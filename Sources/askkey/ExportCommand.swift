import ArgumentParser
import AskKeyCore
import Foundation

struct Export: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "export",
        abstract: "Write every secret into one encrypted archive.",
        discussion: """
            Asks for a passphrase, then writes an Apple Encrypted Archive (AEA) \
            that the passphrase protects. A Mac without askkey opens the file \
            with 'aea decrypt'; the README shows the steps, including the text that \
            askkey appends to a passphrase under 20 bytes. Use a long, unique \
            passphrase of 256 bytes at most, and keep it with the file.

            Warning: a password reset done outside System Settings empties the \
            data protection keychain, and every app's items in it are lost. After \
            that, the export file is the only copy of these secrets.
            """
    )

    @Argument(help: "Where to write the archive. A name without an extension gets .aea added.")
    var file: String

    func run() throws {
        print(try SecretExport.perform(store: try openStore(), file: file))
    }
}
