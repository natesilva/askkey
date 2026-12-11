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
            throw AskKeyError(.invalidInput, "the file holds no secrets")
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
            throw AskKeyError(.invalidInput, "the file does not hold a valid askkey export payload")
        }
        guard wire.version == version else {
            throw AskKeyError(
                .invalidInput,
                "the file uses export format version \(wire.version); this askkey reads version \(version)")
        }
        var records: [Record] = []
        var seen = Set<String>()
        for secret in wire.secrets {
            let name: SecretName
            do {
                name = try SecretName(secret.name)
            } catch {
                throw AskKeyError(.invalidInput, "the name '\(secret.name)' in the file is not a valid askkey name")
            }
            guard seen.insert(secret.name).inserted else {
                throw AskKeyError(.invalidInput, "the name '\(secret.name)' appears twice in the file")
            }
            guard let value = secret.value.data(using: .utf8), !value.contains(0),
                  !secret.value.contains(where: { $0.isNewline })
            else {
                throw AskKeyError(.invalidInput, "the value of '\(name)' in the file is not single-line text")
            }
            records.append(Record(name: name, value: value, created: secret.created, modified: secret.modified))
        }
        return try SecretExportPayload(records: records)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Self.isoString(date))
        }
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            guard let date = Self.isoDate(raw) else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "the date '\(raw)' is not valid ISO 8601")
            }
            return date
        }
        return decoder
    }()

    private static func isoString(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private static func isoDate(_ raw: String) -> Date? {
        let precise = ISO8601DateFormatter()
        precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = precise.date(from: raw) {
            return date
        }
        let whole = ISO8601DateFormatter()
        whole.formatOptions = [.withInternetDateTime]
        return whole.date(from: raw)
    }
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
        writeImage: (SecretExportPayload, Data, URL) throws -> String? = { payload, secret, destination in
            try EncryptedImage.write(payload: try payload.encoded(), passphrase: secret, destination: destination)
        }
    ) throws -> String {
        let secrets = try store.list()
        guard !secrets.isEmpty else {
            throw AskKeyError(.invalidInput, "there are no secrets to export")
        }
        // A name without an extension gets .dmg; the written name, kept as typed, is used everywhere.
        let written = URL(filePath: file).pathExtension.isEmpty ? file + ".dmg" : file
        let destination = URL(filePath: written)
        guard !FileManager.default.fileExists(atPath: destination.path()) else {
            throw AskKeyError(.invalidInput, "'\(written)' already exists. Choose another name")
        }
        let access = Access.export(secrets.map(\.name), file: written)
        _ = try access.reason()
        let secret = try passphrase()
        let values = try store.release(access)
        var records: [SecretExportPayload.Record] = []
        for item in secrets {
            guard let value = values[item.name] else {
                throw AskKeyError(.unreadable, "'\(item.name)' can no longer be read")
            }
            records.append(SecretExportPayload.Record(
                name: item.name, value: value, created: item.created, modified: item.modified))
        }
        let payload = try SecretExportPayload(records: records)
        let warning = try writeImage(payload, secret, destination)
        let report = Self.report(payload, to: written)
        guard let warning else {
            return report
        }
        return "\(report)\n\(warning)"
    }

    static func report(_ payload: SecretExportPayload, to file: String) -> String {
        var lines = ["Exported \(count(payload.records.count)) to \(file)"]
        for record in payload.records {
            lines.append("\(record.name)\tcreated \(date(record.created))\tmodified \(date(record.modified))")
        }
        return lines.joined(separator: "\n")
    }

    static func date(_ value: Date?) -> String {
        value?.formatted(date: .abbreviated, time: .shortened) ?? "not recorded"
    }

    private static func count(_ total: Int) -> String {
        total == 1 ? "1 secret" : "\(total) secrets"
    }
}

public enum SecretImport {
    public static func perform(
        store: SecretStore,
        file: String,
        passphrase: () throws -> Data = { try SecretInput.importPassphrase() },
        readPayload: (String, Data) throws -> SecretExportPayload = {
            try EncryptedImage.withPayload(URL(filePath: $0), passphrase: $1) { $0 }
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
        var lines = ["Restored \(restored.count) of \(results.count) secrets from \(file)"]
        for result in results {
            switch result {
            case .restored(let name):
                let record = dates[name]
                lines.append(
                    "\(name)\trestored\tcreated \(SecretExport.date(record?.created))\tmodified \(SecretExport.date(record?.modified))")
            case .skipped(let name, let reason):
                lines.append("\(name)\tskipped\t\(reason)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func restored(_ result: RestoreResult) -> Bool {
        if case .restored = result { return true }
        return false
    }
}
