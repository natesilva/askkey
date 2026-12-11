import ArgumentParser
import AskKeyCore
import Foundation

struct Export: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "export",
        abstract: "Write every secret into one encrypted disk image.",
        discussion: """
            Asks for a passphrase, then writes an AES-256 encrypted disk image in \
            the standard macOS format. The image opens on any Mac with the \
            passphrase: double-click it and read askkey-secrets.json inside, with \
            or without askkey. Use a long, unique passphrase, and keep it with \
            the file.

            Warning: a password reset done outside System Settings empties the \
            data protection keychain, and every app's items in it are lost. After \
            that, the export file is the only copy of these secrets.
            """
    )

    @Argument(help: "Where to write the image. A name without .dmg gets the extension added.")
    var file: String

    func run() throws {
        print(try SecretExport.perform(store: try openStore(), file: file))
    }
}
