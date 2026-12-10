import ArgumentParser
import AskKeyCore

struct SetCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "set",
        abstract: "Store a secret, or replace its value when the name exists.",
        discussion: """
            The value is read from a hidden prompt, which asks for it twice, or from \
            standard input when it is not a terminal. One final newline is removed \
            from standard input. A value is single-line text; line breaks, NUL \
            characters, and bytes that are not valid UTF-8 are rejected.

            Names are not confidential. Any process can list them, so do not put \
            secret data in a name.
            """
    )

    @Argument(help: "The name of the secret.")
    var name: String

    func run() throws {
        let name = try SecretName(name)
        let store = try openStore()
        try store.set(name, value: SecretInput.read(for: name))
    }
}
