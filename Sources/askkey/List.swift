import ArgumentParser
import AskKeyCore

struct List: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print the name of each secret.",
        aliases: ["ls"]
    )

    func run() throws {
        for secret in try openStore().list() {
            print(secret.name)
        }
    }
}
