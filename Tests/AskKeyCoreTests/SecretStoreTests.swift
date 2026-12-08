import Foundation
import LocalAuthentication
import Security
import Testing

@testable import AskKeyCore

private final class FakeKeychain: Keychain {
    var entries: [SecretName: Policy?] = [:]
    var values: [SecretName: Data] = [:]
    var operations: [String] = []
    var protectedFailure: AskKeyError?

    func addIndex(_ name: SecretName, policy: Policy) -> AddResult {
        operations.append("addIndex")
        guard entries[name] == nil else { return .duplicate }
        entries[name] = policy
        return .added
    }

    func index() -> [SecretName: Policy?] { entries }

    func deleteIndex(_ name: SecretName) {
        operations.append("deleteIndex")
        entries[name] = nil
    }

    func addProtected(_ name: SecretName, value: Data, accessControl: SecAccessControl) throws -> AddResult {
        operations.append("addProtected")
        if let protectedFailure { throw protectedFailure }
        guard values[name] == nil else { return .duplicate }
        values[name] = value
        return .added
    }

    func readProtected(_ name: SecretName, context: LAContext) -> Data? { values[name] }

    func deleteProtected(_ name: SecretName) {
        operations.append("deleteProtected")
        values[name] = nil
    }
}

private final class FakeApprover: Approver {
    var requests: [(requirement: Requirement, reason: String)] = []
    var refusal: AskKeyError?

    func approve(_ requirement: Requirement, reason: String) throws -> LAContext {
        requests.append((requirement, reason))
        if let refusal { throw refusal }
        return LAContext()
    }
}

private func stored(_ secrets: [(String, Policy)]) throws -> FakeKeychain {
    let keychain = FakeKeychain()
    for (raw, policy) in secrets {
        let name = try SecretName(raw)
        keychain.entries[name] = policy
        keychain.values[name] = Data(raw.utf8)
    }
    return keychain
}

private let value = Data("secret".utf8)

private func status(of body: () throws -> Void) -> AskKeyError.Status? {
    do {
        try body()
        return nil
    } catch {
        return (error as? AskKeyError)?.status
    }
}

@Test func addWritesIndexBeforeProtectedItem() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")

    try SecretStore(keychain: keychain).add(name, value: value, policy: .biometryOnly)

    #expect(keychain.operations == ["addIndex", "addProtected"])
    #expect(keychain.entries == [name: .biometryOnly])
    #expect(keychain.values == [name: value])
}

@Test func addOfExistingNameChangesNothing() throws {
    let keychain = FakeKeychain()
    let store = SecretStore(keychain: keychain)
    let name = try SecretName("token")
    try store.add(name, value: value, policy: .standard)

    #expect(status { try store.add(name, value: Data("other".utf8), policy: .biometryOnly) } == .nameExists)
    #expect(keychain.entries == [name: .standard])
    #expect(keychain.values == [name: value])
}

@Test func failedAccessControlStoresNothing() throws {
    let keychain = FakeKeychain()
    let store = SecretStore(keychain: keychain) { _ in
        throw AskKeyError(.approvalNotPossible, "no biometry")
    }
    let name = try SecretName("token")

    #expect(status { try store.add(name, value: value, policy: .biometryOnly) } == .approvalNotPossible)
    #expect(keychain.operations.isEmpty)
}

@Test func failedProtectedAddRemovesIndexEntry() throws {
    let keychain = FakeKeychain()
    keychain.protectedFailure = AskKeyError(.other, "failed")
    let name = try SecretName("token")

    #expect(status { try SecretStore(keychain: keychain).add(name, value: value, policy: .standard) } == .other)
    #expect(keychain.entries.isEmpty)
}

@Test func protectedItemWithoutIndexEntryGetsOne() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.values[name] = value

    #expect(status { try SecretStore(keychain: keychain).add(name, value: value, policy: .standard) } == .nameExists)
    #expect(keychain.entries == [name: .standard])
}

@Test func interruptedAddStaysListed() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.entries[name] = .standard

    #expect(try SecretStore(keychain: keychain).list().map(\.name) == [name])
}

@Test func listIsSortedByName() throws {
    let keychain = FakeKeychain()
    keychain.entries = [try SecretName("b"): .biometryOnly, try SecretName("a"): .standard]

    #expect(try SecretStore(keychain: keychain).list().map(\.name.description) == ["a", "b"])
}

