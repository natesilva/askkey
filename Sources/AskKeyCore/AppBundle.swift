import Foundation

extension Bundle {
    // Bundle.main is the folder of the link when the command runs through its link.
    public static let app: Bundle = containing(executable: Bundle.main.executableURL) ?? .main

    static func containing(executable: URL?) -> Bundle? {
        executable.flatMap {
            Bundle(url: $0.resolvingSymlinksInPath().appending(path: "../../..").standardized)
        }
    }
}
