import Foundation

@main
enum Entry {
    static func main() {
        if opensWindow(program: CommandLine.arguments.first ?? "") {
            AskKeyApp.main()
        } else {
            AskKeyCommand.main()
        }
    }

    // The bundle starts its main executable as askkey-app. The askkey and ak links
    // start the same executable with a different name.
    static func opensWindow(program: String) -> Bool {
        (program as NSString).lastPathComponent == "askkey-app"
    }
}
