import ArgumentParser
import Foundation
import Testing

@testable import AskKeyCore
@testable import askkey

private let resources = URL(filePath: #filePath).appending(path: "../../../Resources").standardized

private func document() throws -> String {
    let bundle = try #require(Bundle(url: resources))
    return String(decoding: try AgentSkill.document(in: bundle), as: UTF8.self)
}

@Test func skillStartsWithFrontmatter() throws {
    #expect(try document().hasPrefix("---\nname: askkey\ndescription: "))
}

@Test(arguments: [
    "Prefer `run` to `get`",
    "Use `askkey get` only to pipe the value directly into a program",
    "Keep secret values out of your output and out of files",
    "tell the user the exact command and the secret names",
    "stop and ask the user. Do not retry",
    "Never look for another way to get a secret",
    "`run` keeps a value out of your transcript. It gives no other protection",
    "cancel any dialog that they did not expect",
    "Values are single-line text",
    "A credential with line breaks, such as a private key, does not fit",
    "A status without an `askkey:` message therefore comes from the program",
    "| 77 | the user did not approve | stop and ask the user, do not retry |",
    "askkey run --env GITHUB_TOKEN -- gh pr create",
    "`run` sets an environment variable that has the same name as the secret",
    "Use single quotes",
    "/opt/homebrew/bin/askkey",
    "/usr/local/bin/askkey",
])
func skillContains(_ instruction: String) throws {
    let text = try document().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    #expect(text.contains(instruction))
}

@Test func skillExamplesUseValidSecretNames() throws {
    let names = try document().matches(of: /(?:--env|askkey (?:get|remove)) +([A-Za-z0-9_.\/-]*[A-Za-z0-9_])/)
    #expect(!names.isEmpty)
    for name in names {
        #expect(throws: Never.self) { try SecretName(String(name.1)) }
    }
}

// The test host is not an app bundle. The missing document error shows that --skill got no further than reading it.
@Test func printingTheSkillDoesNotOpenTheStore() throws {
    var command = try AskKeyCommand.parseAsRoot(["--skill"])

    #expect {
        try command.run()
    } throws: {
        ($0 as? AskKeyError)?.message.hasPrefix("the skill document is missing") == true
    }
}

@Test func helpPointsAgentsToTheSkill() {
    #expect(AskKeyCommand.helpMessage().contains("askkey --skill"))
}

@Test func setTakesNoBiometryOnlyOption() {
    #expect(throws: (any Error).self) {
        try AskKeyCommand.parseAsRoot(["set", "--biometry-only", "token"])
    }
}
