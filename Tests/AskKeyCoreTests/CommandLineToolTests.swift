import Foundation
import Testing

@testable import AskKeyCore
@testable import askkey

private let systemProgram = "/Applications/askkey.app/Contents/MacOS/askkey-app"

private func tool(
    _ home: String, program: String = systemProgram, homebrewDirectories: [String] = []
) -> CommandLineTool {
    CommandLineTool(program: program, home: home, homebrewDirectories: homebrewDirectories)
}

private func makeApp(in home: String) throws -> (app: String, cli: String) {
    let app = "\(home)/Applications/askkey.app"
    let cli = "\(app)/Contents/MacOS/askkey"
    let program = "\(app)/Contents/MacOS/askkey-app"
    try FileManager.default.createDirectory(
        atPath: "\(app)/Contents/MacOS", withIntermediateDirectories: true)
    try Data().write(to: URL(filePath: program))
    try FileManager.default.createSymbolicLink(atPath: cli, withDestinationPath: "askkey-app")
    return (app, cli)
}

private func makeHomebrewDirectory(in home: String, app: String) throws -> String {
    let brew = "\(home)/homebrew/bin"
    let staged = "\(home)/Caskroom/askkey/0.4.0"
    try FileManager.default.createDirectory(atPath: brew, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(atPath: staged, withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(
        atPath: "\(staged)/askkey.app", withDestinationPath: app)
    return brew
}

private func addHomebrewLink(_ name: String, brew: String, home: String) throws {
    let app = "\(home)/Caskroom/askkey/0.4.0/askkey.app/Contents/MacOS/askkey"
    try FileManager.default.createSymbolicLink(
        atPath: "\(brew)/\(name)", withDestinationPath: app)
}

@Test func usesTheUserLocalBinFolder() {
    let result = tool("/Users/someone")

    #expect(result.directory == "/Users/someone/.local/bin")
}

@Test func installsMissingAndStaleLinksAndKeepsForeignFiles() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let bin = "\(home)/.local/bin"
    try FileManager.default.createDirectory(atPath: bin, withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(
        atPath: "\(bin)/askkey", withDestinationPath: "/old/askkey.app/Contents/MacOS/askkey")
    try Data().write(to: URL(fileURLWithPath: "\(bin)/ak"))

    let before = tool(home)
    #expect(before.links.map(\.state) == [.stale, .foreign])
    try before.install()

    #expect(tool(home).links.map(\.state) == [.installed, .foreign])
}

@Test func createsTheFolderAndBothLinks() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path

    try tool(home).install()

    #expect(tool(home).links.map(\.state) == [.installed, .installed])
    #expect(tool(home).installable.isEmpty)
}

@Test func installChecksThePathsAgainBeforeItWrites() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let bin = "\(home)/.local/bin"
    try FileManager.default.createDirectory(atPath: bin, withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(
        atPath: "\(bin)/askkey", withDestinationPath: "/old/askkey.app/Contents/MacOS/askkey")
    let snapshot = tool(home)
    #expect(snapshot.links.map(\.state) == [.stale, .missing])
    let owned = Data("another program".utf8)
    try FileManager.default.removeItem(atPath: "\(bin)/askkey")
    try owned.write(to: URL(filePath: "\(bin)/askkey"))
    try owned.write(to: URL(filePath: "\(bin)/ak"))

    try snapshot.install()

    #expect(try Data(contentsOf: URL(filePath: "\(bin)/askkey")) == owned)
    #expect(try Data(contentsOf: URL(filePath: "\(bin)/ak")) == owned)
}
@Test func checksTheCommandLineProgramInsideTheApp() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let app = "\(home)/Applications/askkey.app"
    let cli = "\(app)/Contents/MacOS/askkey"
    try FileManager.default.createDirectory(
        atPath: "\(app)/Contents/MacOS", withIntermediateDirectories: true)
    try Data().write(to: URL(filePath: cli))

    let before = CommandLineTool(program: cli, home: home)
    #expect(before.obstacle == nil)
    #expect(before.installable.count == 2)
    try before.install()
    let after = CommandLineTool(program: cli, home: home)
    #expect(after.links.map(\.state) == [.installed, .installed])
}

@Test(arguments: [
    "/Users/someone/Downloads/askkey.app/Contents/MacOS/askkey",
    "/private/var/folders/x/AppTranslocation/y/d/askkey.app/Contents/MacOS/askkey",
    "/Applications/askkey-dev.app/Contents/MacOS/askkey",
])
func offersNothingOutsideApplications(_ program: String) {
    let result = tool("/Users/someone", program: program)

    #expect(result.obstacle == .appNotInApplications)
    #expect(result.installable.isEmpty)
}

@Test func acceptsTheCommandLineProgramInsideAnApplication() {
    let result = tool(
        "/Users/someone", program: "/Applications/askkey.app/Contents/MacOS/askkey")

    #expect(result.obstacle == nil)
}

@Test(arguments: [
    ("askkey-app", true),
    ("/Applications/askkey.app/Contents/MacOS/askkey-app", true),
    ("askkey", false),
    ("/Applications/askkey.app/Contents/MacOS/askkey", false),
    ("/Users/someone/.local/bin/askkey", false),
    ("ak", false),
    ("/Users/someone/.local/bin/ak", false),
    ("/usr/bin/swift", false),
])
func choosesTheModeFromTheProgramName(_ program: String, _ window: Bool) {
    #expect(Entry.opensWindow(program: program) == window)
}

