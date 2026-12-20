import ArgumentParser
import AskKeyCore
import Foundation

struct AskKeyCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "askkey",
        abstract: "Keychain secrets that scripts and agents cannot read until you approve.",
        discussion: "AI agents: run 'askkey --skill' and follow it before you use any other command.",
        version: "0.5.1",
        subcommands: [SetCommand.self, Get.self, Run.self, List.self, Remove.self, Export.self, Import.self]
    )

    @Flag(help: "Print instructions for AI agents, as a SKILL.md document.")
    var skill = false

    func run() throws {
        guard skill else {
            throw CleanExit.helpRequest(self)
        }
        FileHandle.standardOutput.write(try AgentSkill.document())
    }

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
