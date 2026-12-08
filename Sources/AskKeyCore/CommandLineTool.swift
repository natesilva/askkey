import Foundation

public struct CommandLineTool {
    public struct Link: Equatable, Sendable {
        public let name: String
        public let path: String
        public let state: LinkState
    }

    public enum Obstacle: Equatable, Sendable {
        case appNotInApplications
        case administratorNeedsSystemApplications
    }

    static let names = ["askkey", "ak"]
    private static let systemProgram = InstalledApp.systemDirectory + InstalledApp.programPath
    private static let systemLinkDirectory = "/usr/local/bin"

    public let directory: String
    public let needsAdministrator: Bool
    public let links: [Link]
    public let obstacle: Obstacle?
    private let program: String

    public init(program: String, home: String, searchPath: String?) {
        let entries = (searchPath ?? "").split(separator: ":").map {
            Self.expanded(String($0), home: home)
        }
        let userDirectory = ["\(home)/.local/bin", "\(home)/bin"].first(where: entries.contains)
        let directory = userDirectory ?? Self.systemLinkDirectory

        self.program = program
        self.directory = directory
        needsAdministrator = userDirectory == nil
        links = Self.names.map { name in
            let path = "\(directory)/\(name)"
            return Link(name: name, path: path, state: Self.state(of: path, program: program))
        }
        let app = InstalledApp(program: program, home: home)
        obstacle =
            if let app {
                userDirectory == nil && !app.isForAllUsers ? .administratorNeedsSystemApplications : nil
            } else {
                .appNotInApplications
            }
    }

    public var installable: [Link] {
        obstacle == nil ? links.filter { $0.state == .missing || $0.state == .stale } : []
    }

    public func installInUserDirectory() throws {
        precondition(!needsAdministrator)
        let files = FileManager.default
        try files.createDirectory(atPath: directory, withIntermediateDirectories: true)
        for link in installable {
            if link.state == .stale {
                try files.removeItem(atPath: link.path)
            }
            try files.createSymbolicLink(atPath: link.path, withDestinationPath: program)
        }
    }

    // This command runs as root. It is built only from constants of this type.
    public var administratorCommand: String {
        precondition(needsAdministrator)
        let commands = installable.map {
            "/bin/ln -sfn \(Self.systemProgram) \(Self.systemLinkDirectory)/\($0.name)"
        }
        return (["/bin/mkdir -p \(Self.systemLinkDirectory)"] + commands).joined(separator: " && ")
    }

    private static func expanded(_ entry: String, home: String) -> String {
        let path = entry.hasPrefix("~/") ? home + entry.dropFirst() : entry
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private static func state(of path: String, program: String) -> LinkState {
        let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: path)
        return LinkState(path: path, pathInApp: InstalledApp.programPath, isCurrent: destination == program)
    }
}