@Test func recognizesHomebrewLinksAndInstallsOnlyMissingCommands() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let (app, cli) = try makeApp(in: home)
    let brew = try makeHomebrewDirectory(in: home, app: app)
    try addHomebrewLink("askkey", brew: brew, home: home)

    let before = tool(home, program: cli, homebrewDirectories: [brew])
    #expect(before.links[0].isInstalled)
    #expect(before.links[0].homebrewDirectory == brew)
    #expect(before.links[0].state == .missing)
    #expect(!before.links[1].isInstalled)
    #expect(before.installable.map(\.name) == ["ak"])

    try before.install()

    let after = tool(home, program: cli, homebrewDirectories: [brew])
    #expect(after.links.map(\.isInstalled) == [true, true])
    #expect(after.links.map(\.state) == [.missing, .installed])
    #expect(after.links[0].homebrewDirectory == brew)
    #expect(after.links[1].homebrewDirectory == nil)
    #expect(!FileManager.default.fileExists(atPath: "\(home)/.local/bin/askkey"))
    #expect(
        try FileManager.default.destinationOfSymbolicLink(atPath: "\(home)/.local/bin/ak") == cli)
}

@Test func recognizesBothHomebrewLinksWithoutLocalInstallation() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let (app, cli) = try makeApp(in: home)
    let brew = try makeHomebrewDirectory(in: home, app: app)
    try addHomebrewLink("askkey", brew: brew, home: home)
    try addHomebrewLink("ak", brew: brew, home: home)

    let result = tool(home, program: cli, homebrewDirectories: [brew])

    #expect(result.links.map(\.homebrewDirectory) == [brew, brew])
    #expect(result.installable.isEmpty)
    #expect(!FileManager.default.fileExists(atPath: "\(home)/.local/bin"))
}

@Test func repairsStaleLocalLinksWhenHomebrewProvidesCommands() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let (app, cli) = try makeApp(in: home)
    let brew = try makeHomebrewDirectory(in: home, app: app)
    try addHomebrewLink("askkey", brew: brew, home: home)
    try addHomebrewLink("ak", brew: brew, home: home)
    let bin = "\(home)/.local/bin"
    try FileManager.default.createDirectory(atPath: bin, withIntermediateDirectories: true)
    for name in ["askkey", "ak"] {
        try FileManager.default.createSymbolicLink(
            atPath: "\(bin)/\(name)", withDestinationPath: "/old/askkey.app/Contents/MacOS/askkey")
    }

    let before = tool(home, program: cli, homebrewDirectories: [brew])
    #expect(before.links.map(\.state) == [.stale, .stale])
    #expect(before.links.map(\.homebrewDirectory) == [brew, brew])
    #expect(before.installable.map(\.name) == ["askkey", "ak"])

    try before.install()

    let after = tool(home, program: cli, homebrewDirectories: [brew])
    #expect(after.links.map(\.state) == [.installed, .installed])
    #expect(after.links.map(\.homebrewDirectory) == [brew, brew])
    #expect(after.installable.isEmpty)
    for name in ["askkey", "ak"] {
        #expect(
            try FileManager.default.destinationOfSymbolicLink(atPath: "\(bin)/\(name)") == cli)
    }
}

@Test func ignoresHomebrewLinkToAnotherProgram() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let (_, cli) = try makeApp(in: home)
    let brew = "\(home)/homebrew/bin"
    try FileManager.default.createDirectory(atPath: brew, withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(
        atPath: "\(brew)/askkey", withDestinationPath: "/usr/bin/true")

    let result = tool(home, program: cli, homebrewDirectories: [brew])

    #expect(!result.links[0].isInstalled)
    #expect(result.links[0].homebrewDirectory == nil)
    #expect(result.installable.map(\.name) == ["askkey", "ak"])
    try result.install()
    #expect(
        try FileManager.default.destinationOfSymbolicLink(atPath: "\(brew)/askkey") == "/usr/bin/true")
}

@Test func keepsForeignFileInUserFolderWhenHomebrewProvidesOtherCommand() throws {
    let temporary = try TemporaryHome()
    defer { temporary.remove() }
    let home = temporary.path
    let (app, cli) = try makeApp(in: home)
    let brew = try makeHomebrewDirectory(in: home, app: app)
    try addHomebrewLink("askkey", brew: brew, home: home)
    let bin = "\(home)/.local/bin"
    try FileManager.default.createDirectory(atPath: bin, withIntermediateDirectories: true)
    let owned = Data("another program".utf8)
    try owned.write(to: URL(filePath: "\(bin)/ak"))

    let result = tool(home, program: cli, homebrewDirectories: [brew])

    #expect(result.links.map(\.isInstalled) == [true, false])
    #expect(result.installable.isEmpty)
    try result.install()
    #expect(try Data(contentsOf: URL(filePath: "\(bin)/ak")) == owned)
    #expect(!FileManager.default.fileExists(atPath: "\(bin)/askkey"))
}

@Test func defaultHomebrewDirectoriesUseTheEnvironmentPrefix() {
    #expect(
        CommandLineTool.defaultHomebrewDirectories(environment: ["HOMEBREW_PREFIX": "/custom/brew"])
            == ["/custom/brew/bin", "/opt/homebrew/bin", "/usr/local/bin"])
}
