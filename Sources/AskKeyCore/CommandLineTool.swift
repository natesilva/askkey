import Foundation

public struct CommandLineTool {
    public enum LinkState: Equatable, Sendable {
        case missing
        case installed
        case stale
        case foreign
    }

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
    private static let programInApp = "/askkey.app/Contents/MacOS/askkey"
    private static let systemProgram = "/Applications" + programInApp
    private static let systemDirectory = "/usr/local/bin"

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
        let directory = userDirectory ?? Self.systemDirectory

        self.program = program
        self.directory = directory
        needsAdministrator = userDirectory == nil
        links = Self.names.map { name in
            let path = "\(directory)/\(name)"
            return Link(name: name, path: path, state: Self.state(of: path, program: program))
        }
        obstacle =
            if program != Self.systemProgram && program != home + "/Applications" + Self.programInApp {
                .appNotInApplications
            } else if userDirectory == nil && program != Self.systemProgram {
                .administratorNeedsSystemApplications
            } else {
                nil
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
            "/bin/ln -sfn \(Self.systemProgram) \(Self.systemDirectory)/\($0.name)"
        }
        return (["/bin/mkdir -p \(Self.systemDirectory)"] + commands).joined(separator: " && ")
    }

    private static func expanded(_ entry: String, home: String) -> String {
        let path = entry.hasPrefix("~/") ? home + entry.dropFirst() : entry
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private static func state(of path: String, program: String) -> LinkState {
        let files = FileManager.default
        if let destination = try? files.destinationOfSymbolicLink(atPath: path) {
            if destination == program { return .installed }
            return destination.hasSuffix(programInApp) ? .stale : .foreign
        }
        return files.fileExists(atPath: path) ? .foreign : .missing
    }
}
