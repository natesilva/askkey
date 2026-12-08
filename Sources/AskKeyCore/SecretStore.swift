import Foundation
import Security

public struct SecretStore {
    private let keychain: any Keychain
    private let approver: any Approver
    private let accessControl: (Policy) throws -> SecAccessControl

    public init(
        keychain: any Keychain,
        approver: any Approver = LocalApprover(),
        accessControl: @escaping (Policy) throws -> SecAccessControl = makeAccessControl
    ) {
        self.keychain = keychain
        self.approver = approver
        self.accessControl = accessControl
    }

    public func add(_ name: SecretName, value: Data, policy: Policy) throws {
        let control = try accessControl(policy)
        guard try keychain.addIndex(name, policy: policy) == .added else {
            throw AskKeyError(.nameExists, "'\(name)' already exists")
        }

        let result: AddResult
        do {
            result = try keychain.addProtected(name, value: value, accessControl: control)
        } catch {
            try keychain.deleteIndex(name)
            throw error
        }

        // The index entry stays, so that `rm` can reach a protected item that had no entry.
        if result == .duplicate {
            throw AskKeyError(.nameExists, "'\(name)' already exists. Run 'askkey rm \(name)', then add it again")
        }
    }

    public func release(_ access: Access) throws -> [SecretName: Data] {
        let policies = try policies(of: access.names)
        let reason = try access.reason()
        let context = try approver.approve(.policy(policies.max() ?? .biometryOnly), reason: reason)
        defer { context.invalidate() }

        var values: [SecretName: Data] = [:]
        for name in access.names {
            guard let value = try keychain.readProtected(name, context: context) else {
                throw AskKeyError(
                    .unreadable, "'\(name)' can no longer be read. Run 'askkey rm \(name)', then add it again")
            }
            values[name] = value
        }
        return values
    }

    public func replace(_ name: SecretName, value: Data) throws {
        let policy = try policies(of: [name])[0]
        let control = try accessControl(policy)
        let context = try approver.approve(.policy(policy), reason: Access.replace(name).reason())
        defer { context.invalidate() }

        try keychain.deleteProtected(name)
        guard try keychain.addProtected(name, value: value, accessControl: control) == .added else {
            throw AskKeyError(.other, "cannot replace '\(name)'")
        }
    }

    public func remove(_ name: SecretName) throws {
        let policy = try policies(of: [name])[0]
        let requirement: Requirement = policy == .biometryOnly ? .anyBiometry : .policy(policy)
        let context = try approver.approve(requirement, reason: Access.delete(name).reason())
        defer { context.invalidate() }

        try keychain.deleteProtected(name)
        try keychain.deleteIndex(name)
    }

    public func requireExisting(_ names: [SecretName]) throws {
        _ = try policies(of: names)
    }

    private func policies(of names: [SecretName]) throws -> [Policy] {
        let index = try keychain.index()
        return try names.map { name in
            guard let policy = index[name] else {
                throw AskKeyError(.unknownName, "there is no secret named '\(name)'")
            }
            return policy
        }
    }

    public func list() throws -> [(name: SecretName, policy: Policy)] {
        try keychain.index()
            .map { (name: $0.key, policy: $0.value) }
            .sorted { $0.name.description < $1.name.description }
    }
}
