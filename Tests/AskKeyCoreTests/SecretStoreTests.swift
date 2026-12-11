import Foundation
import Testing

@testable import AskKeyCore

private func stored(_ secrets: [String]) throws -> FakeKeychain {
    let keychain = FakeKeychain()
    for raw in secrets {
        let name = try SecretName(raw)
        keychain.names.insert(name)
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

    try SecretStore(keychain: keychain).add(name, value: value)

    #expect(keychain.operations == ["addIndex", "addProtected"])
    #expect(keychain.names == [name])
    #expect(keychain.values == [name: value])
}

@Test func addOfExistingNameChangesNothing() throws {
    let keychain = FakeKeychain()
    let store = SecretStore(keychain: keychain)
    let name = try SecretName("token")
    try store.add(name, value: value)

    #expect(status { try store.add(name, value: Data("other".utf8)) } == .nameExists)
    #expect(keychain.names == [name])
    #expect(keychain.values == [name: value])
}

@Test func addRejectsAValueThatIsNotSingleLineText() throws {
    let values = [
        Data("a\nb".utf8), Data("a\r".utf8), Data("a\r\nb".utf8), Data("a\u{2028}b".utf8),
        Data("a\u{2029}b".utf8), Data("a\u{0000}b".utf8), Data([0xFF]),
    ]
    for value in values {
        let keychain = FakeKeychain()
        let store = SecretStore(keychain: keychain)

        #expect(status { try store.add(try SecretName("token"), value: value) } == .invalidInput)
        #expect {
            try store.add(try SecretName("token"), value: value)
        } throws: { error in
            (error as? AskKeyError)?.message == "the value must be single-line text"
        }
        #expect(keychain.names.isEmpty)
        #expect(keychain.values.isEmpty)
        #expect(keychain.operations.isEmpty)
    }
}

@Test func replaceOfANonTextValueShowsNoDialogAndKeepsTheOld() throws {
    let keychain = try stored(["token"])
    let approver = FakeApprover()
    let store = SecretStore(keychain: keychain, approver: approver)
    let name = try SecretName("token")

    for value in [Data("a\nb".utf8), Data("a\r".utf8), Data("a\r\nb".utf8), Data("a\u{2028}b".utf8),
                  Data("a\u{2029}b".utf8), Data("a\u{0000}b".utf8), Data([0xFF])] {
        #expect(status { try store.replace(name, value: value) } == .invalidInput)
    }
    #expect(approver.requests.isEmpty)
    #expect(keychain.values[name] == Data("token".utf8))
    #expect(keychain.operations.isEmpty)
}

@Test func failedAccessControlStoresNothing() throws {
    let keychain = FakeKeychain()
    let store = SecretStore(keychain: keychain) {
        throw AskKeyError(.approvalNotPossible, "no protection")
    }
    let name = try SecretName("token")

    #expect(status { try store.add(name, value: value) } == .approvalNotPossible)
    #expect(keychain.operations.isEmpty)
}

@Test func failedProtectedAddRemovesIndexEntry() throws {
    let keychain = FakeKeychain()
    keychain.protectedFailure = AskKeyError(.other, "failed")
    let name = try SecretName("token")

    #expect(status { try SecretStore(keychain: keychain).add(name, value: value) } == .other)
    #expect(keychain.names.isEmpty)
}

@Test func protectedItemWithoutIndexEntryGetsOne() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.values[name] = value

    #expect(status { try SecretStore(keychain: keychain).add(name, value: value) } == .nameExists)
    #expect(keychain.names == [name])
}

@Test func interruptedAddStaysListed() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.names.insert(name)

    #expect(try SecretStore(keychain: keychain).list().map(\.name) == [name])
}

@Test func listIsSortedByName() throws {
    let keychain = FakeKeychain()
    keychain.names = [try SecretName("b"), try SecretName("a")]

    #expect(try SecretStore(keychain: keychain).list().map(\.name.description) == ["a", "b"])
}

@Test func listCarriesTheDatesOfTheIndexItems() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    let created = Date(timeIntervalSince1970: 1_000)
    let modified = Date(timeIntervalSince1970: 2_000)
    keychain.names.insert(name)
    keychain.created[name] = created
    keychain.modified[name] = modified

    #expect(try SecretStore(keychain: keychain).list() == [Secret(name: name, created: created, modified: modified)])
}

@Test func setOnANewNameStoresWithoutApproval() throws {
    let keychain = FakeKeychain()
    let approver = FakeApprover()
    let name = try SecretName("token")

    try SecretStore(keychain: keychain, approver: approver).set(name, value: value)

    #expect(keychain.operations == ["addIndex", "addProtected"])
    #expect(keychain.values == [name: value])
    #expect(approver.requests.isEmpty)
}

