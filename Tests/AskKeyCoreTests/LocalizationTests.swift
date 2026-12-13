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
        .run([name], program: "/bin/ls", target: nil, arguments: []),
        .run([name], program: "/bin/ls", target: nil, arguments: long),
        .run([name, try SecretName("b")], program: "/bin/ls", target: nil, arguments: ["-l"]),
        .export([name], file: "secrets.aea"),
        .export([name, try SecretName("b")], file: "secrets.aea"),
        .restore([name], replaces: [name], file: "secrets.aea"),
        .restore([name], replaces: [], file: "secrets.aea"),
        .restore([name, try SecretName("b")], replaces: [name], file: "secrets.aea"),
        .restore([name, try SecretName("b")], replaces: [], file: "secrets.aea"),
    ]
    for access in accesses {
        #expect(try access.reason(in: bundle) == access.reason())
    }
}

@Test(arguments: [
    "get", "replace", "delete", "show", "run.one", "run.many", "run.arguments", "run.end.one", "run.end.many",
    "run.omitted", "export.one", "export.many",
    "restore.one.replace", "restore.one.add", "restore.many.add", "restore.many.replace",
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
