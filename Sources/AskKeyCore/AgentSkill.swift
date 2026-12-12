import Foundation

public struct AgentSkill {
    public enum Destination: CaseIterable, Sendable {
        case claudeCode
        case shared
        case hermes

        public var agents: String {
            switch self {
            case .claudeCode: "Claude Code"
            case .shared: "Codex, OpenCode, Pi"
            case .hermes: "Hermes Agent"
            }
        }

        public var skillsDirectory: String {
            switch self {
            case .claudeCode: ".claude/skills"
            case .shared: ".agents/skills"
            case .hermes: ".hermes/skills"
            }
        }

        var agentDirectories: [String] {
            switch self {
            case .claudeCode: [".claude"]
            case .shared: [".codex", ".config/opencode", ".pi", ".agents"]
            case .hermes: [".hermes"]
            }
        }
    }

    public struct Installation: Equatable, Sendable {
        public let destination: Destination
        public let path: String
        public let state: LinkState
        public let isDetected: Bool

        public var isInstallable: Bool { state == .missing || state == .stale }
    }

    private static let resourceDirectory = "skills/askkey"
    private static let pathInApp = InstalledApp.name + "/Contents/Resources/" + resourceDirectory

    private let source: String
    private let home: String

    public init?(program: String, home: String) {
        guard let app = InstalledApp(program: program, home: home) else { return nil }
        source = app.path + "/Contents/Resources/" + Self.resourceDirectory
        self.home = home
    }

    public static func document() throws -> Data {
        try document(in: .app)
    }

    static func document(in bundle: Bundle) throws -> Data {
        guard let url = bundle.url(forResource: "SKILL", withExtension: "md", subdirectory: resourceDirectory) else {
            throw AskKeyError(.other, localized: "the skill document is missing. Run askkey from the askkey app")
        }
        return try Data(contentsOf: url)
    }

    public var installations: [Installation] {
        Destination.allCases.map(installation)
    }

    public func install(_ destinations: Set<Destination>) -> [Destination: any Error] {
        var failures: [Destination: any Error] = [:]
        for destination in Destination.allCases where destinations.contains(destination) {
            do {
                // The state is read here because two skills folders can be the same folder through a link.
                try link(installation(destination))
            } catch {
                failures[destination] = error
            }
        }
        return failures
    }

    public func uninstall(_ destination: Destination) throws {
        let installation = self.installation(destination)
        guard installation.state == .installed else { return }
        try FileManager.default.removeItem(atPath: installation.path)
    }

    private func installation(_ destination: Destination) -> Installation {
        let path = "\(home)/\(destination.skillsDirectory)/askkey"
        let isCurrent = Self.resolved(path) == Self.resolved(source)
        return Installation(
            destination: destination, path: path,
            state: LinkState(path: path, pathInApp: Self.pathInApp, isCurrent: isCurrent),
            isDetected: destination.agentDirectories.contains(where: hasDirectory))
    }

    private func hasDirectory(_ relative: String) -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: "\(home)/\(relative)", isDirectory: &isDirectory)
        return exists && isDirectory.boolValue
    }

    private func link(_ installation: Installation) throws {
        guard installation.isInstallable else { return }
        let files = FileManager.default
        let directory = (installation.path as NSString).deletingLastPathComponent
        try files.createDirectory(atPath: directory, withIntermediateDirectories: true)
        if installation.state == .stale {
            try files.removeItem(atPath: installation.path)
        }
        try files.createSymbolicLink(atPath: installation.path, withDestinationPath: source)
    }

    private static func resolved(_ path: String) -> String {
        URL(filePath: path).resolvingSymlinksInPath().path
    }
}
