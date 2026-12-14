import Foundation
import LocalAuthentication
import Testing

@testable import AskKeyCore

private func tempDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "askkey-tests-" + UUID().uuidString, directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func entries(_ directory: URL) -> [String] {
    (try? FileManager.default.contentsOfDirectory(atPath: directory.path())) ?? []
}

private func permissions(_ file: URL) throws -> Int {
    let attributes = try FileManager.default.attributesOfItem(atPath: file.path())
    return (attributes[.posixPermissions] as? Int) ?? -1
}

private func dated(_ keychain: FakeKeychain, _ raw: String, value: String, created: Date?, modified: Date?) throws {
    let name = try SecretName(raw)
    keychain.names.insert(name)
    keychain.values[name] = Data(value.utf8)
    if let created { keychain.created[name] = created }
    if let modified { keychain.modified[name] = modified }
}

private func status(of body: () throws -> Void) -> AskKeyError.Status? {
    do {
        try body()
        return nil
    } catch {
        return (error as? AskKeyError)?.status
    }
}

private func payload() throws -> SecretExportPayload {
    let created = Date(timeIntervalSince1970: 1_700_000_000)
    return try SecretExportPayload(records: [
        .init(name: SecretName("alpha"), value: Data("one".utf8), created: created, modified: created),
        .init(name: SecretName("beta"), value: Data("two".utf8), created: nil, modified: created),
    ])
}

// MARK: payload

@Test func payloadRoundTripPreservesEveryRecord() throws {
    let original = try payload()

    #expect(try SecretExportPayload.decode(try original.encoded()) == original)
}

@Test func payloadEncodingIsPrettyJSONWithTheNamesInside() throws {
    let text = String(decoding: try payload().encoded(), as: UTF8.self)

    #expect(text.contains("\"version\" : 1"))
    #expect(text.contains("\"name\" : \"alpha\""))
    #expect(text.contains("\"value\" : \"one\""))
}

@Test(arguments: [
    #"{"version":9,"secrets":[]}"#,
    #"{"version":1}"#,
    "not json",
])
func payloadWithUnknownOrMalformedContentIsInvalid(_ json: String) throws {
    #expect(status { try SecretExportPayload.decode(Data(json.utf8)) } == .invalidInput)
}

@Test func payloadWithNoRecordsIsInvalid() throws {
    #expect(status { try SecretExportPayload.decode(Data(#"{"version":1,"secrets":[]}"#.utf8)) } == .invalidInput)
}

@Test func payloadWithRepeatedNamesIsInvalid() throws {
    let json = #"{"version":1,"secrets":[{"name":"ok","value":"a"},{"name":"ok","value":"b"}]}"#
    #expect(status { try SecretExportPayload.decode(Data(json.utf8)) } == .invalidInput)
    #expect {
        try SecretExportPayload.decode(Data(json.utf8))
    } throws: { error in
        (error as? AskKeyError)?.message.contains("twice") == true
    }
}

@Test func unknownVersionNamesTheVersionItReads() throws {
    #expect(status { try SecretExportPayload.decode(Data(#"{"version":9,"secrets":[]}"#.utf8)) } == .invalidInput)
    #expect {
        try SecretExportPayload.decode(Data(#"{"version":9,"secrets":[]}"#.utf8))
    } throws: { error in
        (error as? AskKeyError)?.message.contains("version 9") == true
    }
}

@Test func payloadWithAWholeSecondDateIsValid() throws {
    let json = #"{"version":1,"secrets":[{"name":"ok","value":"v","created":"2026-12-11T10:00:00Z"}]}"#

    #expect(try SecretExportPayload.decode(Data(json.utf8)).records.first?.created != nil)
}

@Test func payloadWithATrailingJunkDateIsInvalid() throws {
    let json = #"{"version":1,"secrets":[{"name":"ok","value":"v","created":"2026-12-11T10:00:00Z junk 10:00:00.5"}]}"#

    #expect(status { try SecretExportPayload.decode(Data(json.utf8)) } == .invalidInput)
}

@Test func payloadWithABadNameOrValueOrDateIsInvalid() throws {
    #expect(status {
        try SecretExportPayload.decode(Data(#"{"version":1,"secrets":[{"name":"bad space","value":"v"}]}"#.utf8))
    } == .invalidInput)
    #expect(status {
        try SecretExportPayload.decode(Data(#"{"version":1,"secrets":[{"name":"ok","value":"a\nb"}]}"#.utf8))
    } == .invalidInput)
    #expect(status {
        try SecretExportPayload.decode(Data(#"{"version":1,"secrets":[{"name":"ok","value":"a\u0000b"}]}"#.utf8))
    } == .invalidInput)
    #expect(status {
        try SecretExportPayload.decode(Data(
            #"{"version":1,"secrets":[{"name":"ok","value":"v","created":"yesterday"}]}"#.utf8))
    } == .invalidInput)
}

// MARK: passphrase prompts

@Test func exportPromptRejectsAnEmptyOrShortPassphrase() throws {
    #expect(status {
        try SecretInput.exportPassphrase(read: { _ in Data() }, isTerminal: { true })
    } == .invalidInput)
    #expect(status {
        try SecretInput.exportPassphrase(read: { _ in Data("1234567".utf8) }, isTerminal: { true })
    } == .invalidInput)
}

