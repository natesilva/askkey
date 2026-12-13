import AppleArchive
import Darwin
import Foundation
import System

public enum EncryptedArchive {
    public static let maximumPassphraseBytes = 256
    public static let padding = ".askkey-backup"
    static let frameworkMinimumBytes = 20

    private static var profile: ArchiveEncryptionContext.Profile { .hkdf_sha256_aesctr_hmac__scrypt__none }

    /// Validates a passphrase for a new export and applies the padding. Import uses
    /// `archivePassword` directly, because an existing archive can have any password
    /// the user chose when a previous export accepted it.
    static func newArchivePassword(_ passphrase: Data) throws -> String {
        guard !passphrase.isEmpty else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is empty")
        }
        guard let text = String(data: passphrase, encoding: .utf8) else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is not valid UTF-8")
        }
        guard text.count >= 8 else {
            throw AskKeyError(.invalidInput, localized: "the passphrase must be at least 8 characters")
        }
        return try archivePassword(passphrase)
    }

    /// The AppleArchive framework refuses a password shorter than 20 bytes. A shorter
    /// passphrase gets the fixed text in `padding` appended, so that `aea decrypt` opens the
    /// file with the same padded text, which the README documents.
    static func archivePassword(_ passphrase: Data) throws -> String {
        guard let text = String(data: passphrase, encoding: .utf8) else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is not valid UTF-8")
        }
        guard passphrase.count <= maximumPassphraseBytes else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is longer than \(maximumPassphraseBytes) bytes")
        }
        return passphrase.count < frameworkMinimumBytes ? text + padding : text
    }

    private static func context(passphrase: Data) throws -> ArchiveEncryptionContext {
        let text = try newArchivePassword(passphrase)
        let context = ArchiveEncryptionContext(profile: profile, compressionAlgorithm: .none)
        do {
            try context.setPassword(text)
        } catch {
            throw AskKeyError(.invalidInput, localized: "the archive does not accept this passphrase")
        }
        return context
    }

    public struct DestinationExists: Error {}

    public static func write(payload: Data, passphrase: Data, destination: URL) throws {
        let encryption = try context(passphrase: passphrase)
        try write(payload: payload, encryption: encryption, destination: destination) { payload, encryption, descriptor in
            try encrypt(payload, with: encryption, to: descriptor)
        }
    }

    static func write(
        payload: Data,
        encryption: ArchiveEncryptionContext,
        destination: URL,
        encrypt: (Data, ArchiveEncryptionContext, Int32) throws -> Void
    ) throws {
        let path = destination.path(percentEncoded: false)
        let descriptor = open(path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else {
            if errno == EEXIST {
                throw DestinationExists()
            }
            throw AskKeyError(.other, localized: "cannot write the export file: \(String(cString: strerror(errno)))")
        }
        do {
            try encrypt(payload, encryption, descriptor)
        } catch {
            // The open above used O_EXCL, so this unlinks only the file this call created.
            // A partial encrypted file is not useful for troubleshooting.
            unlink(path)
            throw error
        }
    }

    public static func withPayload<T>(
        _ file: URL, passphrase: Data, _ body: (SecretExportPayload) throws -> T
    ) throws -> T {
        let data = try decrypt(file, passphrase: passphrase)
        return try body(try SecretExportPayload.decode(data))
    }

    private static func encrypt(_ payload: Data, with encryption: ArchiveEncryptionContext, to descriptor: Int32) throws {
        let failure = AskKeyError(.other, localized: "cannot write the export file")
        guard let file = ArchiveByteStream.fileStream(fd: FileDescriptor(rawValue: descriptor)),
            let stream = ArchiveByteStream.encryptionStream(
                writingTo: file, encryptionContext: encryption)
        else {
            close(descriptor)
            throw failure
        }
        do {
            var offset = 0
            while offset < payload.count {
                let written = try payload.withUnsafeBytes { bytes in
                    try stream.write(from: UnsafeRawBufferPointer(rebasing: bytes[offset...]))
                }
                guard written > 0 else {
                    throw failure
                }
                offset += written
            }
            try stream.close()
            guard fcntl(descriptor, F_FULLFSYNC) == 0 else {
                throw failure
            }
            try file.close()
        } catch {
            try? stream.close()
            try? file.close()
            throw failure
        }
    }

    private static func decrypt(_ file: URL, passphrase: Data) throws -> Data {
        let opens = AskKeyError(.unreadable, localized: "the file does not open: wrong passphrase or damaged file")
        let text = try archivePassword(passphrase)
        guard
            let source = ArchiveByteStream.fileStream(
                path: FilePath(file.path(percentEncoded: false)), mode: .readOnly, options: [], permissions: FilePermissions(rawValue: 0)),
            let encryption = ArchiveEncryptionContext(from: source)
        else {
            throw AskKeyError(.unreadable, localized: "the file is not an askkey export archive")
        }
        defer { try? source.close() }
        guard encryption.profile == profile else {
            throw AskKeyError(.unreadable, localized: "the file is not an askkey export archive")
        }
        do {
            try encryption.setPassword(text)
        } catch {
            throw opens
        }
        guard let stream = ArchiveByteStream.decryptionStream(
            readingFrom: source, encryptionContext: encryption)
        else {
            throw opens
        }
        defer { try? stream.close() }
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 65536)
        do {
            while true {
                let count = try buffer.withUnsafeMutableBytes { try stream.read(into: $0) }
                if count == 0 {
                    break
                }
                result.append(contentsOf: buffer[0..<count])
            }
        } catch {
            throw opens
        }
        return result
    }
}
