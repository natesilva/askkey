import Foundation
import Testing

@testable import AskKeyCore

private let resources = URL(filePath: #filePath).appending(path: "../../../Resources").standardized

@Test func englishStringsFileMatchesTheTextInTheCode() throws {
    let bundle = try #require(Bundle(url: resources))
    let name = try SecretName("a")
    let long = [String(repeating: "x", count: 2000)]
    let accesses: [Access] = [
        .get(name), .replace(name), .delete(name), .show(name),
        .exec([name], program: "/bin/ls", arguments: []),
        .exec([name], program: "/bin/ls", arguments: long),
        .exec([name, try SecretName("b")], program: "/bin/ls", arguments: ["-l"]),
    ]
    for access in accesses {
        #expect(try access.reason(in: bundle) == access.reason())
    }
}

@Test(arguments: [
    "get", "replace", "delete", "show", "exec.one", "exec.many", "exec.arguments", "exec.end.one", "exec.end.many",
    "exec.omitted",
])
func englishStringsFileHasEveryDialogText(_ name: String) throws {
    let bundle = try #require(Bundle(url: resources))
    #expect(bundle.localizedString(forKey: "dialog.\(name)", value: "missing", table: nil) != "missing")
}

@Test func findsTheAppThroughALinkToItsProgram() throws {
    let root = URL.temporaryDirectory.appending(path: UUID().uuidString).resolvingSymlinksInPath()
    defer { try? FileManager.default.removeItem(at: root) }
    let program = root.appending(path: "a.app/Contents/MacOS/askkey")
    try FileManager.default.createDirectory(at: program.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data().write(to: program)
    let link = root.appending(path: "ak")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: program)

    #expect(Bundle.containing(executable: link)?.bundleURL.lastPathComponent == "a.app")
}
