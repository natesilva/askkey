import Foundation
import Testing

@testable import AskKeyCore
@testable import askkey

private let systemProgram = "/Applications/askkey.app/Contents/MacOS/askkey"

private func temporaryHome() throws -> String {
    let home = FileManager.default.temporaryDirectory.appending(path: "askkey-\(UUID())")
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    return home.path
}

private func tool(_ home: String, program: String = systemProgram, path: String?) -> CommandLineTool {
    CommandLineTool(program: program, home: home, searchPath: path)
}

@Test(arguments: [
    ("/usr/bin:HOME/bin:HOME/.local/bin", "HOME/.local/bin"),
    ("/usr/bin:HOME/bin/", "HOME/bin"),
    ("~/.local/bin:/usr/bin", "HOME/.local/bin"),
    ("/usr/bin:/opt/homebrew/bin", "/usr/local/bin"),
])
func choosesTheLinkFolder(_ path: String, _ expected: String) {
    let home = "/Users/someone"
    let result = tool(home, path: path.replacing("HOME", with: home))

    #expect(result.directory == expected.replacing("HOME", with: home))
    #expect(result.needsAdministrator == (expected == "/usr/local/bin"))
}

@Test func unknownPathMeansTheSystemFolder() {
    #expect(tool("/Users/someone", path: nil).directory == "/usr/local/bin")
}

@Test func installsMissingAndStaleLinksAndKeepsForeignFiles() throws {
    let home = try temporaryHome()
    let bin = "\(home)/.local/bin"
    try FileManager.default.createDirectory(atPath: bin, withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(
        atPath: "\(bin)/askkey", withDestinationPath: "/old/askkey.app/Contents/MacOS/askkey")
    try Data().write(to: URL(fileURLWithPath: "\(bin)/ak"))

    let before = tool(home, path: bin)
    #expect(before.links.map(\.state) == [.stale, .foreign])
    try before.installInUserDirectory()

    #expect(tool(home, path: bin).links.map(\.state) == [.installed, .foreign])
}

@Test func createsTheFolderAndBothLinks() throws {
    let home = try temporaryHome()
    let bin = "\(home)/bin"

    try tool(home, path: bin).installInUserDirectory()

    #expect(tool(home, path: bin).links.map(\.state) == [.installed, .installed])
    #expect(tool(home, path: bin).installable.isEmpty)
}

@Test(arguments: [
    "/Users/someone/Downloads/askkey.app/Contents/MacOS/askkey",
    "/private/var/folders/x/AppTranslocation/y/d/askkey.app/Contents/MacOS/askkey",
    "/Applications/askkey-dev.app/Contents/MacOS/askkey",
])
func offersNothingOutsideApplications(_ program: String) {
    let result = tool("/Users/someone", program: program, path: "/Users/someone/bin")

    #expect(result.obstacle == .appNotInApplications)
    #expect(result.installable.isEmpty)
}

@Test func administratorInstallNeedsTheSystemApplicationsFolder() {
    let result = tool(
        "/Users/someone", program: "/Users/someone/Applications/askkey.app/Contents/MacOS/askkey", path: "/usr/bin")

    #expect(result.obstacle == .administratorNeedsSystemApplications)
    #expect(result.installable.isEmpty)
}

@Test func administratorCommandContainsOnlyFixedPaths() {
    let result = tool("/Users/o'brien; rm -rf x", path: "/usr/bin")
    let allowed = result.installable.map {
        "/bin/ln -sfn \(systemProgram) /usr/local/bin/\($0.name)"
    }

    #expect(result.administratorCommand == (["/bin/mkdir -p /usr/local/bin"] + allowed).joined(separator: " && "))
}

@Test func readsThePathBetweenTheMarkers() {
    #expect(LoginShell.parse("hello\n__ASKKEY_PATH__/a:/b\n__ASKKEY_PATH__bye") == "/a:/b")
    #expect(LoginShell.parse("no markers") == nil)
}

@Test func readsThePathFromAShell() {
    #expect(LoginShell.searchPath(shell: "/bin/sh")?.contains("/usr/bin") == true)
    #expect(LoginShell.searchPath(shell: "/no/such/shell") == nil)
}

@Test(arguments: [
    (["askkey"], 1, true),
    (["askkey"], 500, false),
    (["askkey", "list"], 1, false),
])
func opensAWindowOnlyForTheFinder(_ arguments: [String], _ parent: Int, _ expected: Bool) {
    #expect(Entry.opensWindow(arguments: arguments, parent: pid_t(parent)) == expected)
}
