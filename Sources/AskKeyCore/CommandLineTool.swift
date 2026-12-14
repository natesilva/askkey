import Foundation

public struct CommandLineTool {
    public struct Link: Equatable, Sendable {
        public let name: String
        public let path: String
        public let state: LinkState
    }

    public enum Obstacle: Equatable, Sendable {
        case appNotInApplications
    }

    static let names = ["askkey", "ak"]
    private static let linkDirectory = ".local/bin"

    public let directory: String
    public let links: [Link]
    public let obstacle: Obstacle?
    private let program: String

    public init(program: String, home: String) {
        let directory = "\(home)/\(Self.linkDirectory)"
        let links = Self.names.map { name in
            let path = "\(directory)/\(name)"
            return Link(name: name, path: path, state: Self.state(of: path, program: program))
        }
        self.directory = directory
        self.program = program
        self.links = links
        obstacle = InstalledApp(program: program, home: home) == nil ? .appNotInApplications : nil
    }

    public var installable: [Link] {
        obstacle == nil ? links.filter { $0.state == .missing || $0.state == .stale } : []
    }

    public func install() throws {
        guard obstacle == nil else { return }
        let files = FileManager.default
        try files.createDirectory(atPath: directory, withIntermediateDirectories: true)
        for name in Self.names {
            let path = "\(directory)/\(name)"
            let state = Self.state(of: path, program: program)
            guard state == .missing || state == .stale else { continue }
            if state == .stale {
                try files.removeItem(atPath: path)
            }
            try files.createSymbolicLink(atPath: path, withDestinationPath: program)
        }
    }

    private static func state(of path: String, program: String) -> LinkState {
        let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: path)
        return LinkState(path: path, pathInApp: InstalledApp.cliPath, isCurrent: destination == program)
    }
}