@Test func setOnAnExistingNameReplacesAfterApproval() throws {
    let keychain = try stored(["token"])
    let approver = FakeApprover()
    let name = try SecretName("token")

    try SecretStore(keychain: keychain, approver: approver).set(name, value: value)

    #expect(keychain.values == [name: value])
    #expect(approver.requests.count == 1)
    #expect(keychain.operations == ["addIndex", "updateProtected", "updateIndex"])
}

@Test func setReplacesAProtectedItemWithoutAnIndexEntry() throws {
    let keychain = FakeKeychain()
    let approver = FakeApprover()
    let name = try SecretName("token")
    keychain.values[name] = Data("old".utf8)

    try SecretStore(keychain: keychain, approver: approver).set(name, value: value)

    #expect(keychain.values == [name: value])
    #expect(approver.requests.count == 1)
}

@Test func setWithANonTextValueShowsNoDialogAndStoresNothing() throws {
    let values = [Data("a\nb".utf8), Data("a\u{0000}b".utf8), Data([0xFF])]
    for nonText in values {
        let newKeychain = FakeKeychain()
        let newApprover = FakeApprover()
        #expect(status { try SecretStore(keychain: newKeychain, approver: newApprover).set(try SecretName("token"), value: nonText) } == .invalidInput)
        #expect(newKeychain.operations.isEmpty)
        #expect(newApprover.requests.isEmpty)

        let existingKeychain = try stored(["token"])
        let existingApprover = FakeApprover()
        let existingName = try SecretName("token")
        let store = SecretStore(keychain: existingKeychain, approver: existingApprover)
        #expect(status { try store.set(existingName, value: nonText) } == .invalidInput)
        #expect(existingApprover.requests.isEmpty)
        #expect(existingKeychain.values[existingName] == Data("token".utf8))
    }
}

@Test func releaseAsksOnceForEverySecret() throws {
    let keychain = try stored(["a", "b", "c"])
    let approver = FakeApprover()
    let names = try ["a", "b", "c"].map { try SecretName($0) }

    let values = try SecretStore(keychain: keychain, approver: approver)
        .release(.run(names, program: "/bin/ls", arguments: []))

    #expect(values.count == 3)
    #expect(approver.requests.count == 1)
}

@Test func unknownNameFailsBeforeApproval() throws {
    let approver = FakeApprover()
    let store = SecretStore(keychain: try stored(["a"]), approver: approver)
    let names = try ["a", "missing"].map { try SecretName($0) }

    #expect(status { _ = try store.release(.run(names, program: "/bin/ls", arguments: [])) } == .unknownName)
    #expect(approver.requests.isEmpty)
}

@Test func missingProtectedItemIsUnreadable() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.names.insert(name)

    #expect(status { _ = try SecretStore(keychain: keychain, approver: FakeApprover()).release(.get(name)) } == .unreadable)
}

@Test func refusalChangesNothing() throws {
    let keychain = try stored(["token"])
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "no")
    let store = SecretStore(keychain: keychain, approver: approver)
    let name = try SecretName("token")

    #expect(status { try store.remove(name) } == .refused)
    #expect(status { try store.replace(name, value: value) } == .refused)
    #expect(status { _ = try store.release(.get(name)) } == .refused)
    #expect(keychain.operations.isEmpty)
}

@Test func refusedSetReplacementKeepsTheOldValue() throws {
    let keychain = try stored(["token"])
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "no")
    let store = SecretStore(keychain: keychain, approver: approver)
    let name = try SecretName("token")

    #expect(status { try store.set(name, value: value) } == .refused)
    #expect(keychain.values[name] == Data("token".utf8))
    #expect(keychain.operations == ["addIndex"])
}

@Test func replaceUpdatesTheValueItemInPlace() throws {
    let keychain = try stored(["token"])
    let approver = FakeApprover()
    let name = try SecretName("token")

    try SecretStore(keychain: keychain, approver: approver).replace(name, value: value)

    #expect(approver.requests.count == 1)
    #expect(keychain.operations == ["updateProtected", "updateIndex"])
    #expect(keychain.values == [name: value])
}

@Test func replaceAddsTheValueItemWhenItIsMissing() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.names.insert(name)
    let store = SecretStore(keychain: keychain, approver: FakeApprover())

    try store.replace(name, value: value)

    #expect(keychain.operations == ["updateProtected", "addIndex", "addProtected", "updateIndex"])
    #expect(keychain.values == [name: value])
}

@Test func replaceKeepsTheOldValueWhenTheUpdateFails() throws {
    let keychain = try stored(["token"])
    keychain.updateFailure = AskKeyError(.other, "failed")
    let name = try SecretName("token")
    let store = SecretStore(keychain: keychain, approver: FakeApprover())

    #expect(status { try store.replace(name, value: Data("new".utf8)) } == .other)
    #expect(keychain.values[name] == Data("token".utf8))
    #expect(keychain.operations == ["updateProtected"])
}