@Test func exportPromptRejectsAMismatch() throws {
    var answers = [Data("first secret".utf8), Data("second secret".utf8)]

    #expect {
        try SecretInput.exportPassphrase(read: { _ in answers.removeFirst() }, isTerminal: { true })
    } throws: { error in
        (error as? AskKeyError)?.message.contains("do not match") == true
    }
}

@Test func exportPromptReadsTwiceAndReturnsThePassphrase() throws {
    var answers = [Data("long enough".utf8), Data("long enough".utf8)]
    var prompts: [String] = []

    let secret = try SecretInput.exportPassphrase(
        read: {
            prompts.append($0)
            return answers.removeFirst()
        },
        isTerminal: { true }
    )

    #expect(secret == Data("long enough".utf8))
    #expect(prompts == ["New export passphrase: ", "Type it again: "])
}

@Test func promptsRefuseAPassphraseThatIsNotUTF8() throws {
    let invalid = Data([0x70, 0xFF, 0xFE, 0x70, 0x70, 0x70, 0x70, 0x70, 0x70])

    #expect(status {
        _ = try SecretInput.exportPassphrase(read: { _ in invalid }, isTerminal: { true })
    } == .invalidInput)
    #expect(status {
        _ = try SecretInput.importPassphrase(read: { _ in invalid }, isTerminal: { true })
    } == .invalidInput)
}

@Test func promptsRefuseAPassphraseOver256Bytes() throws {
    let long = Data(repeating: UInt8(ascii: "p"), count: 257)
    let limit = Data(repeating: UInt8(ascii: "p"), count: 256)

    #expect(status {
        _ = try SecretInput.exportPassphrase(read: { _ in long }, isTerminal: { true })
    } == .invalidInput)
    #expect(status {
        _ = try SecretInput.importPassphrase(read: { _ in long }, isTerminal: { true })
    } == .invalidInput)
    #expect(try SecretInput.exportPassphrase(read: { _ in limit }, isTerminal: { true }) == limit)
    #expect(try SecretInput.importPassphrase(read: { _ in limit }, isTerminal: { true }) == limit)
}

@Test func promptsRefuseANonTerminal() throws {
    #expect(status {
        try SecretInput.exportPassphrase(read: { _ in Data() }, isTerminal: { false })
    } == .approvalNotPossible)
    #expect(status {
        try SecretInput.importPassphrase(read: { _ in Data() }, isTerminal: { false })
    } == .approvalNotPossible)
}

@Test func importPromptAsksOnceWithoutTheNewPassphraseMinimum() throws {
    var prompts: [String] = []
    let secret = try SecretInput.importPassphrase(
        read: {
            prompts.append($0)
            return Data("1234567".utf8)
        },
        isTerminal: { true }
    )

    #expect(secret == Data("1234567".utf8))
    #expect(prompts == ["Passphrase for the export file: "])
}

