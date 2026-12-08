import ArgumentParser
import AskKeyCore

struct Remove: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Delete a secret after you approve.",
        aliases: ["rm"]
    )

    @Argument(help: "The name of the secret.")
    var name: String

    func run() throws {
        try openStore().remove(SecretName(name))
    }
}
