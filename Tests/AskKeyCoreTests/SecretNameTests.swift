import Testing

@testable import AskKeyCore

@Test(arguments: ["a", "GITHUB_TOKEN", "_private", String(repeating: "x", count: 128)])
func acceptsName(_ raw: String) throws {
    #expect(try SecretName(raw).description == raw)
}

@Test(arguments: [
    "", "-leading", "github-token", "a/b", ".hidden", "1A", "has space", "quo\"te", "quo'te",
    "line\nbreak", "trailing\n", "caf\u{e9}", "\u{ff41}", "a\u{202e}b",
    String(repeating: "x", count: 129),
])
func rejectsName(_ raw: String) {
    #expect {
        try SecretName(raw)
    } throws: {
        ($0 as? AskKeyError)?.status == .invalidInput
    }
}
