import LocalAuthentication
import Testing

@testable import AskKeyCore

private func names(_ raw: [String]) throws -> [SecretName] {
    try raw.map { try SecretName($0) }
}

private func reason(_ arguments: [String], program: String = "/opt/bin/gh") throws -> String {
    try Access.exec(try names(["github-token"]), program: program, arguments: arguments).reason()
}

@Test func execReasonNamesSecretsThenProgramThenArguments() throws {
    let access = Access.exec(try names(["a", "b"]), program: "/opt/bin/gh", arguments: ["pr", "create"])

    #expect(try access.reason() == "give a, b to /opt/bin/gh with arguments: pr create")
}

@Test func getReasonSaysWhereTheValueGoes() throws {
    #expect(try Access.get(SecretName("a")).reason() == "give the value of a to the calling process")
}

@Test(arguments: [
    ("a\u{202e}b", "a\\xe2\\x80\\xaeb"),
    ("line\nbreak", "line\\x0abreak"),
    ("two words", "\"two words\""),
    ("", "\"\""),
    ("say \"hi\"", "\"say \\\"hi\\\"\""),
    ("back\\slash", "back\\\\slash"),
])
func escapesArguments(_ argument: String, _ expected: String) throws {
    #expect(try reason([argument]) == "give github-token to /opt/bin/gh with arguments: \(expected)")
}

@Test func escapesTheProgramPath() throws {
    #expect(try reason([], program: "/tmp/g\u{200b}h") == "give github-token to /tmp/g\\xe2\\x80\\x8bh")
}

@Test func shortensOnlyArgumentsAndSaysSo() throws {
    let text = try reason([String(repeating: "x", count: 2000)])

    #expect(text.count <= Access.reasonLimit)
    #expect(text.hasPrefix("give github-token to /opt/bin/gh with arguments: xxx"))
    #expect(text.hasSuffix(" more characters not shown]"))
}

@Test func rejectsNamesThatDoNotFit() throws {
    let many = try names((0..<5).map { "\($0)" + String(repeating: "n", count: 120) })

    #expect(throws: AskKeyError.self) {
        try Access.exec(many, program: "/bin/ls", arguments: []).reason()
    }
}

@Test(arguments: [
    (LAError.Code.userCancel, AskKeyError.Status.refused),
    (.userFallback, .refused),
    (.authenticationFailed, .refused),
    (.notInteractive, .approvalNotPossible),
    (.biometryNotAvailable, .approvalNotPossible),
    (.biometryLockout, .approvalNotPossible),
    (.systemCancel, .approvalNotPossible),
    (.invalidContext, .other),
])
func mapsApprovalFailures(_ code: LAError.Code, _ expected: AskKeyError.Status) {
    #expect(LocalApprover.failure(LAError(code)).status == expected)
}

@Test func escapesEverySpaceAfterTheFirst() throws {
    let access = Access.exec([try SecretName("a")], program: "/bin/ls", arguments: ["x   y"])

    #expect(try access.reason().hasSuffix("\"x \\x20\\x20y\""))
}