@Test func typedInputPastTheTerminalLimitIsRefused() throws {
    #expect(status {
        try SecretInput.typedLimit(Data(repeating: UInt8(ascii: "x"), count: SecretInput.terminalLimit))
    } == .invalidInput)
    #expect(try SecretInput.typedLimit(Data(repeating: UInt8(ascii: "x"), count: 100)).count == 100)
}

// MARK: export flow

private func exported(
    _ names: [String],
    approver: FakeApprover = FakeApprover(),
    isTerminal: @escaping () -> Bool = { true }
) throws -> (report: String, payload: SecretExportPayload?, destination: URL?, keychain: FakeKeychain) {
    let keychain = FakeKeychain()
    let created = Date(timeIntervalSince1970: 1_700_000_000)
    for (index, raw) in names.enumerated() {
        try dated(keychain, raw, value: "value of \(raw)", created: created, modified: created)
    }
    var written: (payload: Data, destination: URL)?
    let report = try SecretExport.perform(
        store: SecretStore(keychain: keychain, approver: approver),
        file: "secrets.aea",
        passphrase: { Data("long enough".utf8) },
        writeArchive: { payload, _, destination in written = (payload, destination) }
    )
    let decoded = try written.map { try SecretExportPayload.decode($0.payload) }
    return (report, decoded, written?.destination, keychain)
}

@Test func exportWritesEverySecretAndReportsDates() throws {
    let result = try exported(["b", "a"])

    #expect(result.payload?.records.map(\.name.description) == ["a", "b"])
    #expect(result.payload?.records.map { String(decoding: $0.value, as: UTF8.self) } == ["value of a", "value of b"])
    #expect(result.report == "Exported 2 secrets to secrets.aea")
}

@Test func exportApprovesOnceWithTheCountAndTheFile() throws {
    let approver = FakeApprover()
    _ = try exported(["a", "b"], approver: approver)

    #expect(approver.requests.count == 1)
    #expect(approver.requests[0].contains("export all 2 secrets to a file:"))
    #expect(approver.requests[0].contains("The file secrets.aea will hold their values under your passphrase"))
    #expect(!approver.requests[0].contains("a\nb"))
}

@Test func exportRefusesAnExistingFileBeforeAnyPromptOrApproval() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.aea")
    try Data().write(to: destination)
    let keychain = FakeKeychain()
    try dated(keychain, "a", value: "one", created: nil, modified: nil)
    var approvals = 0

    #expect(status {
        try SecretExport.perform(
            store: SecretStore(keychain: keychain, approver: CountingApprover { approvals += 1 }),
            file: destination.path(),
            passphrase: { Data("12345678".utf8) }
        )
    } == .invalidInput)
    #expect(approvals == 0)
}

final class CountingApprover: Approver, @unchecked Sendable {
    private let count: () -> Void

    init(count: @escaping () -> Void) {
        self.count = count
    }

    func approve(reason: String) throws -> LAContext {
        count()
        return LAContext()
    }
}

@Test func exportAddsTheAeaExtensionWhenTheNameHasNone() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let keychain = FakeKeychain()
    try dated(keychain, "a", value: "one", created: nil, modified: nil)
    var written: URL?

    let report = try SecretExport.perform(
        store: SecretStore(keychain: keychain, approver: FakeApprover()),
        file: directory.appending(path: "secrets").path(),
        passphrase: { Data("12345678".utf8) },
        writeArchive: { _, _, destination in written = destination }
    )

    #expect(written == directory.appending(path: "secrets.aea"))
    #expect(report.contains("Exported 1 secret to "))
    #expect(report.contains("secrets.aea"))
}

@Test func exportAndImportUseFileNamesWithSpacesAsTyped() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let folder = directory.appending(path: "My Backups", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.path(percentEncoded: false) + "my backup.aea"
    let keychain = FakeKeychain()
    try dated(keychain, "a", value: "one", created: nil, modified: nil)
    let store = SecretStore(keychain: keychain, approver: FakeApprover())

    _ = try SecretExport.perform(store: store, file: file, passphrase: { Data("long enough".utf8) })

    #expect(FileManager.default.fileExists(atPath: file))
    let report = try SecretImport.perform(store: store, file: file, passphrase: { Data("long enough".utf8) })
    #expect(report.contains("Restored 1 of 1 secrets"))
}

