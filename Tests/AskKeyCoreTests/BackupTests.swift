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

@Test func payloadWithAWholeSecondDateIsInvalid() throws {
    let json = #"{"version":1,"secrets":[{"name":"ok","value":"v","created":"2026-12-11T10:00:00Z"}]}"#

    #expect(status { try SecretExportPayload.decode(Data(json.utf8)) } == .invalidInput)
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

// MARK: disk image writer

@Test func writerRefusesAnExistingDestinationWithoutLeavingAnything() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")
    try Data().write(to: destination)

    #expect(status {
        try EncryptedImage.write(payload: Data(), passphrase: Data(), destination: destination) { _, _, _ in
            URL(filePath: "/never-created")
        }
    } == .invalidInput)
    #expect(entries(directory) == ["out.dmg"])
}

@Test func writerSealsTheImageOwnerOnlyAndRemovesTheStagingFolder() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")
    let bytes = try payload().encoded()
    var seen: [(directoryMode: Int, payload: Data, payloadMode: Int)] = []

    try EncryptedImage.write(payload: bytes, passphrase: Data("passphrase".utf8), destination: destination) {
        staging, image, _ in
        seen.append((
            try permissions(staging),
            try Data(contentsOf: staging.appending(path: EncryptedImage.payloadName)),
            try permissions(staging.appending(path: EncryptedImage.payloadName))
        ))
        try Data("sealed".utf8).write(to: image)
        return image
    }

    #expect(seen.count == 1)
    #expect(seen[0].directoryMode == 0o700)
    #expect(seen[0].payload == bytes)
    #expect(seen[0].payloadMode == 0o600)
    #expect(try Data(contentsOf: destination) == Data("sealed".utf8))
    #expect(try permissions(destination) == 0o600)
    #expect(entries(directory) == ["out.dmg"])
}

@Test func writerRemovesEverythingWhenTheImageStepFails() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")

    struct Boom: Error {}

    #expect(status {
        try EncryptedImage.write(payload: Data(), passphrase: Data(), destination: destination) { _, _, _ in
            throw Boom()
        }
    } == .other)
    #expect(entries(directory) == [])
}

@Test func writerRemovesEverythingWhenTheImageIsMissing() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")

    #expect(status {
        try EncryptedImage.write(payload: Data(), passphrase: Data(), destination: destination) { _, image, _ in
            image
        }
    } == .other)
    #expect(entries(directory) == [])
}

@Test func writerSweepsStaleStagingMarkersBeforeItWrites() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")
    try FileManager.default.createDirectory(
        at: directory.appending(path: ".askkey-export-stale-1", directoryHint: .isDirectory), withIntermediateDirectories: true)
    try Data().write(to: directory.appending(path: ".askkey-export-stale-2.dmg"))
    struct Boom: Error {}

    #expect(status {
        try EncryptedImage.write(payload: Data(), passphrase: Data(), destination: destination) { _, _, _ in
            throw Boom()
        }
    } == .other)
    #expect(entries(directory) == [])
}

@Test func writerClearsInheritedPermissionEntries() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")
    try run(
        "/bin/chmod",
        ["+a", "group:everyone allow read,file_inherit,directory_inherit", directory.path()])
    try Data("x".utf8).write(to: directory.appending(path: "pre.txt"))
    #expect(aclLines(directory.appending(path: "pre.txt")).contains("everyone"))
    var stagingACL = ""
    try EncryptedImage.write(payload: Data("x".utf8), passphrase: Data("passphrase".utf8), destination: destination) { staging, image, _ in
        stagingACL = aclLines(staging)
        try Data("sealed".utf8).write(to: image)
        return image
    }

    #expect(stagingACL.isEmpty)
    #expect(aclLines(destination).isEmpty)
    #expect(try permissions(destination) == 0o600)
}

private func run(_ executable: String, _ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(filePath: executable)
    process.arguments = arguments
    process.standardOutput = Pipe()
    process.standardError = Pipe()
    try process.run()
    process.waitUntilExit()
    try #require(process.terminationStatus == 0)
}

