import AppleArchive
import Darwin
import Foundation
import System

public enum EncryptedArchive {
    private static let hiddenPrefix = ".askkey-export-"
    public static let maximumPassphraseBytes = 256
    public static let padding = ".askkey-backup"
    static let frameworkMinimumBytes = 20

    private static var profile: ArchiveEncryptionContext.Profile { .hkdf_sha256_aesctr_hmac__scrypt__none }

    /// The AppleArchive framework refuses a password shorter than 20 bytes. A shorter
    /// passphrase gets the fixed text in `padding` appended, so that `aea decrypt` opens the
    /// file with the same padded text, which the README documents.
    static func archivePassword(_ passphrase: Data) throws -> String {
        guard var text = String(data: passphrase, encoding: .utf8) else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is not valid UTF-8")
        }
        guard passphrase.count <= maximumPassphraseBytes else {
            throw AskKeyError(.invalidInput, localized: "the passphrase is longer than \(maximumPassphraseBytes) bytes")
        }
        if passphrase.count < frameworkMinimumBytes {
            text += padding
        }
        return text
    }

    private static func context(passphrase: Data) throws -> ArchiveEncryptionContext {
        let text = try archivePassword(passphrase)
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
        let parent = destination.deletingLastPathComponent()
        let hidden = parent.appending(path: hiddenPrefix + UUID().uuidString)
        do {
            try encrypt(payload, with: encryption, to: hidden)
            try publish(hidden, as: destination)
        } catch {
            try? FileManager.default.removeItem(at: hidden)
            throw error
        }
    }

    public static func withPayload<T>(
        _ file: URL, passphrase: Data, _ body: (SecretExportPayload) throws -> T
    ) throws -> T {
        let data = try decrypt(file, passphrase: passphrase)
        return try body(try SecretExportPayload.decode(data))
    }

    private static func encrypt(_ payload: Data, with encryption: ArchiveEncryptionContext, to hidden: URL) throws {
        let failure = AskKeyError(.other, localized: "cannot write the export file")
        let descriptor = open(hidden.path(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else {
            throw failure
        }
        guard clearAccessEntries(descriptor),
            let file = ArchiveByteStream.fileStream(fd: FileDescriptor(rawValue: descriptor)),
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

    /// The mode 0600 does not remove access control entries that the parent folder passes
    /// down to a new file, so they are removed before any data is written.
    private static func clearAccessEntries(_ descriptor: Int32) -> Bool {
        guard let empty = acl_init(0) else {
            return false
        }
        defer { acl_free(UnsafeMutableRawPointer(empty)) }
        return acl_set_fd_np(descriptor, empty, ACL_TYPE_EXTENDED) == 0
    }

    private static func publish(_ hidden: URL, as destination: URL) throws {
        guard renamex_np(hidden.path(), destination.path(), UInt32(RENAME_EXCL)) == 0 else {
            if errno == EEXIST {
                throw DestinationExists()
            }
            throw AskKeyError(.other, localized: "cannot write the export file: \(String(cString: strerror(errno)))")
        }
    }

    private static func decrypt(_ file: URL, passphrase: Data) throws -> Data {
        let opens = AskKeyError(.unreadable, localized: "the file does not open: wrong passphrase or damaged file")
        let text = try archivePassword(passphrase)
        guard
            let source = ArchiveByteStream.fileStream(
                path: FilePath(file.path()), mode: .readOnly, options: [], permissions: FilePermissions(rawValue: 0)),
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
