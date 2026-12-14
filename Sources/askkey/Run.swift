import ArgumentParser
import AskKeyCore
import Foundation

struct Run: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Run a program with secrets in its environment after you approve.",
        discussion: """
            Example: askkey run --env GITHUB_TOKEN -- gh pr create

            Other processes of your user can possibly read the environment of the \
            program while it runs.
            """
    )

    @Option(help: ArgumentHelp("Set the environment variable NAME to the secret with the same name. Repeatable.", valueName: "NAME"))
    var env: [String] = []

    @Argument(parsing: .postTerminator, help: "The command to run, after '--'.")
    var command: [String] = []

    func run() throws {
        let inherited = ProcessInfo.processInfo.environment
        let request = try RunRequest(
            env: env,
            command: command,
            searchPath: inherited["PATH"] ?? "/usr/bin:/bin",
            directory: FileManager.default.currentDirectoryPath)
        let values = try openStore().release(request.access)
        try request.validateBeforeRun()
        let environment = try request.environment(from: inherited, values: values)
        try replaceProcess(
            program: request.executable,
            arguments: request.argumentVector.map { Data($0.utf8) },
            environment: environment)
    }

    static func cStrings(_ strings: [Data]) -> [UnsafeMutablePointer<CChar>?] {
        strings.map { string in
            let copy = UnsafeMutablePointer<CChar>.allocate(capacity: string.count + 1)
            copy.initialize(repeating: 0, count: string.count + 1)
            string.withUnsafeBytes { bytes in
                guard let base = bytes.baseAddress else {
                    return
                }
                copy.update(from: base.assumingMemoryBound(to: CChar.self), count: bytes.count)
            }
            return copy
        } + [nil]
    }

    private func replaceProcess(program: String, arguments: [Data], environment: [Data]) throws {
        let argv = Self.cStrings(arguments)
        let environment = Self.cStrings(environment)
        defer {
            for pointer in argv + environment {
                pointer?.deallocate()
            }
        }
        execve(program, argv, environment)
        throw AskKeyError(.other, "cannot run \(program): \(String(cString: strerror(errno)))")
    }
}
