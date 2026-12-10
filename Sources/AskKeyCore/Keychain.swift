import Foundation
import LocalAuthentication
import Security

public enum AddResult: Equatable, Sendable {
    case added
    case duplicate
}

public protocol Keychain: Sendable {
    func addIndex(_ name: SecretName, data: Data) throws -> AddResult
    func index() throws -> [Secret]
    func updateIndex(_ name: SecretName, data: Data) throws
    func deleteIndex(_ name: SecretName) throws
    func addProtected(_ name: SecretName, value: Data, accessControl: SecAccessControl) throws -> AddResult
    func updateProtected(_ name: SecretName, value: Data, context: LAContext) throws -> Bool
    func readProtected(_ name: SecretName, context: LAContext) throws -> Data?
    func deleteProtected(_ name: SecretName) throws
}