@Test func exportNamesTheTypedFileWhenItAppearsDuringTheWrite() throws {
    let typed = FileManager.default.temporaryDirectory.appending(path: "out").path()
    let keychain = FakeKeychain()
    try dated(keychain, "a", value: "one", created: nil, modified: nil)

    #expect {
        try SecretExport.perform(
            store: SecretStore(keychain: keychain, approver: FakeApprover()),
            file: typed,
            passphrase: { Data("12345678".utf8) },
            writeArchive: { _, _, _ in throw EncryptedArchive.DestinationExists() }
        )
    } throws: { error in
        (error as? AskKeyError)?.message == "'\(typed).aea' already exists. Choose another name"
    }
}

@Test func exportReportsACannotWriteDestination() throws {
    let keychain = FakeKeychain()
    try dated(keychain, "a", value: "one", created: nil, modified: nil)
    let approver = FakeApprover()
    let destination = URL(filePath: "/nonexistent-askkey-folder/out.aea")

    #expect(throws: AskKeyError.self) {
        try SecretExport.perform(
            store: SecretStore(keychain: keychain, approver: approver),
            file: destination.path(),
            passphrase: { Data("12345678".utf8) }
        )
    }
    #expect(approver.requests.count == 1)
}

@Test func exportRefusesTheExtendedNameWhenItsFileExists() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.aea")
    try Data().write(to: destination)
    let keychain = FakeKeychain()
    try dated(keychain, "a", value: "one", created: nil, modified: nil)
    var approvals = 0

    #expect(status {
        try SecretExport.perform(
            store: SecretStore(keychain: keychain, approver: CountingApprover { approvals += 1 }),
            file: directory.appending(path: "out").path(),
            passphrase: { Data("12345678".utf8) }
        )
    } == .invalidInput)
    #expect(approvals == 0)
    #expect(entries(directory) == ["out.aea"])
}

@Test func exportRefusesAnEmptyStoreBeforeAnyPromptOrApproval() throws {
    let keychain = FakeKeychain()
    var approvals = 0

    #expect(status {
        try SecretExport.perform(
            store: SecretStore(keychain: keychain, approver: CountingApprover { approvals += 1 }),
            file: "secrets.aea",
            passphrase: { Data("12345678".utf8) }
        )
    } == .invalidInput)
    #expect(approvals == 0)
}

@Test func exportFailsWithRefusalAndWritesNothing() throws {
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "the request was not approved")

    #expect(status { try exported(["a"], approver: approver).report } == .refused)
}

@Test func exportHandlesAStoreThatExceedsTheOldNameListLimit() throws {
    let long = (0..<8).map { "n\($0)" + String(repeating: "n", count: 119) }
    let result = try exported(long)

    #expect(result.payload?.records.count == 8)
    #expect(result.report.contains("Exported 8 secrets to secrets.aea"))
}

// MARK: import flow

private func imported(
    _ records: [SecretExportPayload.Record],
    keychain: FakeKeychain = FakeKeychain(),
    approver: FakeApprover = FakeApprover(),
    readPayload: ((String, Data) throws -> SecretExportPayload)? = nil
) throws -> (report: String, keychain: FakeKeychain) {
    let report = try SecretImport.perform(
        store: SecretStore(keychain: keychain, approver: approver),
        file: "secrets.aea",
        passphrase: { Data("long enough".utf8) },
        readPayload: { _, _ in
            if let readPayload {
                return try readPayload("secrets.aea", Data())
            }
            return try SecretExportPayload(records: records)
        }
    )
    return (report, keychain)
}

private func record(_ raw: String, _ value: String) throws -> SecretExportPayload.Record {
    .init(name: try SecretName(raw), value: Data(value.utf8))
}

@Test func importApprovesOnceEvenWhenEveryNameIsNew() throws {
    let alpha = try SecretName("alpha")
    let beta = try SecretName("beta")
    let approver = FakeApprover()
    let result = try imported([try record("alpha", "one"), try record("beta", "two")], approver: approver)

    #expect(result.keychain.values == [alpha: Data("one".utf8), beta: Data("two".utf8)])
    #expect(approver.requests.count == 1)
    #expect(approver.requests[0].contains("restore 2 secrets from a file:"))
    #expect(approver.requests[0].contains("every name is new on this Mac"))
    #expect(result.report.contains("Restored 2 of 2 secrets from secrets.aea"))
}

