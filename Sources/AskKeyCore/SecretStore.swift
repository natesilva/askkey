import Foundation
import Security

public struct SecretStore {
    private let keychain: any Keychain
    private let accessControl: (Policy) throws -> SecAccessControl

    public init(
        keychain: any Keychain,
        accessControl: @escaping (Policy) throws -> SecAccessControl = makeAccessControl
    ) {
        self.keychain = keychain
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

    public func list() throws -> [(name: SecretName, policy: Policy)] {
        try keychain.index()
            .map { (name: $0.key, policy: $0.value) }
            .sorted { $0.name.description < $1.name.description }
    }
}
