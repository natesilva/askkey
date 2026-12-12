import ArgumentParser
import AskKeyCore
import Foundation

struct Import: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "import",
        abstract: "Restore secrets from an export archive.",
        discussion: """
            Asks for the passphrase of an archive written by 'askkey export', then \
            stores every secret in it with fresh protection on this Mac. One \
            approval covers the whole restore and names the secrets it will \
            replace; refusing it stores nothing. A failed write skips only \
            that secret and the report says so. Re-running after an \
            interruption stores the rest.

            Warning: a password reset done outside System Settings empties the \
            data protection keychain, and every app's items in it are lost. After \
            that, the export file is the only copy of these secrets.
            """
    )

    @Argument(help: "The archive to read, as written by 'askkey export'.")
    var file: String

    func run() throws {
        print(try SecretImport.perform(store: try openStore(), file: file))
    }
}