@Test func replaceCountsAsDoneWhenTheIndexUpdateFails() throws {
    let keychain = try stored(["token"])
    keychain.indexUpdateFailure = AskKeyError(.other, "failed")
    let name = try SecretName("token")

    try SecretStore(keychain: keychain, approver: FakeApprover()).replace(name, value: value)

    #expect(keychain.values == [name: value])
}

@Test func writesTheTimeIntoTheIndexItem() async throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    let store = SecretStore(keychain: keychain, approver: FakeApprover())
    let strategy = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    try store.add(name, value: value)
    let added = try #require(keychain.indexData[name])
    let addedDate = try Date(String(decoding: added, as: UTF8.self), strategy: strategy)
    #expect(abs(addedDate.timeIntervalSinceNow) < 5)

    try await Task.sleep(for: .milliseconds(10))
    try store.replace(name, value: value)
    #expect(keychain.indexData[name] != added)
}

@Test func removeDeletesTheProtectedItemFirst() throws {
    let keychain = try stored(["token"])
    let approver = FakeApprover()

    try SecretStore(keychain: keychain, approver: approver).remove(try SecretName("token"))

    #expect(approver.requests.count == 1)
    #expect(keychain.operations == ["deleteProtected", "deleteIndex"])
    #expect(keychain.names.isEmpty)
}

@Test func unknownNameFailsBeforeReplaceAndRemove() throws {
    let keychain = FakeKeychain()
    let approver = FakeApprover()
    let store = SecretStore(keychain: keychain, approver: approver)
    let name = try SecretName("token")

    #expect(status { try store.replace(name, value: value) } == .unknownName)
    #expect(status { try store.remove(name) } == .unknownName)
    #expect(approver.requests.isEmpty)
    #expect(keychain.operations.isEmpty)
}

@Test func lockedKeychainMeansApprovalIsNotPossible() {
    #expect(DataProtectionKeychain.failure("x", errSecInteractionNotAllowed).status == .approvalNotPossible)
    #expect(DataProtectionKeychain.failure("x", errSecAuthFailed).status == .other)
}

// MARK: restore

@Test func restoreApprovesOnceAndReplacesInPlace() throws {
    let keychain = try stored(["a", "b"])
    let approver = FakeApprover()
    let store = SecretStore(keychain: keychain, approver: approver)
    let a = try SecretName("a")
    let b = try SecretName("b")

    let results = try store.restore([
        RestoreRecord(name: a, value: Data("new-a".utf8)),
        RestoreRecord(name: b, value: Data("new-b".utf8)),
    ], file: "secrets.dmg")

    #expect(results == [.restored(a), .restored(b)])
    #expect(approver.requests.count == 1)
    #expect(approver.requests[0].contains("2 of them replace stored secrets:"))
    #expect(approver.requests[0].contains("a\nb"))
    #expect(keychain.operations == ["updateProtected", "updateIndex", "updateProtected", "updateIndex"])
}

@Test func restoreAddsNewNamesAfterOneApproval() throws {
    let keychain = FakeKeychain()
    let approver = FakeApprover()
    let store = SecretStore(keychain: keychain, approver: approver)
    let token = try SecretName("token")
    let other = try SecretName("other")

    let results = try store.restore([
        RestoreRecord(name: token, value: value),
        RestoreRecord(name: other, value: Data("second".utf8)),
    ], file: "secrets.dmg")

    #expect(results == [.restored(token), .restored(other)])
    #expect(approver.requests.count == 1)
    #expect(approver.requests[0].contains("restore 2 secrets from a file:"))
    #expect(approver.requests[0].contains("every name is new on this Mac"))
    #expect(keychain.operations == [
        "addIndex", "addProtected", "updateIndex", "addIndex", "addProtected", "updateIndex",
    ])
    #expect(keychain.values == [token: value, other: Data("second".utf8)])
}

@Test func restoreRefusalStoresNothing() throws {
    let keychain = try stored(["a"])
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "no")
    let store = SecretStore(keychain: keychain, approver: approver)

    #expect(status {
        try store.restore([RestoreRecord(name: try SecretName("a"), value: Data("new".utf8))], file: "f.dmg")
    } == .refused)
    #expect(keychain.values == [try SecretName("a"): Data("a".utf8)])
    #expect(keychain.operations.isEmpty)
}

