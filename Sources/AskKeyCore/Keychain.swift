import Foundation
import Security

public enum AddResult: Equatable, Sendable {
    case added
    case duplicate
}

public protocol Keychain {
    func addIndex(_ name: SecretName, policy: Policy) throws -> AddResult
    func index() throws -> [SecretName: Policy]
    func deleteIndex(_ name: SecretName) throws
    func addProtected(_ name: SecretName, value: Data, accessControl: SecAccessControl) throws -> AddResult
}
