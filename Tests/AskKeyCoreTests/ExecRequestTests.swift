import Foundation
import Testing

@testable import AskKeyCore

private func request(
    env: [String] = ["TOKEN=token"], command: [String] = ["ls"],
    searchPath: String = "/usr/bin:/bin", directory: String = "/"
) throws -> ExecRequest {
    try ExecRequest(env: env, command: command, searchPath: searchPath, directory: directory)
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
    [], ["TOKEN"], ["=token"], ["1A=token"], ["A-B=token"], ["A=bad name"], ["A=token=x"],
    ["DYLD_INSERT_LIBRARIES=token"], ["A=token", "A=other"],
])
func rejectsBadVariables(_ env: [String]) {
    #expect {
        try request(env: env)
    } throws: {
        ($0 as? AskKeyError)?.status == .invalidInput
    }
}

@Test func namesEachSecretOnce() throws {
    let access = try request(env: ["A=token", "B=token", "C=other"]).access

    #expect(access.names.map(\.description) == ["token", "other"])
}

@Test func removesInheritedLoaderVariablesAndSetsSecrets() throws {
    let environment = try request().environment(
        from: ["DYLD_INSERT_LIBRARIES": "/tmp/evil.dylib", "DYLD_X": "1", "TOKEN": "old", "HOME": "/h"],
        values: [SecretName("token"): Data("new".utf8)])

    #expect(Set(environment.map { String(decoding: $0, as: UTF8.self) }) == ["TOKEN=new", "HOME=/h"])
}

@Test func rejectsAValueWithANullByte() throws {
    #expect(throws: AskKeyError.self) {
        try request().environment(from: [:], values: [SecretName("token"): Data([0x61, 0])])
    }
}


@Test(arguments: ["/usr/bin/../../bin/ls", "./ls", "../bin/./ls"])
func resolvesDotComponentsBeforeTheyAreShown(_ command: String) throws {
    #expect(try request(command: [command], directory: "/bin").program == "/bin/ls")
}
