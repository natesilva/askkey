import Foundation
import LocalAuthentication
import Security

/// One secret to write during an import restore.
public struct RestoreRecord: Sendable {
    public let name: SecretName
    public let value: Data

    public init(name: SecretName, value: Data) {
        self.name = name
        self.value = value
    }
}

/// The outcome of one record during an import restore.
public enum RestoreResult: Equatable, Sendable {
    case restored(SecretName)
    case skipped(SecretName, reason: String)
}

public struct SecretStore: Sendable {
    private let keychain: any Keychain
    private let approver: any Approver
    private let accessControl: @Sendable () throws -> SecAccessControl

    public init(
        keychain: any Keychain,
        approver: any Approver = LocalApprover(),
        accessControl: @escaping @Sendable () throws -> SecAccessControl = makeAccessControl
    ) {
        self.keychain = keychain
        self.approver = approver
        self.accessControl = accessControl
    }

    public func add(_ name: SecretName, value: Data) throws {
        try requireText(value)
        let control = try accessControl()
        guard try keychain.addIndex(name, data: indexData()) == .added else {
            throw AskKeyError.nameExists(name)
        }

        let result: AddResult
        do {
            result = try keychain.addProtected(name, value: value, accessControl: control)
        } catch {
            try keychain.deleteIndex(name)
            throw error
        }

        // The index entry stays, so that `remove` can reach a protected item that had no entry.
        if result == .duplicate {
            throw AskKeyError.nameExists(name)
        }
    }

    public func set(_ name: SecretName, value: Data) throws {
        do {
            try add(name, value: value)
        } catch let error as AskKeyError where error.status == .nameExists {
            try replace(name, value: value)
        }
    }

    public func release(_ access: Access) throws -> [SecretName: Data] {
        try requireExisting(access.names)
        let context = try approver.approve(reason: access.reason())
        defer { context.invalidate() }

        var values: [SecretName: Data] = [:]
        for name in access.names {
            guard let value = try keychain.readProtected(name, context: context) else {
                throw AskKeyError(.unreadable, localized: "'\(name.description)' can no longer be read. Run 'askkey remove \(name.description)', then set it again")
            }
            values[name] = value
        }
        return values
    }

    /// Approves once for the whole set, then writes every record with the authenticated
    /// context the approval produced. A refusal throws before any write; a write that
    /// fails is skipped for the report, and the rest still land.
    public func restore(_ records: [RestoreRecord], file: String) throws -> [RestoreResult] {
        let index = Set(try keychain.index().map(\.name))
        let replaces = records.map(\.name).filter { index.contains($0) }
        let context = try approver.approve(
            reason: try Access.restore(records.map(\.name), replaces: replaces, file: file).reason())
        defer { context.invalidate() }
        let control = try accessControl()

        var results: [RestoreResult] = []
        for record in records {
            do {
                try requireText(record.value)
                try writeRecord(record, replaces: index.contains(record.name), context: context, control: control)
                results.append(.restored(record.name))
            } catch let error as AskKeyError {
                results.append(.skipped(record.name, reason: error.message))
            }
        }
        return results
    }

    /// Writes one record so that the index entry and the value item stay consistent: either
    /// both exist or neither does. A name that another run removes or adds while the approval
    /// is open leaves no unlisted value behind; the caller reports it for a re-run.
    private func writeRecord(
        _ record: RestoreRecord, replaces: Bool, context: LAContext, control: SecAccessControl
    ) throws {
        let name = record.name
        let stamp = indexData()
        var reservedIndex = false
        if replaces {
            if try keychain.updateProtected(name, value: record.value, context: context) {
                try? keychain.updateIndex(name, data: stamp)
                return
            }
            // The name was removed while the approval was open: reserve its index again.
            if (try keychain.addIndex(name, data: stamp)) == .added {
                reservedIndex = true
            }
        } else {
            guard try keychain.addIndex(name, data: stamp) == .added else {
                throw AskKeyError.nameExists(name)
            }
            reservedIndex = true
        }
        let added: AddResult
        do {
            added = try keychain.addProtected(name, value: record.value, accessControl: control)
        } catch {
            if reservedIndex {
                try? keychain.deleteIndex(name)
            }
            throw error
        }
        guard added == .added else {
            throw AskKeyError(.other, localized: "the name '\(name.description)' changed while the approval was open. Run the import again")
        }
        try? keychain.updateIndex(name, data: stamp)
    }

    public func replace(_ name: SecretName, value: Data) throws {
        try requireExisting([name])
        try requireText(value)
        let control = try accessControl()
        let context = try approver.approve(reason: Access.replace(name).reason())
        defer { context.invalidate() }

        try writeRecord(RestoreRecord(name: name, value: value), replaces: true, context: context, control: control)
    }

    public func remove(_ name: SecretName) throws {
        try requireExisting([name])
        let context = try approver.approve(reason: Access.delete(name).reason())
        defer { context.invalidate() }

        try keychain.deleteProtected(name)
        try keychain.deleteIndex(name)
    }

    public func requireExisting(_ names: [SecretName]) throws {
        let index = Set(try keychain.index().map(\.name))
        for name in names where !index.contains(name) {
            throw AskKeyError(.unknownName, localized: "there is no secret named '\(name.description)'")
        }
    }

    public func list() throws -> [Secret] {
        try keychain.index().sorted { $0.name.description < $1.name.description }
    }

    static func isSingleLineText(_ value: Data) -> Bool {
        guard let text = String(data: value, encoding: .utf8) else {
            return false
        }
        return !text.contains("\u{0000}") && !text.contains(where: { $0.isNewline })
    }

    private func requireText(_ value: Data) throws {
        guard Self.isSingleLineText(value) else {
            throw AskKeyError(.invalidInput, localized: "the value must be single-line text")
        }
    }

    private func indexData() -> Data {
        Data(Date().formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)).utf8)
    }
}
