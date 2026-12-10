import Foundation
import Testing

@testable import AskKeyCore

private var files: FileManager { .default }

private struct Home {
    private let temporary: TemporaryHome
    let path: String
    let source: String
    let skill: AgentSkill

    init() throws {
        temporary = try TemporaryHome()
        path = temporary.path
        source = "\(path)/Applications/askkey.app/Contents/Resources/skills/askkey"
        try files.createDirectory(atPath: source, withIntermediateDirectories: true)
        skill = try #require(
            AgentSkill(program: "\(path)/Applications/askkey.app/Contents/MacOS/askkey", home: path))
    }

    func remove() {
        temporary.remove()
    }

    func state(_ destination: AgentSkill.Destination) -> LinkState? {
        skill.installations.first { $0.destination == destination }?.state
    }

    func isDetected(_ destination: AgentSkill.Destination) -> Bool? {
        skill.installations.first { $0.destination == destination }?.isDetected
    }

    func directory(_ relative: String) throws {
        try files.createDirectory(atPath: "\(path)/\(relative)", withIntermediateDirectories: true)
    }

    func link(_ relative: String, to destination: String) throws {
        try files.createSymbolicLink(atPath: "\(path)/\(relative)", withDestinationPath: destination)
    }
}

@Test(arguments: [
    (".claude", AgentSkill.Destination.claudeCode),
    (".codex", .shared),
    (".config/opencode", .shared),
    (".pi", .shared),
    (".agents", .shared),
    (".hermes", .hermes),
])
func detectsOnlyTheDestinationOfAnExistingDirectory(_ directory: String, _ destination: AgentSkill.Destination) throws {
    let home = try Home()
    defer { home.remove() }

    try home.directory(directory)

    #expect(home.skill.installations.filter(\.isDetected).map(\.destination) == [destination])
}

@Test func aFileIsNotADetectedDirectory() throws {
    let home = try Home()
    defer { home.remove() }
    try Data().write(to: URL(filePath: "\(home.path)/.claude"))

    #expect(home.isDetected(.claudeCode) == false)
}

@Test func installsOnlyTheSelectedDestinationsAndCreatesFolders() throws {
    let home = try Home()
    defer { home.remove() }

    #expect(home.skill.install([.hermes]).isEmpty)

    #expect(try files.destinationOfSymbolicLink(atPath: "\(home.path)/.hermes/skills/askkey") == home.source)
    #expect(home.state(.hermes) == .installed)
    #expect(home.state(.claudeCode) == .missing)
    #expect(home.state(.shared) == .missing)
}

@Test func aChainOfLinksToTheSkillIsInstalled() throws {
    let home = try Home()
    defer { home.remove() }
    _ = home.skill.install([.shared])
    try home.directory(".claude/skills")
    try home.link(".claude/skills/askkey", to: "../../.agents/skills/askkey")

    #expect(home.state(.claudeCode) == .installed)
}

@Test func replacesALinkToAnotherCopyOfTheApp() throws {
    let home = try Home()
    defer { home.remove() }
    try home.directory(".claude/skills")
    try home.link(".claude/skills/askkey", to: "/old/askkey.app/Contents/Resources/skills/askkey")
    #expect(home.state(.claudeCode) == .stale)

    #expect(home.skill.install([.claudeCode]).isEmpty)

    #expect(home.state(.claudeCode) == .installed)
}

@Test func keepsOtherFilesFoldersAndLinks() throws {
    let home = try Home()
    defer { home.remove() }
    try home.directory(".claude/skills/askkey")
    try home.directory(".agents/skills")
    try Data().write(to: URL(filePath: "\(home.path)/.agents/skills/askkey"))
    try home.directory(".hermes/skills")
    try home.link(".hermes/skills/askkey", to: "/somewhere/else")

    #expect(home.skill.install(Set(AgentSkill.Destination.allCases)).isEmpty)

    #expect(home.skill.installations.map(\.state) == [.foreign, .foreign, .foreign])
    #expect(try files.destinationOfSymbolicLink(atPath: "\(home.path)/.hermes/skills/askkey") == "/somewhere/else")
}

@Test func twoSkillsFoldersCanBeTheSameFolder() throws {
    let home = try Home()
    defer { home.remove() }
    try home.directory(".agents/skills")
    try home.directory(".claude")
    try home.link(".claude/skills", to: "../.agents/skills")

    #expect(home.skill.install([.claudeCode, .shared]).isEmpty)

    #expect(home.state(.claudeCode) == .installed)
    #expect(home.state(.shared) == .installed)
}

@Test func oneFailureDoesNotStopTheOtherDestinations() throws {
    let home = try Home()
    defer { home.remove() }
    try Data().write(to: URL(filePath: "\(home.path)/.claude"))

    let failures = home.skill.install([.claudeCode, .shared])

    #expect(Array(failures.keys) == [.claudeCode])
    #expect(home.state(.shared) == .installed)
}

@Test(arguments: [
    "/Users/someone/Downloads/askkey.app/Contents/MacOS/askkey",
    "/Applications/askkey-dev.app/Contents/MacOS/askkey",
])
func offersNoSkillOutsideApplications(_ program: String) {
    #expect(AgentSkill(program: program, home: "/Users/someone") == nil)
}
