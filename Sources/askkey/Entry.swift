import Foundation

@main
enum Entry {
    static func main() {
        if opensWindow(arguments: CommandLine.arguments, parent: getppid()) {
            AskKeyApp.main()
        } else {
            AskKeyCommand.main()
        }
    }

    // Finder and Launch Services start the app with no arguments, as a child of launchd.
    static func opensWindow(arguments: [String], parent: pid_t) -> Bool {
        arguments.count == 1 && parent == 1
    }
}
