import ArgumentParser
import AskKeyCore
import Foundation

@main
struct AskKeyCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "askkey",
        abstract: "Keychain secrets that macOS releases only after you approve.",
        subcommands: [Add.self, Get.self, Exec.self, List.self, Remove.self]
    )

    static func main() {
        do {
            var command = try parseAsRoot()
            try command.run()
        } catch let error as AskKeyError {
            fail(error.message, status: error.status.rawValue)
        } catch {
            let status = exitCode(for: error)
            if status.isSuccess {
                exit(withError: error)
            }
            fail(
                message(for: error),
                status: status == .validationFailure ? status.rawValue : AskKeyError.Status.other.rawValue)
        }
    }

    private static func fail(_ message: String, status: Int32) -> Never {
        FileHandle.standardError.write(Data("askkey: \(message)\n".utf8))
        Foundation.exit(status)
    }
}

func openStore() throws -> SecretStore {
    SecretStore(keychain: try DataProtectionKeychain())
}
