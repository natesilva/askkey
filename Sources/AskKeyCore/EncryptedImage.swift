import Darwin
import Foundation

public enum EncryptedImage {
    public static let payloadName = "askkey-secrets.json"

    private static let tool = "/usr/bin/hdiutil"
    private static let volumeName = "askkey-export"
    private static let markerPrefix = ".askkey-export-"

    private struct HdiutilError: Error {
        let detail: String
    }

    private struct Attachment {
        let device: String
        let mount: URL
    }

    private struct AttachedImage {
        let path: String
        let encrypted: Bool
    }

    /// Writes the payload into an AES-256 encrypted disk image at destination.
    /// The destination appears only complete and owner-only; on any failure nothing is left
    /// behind, and staging folders from earlier interrupted runs are swept first. Returns a
    /// warning when a temporary path could not be removed.
    public static func write(payload: Data, passphrase: Data, destination: URL) throws -> String? {
        try write(payload: payload, passphrase: passphrase, destination: destination, makeImage: hdiutilCreate)
    }

    public static func write(
        payload: Data,
        passphrase: Data,
        destination: URL,
        makeImage: (URL, URL, Data) throws -> URL
    ) throws -> String? {
        let files = FileManager.default
        guard !files.fileExists(atPath: destination.path()) else {
            throw AskKeyError(.invalidInput, "'\(destination.lastPathComponent)' already exists. Choose another name")
        }
        let parent = destination.deletingLastPathComponent()
        sweepStaleMarkers(parent)
        let marker = markerPrefix + UUID().uuidString
        let staging = parent.appending(path: marker, directoryHint: .isDirectory)
        let image = parent.appending(path: "\(marker).dmg")
        do {
            try files.createDirectory(
                at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: NSNumber(value: 0o700)])
            try clearACLEntries(staging.path)
            try files.setAttributes([.posixPermissions: NSNumber(value: 0o700)], ofItemAtPath: staging.path())
            try payload.write(to: staging.appending(path: payloadName), options: .atomic)
            try files.setAttributes(
                [.posixPermissions: NSNumber(value: 0o600)],
                ofItemAtPath: staging.appending(path: payloadName).path())
            let built = try makeImage(staging, image, passphrase)
            try clearACLEntries(built.path)
            try files.setAttributes([.posixPermissions: NSNumber(value: 0o600)], ofItemAtPath: built.path())
            try files.moveItem(at: built, to: destination)
        } catch let error as AskKeyError {
            throw withLeftovers(error, cleanup(staging, image))
        } catch {
            throw withLeftovers(
                AskKeyError(.other, "cannot write the export file: \(error.localizedDescription)"),
                cleanup(staging, image))
        }
        return warning(from: cleanup(staging, image))
    }

    /// Opens an image with the passphrase, hands the payload to body, and unmounts on every
    /// path. A detach that fails after the body succeeded throws, so nothing is stored from
    /// a volume that stays mounted.
    public static func withPayload<T>(
        _ file: URL, passphrase: Data, _ body: (SecretExportPayload) throws -> T
    ) throws -> T {
        try withMountedVolume(file, passphrase: passphrase) { volume in
            let entry = volume.appending(path: payloadName)
            guard !isSymbolicLink(entry.path) else {
                throw AskKeyError(.invalidInput, "the payload entry in the image is not a regular file")
            }
            guard let data = try? Data(contentsOf: entry) else {
                throw AskKeyError(.invalidInput, "the image holds no askkey payload (\(payloadName))")
            }
            return try body(try SecretExportPayload.decode(data))
        }
    }

    public static func withMountedVolume<T>(
        _ file: URL, passphrase: Data, _ body: (URL) throws -> T
    ) throws -> T {
        try refuseAlreadyAttached(file)
        let attached = try attach(file, passphrase: passphrase)
        var detached = false
        do {
            guard isEncrypted(file) else {
                detached = true
                detachBestEffort(attached.device)
                throw AskKeyError(.invalidInput, "the image is not an encrypted askkey export")
            }
            let result = try body(attached.mount)
            try detachStrict(attached.device)
            detached = true
            return result
        } catch {
            if !detached {
                detachBestEffort(attached.device)
            }
            throw error
        }
    }

    // MARK: writing

    private static func sweepStaleMarkers(_ parent: URL) {
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: parent.path())) ?? []
        for name in contents where name.hasPrefix(markerPrefix) {
            try? FileManager.default.removeItem(at: parent.appending(path: name))
        }
    }

    private static func hdiutilCreate(staging: URL, image: URL, passphrase: Data) throws -> URL {
        do {
            _ = try hdiutil(
                ["create", "-volname", volumeName, "-srcfolder", staging.path(), "-fs", "APFS",
                 "-encryption", "AES-256", "-stdinpass", "-quiet", image.path()],
                stdin: passphrase)
        } catch let error as HdiutilError {
            throw AskKeyError(.other, "cannot write the export file: \(error.detail)")
        }
        return image
    }

    private static func cleanup(_ staging: URL, _ image: URL) -> String? {
        for path in [staging, image] where FileManager.default.fileExists(atPath: path.path()) {
            do {
                try FileManager.default.removeItem(at: path)
            } catch {
                return path.path()
            }
        }
        return nil
    }

    private static func withLeftovers(_ error: AskKeyError, _ leftover: String?) -> AskKeyError {
        guard let leftover else { return error }
        return AskKeyError(error.status, "\(error.message). The staging folder \(leftover) could not be removed; remove it")
    }

    private static func warning(from leftover: String?) -> String? {
        guard let leftover else { return nil }
        return "warning: askkey could not remove \(leftover); remove it"
    }

    /// Mode bits pass down on their own, but access control entries inherited from the
    /// parent folder do not; askkey removes them before any plaintext lands.
    private static func clearACLEntries(_ path: String) throws {
        do {
            _ = try spawn(URL(filePath: "/bin/chmod"), ["-N", path], stdin: nil)
        } catch let error as HdiutilError {
            throw AskKeyError(.other, "cannot clear the access control entries of \(path): \(error.detail)")
        }
    }

    // MARK: mounting

    private static func refuseAlreadyAttached(_ file: URL) throws {
        let path = standardPath(file.path)
        guard attachedImages().contains(where: { $0.path == path }) else {
            return
        }
        throw AskKeyError(.invalidInput, "the image is already attached. Detach it and run the import again")
    }

    /// The image-encrypted flag of hdiutil info is the reliable encryption signal, and it
    /// exists only while the image is attached; askkey queries it right after its own
    /// silently attached mount. A failed query reads as not-encrypted, which refuses the
    /// import, so the check fails closed.
    private static func isEncrypted(_ file: URL) -> Bool {
        let path = standardPath(file.path)
        return attachedImages().first { $0.path == path }?.encrypted ?? false
    }

    private static func attachedImages() -> [AttachedImage] {
        guard
            let data = try? hdiutil(["info", "-plist"], stdin: nil),
            let raw = try? plist(data),
            let images = (raw as? [String: Any])?["images"] as? [[String: Any]]
        else {
            return []
        }
        return images.compactMap { image in
            guard let path = image["image-path"] as? String else { return nil }
            return AttachedImage(
                path: standardPath(path), encrypted: (image["image-encrypted"] as? Bool) == true)
        }
    }

    private static func attach(_ file: URL, passphrase: Data) throws -> Attachment {
        let output: Data
        do {
            output = try hdiutil(["attach", "-stdinpass", "-readonly", "-plist", file.path()], stdin: passphrase)
        } catch let error as HdiutilError {
            throw AskKeyError(.unreadable, "the image does not mount: \(error.detail)")
        }
        do {
            let raw = try plist(output)
            let entities = (raw as? [String: Any])?["system-entities"] as? [[String: Any]] ?? []
            let mountable = entities.last { entity in
                (entity["mount-point"] as? String)?.isEmpty == false && entity["dev-entry"] is String
            }
            guard let mountable,
                  let mountPoint = mountable["mount-point"] as? String,
                  let device = mountable["dev-entry"] as? String else {
                throw HdiutilError(detail: "the report holds no mounted volume")
            }
            return Attachment(device: device, mount: URL(filePath: mountPoint))
        } catch {
            throw AskKeyError(.other, "cannot find the mounted volume")
        }
    }

    private static func detachStrict(_ device: String) throws {
        do {
            _ = try hdiutil(["detach", device], stdin: nil)
        } catch let error as HdiutilError {
            throw AskKeyError(
                .other,
                "the image did not detach after the payload was read (\(error.detail)). Detach it, then run the import again")
        }
    }

    private static func detachBestEffort(_ device: String) {
        _ = try? hdiutil(["detach", device], stdin: nil)
    }

    // MARK: process and plist helpers

    private static func plist(_ data: Data) throws -> Any {
        var format = PropertyListSerialization.PropertyListFormat.xml
        do {
            return try PropertyListSerialization.propertyList(from: data, options: [], format: &format)
        } catch {
            throw HdiutilError(detail: "cannot read the hdiutil report")
        }
    }

    private static func standardPath(_ path: String) -> String {
        guard let resolved = realpath(path, nil) else {
            return URL(filePath: path).standardizedFileURL.path
        }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    private static func isSymbolicLink(_ path: String) -> Bool {
        var status = stat()
        return lstat(path, &status) == 0 && (status.st_mode & S_IFMT) == S_IFLNK
    }

    /// Runs a tool to completion with the exact stdin bytes, and returns standard output.
    /// The stdin bytes pass unchanged; hdiutil treats them as the passphrase with no
    /// newline handling on both create and attach.
    private static func spawn(_ executable: URL, _ arguments: [String], stdin: Data?) throws -> Data {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        let standardOutput = Pipe()
        let standardError = Pipe()
        process.standardOutput = standardOutput
        process.standardError = standardError
        let input = Pipe()
        process.standardInput = input
        do {
            try process.run()
        } catch {
            throw HdiutilError(detail: "cannot run \(executable.lastPathComponent): \(error.localizedDescription)")
        }
        do {
            try input.fileHandleForWriting.write(contentsOf: stdin ?? Data())
        } catch {
            // the tool exited before consuming the input; its report follows
        }
        try? input.fileHandleForWriting.close()
        let output = standardOutput.fileHandleForReading.readDataToEndOfFile()
        let errorText = standardError.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw HdiutilError(detail: detail(errorText, output))
        }
        return output
    }

    private static func hdiutil(_ arguments: [String], stdin: Data?) throws -> Data {
        try spawn(URL(filePath: tool), arguments, stdin: stdin)
    }

    static func detail(_ error: Data, _ output: Data) -> String {
        let text = [error, output].compactMap { data -> String? in
            let lines = String(decoding: data, as: UTF8.self)
                .split(separator: "\n", omittingEmptySubsequences: false)
            var kept: [String] = []
            var skipContinuation = false
            for line in lines {
                if skipContinuation {
                    skipContinuation = false
                    continue
                }
                if line.hasPrefix("hdiutil: WARNING:") {
                    skipContinuation = true
                    continue
                }
                kept.append(String(line))
            }
            let value = kept.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        .joined(separator: " ")
        return String(text.prefix(200))
    }
}