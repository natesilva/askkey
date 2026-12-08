import Foundation
import Testing

@testable import AskKeyCore

@Test(arguments: [("token\n", "token"), ("token", "token"), ("token\n\n", "token\n"), ("a\nb\n", "a\nb")])
func removesOneFinalNewlineFromPipe(_ input: String, _ expected: String) throws {
    #expect(try SecretInput.value(fromPipe: Data(input.utf8)) == Data(expected.utf8))
}

@Test(arguments: ["", "\n"])
func rejectsEmptyValue(_ input: String) {
    #expect(throws: AskKeyError.self) { try SecretInput.value(fromPipe: Data(input.utf8)) }
}

@Test func rejectsValueThatTheTerminalWouldCut() {
    #expect(throws: AskKeyError.self) {
        try SecretInput.value(fromTerminal: Data(repeating: UInt8(ascii: "x"), count: 1023))
    }
}

@Test func acceptsAValueThatIsTypedTheSameTwice() throws {
    let value = try SecretInput.typedTwice(for: SecretName("token")) { _ in Data("abc".utf8) }
    #expect(value == Data("abc".utf8))
}

@Test func rejectsAValueThatIsTypedDifferently() throws {
    var answers = ["abc", "abd"]
    #expect(throws: AskKeyError.self) {
        try SecretInput.typedTwice(for: SecretName("token")) { _ in Data(answers.removeFirst().utf8) }
    }
}
