import ArgumentParser
import AskKeyCore

struct List: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print the name and policy of each secret.",
        aliases: ["ls"]
    )

    func run() throws {
        for line in SecretTable.lines(for: try openStore().list()) {
            print(line)
        }
    }
}
