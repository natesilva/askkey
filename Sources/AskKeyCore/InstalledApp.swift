struct InstalledApp {
    static let systemDirectory = "/Applications"
    static let name = "/askkey.app"
    static let programPath = name + "/Contents/MacOS/askkey-app"
    static let cliPath = name + "/Contents/MacOS/askkey"

    let path: String

    init?(program: String, home: String) {
        let directories = [Self.systemDirectory, home + "/Applications"]
        guard let directory = directories.first(where: { program == $0 + Self.programPath || program == $0 + Self.cliPath }) else {
            return nil
        }
        path = directory + Self.name
    }
}
