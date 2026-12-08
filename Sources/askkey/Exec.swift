import ArgumentParser
import AskKeyCore
import Foundation

struct Exec: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Run a program with secrets in its environment after you approve.",
        discussion: """
            Example: askkey exec --env GH_TOKEN=github-token -- gh pr create

            Other processes of your user can possibly read the environment of the \
            program while it runs.
            """
    )

    @Option(help: ArgumentHelp("Set VAR to the secret NAME. Repeatable.", valueName: "VAR=NAME"))
    var env: [String] = []

    @Argument(parsing: .postTerminator, help: "The command to run, after '--'.")
    var command: [String] = []

    func run() throws {
        let inherited = ProcessInfo.processInfo.environment
        let request = try ExecRequest(
            env: env,
            command: command,
            searchPath: inherited["PATH"] ?? "/usr/bin:/bin",
            directory: FileManager.default.currentDirectoryPath)
        let values = try openStore().release(request.access)
        let environment = try request.environment(from: inherited, values: values)
        try replaceProcess(
            program: request.program,
            arguments: request.argumentVector.map { Data($0.utf8) },
            environment: environment)
    }

    private func replaceProcess(program: String, arguments: [Data], environment: [Data]) throws {
        func cStrings(_ strings: [Data]) -> [UnsafeMutablePointer<CChar>?] {
            strings.map { string in
                let copy = UnsafeMutablePointer<CChar>.allocate(capacity: string.count + 1)
                string.withUnsafeBytes { bytes in
                    copy.withMemoryRebound(to: UInt8.self, capacity: bytes.count) {
                        $0.update(from: bytes.bindMemory(to: UInt8.self).baseAddress!, count: bytes.count)
                    }
                }
                copy[string.count] = 0
                return copy
            } + [nil]
        }
        execve(program, cStrings(arguments), cStrings(environment))
        throw AskKeyError(.other, "cannot run \(program): \(String(cString: strerror(errno)))")
    }
}
