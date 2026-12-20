import Foundation

public struct CommandLineTool {
    public struct Link: Equatable, Sendable {
        public let name: String
        public let path: String
        public let state: LinkState
        public let homebrewDirectory: String?

        public var isInstalled: Bool {
            state == .installed || homebrewDirectory != nil
        }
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
    private let homebrewDirectories: [String]

    public init(program: String, home: String, homebrewDirectories: [String]? = nil) {
        let directory = "\(home)/\(Self.linkDirectory)"
        let homebrewDirectories = homebrewDirectories ?? Self.defaultHomebrewDirectories()
        let links = Self.names.map { name in
            let path = "\(directory)/\(name)"
            let state = Self.state(of: path, program: program)
            let homebrewDirectory = homebrewDirectories.first {
                Self.isCurrentLink("\($0)/\(name)", program: program)
            }
            return Link(
                name: name, path: path, state: state, homebrewDirectory: homebrewDirectory)
        }
        self.directory = directory
        self.program = program
        self.homebrewDirectories = homebrewDirectories
        self.links = links
        obstacle = InstalledApp(program: program, home: home) == nil ? .appNotInApplications : nil
    }

    public var installable: [Link] {
        obstacle == nil ? links.filter(Self.needsInstall) : []
    }

    public func install() throws {
        guard obstacle == nil else { return }
        let files = FileManager.default
        try files.createDirectory(atPath: directory, withIntermediateDirectories: true)
        for name in Self.names {
            let path = "\(directory)/\(name)"
            let state = Self.state(of: path, program: program)
            guard state == .missing || state == .stale else { continue }
            if state == .missing && homebrewDirectories.contains(where: {
                Self.isCurrentLink("\($0)/\(name)", program: program)
            }) {
                continue
            }
            if state == .stale {
                try files.removeItem(atPath: path)
            }
            try files.createSymbolicLink(atPath: path, withDestinationPath: program)
        }
    }

    static func defaultHomebrewDirectories(environment: [String: String] = ProcessInfo.processInfo.environment) -> [String] {
        var directories: [String] = []
        if let prefix = environment["HOMEBREW_PREFIX"], !prefix.isEmpty {
            directories.append("\(prefix)/bin")
        }
        directories.append("/opt/homebrew/bin")
        directories.append("/usr/local/bin")
        return directories
    }

    private static func needsInstall(_ link: Link) -> Bool {
        switch link.state {
        case .stale: true
        case .missing: !link.isInstalled
        case .installed, .foreign: false
        }
    }

    private static func isCurrentLink(_ path: String, program: String) -> Bool {
        guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: path) else { return false }
        return destination == program || resolvedPath(path) == resolvedPath(program)
    }

    private static func state(of path: String, program: String) -> LinkState {
        let isCurrent = isCurrentLink(path, program: program)
        return LinkState(path: path, pathInApp: InstalledApp.cliPath, isCurrent: isCurrent)
    }
}
