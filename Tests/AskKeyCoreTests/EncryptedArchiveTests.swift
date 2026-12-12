import AppleArchive
import CryptoKit
import Foundation
import System
import Testing

@testable import AskKeyCore

private func tempDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "askkey-archive-tests-" + UUID().uuidString, directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func entries(_ directory: URL) -> [String] {
    (try? FileManager.default.contentsOfDirectory(atPath: directory.path())) ?? []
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

private func write(_ passphrase: String, to destination: URL) throws {
    try EncryptedArchive.write(
        payload: try payload().encoded(), passphrase: Data(passphrase.utf8), destination: destination)
}

private func read(_ file: URL, _ passphrase: String) throws -> SecretExportPayload {
    try EncryptedArchive.withPayload(file, passphrase: Data(passphrase.utf8)) { $0 }
}

private func aeaDecrypt(_ file: URL, password: String, in directory: URL) throws -> (status: Int32, output: Data?) {
    let passwordFile = directory.appending(path: "password-\(UUID().uuidString)")
    let output = directory.appending(path: "payload-\(UUID().uuidString).json")
    try Data(password.utf8).write(to: passwordFile)
    let process = Process()
    process.executableURL = URL(filePath: "/usr/bin/aea")
    process.arguments = ["decrypt", "-i", file.path(), "-o", output.path(), "-password", passwordFile.path()]
    process.standardOutput = Pipe()
    process.standardError = Pipe()
    try process.run()
    process.waitUntilExit()
    return (process.terminationStatus, try? Data(contentsOf: output))
}

@Test func archiveRoundTripReturnsTheSamePayload() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")

    try write("correct horse battery", to: file)

    #expect(try read(file, "correct horse battery") == payload())
    #expect(entries(directory) == ["out.aea"])
}

@Test(arguments: [8, 19, 20, 256])
func archiveAcceptsPassphrasesAtBothAskkeyLimits(_ length: Int) throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    let passphrase = String(repeating: "p", count: length)

    try write(passphrase, to: file)

    #expect(try read(file, passphrase) == payload())
}

@Test func passphraseAboveTheMaximumIsRefusedWithStatus64() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")

    #expect(status { try write(String(repeating: "p", count: 257), to: file) } == .invalidInput)
    #expect(entries(directory).isEmpty)
}

@Test func shortPassphraseGetsThePaddingAndLongOnesDoNot() throws {
    #expect(try EncryptedArchive.archivePassword(Data("12345678".utf8)) == "12345678.askkey-backup")
    #expect(try EncryptedArchive.archivePassword(Data("1234567890123456789".utf8)) == "1234567890123456789.askkey-backup")
    #expect(try EncryptedArchive.archivePassword(Data("12345678901234567890".utf8)) == "12345678901234567890")
}

@Test func paddedLengthReachesTheFrameworkMinimumForEveryAllowedShortPassphrase() throws {
    for count in 8..<EncryptedArchive.frameworkMinimumBytes {
        let padded = try EncryptedArchive.archivePassword(Data(String(repeating: "p", count: count).utf8))
        #expect(padded.utf8.count >= EncryptedArchive.frameworkMinimumBytes)
    }
}

@Test func multiByteShortPassphraseIsCountedInBytes() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    let passphrase = String(repeating: "é", count: 9)

    try write(passphrase, to: file)

    #expect(try read(file, passphrase) == payload())
}

@Test func archiveIsOwnerOnly() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")

    try write("correct horse battery", to: file)

    let attributes = try FileManager.default.attributesOfItem(atPath: file.path())
    #expect(attributes[.posixPermissions] as? Int == 0o600)
}

@Test func archiveIgnoresAccessEntriesThatTheFolderPasses() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let chmod = Process()
    chmod.executableURL = URL(filePath: "/bin/chmod")
    chmod.arguments = ["+a", "everyone allow read,write,file_inherit", directory.path()]
    try chmod.run()
    chmod.waitUntilExit()
    try #require(chmod.terminationStatus == 0)
    let file = directory.appending(path: "out.aea")

    try write("correct horse battery", to: file)

    let listing = Process()
    listing.executableURL = URL(filePath: "/bin/ls")
    listing.arguments = ["-le", file.path()]
    let output = Pipe()
    listing.standardOutput = output
    try listing.run()
    let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    listing.waitUntilExit()
    #expect(!text.contains("everyone"))
}

