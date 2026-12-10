import Foundation
import Security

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
            throw AskKeyError(.nameExists, "'\(name)' already exists. Run 'askkey remove \(name)', then add it again")
        }
    }

    public func release(_ access: Access) throws -> [SecretName: Data] {
        try requireExisting(access.names)
        let context = try approver.approve(reason: access.reason())
        defer { context.invalidate() }

        var values: [SecretName: Data] = [:]
        for name in access.names {
            guard let value = try keychain.readProtected(name, context: context) else {
                throw AskKeyError(
                    .unreadable, "'\(name)' can no longer be read. Run 'askkey remove \(name)', then add it again")
            }
            values[name] = value
        }
        return values
    }

    public func replace(_ name: SecretName, value: Data) throws {
        try requireExisting([name])
        try requireText(value)
        let control = try accessControl()
        let context = try approver.approve(reason: Access.replace(name).reason())
        defer { context.invalidate() }

        if try keychain.updateProtected(name, value: value, context: context) == false {
            guard try keychain.addProtected(name, value: value, accessControl: control) == .added else {
                throw AskKeyError(.other, "cannot replace '\(name)'")
            }
        }
        try? keychain.updateIndex(name, data: indexData())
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
            throw AskKeyError(.unknownName, "there is no secret named '\(name)'")
        }
    }

    public func requireAbsent(_ name: SecretName) throws {
        if try keychain.index().contains(where: { $0.name == name }) {
            throw AskKeyError.nameExists(name)
        }
    }

    public func list() throws -> [Secret] {
        try keychain.index().sorted { $0.name.description < $1.name.description }
    }

    private func requireText(_ value: Data) throws {
        guard let text = String(data: value, encoding: .utf8),
              !text.contains("\u{0000}"),
              !text.contains(where: { $0.isNewline }) else {
            throw AskKeyError(.invalidInput, "the value must be single-line text")
        }
    }

    private func indexData() -> Data {
        Data(Date().formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)).utf8)
    }
}
