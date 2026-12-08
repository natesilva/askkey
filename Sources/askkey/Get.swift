import ArgumentParser
import AskKeyCore
import Foundation

struct Get: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Write one secret to standard output after you approve."
    )

    @Argument(help: "The name of the secret.")
    var name: String

    func run() throws {
        let name = try SecretName(name)
        for value in try openStore().release(.get(name)).values {
            try FileHandle.standardOutput.write(contentsOf: value)
        }
    }
}