@Test func existingDestinationIsKeptAndRefused() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    try Data("keep".utf8).write(to: file)

    #expect(throws: EncryptedArchive.DestinationExists.self) { try write("correct horse battery", to: file) }
    #expect(try Data(contentsOf: file) == Data("keep".utf8))
    #expect(entries(directory) == ["out.aea"])
}

@Test func failedWriteLeavesNoHiddenFileAndNoDestination() throws {
    let directory = try tempDirectory()
    defer {
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path())
        try? FileManager.default.removeItem(at: directory)
    }
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: directory.path())

    #expect(status { try write("correct horse battery", to: directory.appending(path: "out.aea")) } == .other)
    #expect(entries(directory).isEmpty)
}

@Test func wrongPassphraseIsRefusedWithStatus65() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    try write("correct horse battery", to: file)

    #expect(status { _ = try read(file, "wrong horse battery") } == .unreadable)
    #expect(status { _ = try read(file, "correct horse battery\n") } == .unreadable)
}

@Test func missingFileIsRefusedWithStatus65() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    #expect(status { _ = try read(directory.appending(path: "absent.aea"), "correct horse battery") } == .unreadable)
}

@Test func fileThatIsNotAnArchiveIsRefusedWithStatus65() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "junk.aea")
    try Data("not an archive".utf8).write(to: file)

    #expect(status { _ = try read(file, "correct horse battery") } == .unreadable)
}

@Test func damagedArchiveIsRefusedWithStatus65() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    try write("correct horse battery", to: file)
    var bytes = try Data(contentsOf: file)
    bytes[bytes.count / 2] ^= 0xFF
    try bytes.write(to: file)

    #expect(status { _ = try read(file, "correct horse battery") } == .unreadable)
}

@Test func archiveWithAnotherProfileIsRefusedWithStatus65() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "symmetric.aea")
    let context = ArchiveEncryptionContext(
        profile: .hkdf_sha256_aesctr_hmac__symmetric__none, compressionAlgorithm: .none)
    try context.setSymmetricKey(SymmetricKey(size: .bits256))
    let target = try #require(ArchiveByteStream.fileStream(
        path: FilePath(file.path()), mode: .writeOnly, options: [.create, .exclusiveCreate],
        permissions: FilePermissions(rawValue: 0o600)))
    let stream = try #require(ArchiveByteStream.encryptionStream(writingTo: target, encryptionContext: context))
    _ = try Data("payload".utf8).withUnsafeBytes { try stream.write(from: $0) }
    try stream.close()
    try target.close()

    #expect(status { _ = try read(file, "correct horse battery") } == .unreadable)
}

@Test func payloadThatDoesNotDecodeIsRefusedWithStatus64() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    try EncryptedArchive.write(
        payload: Data("not json".utf8), passphrase: Data("correct horse battery".utf8), destination: file)

    #expect(status { _ = try read(file, "correct horse battery") } == .invalidInput)
}

@Test func passphraseThatIsNotUTF8IsRefusedWithStatus64() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")

    #expect(status {
        try EncryptedArchive.write(payload: Data("x".utf8), passphrase: Data([0xFF, 0xFE, 0x41]), destination: file)
    } == .invalidInput)
    #expect(entries(directory).isEmpty)
}

@Test(arguments: ["correct horse battery", "pässwörd-日本語-ok-long", "short-pw1"])
func stockAeaToolDecryptsTheExportedFileWithTheDocumentedPassword(_ passphrase: String) throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    let original = try payload().encoded()
    try EncryptedArchive.write(payload: original, passphrase: Data(passphrase.utf8), destination: file)
    let documented = passphrase.utf8.count < 20 ? passphrase + ".askkey-backup" : passphrase

    let result = try aeaDecrypt(file, password: documented, in: directory)

    #expect(result.status == 0)
    #expect(result.output == original)
}

@Test func stockAeaToolRefusesTheShortPassphraseWithoutThePadding() throws {
    let directory = try tempDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appending(path: "out.aea")
    try write("short-pw1", to: file)

    #expect(try aeaDecrypt(file, password: "short-pw1", in: directory).status != 0)
}
