import Foundation

func resolvedPath(_ path: String) -> String {
    URL(filePath: path).resolvingSymlinksInPath().path
}

public enum LinkState: Equatable, Sendable {
    case missing
    case installed
    case stale
    case foreign

    // A link is stale when it leads to the same item in another copy of the app.
    init(path: String, pathInApp: String, isCurrent: Bool) {
        let files = FileManager.default
        if isCurrent {
            self = .installed
        } else if let destination = try? files.destinationOfSymbolicLink(atPath: path) {
            self = destination.hasSuffix(pathInApp) ? .stale : .foreign
        } else {
            self = files.fileExists(atPath: path) ? .foreign : .missing
        }
    }
}
