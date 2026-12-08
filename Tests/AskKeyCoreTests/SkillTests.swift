import ArgumentParser
import Testing

@testable import AskKeyCore
@testable import askkey

private let text = Skill.document.split(whereSeparator: \.isWhitespace).joined(separator: " ")

@Test func skillStartsWithFrontmatter() {
    #expect(Skill.document.hasPrefix("---\nname: askkey\ndescription: "))
}

@Test(arguments: [
    "Prefer `exec` to `get`",
    "Use `askkey get` only to pipe the value directly into a program",
    "Keep secret values out of your output and out of files",
    "tell the user the exact command and the secret names",
    "stop and ask the user. Do not retry",
    "Never look for another way to get a secret",
    "`exec` keeps a value out of your transcript. It gives no other protection",
    "cancel any dialog that they did not expect",
    "A status without an `askkey:` message therefore comes from the program",
    "| 77 | the user did not approve | stop and ask the user, do not retry |",
])
func skillContains(_ instruction: String) {
    #expect(text.contains(instruction))
}

// The test host has no keychain access group, so opening the store would throw.
@Test func printingTheSkillDoesNotOpenTheStore() throws {
    var command = try AskKeyCommand.parseAsRoot(["--skill"])

    try command.run()
}

@Test func helpPointsAgentsToTheSkill() {
    #expect(AskKeyCommand.helpMessage().contains("askkey --skill"))
}

@Test func replaceTakesNoPolicyOption() throws {
    var command = try AskKeyCommand.parseAsRoot(["add", "--replace", "--biometry-only", "token"])

    #expect {
        try command.run()
    } throws: {
        ($0 as? AskKeyError)?.status == .invalidInput
    }
}
