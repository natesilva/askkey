import Foundation
import Testing

@testable import AskKeyCore
@testable import askkey

private let systemProgram = "/Applications/askkey.app/Contents/MacOS/askkey-app"

private func tool(_ home: String, program: String = systemProgram) -> CommandLineTool {
    CommandLineTool(program: program, home: home)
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