@Test func releaseAsksOnceWithTheStrictestPolicy() throws {
    let keychain = try stored([("a", .standard), ("b", .biometryOnly), ("c", .standard)])
    let approver = FakeApprover()
    let names = try ["a", "b", "c"].map { try SecretName($0) }

    let values = try SecretStore(keychain: keychain, approver: approver)
        .release(.exec(names, program: "/bin/ls", arguments: []))

    #expect(values.count == 3)
    #expect(approver.requests.map(\.requirement) == [.policy(.biometryOnly)])
}

@Test func unknownNameFailsBeforeApproval() throws {
    let approver = FakeApprover()
    let store = SecretStore(keychain: try stored([("a", .standard)]), approver: approver)
    let names = try ["a", "missing"].map { try SecretName($0) }

    #expect(status { _ = try store.release(.exec(names, program: "/bin/ls", arguments: [])) } == .unknownName)
    #expect(approver.requests.isEmpty)
}

@Test func missingProtectedItemIsUnreadable() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.entries[name] = .standard

    #expect(status { _ = try SecretStore(keychain: keychain, approver: FakeApprover()).release(.get(name)) } == .unreadable)
}

@Test func refusalChangesNothing() throws {
    let keychain = try stored([("token", .standard)])
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "no")
    let store = SecretStore(keychain: keychain, approver: approver)
    let name = try SecretName("token")

    #expect(status { try store.remove(name) } == .refused)
    #expect(status { try store.replace(name, value: value) } == .refused)
    #expect(status { _ = try store.release(.get(name)) } == .refused)
    #expect(keychain.operations.isEmpty)
}

@Test func replaceKeepsThePolicy() throws {
    let keychain = try stored([("token", .biometryOnly)])
    let approver = FakeApprover()
    let name = try SecretName("token")

    try SecretStore(keychain: keychain, approver: approver).replace(name, value: value)

    #expect(approver.requests.map(\.requirement) == [.policy(.biometryOnly)])
    #expect(keychain.operations == ["deleteProtected", "addProtected"])
    #expect(keychain.entries == [name: .biometryOnly])
    #expect(keychain.values == [name: value])
}

@Test(arguments: [(Policy.biometryOnly, Requirement.anyBiometry), (.standard, .policy(.standard))])
func removeDeletesTheProtectedItemFirst(_ policy: Policy, _ requirement: Requirement) throws {
    let keychain = try stored([("token", policy)])
    let approver = FakeApprover()

    try SecretStore(keychain: keychain, approver: approver).remove(SecretName("token"))

    #expect(approver.requests.map(\.requirement) == [requirement])
    #expect(keychain.operations == ["deleteProtected", "deleteIndex"])
    #expect(keychain.entries.isEmpty)
}

@Test func lockedKeychainMeansApprovalIsNotPossible() {
    #expect(DataProtectionKeychain.failure("x", errSecInteractionNotAllowed).status == .approvalNotPossible)
    #expect(DataProtectionKeychain.failure("x", errSecAuthFailed).status == .other)
}

@Test func replaceRepairsAnInterruptedAdd() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.entries[name] = .standard
    let store = SecretStore(keychain: keychain, approver: FakeApprover())

    try store.replace(name, value: value)

    #expect(keychain.values == [name: value])
}

@Test func existingNameMessageStatesThePolicy() throws {
    let store = SecretStore(keychain: try stored([("token", .standard)]), approver: FakeApprover())

    #expect {
        try store.requireAbsent(SecretName("token"))
    } throws: { error in
        let message = (error as? AskKeyError)?.message ?? ""
        return ["default policy", "askkey remove token", "--replace token"].allSatisfy(message.contains)
    }
}

@Test func unrecognizedEntryCanOnlyBeDeleted() throws {
    let keychain = try stored([("good", .standard)])
    let name = try SecretName("odd")
    keychain.entries.updateValue(nil, forKey: name)
    let approver = FakeApprover()
    let store = SecretStore(keychain: keychain, approver: approver)

    #expect(status { _ = try store.release(.get(name)) } == .unreadable)
    #expect(status { try store.replace(name, value: value) } == .unreadable)
    #expect(approver.requests.isEmpty)
    _ = try store.release(.get(SecretName("good")))
    try store.remove(name)
    #expect(approver.requests.map(\.requirement) == [.policy(.standard), .policy(.standard)])
    #expect(keychain.entries[name] == nil)
}
