import Foundation

public struct SecretExportPayload: Equatable, Sendable {
    public struct Record: Equatable, Sendable {
        public let name: SecretName
        public let value: Data
        public let created: Date?
        public let modified: Date?

        public init(name: SecretName, value: Data, created: Date? = nil, modified: Date? = nil) {
            self.name = name
            self.value = value
            self.created = created
            self.modified = modified
        }
    }

    public static let version = 1

    public let records: [Record]

    public init(records: [Record]) throws {
        guard !records.isEmpty else {
            throw AskKeyError(.invalidInput, localized: "the file holds no secrets")
        }
        self.records = records
    }

    public func encoded() throws -> Data {
        let wire = Wire(
            version: Self.version,
            secrets: records.map {
                WireRecord(
                    name: $0.name.description,
                    value: String(decoding: $0.value, as: UTF8.self),
                    created: $0.created,
                    modified: $0.modified)
            })
        return try Self.encoder.encode(wire)
    }

    public static func decode(_ data: Data) throws -> SecretExportPayload {
        let wire: Wire
        do {
            wire = try decoder.decode(Wire.self, from: data)
        } catch {
            throw AskKeyError(.invalidInput, localized: "the file does not hold a valid askkey export payload")
        }
        guard wire.version == version else {
            throw AskKeyError(.invalidInput, localized: "the file uses export format version \(wire.version); this askkey reads version \(version)")
        }
        var records: [Record] = []
        var seen = Set<String>()
        for secret in wire.secrets {
            let name: SecretName
            do {
                name = try SecretName(secret.name)
            } catch {
                throw AskKeyError(.invalidInput, localized: "the name '\(secret.name)' in the file is not a valid askkey name")
            }
            guard seen.insert(secret.name).inserted else {
                throw AskKeyError(.invalidInput, localized: "the name '\(secret.name)' appears twice in the file")
            }
            let value = Data(secret.value.utf8)
            guard SecretStore.isSingleLineText(value) else {
                throw AskKeyError(.invalidInput, localized: "the value of '\(name.description)' in the file is not single-line text")
            }
            records.append(Record(name: name, value: value, created: secret.created, modified: secret.modified))
        }
        return try SecretExportPayload(records: records)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let format = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(format))
        }
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        let format = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            let pattern = /\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d+(Z|[+-]\d{2}:\d{2})/
            guard raw.wholeMatch(of: pattern) != nil, let date = try? format.parse(raw) else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "the date '\(raw)' is not valid ISO 8601")
            }
            return date
        }
        return decoder
    }()
}

private struct Wire: Codable {
    var version: Int
    var secrets: [WireRecord]
}

private struct WireRecord: Codable {
    var name: String
    var value: String
    var created: Date?
    var modified: Date?
}

public enum SecretExport {
    public static func perform(
        store: SecretStore,
        file: String,
        passphrase: () throws -> Data = { try SecretInput.exportPassphrase() },
        writeArchive: (SecretExportPayload, Data, URL) throws -> Void = { payload, secret, destination in
            try EncryptedArchive.write(payload: try payload.encoded(), passphrase: secret, destination: destination)
        }
    ) throws -> String {
        let secrets = try store.list()
        guard !secrets.isEmpty else {
            throw AskKeyError(.invalidInput, localized: "there are no secrets to export")
        }
        // A name without an extension gets .aea; the written name, kept as typed, is used everywhere.
        let written = URL(filePath: file).pathExtension.isEmpty ? file + ".aea" : file
        let destination = URL(filePath: written)
        guard !FileManager.default.fileExists(atPath: destination.path()) else {
            throw AskKeyError(.invalidInput, localized: "'\(written)' already exists. Choose another name")
        }
        guard FileManager.default.isWritableFile(atPath: destination.deletingLastPathComponent().path()) else {
            throw AskKeyError(.invalidInput, localized: "cannot write in the folder of '\(written)'")
        }
        let access = Access.export(secrets.map(\.name), file: written)
        _ = try access.reason()
        let secret = try passphrase()
        let values = try store.release(access)
        var records: [SecretExportPayload.Record] = []
        for item in secrets {
            guard let value = values[item.name] else {
                throw AskKeyError(.unreadable, localized: "'\(item.name.description)' can no longer be read")
            }
            records.append(SecretExportPayload.Record(
                name: item.name, value: value, created: item.created, modified: item.modified))
        }
        let payload = try SecretExportPayload(records: records)
        do {
            try writeArchive(payload, secret, destination)
        } catch is EncryptedArchive.DestinationExists {
            throw AskKeyError(.invalidInput, localized: "'\(written)' already exists. Choose another name")
        }
        return Self.report(payload, to: written)
    }

    static func report(_ payload: SecretExportPayload, to file: String) -> String {
        var lines = [String(localized: "Exported \(count(payload.records.count)) to \(file)", bundle: .app)]
        for record in payload.records {
            lines.append("\(record.name)\t" + String(localized: "created \(date(record.created))", bundle: .app) + "\t" + String(localized: "modified \(date(record.modified))", bundle: .app))
        }
        return lines.joined(separator: "\n")
    }

    static func date(_ value: Date?) -> String {
        value?.formatted(date: .abbreviated, time: .shortened) ?? String(localized: "not recorded", bundle: .app)
    }

    private static func count(_ total: Int) -> String {
        total == 1 ? String(localized: "1 secret", bundle: .app) : String(localized: "\(total) secrets", bundle: .app)
    }
}

public enum SecretImport {
    public static func perform(
        store: SecretStore,
        file: String,
        passphrase: () throws -> Data = { try SecretInput.importPassphrase() },
        readPayload: (String, Data) throws -> SecretExportPayload = {
            try EncryptedArchive.withPayload(URL(filePath: $0), passphrase: $1) { $0 }
        }
    ) throws -> String {
        let secret = try passphrase()
        let payload = try readPayload(file, secret)
        let results = try store.restore(
            payload.records.map { RestoreRecord(name: $0.name, value: $0.value) }, file: file)
        return report(results: results, payload: payload, from: file)
    }

    static func report(results: [RestoreResult], payload: SecretExportPayload, from file: String) -> String {
        let dates = Dictionary(payload.records.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        let restored = results.filter { Self.restored($0) }
        var lines = [String(localized: "Restored \(restored.count) of \(results.count) secrets from \(file)", bundle: .app)]
        for result in results {
            switch result {
            case .restored(let name):
                let record = dates[name]
                lines.append(
                    "\(name)\t" + String(localized: "restored", bundle: .app)
                        + "\t" + String(localized: "created \(SecretExport.date(record?.created))", bundle: .app)
                        + "\t" + String(localized: "modified \(SecretExport.date(record?.modified))", bundle: .app))
            case .skipped(let name, let reason):
                lines.append("\(name)\t" + String(localized: "skipped", bundle: .app) + "\t\(reason)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func restored(_ result: RestoreResult) -> Bool {
        if case .restored = result { return true }
        return false
    }
}
