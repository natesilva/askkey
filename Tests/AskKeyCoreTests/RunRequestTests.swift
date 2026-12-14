import Foundation
import Testing

@testable import AskKeyCore
@testable import askkey

private func request(
    env: [String] = ["TOKEN"], command: [String] = ["ls"],
    searchPath: String = "/usr/bin:/bin", directory: String = "/"
) throws -> RunRequest {
    try RunRequest(env: env, command: command, searchPath: searchPath, directory: directory)
}

@Test func resolvesAProgramFromTheSearchPath() throws {
    #expect(try request().program == "/bin/ls")
    #expect(try request().argumentVector == ["ls"])
}

@Test func resolvesARelativePathAgainstTheDirectory() throws {
    #expect(try request(command: ["bin/ls"]).program == "/bin/ls")
}

@Test(arguments: [["no-such-program"], ["/usr/bin"], ["/etc/hosts"], [""], []])
func rejectsWhatIsNotAnExecutableProgram(_ command: [String]) {
    #expect(throws: AskKeyError.self) { try request(command: command) }
}

@Test(arguments: [
    [], ["1A"], ["A-B"], ["A B"], ["A/B"], [".hidden"], ["A=token"], ["DYLD_INSERT_LIBRARIES"],
])
func rejectsBadVariables(_ env: [String]) {
    #expect {
        try request(env: env)
    } throws: {
        ($0 as? AskKeyError)?.status == .invalidInput
    }
}

@Test func namesEachSecretOnce() throws {
    let access = try request(env: ["TOKEN", "TOKEN", "OTHER"]).access

    #expect(access.names.map(\.description) == ["TOKEN", "OTHER"])
}

@Test func removesInheritedLoaderVariablesAndSetsSecrets() throws {
    let environment = try request(env: ["TOKEN", "TOKEN"]).environment(
        from: ["DYLD_INSERT_LIBRARIES": "/tmp/evil.dylib", "DYLD_X": "1", "TOKEN": "old", "HOME": "/h"],
        values: [SecretName("TOKEN"): Data("new".utf8)])

    #expect(Set(environment.map { String(decoding: $0, as: UTF8.self) }) == ["TOKEN=new", "HOME=/h"])
    #expect(environment.filter { $0.starts(with: Data("TOKEN=".utf8)) }.count == 1)
}

@Test func rejectsAValueWithANullByte() throws {
    #expect(throws: AskKeyError.self) {
        try request().environment(from: [:], values: [SecretName("TOKEN"): Data([0x61, 0])])
    }
}

@Test func preservesAnEmptyArgument() throws {
    let request = try request(command: ["echo", ""])

    #expect(request.argumentVector == ["echo", ""])
}

@Test func showsThePhysicalProgramAndStartsTheLink() throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let link = directory.appending(path: "tool")
    try FileManager.default.createSymbolicLink(
        at: link, withDestinationURL: URL(filePath: "/bin/ls"))

    let request = try request(command: [link.path])

    #expect(request.program == "/bin/ls")
    #expect(request.executable == link.path)
    let reason = try request.access.reason()
    #expect(reason.contains(link.path))
    #expect(reason.contains("/bin/ls"))
}

@Test func buildsCStringsForEmptyAndNonEmptyArguments() throws {
    let strings = Run.cStrings([Data(), Data("value".utf8)])
    defer {
        for string in strings {
            string?.deallocate()
        }
    }

    let empty = try #require(strings[0])
    let value = try #require(strings[1])
    #expect(strings[2] == nil)
    #expect(String(cString: empty).isEmpty)
    #expect(String(cString: value) == "value")
}

@Test(arguments: ["/usr/bin/../../bin/ls", "./ls", "../bin/./ls"])
func resolvesDotComponentsBeforeTheyAreShown(_ command: String) throws {
    let request = try request(command: [command], directory: "/bin")

    #expect(request.program == "/bin/ls")
    #expect(request.executable == "/bin/ls")
}

@Test func refusesAProgramWhoseLinkChangedAfterApproval() throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let link = directory.appending(path: "tool")
    try FileManager.default.createSymbolicLink(
        at: link, withDestinationURL: URL(filePath: "/bin/ls"))
    let request = try request(command: [link.path])
    try FileManager.default.removeItem(at: link)
    try FileManager.default.createSymbolicLink(
        at: link, withDestinationURL: URL(filePath: "/bin/echo"))

    #expect(throws: AskKeyError.self) { try request.validateBeforeRun() }
}