@Test func importListsTheReplacedSecretAndRestoresItInPlace() throws {
    let alpha = try SecretName("alpha")
    let keychain = FakeKeychain()
    try dated(keychain, "alpha", value: "old", created: nil, modified: nil)
    let approver = FakeApprover()

    let result = try imported([try record("alpha", "new")], keychain: keychain, approver: approver)

    #expect(result.keychain.values == [alpha: Data("new".utf8)])
    #expect(approver.requests.count == 1)
    #expect(approver.requests[0].contains("restore this secret from a file:"))
    #expect(approver.requests[0].contains("The file secrets.aea holds its replacement; the old value is lost"))
}

@Test func importTrimsABigReplaceListWithACount() throws {
    let raw = (0..<8).map { "n\($0)" + String(repeating: "n", count: 119) }
    let keychain = FakeKeychain()
    for name in raw {
        try dated(keychain, name, value: "old", created: nil, modified: nil)
    }
    let approver = FakeApprover()
    let records = try raw.enumerated().map { index, name in try record(name, "new-\(index)") }

    let result = try imported(records, keychain: keychain, approver: approver)

    #expect(approver.requests.count == 1)
    #expect(approver.requests[0].contains("8 of them replace stored secrets:"))
    #expect(approver.requests[0].contains("\nAnd "))
    #expect(approver.requests[0].hasSuffix("The old values are lost"))
    #expect(result.report.contains("Restored 8 of 8"))
}

@Test func importRefusesTheWholeRestoreWhenTheDialogIsRefused() throws {
    let keychain = FakeKeychain()
    try dated(keychain, "alpha", value: "old", created: nil, modified: nil)
    let approver = FakeApprover()
    approver.refusal = AskKeyError(.refused, "the request was not approved")

    #expect(status {
        try imported(
            [try record("alpha", "new"), try record("beta", "two")], keychain: keychain, approver: approver)
            .report
    } == .refused)
    #expect(keychain.values == [try SecretName("alpha"): Data("old".utf8)])
    #expect(keychain.operations.isEmpty)
}

@Test func importSkipsARecordWhoseWriteFailsAndRestoresTheRest() throws {
    let alpha = try SecretName("alpha")
    let beta = try SecretName("beta")
    let keychain = FakeKeychain()
    try dated(keychain, "alpha", value: "old", created: nil, modified: nil)
    keychain.updateFailure = AskKeyError(.other, "failed")

    let result = try imported([try record("alpha", "new"), try record("beta", "two")], keychain: keychain)

    #expect(result.keychain.values == [alpha: Data("old".utf8), beta: Data("two".utf8)])
    #expect(result.report.contains("Restored 1 of 2 secrets from secrets.aea"))
    #expect(result.report.contains("alpha\tskipped\tfailed"))
}

@Test func importReRunAfterAnInterruptionReplacesTheStoredNames() throws {
    let alpha = try SecretName("alpha")
    let beta = try SecretName("beta")
    let keychain = FakeKeychain()
    try dated(keychain, "alpha", value: "restored-earlier", created: nil, modified: nil)

    let result = try imported(
        [try record("alpha", "restored-earlier"), try record("beta", "two")], keychain: keychain)

    #expect(result.keychain.values == [
        alpha: Data("restored-earlier".utf8), beta: Data("two".utf8),
    ])
    #expect(result.report.contains("Restored 2 of 2"))
}

@Test func importMapsTheOpenAndValidationFailures() throws {
    let keychain = FakeKeychain()

    #expect(status {
        try imported([], keychain: keychain) { _, _ in
            throw AskKeyError(.unreadable, "the file does not open")
        }.report
    } == .unreadable)

    #expect(status {
        try imported([], keychain: keychain) { _, _ in
            throw AskKeyError(.invalidInput, "the file does not hold a valid askkey export payload")
        }.report
    } == .invalidInput)
}
