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
            throw AskKeyError.nameExists(name, policy: try keychain.index()[name] ?? nil)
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
        let policies = try policies(of: access.names)
        let reason = try access.reason()
        let context = try approver.approve(.policy(policies.max() ?? .biometryOnly), reason: reason)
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
        let policy = try entry(name)
        let requirement: Requirement = policy == .biometryOnly ? .anyBiometry : .policy(policy ?? .standard)
        let context = try approver.approve(requirement, reason: Access.delete(name).reason())
        defer { context.invalidate() }

        try keychain.deleteProtected(name)
        try keychain.deleteIndex(name)
    }

    public func requireExisting(_ names: [SecretName]) throws {
        _ = try policies(of: names)
    }

    public func requireAbsent(_ name: SecretName) throws {
        if let policy = try keychain.index()[name] {
            throw AskKeyError.nameExists(name, policy: policy)
        }
    }

    private func entry(_ name: SecretName) throws -> Policy? {
        guard let policy = try keychain.index()[name] else {
            throw AskKeyError(.unknownName, "there is no secret named '\(name)'")
        }
        return policy
    }

    private func policies(of names: [SecretName]) throws -> [Policy] {
        try names.map { name in
            guard let policy = try entry(name) else {
                throw AskKeyError(
                    .unreadable, "'\(name)' has a policy that this build does not know. Run 'askkey remove \(name)'")
            }
            return policy
        }
    }

    public func list() throws -> [(name: SecretName, policy: Policy?)] {
        try keychain.index()
            .map { (name: $0.key, policy: $0.value) }
            .sorted { $0.name.description < $1.name.description }
    }
}