private func aclLines(_ file: URL) -> String {
    let process = Process()
    process.executableURL = URL(filePath: "/bin/ls")
    process.arguments = ["-le", file.path()]
    let output = Pipe()
    process.standardOutput = output
    process.standardError = Pipe()
    try? process.run()
    let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    return String(
        text.split(separator: "\n")
            .filter { line in
                line.hasPrefix(" ") && line.trimmingCharacters(in: .whitespaces).first?.isNumber == true
            }
            .joined(separator: "\n"))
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

@Test func promptsRefuseANonTerminal() throws {
    #expect(status {
        try SecretInput.exportPassphrase(read: { _ in Data() }, isTerminal: { false })
    } == .approvalNotPossible)
    #expect(status {
        try SecretInput.importPassphrase(read: { _ in Data() }, isTerminal: { false })
    } == .approvalNotPossible)
}

@Test func importPromptAsksOnceWithoutALengthPolicy() throws {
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
    var written: (payload: SecretExportPayload, destination: URL)?
    let report = try SecretExport.perform(
        store: SecretStore(keychain: keychain, approver: approver),
        file: "secrets.dmg",
        passphrase: { Data("long enough".utf8) },
        writeImage: { payload, _, destination in written = (payload, destination); return nil }
    )
    return (report, written?.payload, written?.destination, keychain)
}

@Test func exportWritesEverySecretAndReportsDates() throws {
    let result = try exported(["b", "a"])

    #expect(result.payload?.records.map(\.name.description) == ["a", "b"])
    #expect(result.payload?.records.map { String(decoding: $0.value, as: UTF8.self) } == ["value of a", "value of b"])
    #expect(result.report.contains("Exported 2 secrets to secrets.dmg"))
    #expect(result.report.contains("a\tcreated"))
    #expect(result.report.contains("b\tcreated"))
}

@Test func exportApprovesOnceWithTheCountAndTheFile() throws {
    let approver = FakeApprover()
    _ = try exported(["a", "b"], approver: approver)

    #expect(approver.requests.count == 1)
    #expect(approver.requests[0].contains("export all 2 secrets to a file:"))
    #expect(approver.requests[0].contains("The file secrets.dmg will hold their values under your passphrase"))
    #expect(!approver.requests[0].contains("a\nb"))
}

@Test func exportRefusesAnExistingFileBeforeAnyPromptOrApproval() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")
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

@Test func exportAddsTheDmgExtensionWhenTheNameHasNone() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let keychain = FakeKeychain()
    try dated(keychain, "a", value: "one", created: nil, modified: nil)
    var written: URL?

    let report = try SecretExport.perform(
        store: SecretStore(keychain: keychain, approver: FakeApprover()),
        file: directory.appending(path: "secrets").path(),
        passphrase: { Data("12345678".utf8) },
        writeImage: { _, _, destination in written = destination; return nil }
    )

    #expect(written == directory.appending(path: "secrets.dmg"))
    #expect(report.contains("Exported 1 secret to "))
    #expect(report.contains("secrets.dmg"))
}

@Test func exportRefusesTheExtendedNameWhenItsFileExists() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let destination = directory.appending(path: "out.dmg")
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
    #expect(entries(directory) == ["out.dmg"])
}