@Test func restoreSkipsARecordWhoseWriteFailsAndRestoresTheRest() throws {
    let keychain = try stored(["a"])
    keychain.updateFailure = AskKeyError(.other, "failed")
    let store = SecretStore(keychain: keychain, approver: FakeApprover())
    let a = try SecretName("a")
    let b = try SecretName("b")

    let results = try store.restore([
        RestoreRecord(name: a, value: Data("new-a".utf8)),
        RestoreRecord(name: b, value: Data("new-b".utf8)),
    ], file: "secrets.dmg")

    #expect(results == [.skipped(a, reason: "failed"), .restored(b)])
    #expect(keychain.values == [a: Data("a".utf8), b: Data("new-b".utf8)])
}

@Test func restoreSkipsAValueThatIsNotSingleLineText() throws {
    let keychain = FakeKeychain()
    let store = SecretStore(keychain: keychain, approver: FakeApprover())
    let token = try SecretName("token")
    let fine = try SecretName("fine")

    let results = try store.restore([
        RestoreRecord(name: token, value: Data("a\nb".utf8)),
        RestoreRecord(name: fine, value: value),
    ], file: "secrets.dmg")

    #expect(results == [.skipped(token, reason: "the value must be single-line text"), .restored(fine)])
    #expect(keychain.names == [fine])
}

@Test func restoreReplacesAProtectedItemThatHasNoIndexValue() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    keychain.names.insert(name)

    let results = try SecretStore(keychain: keychain, approver: FakeApprover())
        .restore([RestoreRecord(name: name, value: value)], file: "secrets.dmg")

    #expect(results == [.restored(name)])
    #expect(keychain.values == [name: value])
    #expect(keychain.operations == ["updateProtected", "addIndex", "addProtected", "updateIndex"])
}

// MARK: race windows while the approval is open

@Test func restoreReservesTheIndexWhenTheSecretWasRemovedDuringApproval() throws {
    let keychain = try stored(["token"])
    let name = try SecretName("token")
    let approver = FakeApprover()
    approver.onApprove = {
        keychain.deleteProtected(name)
        keychain.deleteIndex(name)
    }

    let results = try SecretStore(keychain: keychain, approver: approver)
        .restore([RestoreRecord(name: name, value: value)], file: "secrets.dmg")

    #expect(results == [.restored(name)])
    #expect(keychain.names == [name])
    #expect(keychain.values == [name: value])
    #expect(keychain.operations == [
        "deleteProtected", "deleteIndex", "updateProtected", "addIndex", "addProtected", "updateIndex",
    ])
}

@Test func restoreSkipsANameThatAppearedDuringApproval() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    let approver = FakeApprover()
    approver.onApprove = {
        keychain.names.insert(name)
        keychain.values[name] = Data("appeared".utf8)
    }

    let results = try SecretStore(keychain: keychain, approver: approver)
        .restore([RestoreRecord(name: name, value: value)], file: "secrets.dmg")

    #expect(results == [.skipped(name, reason: "'token' already exists")])
    #expect(keychain.names == [name])
    #expect(keychain.values == [name: Data("appeared".utf8)])
}

@Test func restoreRecordsEachChangeOfANameForARerun() throws {
    let keychain = FakeKeychain()
    let name = try SecretName("token")
    let approver = FakeApprover()
    approver.onApprove = {
        keychain.values[name] = Data("appeared".utf8)
    }

    let results = try SecretStore(keychain: keychain, approver: approver)
        .restore([RestoreRecord(name: name, value: value)], file: "secrets.dmg")

    #expect(results == [.skipped(name, reason: "the name 'token' changed while the approval was open. Run the import again")])
    #expect(keychain.names == [name])
    #expect(keychain.values == [name: Data("appeared".utf8)])
}

@Test func replaceReservesTheIndexWhenTheSecretVanishedDuringApproval() throws {
    let keychain = try stored(["token"])
    let name = try SecretName("token")
    let approver = FakeApprover()
    approver.onApprove = {
        keychain.deleteProtected(name)
        keychain.deleteIndex(name)
    }

    try SecretStore(keychain: keychain, approver: approver).replace(name, value: value)

    #expect(keychain.names == [name])
    #expect(keychain.values == [name: value])
}

@Test func restoreApprovesOnceAndUsesOneContextForEveryWrite() throws {
    let keychain = try stored(["a", "b"])
    let approver = FakeApprover()

    let results = try SecretStore(keychain: keychain, approver: approver).restore([
        RestoreRecord(name: try SecretName("a"), value: Data("new-a".utf8)),
        RestoreRecord(name: try SecretName("b"), value: Data("new-b".utf8)),
    ], file: "secrets.dmg")

    #expect(results.allSatisfy { if case .restored = $0 { return true }; return false })
    #expect(approver.responses.count == 1)
    #expect(keychain.updateContexts.count == 2)
    #expect(keychain.updateContexts.allSatisfy { $0 === approver.responses[0] })
    #expect(keychain.updateContexts[0] === keychain.updateContexts[1])
}
