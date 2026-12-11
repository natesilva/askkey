import Foundation
import LocalAuthentication
import Security

@testable import AskKeyCore

final class FakeKeychain: Keychain, @unchecked Sendable {
    var names: Set<SecretName> = []
    var indexData: [SecretName: Data] = [:]
    var created: [SecretName: Date] = [:]
    var modified: [SecretName: Date] = [:]
    var values: [SecretName: Data] = [:]
    var operations: [String] = []
    var readContexts: [LAContext] = []
    var updateContexts: [LAContext] = []
    var protectedFailure: AskKeyError?
    var updateFailure: AskKeyError?
    var indexUpdateFailure: AskKeyError?

    func addIndex(_ name: SecretName, data: Data) -> AddResult {
        operations.append("addIndex")
        guard !names.contains(name) else { return .duplicate }
        names.insert(name)
        indexData[name] = data
        return .added
    }

    func index() -> [Secret] {
        names.map { Secret(name: $0, created: created[$0], modified: modified[$0]) }
    }

    func updateIndex(_ name: SecretName, data: Data) throws {
        operations.append("updateIndex")
        if let indexUpdateFailure { throw indexUpdateFailure }
        indexData[name] = data
    }

    func deleteIndex(_ name: SecretName) {
        operations.append("deleteIndex")
        names.remove(name)
    }

    func addProtected(_ name: SecretName, value: Data, accessControl: SecAccessControl) throws -> AddResult {
        operations.append("addProtected")
        if let protectedFailure { throw protectedFailure }
        guard values[name] == nil else { return .duplicate }
        values[name] = value
        return .added
    }

    func updateProtected(_ name: SecretName, value: Data, context: LAContext) throws -> Bool {
        operations.append("updateProtected")
        updateContexts.append(context)
        if let updateFailure { throw updateFailure }
        guard values[name] != nil else { return false }
        values[name] = value
        return true
    }

    func readProtected(_ name: SecretName, context: LAContext) -> Data? {
        operations.append("readProtected")
        readContexts.append(context)
        return values[name]
    }

    func deleteProtected(_ name: SecretName) {
        operations.append("deleteProtected")
        values[name] = nil
    }
}

final class FakeApprover: Approver, @unchecked Sendable {
    var requests: [String] = []
    var refusal: AskKeyError?
    var onApprove: (() -> Void)?
    var responses: [LAContext] = []

    func approve(reason: String) throws -> LAContext {
        requests.append(reason)
        onApprove?()
        if let refusal { throw refusal }
        let context = LAContext()
        responses.append(context)
        return context
    }
}
