import ArgumentParser
import AskKeyCore

struct List: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Print the name and policy of each secret.")

    func run() throws {
        for secret in try openStore().list() {
            print("\(secret.name)\t\(secret.policy?.rawValue ?? "unknown")")
        }
    }
}
