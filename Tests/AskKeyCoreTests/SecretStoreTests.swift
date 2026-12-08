import Foundation
import Security
import Testing

@testable import AskKeyCore

private final class FakeKeychain: Keychain {
    var entries: [SecretName: Policy] = [:]
    var values: [SecretName: Data] = [:]
    var operations: [String] = []
    var protectedFailure: AskKeyError?

    func addIndex(_ name: SecretName, policy: Policy) -> AddResult {
        operations.append("addIndex")
        guard entries[name] == nil else { return .duplicate }
        entries[name] = policy
        return .added
    }

    func index() -> [SecretName: Policy] { entries }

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

    try SecretStore(keychain: keychain).add(name, value: value, policy: .watch)

    #expect(keychain.operations == ["addIndex", "addProtected"])
    #expect(keychain.entries == [name: .watch])
    #expect(keychain.values == [name: value])
}

@Test func addOfExistingNameChangesNothing() throws {
    let keychain = FakeKeychain()
    let store = SecretStore(keychain: keychain)
    let name = try SecretName("token")
    try store.add(name, value: value, policy: .standard)

    #expect(status { try store.add(name, value: Data("other".utf8), policy: .watch) } == .nameExists)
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
    keychain.entries = [try SecretName("b"): .watch, try SecretName("a"): .standard]

    #expect(try SecretStore(keychain: keychain).list().map(\.name.description) == ["a", "b"])
}
