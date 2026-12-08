import ArgumentParser
import AskKeyCore

@main
struct AskKeyCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: AskKey.commandName,
        abstract: "Keychain secrets that macOS releases only after you approve."
    )
}