@Test func exportRefusesAnEmptyStoreBeforeAnyPromptOrApproval() throws {
    let keychain = FakeKeychain()
    var approvals = 0

    #expect(status {
        try SecretExport.perform(
            store: SecretStore(keychain: keychain, approver: CountingApprover { approvals += 1 }),
            file: "secrets.dmg",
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
    let long = (0..<8).map { "\($0)" + String(repeating: "n", count: 120) }
    let result = try exported(long)

    #expect(result.payload?.records.count == 8)
    #expect(result.report.contains("Exported 8 secrets to secrets.dmg"))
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
        file: "secrets.dmg",
        passphrase: { Data("long enough".utf8) },
        readPayload: { _, _ in
            if let readPayload {
                return try readPayload("secrets.dmg", Data())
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
    #expect(result.report.contains("Restored 2 of 2 secrets from secrets.dmg"))
    #expect(result.report.contains("alpha\trestored"))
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
    #expect(approver.requests[0].contains("The file secrets.dmg holds its replacement; the old value is lost"))
}

@Test func importTrimsABigReplaceListWithACount() throws {
    let raw = (0..<8).map { "\($0)" + String(repeating: "n", count: 120) }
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
    #expect(result.report.contains("Restored 1 of 2 secrets from secrets.dmg"))
    #expect(result.report.contains("alpha\tskipped\tfailed"))
    #expect(result.report.contains("beta\trestored"))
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
            throw AskKeyError(.unreadable, "the image does not mount")
        }.report
    } == .unreadable)

    #expect(status {
        try imported([], keychain: keychain) { _, _ in
            throw AskKeyError(.invalidInput, "the file does not hold a valid askkey export payload")
        }.report
    } == .invalidInput)
}

@Test func hdiutilWarningsDoNotHideTheFailureDetail() throws {
    let error = Data("""
hdiutil: WARNING: 'hdiutil attach -readonly ...' is deprecated.
Please use 'diskutil image attach --readOnly ...' instead.
hdiutil: attach failed - Resource temporarily unavailable
""".utf8)

    let detail = EncryptedImage.detail(error, Data())
    #expect(detail.contains("Resource temporarily unavailable"))
    #expect(!detail.contains("hdiutil: WARNING:"))
    #expect(!detail.contains("Please use"))
}

// MARK: real disk images
// These run hdiutil against the real DiskImages system, so they run one at a time.

@Suite(.serialized)
private struct RealImageTests {
    @Test func realImageRoundTripSealsAndOpensWithTheSamePassphrase() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appending(path: "secrets.dmg")
        let original = try payload()

        try EncryptedImage.write(payload: try original.encoded(), passphrase: Data("correct horse".utf8), destination: destination)

