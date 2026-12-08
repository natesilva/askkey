import Foundation

public enum LoginShell {
    private static let marker = "__ASKKEY_PATH__"
    private static let timeLimit: DispatchTimeInterval = .seconds(5)

    /// The PATH that an interactive login shell of this account sets, or nil if it cannot be read.
    public static func searchPath() -> String? {
        guard let entry = getpwuid(getuid()) else { return nil }
        return searchPath(shell: String(cString: entry.pointee.pw_shell))
    }

    static func searchPath(shell: String) -> String? {
        // A file instead of a pipe: a process that the shell leaves running cannot block the read.
        let output = FileManager.default.temporaryDirectory.appending(path: "askkey-path-\(UUID())")
        guard FileManager.default.createFile(atPath: output.path, contents: nil),
            let handle = try? FileHandle(forWritingTo: output)
        else { return nil }
        defer { try? FileManager.default.removeItem(at: output) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-l", "-i", "-c", "printf \(marker); /usr/bin/printenv PATH; printf \(marker)"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = handle
        process.standardError = FileHandle.nullDevice
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        guard (try? process.run()) != nil else { return nil }
        if finished.wait(timeout: .now() + timeLimit) == .timedOut {
            // An interactive shell ignores SIGTERM.
            kill(process.processIdentifier, SIGKILL)
            return nil
        }
        return (try? Data(contentsOf: output)).flatMap { parse(String(decoding: $0, as: UTF8.self)) }
    }

    static func parse(_ output: String) -> String? {
        let parts = output.components(separatedBy: marker)
        guard parts.count >= 3 else { return nil }
        let path = parts[parts.count - 2].trimmingCharacters(in: .newlines)
        return path.isEmpty ? nil : path
    }
}
