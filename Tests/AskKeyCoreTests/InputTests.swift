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

@Test func choosesPolicyFromOptions() throws {
    #expect(try Policy(watch: false, biometryOnly: false) == .standard)
    #expect(try Policy(watch: true, biometryOnly: false) == .watch)
    #expect(try Policy(watch: false, biometryOnly: true) == .biometryOnly)
    #expect(throws: AskKeyError.self) { try Policy(watch: true, biometryOnly: true) }
}