        #expect(!FileManager.default.fileExists(atPath: "/Volumes/askkey-export"))
        let opened = try EncryptedImage.withPayload(destination, passphrase: Data("correct horse".utf8)) { $0 }
        #expect(opened == original)
        #expect(!FileManager.default.fileExists(atPath: "/Volumes/askkey-export"))
    }

    @Test func wrongPassphraseDoesNotMountTheImage() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appending(path: "secrets.dmg")
        try EncryptedImage.write(payload: try payload().encoded(), passphrase: Data("correct horse".utf8), destination: destination)

        #expect(status {
            try EncryptedImage.withPayload(destination, passphrase: Data("wrong horse".utf8)) { _ in }
        } == .unreadable)
    }

    @Test func aPlainFileDoesNotMount() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "junk.bin")
        try Data("not an image".utf8).write(to: file)

        #expect(status {
            try EncryptedImage.withPayload(file, passphrase: Data("anything at all".utf8)) { _ in }
        } == .unreadable)
    }

    @Test func aForeignImageWithoutThePayloadIsInvalid() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let image = try foreignImage(at: directory, passphrase: "foreignpass1")

        #expect(status {
            try EncryptedImage.withPayload(image, passphrase: Data("foreignpass1".utf8)) { _ in }
        } == .invalidInput)
    }

    @Test func theExportedImageMountsOwnerOnly() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appending(path: "secrets.dmg")

        try EncryptedImage.write(payload: try payload().encoded(), passphrase: Data("correct horse".utf8), destination: destination)

        #expect(try permissions(destination) == 0o600)
    }

    @Test func theStoredPassphraseIsTheExactBytes() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appending(path: "secrets.dmg")
        try EncryptedImage.write(payload: try payload().encoded(), passphrase: Data("correct horse".utf8), destination: destination)

        #expect(status {
            try EncryptedImage.withPayload(destination, passphrase: Data("correct horse\n".utf8)) { _ in }
        } == .unreadable)
    }

    @Test func aPlainImageIsNotAnAskkeyExport() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let contents = try contentFolder(in: directory, withPayload: true, linked: false)
        let image = try diskImage(at: directory, contents: contents, passphrase: nil, encrypted: false)

        #expect(status {
            try EncryptedImage.withPayload(image, passphrase: Data("anything at all".utf8)) { _ in }
        } == .invalidInput)
    }

    @Test func aSymlinkPayloadIsNotFollowed() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let contents = try contentFolder(in: directory, withPayload: false, linked: true)
        let image = try diskImage(at: directory, contents: contents, passphrase: "foreignpass2", encrypted: true)

        #expect(status {
            try EncryptedImage.withPayload(image, passphrase: Data("foreignpass2".utf8)) { _ in }
        } == .invalidInput)
    }

    @Test func anAlreadyAttachedImageIsRefusedAndLeftAttached() throws {
        let directory = try tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appending(path: "secrets.dmg")
        try EncryptedImage.write(payload: try payload().encoded(), passphrase: Data("correct horse".utf8), destination: destination)
        let device = try attachDeviceOnly(at: destination, passphrase: "correct horse")
        defer { detach(device) }

        #expect(status {
            try EncryptedImage.withPayload(destination, passphrase: Data("correct horse".utf8)) { _ in }
        } == .invalidInput)
    }

    private func foreignImage(at directory: URL, passphrase: String) throws -> URL {
        let contents = try contentFolder(in: directory, withPayload: false, linked: false)
        return try diskImage(at: directory, contents: contents, passphrase: passphrase, encrypted: true)
    }

    private func contentFolder(in directory: URL, withPayload: Bool, linked: Bool) throws -> URL {
        let contents = directory.appending(path: "volume", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        if linked {
            try FileManager.default.createSymbolicLink(
                at: contents.appending(path: EncryptedImage.payloadName), withDestinationURL: URL(filePath: "/etc/hosts"))
        } else if withPayload {
            let encoded = String(decoding: try payload().encoded(), as: UTF8.self)
            try encoded.write(to: contents.appending(path: EncryptedImage.payloadName), atomically: true, encoding: .utf8)
        } else {
            try Data("notes".utf8).write(to: contents.appending(path: "notes.txt"))
        }
        return contents
    }

    private func diskImage(at directory: URL, contents: URL, passphrase: String?, encrypted: Bool) throws -> URL {
        let image = directory.appending(path: "made-\(UUID().uuidString).dmg")
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/hdiutil")
        var arguments = ["create", "-volname", "askkey-tests", "-srcfolder", contents.path(), "-fs", "APFS"]
        if encrypted {
            arguments += ["-encryption", "AES-256", "-stdinpass"]
        }
        arguments += ["-quiet", image.path()]
        process.arguments = arguments
        let input = Pipe()
        process.standardInput = input
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        if let passphrase {
            try input.fileHandleForWriting.write(contentsOf: Data(passphrase.utf8))
        }
        try? input.fileHandleForWriting.close()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
        return image
    }

    private func attachDeviceOnly(at image: URL, passphrase: String) throws -> String {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/hdiutil")
        process.arguments = ["attach", "-stdinpass", "-nomount", image.path()]
        let input = Pipe()
        let output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = Pipe()
        try process.run()
        try input.fileHandleForWriting.write(contentsOf: Data(passphrase.utf8))
        try? input.fileHandleForWriting.close()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        try #require(process.terminationStatus == 0)
        guard let range = text.range(of: "/dev/disk[0-9]+", options: .regularExpression) else {
            throw AskKeyError(.other, "the test could not attach \(image.path())")
        }
        return String(text[range])
    }

    private func detach(_ device: String) {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/hdiutil")
        process.arguments = ["detach", device]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try? process.run()
        process.waitUntilExit()
    }
}
