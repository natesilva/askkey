import ArgumentParser
import AskKeyCore

struct Remove: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "rm",
        abstract: "Delete a secret after you approve."
    )

    @Argument(help: "The name of the secret.")
    var name: String

    func run() throws {
        try openStore().remove(SecretName(name))
    }
}
