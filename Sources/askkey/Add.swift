import ArgumentParser
import AskKeyCore

struct Add: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Store a secret.",
        discussion: """
            The value is read from a hidden prompt, or from standard input when it \
            is not a terminal. One final newline is removed.

            Names are not confidential. Any process can list them, so do not put \
            secret data in a name.
            """
    )

    @Argument(help: "The name of the secret.")
    var name: String

    @Flag(help: "Also accept Apple Watch. The watch does not show the secret or the operation that you approve.")
    var watch = false

    @Flag(help: "Accept only the fingerprints enrolled now. The secret becomes unreadable if they change.")
    var biometryOnly = false

    @Flag(help: "Replace the value of an existing secret after you approve. Its policy does not change.")
    var replace = false

    func run() throws {
        let name = try SecretName(name)
        let policy = try Policy(watch: watch, biometryOnly: biometryOnly)
        if replace && policy != .standard {
            throw AskKeyError(.invalidInput, "--replace keeps the policy and takes no policy option")
        }
        let store = try openStore()
        if replace {
            try store.requireExisting([name])
            try store.replace(name, value: SecretInput.read(for: name))
            return
        }
        if try store.list().contains(where: { $0.name == name }) {
            throw AskKeyError(.nameExists, "'\(name)' already exists")
        }
        try store.add(name, value: SecretInput.read(for: name), policy: policy)
    }
}
