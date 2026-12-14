import LocalAuthentication
import Testing

@testable import AskKeyCore

private func names(_ raw: [String]) throws -> [SecretName] {
    try raw.map { try SecretName($0) }
}

private func reason(_ arguments: [String], program: String = "/opt/bin/gh") throws -> String {
    try Access.run(try names(["GITHUB_TOKEN"]), program: program, target: nil, arguments: arguments).reason()
}

@Test func runReasonNamesSecretsThenProgramThenArguments() throws {
    let access = Access.run(try names(["a", "b"]), program: "/opt/bin/gh", target: nil, arguments: ["pr", "create"])

    #expect(try access.reason() == 
            "run a program with these secrets:\n\na\nb\n\nProgram: /opt/bin/gh\nArguments: pr create\n\nThe program receives the values")
}

@Test func getReasonSaysWhereTheValueGoes() throws {
    #expect(try Access.get(SecretName("a")).reason() == "read this secret:\n\na\n\nThe calling program receives the value")
}

@Test(arguments: [
    ("secrets.aea", "secrets.aea"),
    ("my secrets.aea", "\"my secrets.aea\""),
])
func exportReasonForOneSecretStatesTheFile(_ file: String, _ shown: String) throws {
    let access = Access.export(try names(["a"]), file: file)

    #expect(try access.reason() == "export this secret to a file:\n\nThe file \(shown) will hold its value under your passphrase")
}

@Test func exportReasonForManySecretsStatesTheCountAndTheFile() throws {
    let access = Access.export(try names(["a", "b"]), file: "secrets.aea")

    #expect(try access.reason() == "export all 2 secrets to a file:\n\nThe file secrets.aea will hold their values under your passphrase")
}

@Test func restoreReasonForOneReplacedSecretNamesItAndSaysTheOldValueIsLost() throws {
    let access = Access.restore(try names(["a"]), replaces: try names(["a"]), file: "secrets.aea")

    #expect(try access.reason() == "restore this secret from a file:\n\na\n\nThe file secrets.aea holds its replacement; the old value is lost")
}

@Test func restoreReasonForOneNewSecretNamesIt() throws {
    let access = Access.restore(try names(["a"]), replaces: [], file: "secrets.aea")

    #expect(try access.reason() == "restore this secret from a file:\n\na\n\nThe file secrets.aea holds it under a name this Mac does not store yet")
}

@Test func restoreReasonForAllNewSecretsSaysEveryNameIsNew() throws {
    let access = Access.restore(try names(["a", "b"]), replaces: [], file: "secrets.aea")

    #expect(try access.reason() == "restore 2 secrets from a file:\n\nThe file secrets.aea holds them; every name is new on this Mac")
}

@Test func restoreReasonForManySecretsListsTheReplacedNames() throws {
    let replaces = try names(["a", "c"])
    let access = Access.restore(try names(["a", "b", "c"]), replaces: replaces, file: "secrets.aea")

    #expect(try access.reason() ==
            "restore 3 secrets from a file:\n\nThe file secrets.aea holds them; 2 of them replace stored secrets:\n\na\nc\n\nThe old values are lost")
}

@Test func restoreReasonTrimsTheReplacedListUnderTheDialogLimit() throws {
    let replaced = try names((0..<8).map { "n\($0)" + String(repeating: "n", count: 119) })
    let others = try names(["extra_one", "extra_two"])
    let access = Access.restore(others + replaced, replaces: replaced, file: "secrets.aea")
    let text = try access.reason()

    #expect(text.count <= Access.reasonLimit)
    #expect(text.hasSuffix("The old values are lost"))
    #expect(text.contains("\nAnd "))
    #expect(text.contains("8 of them replace stored secrets:"))
    let listed = replaced.filter { text.contains($0.description) }
    #expect(!listed.isEmpty)
    #expect(listed.count < replaced.count)
    for name in listed {
        #expect(text.contains("\n\(name.description)\n"))
    }
}

@Test func restoreReasonFailsWhenEvenOneLineDoesNotFit() throws {
    let file = String(repeating: "g", count: 600)

    #expect(throws: AskKeyError.self) {
        try Access.restore(try names(["a"]), replaces: try names(["a"]), file: file).reason()
    }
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
    #expect(try reason([argument]) .contains("\nArguments: \(expected)\n\n"))
}

@Test func escapesTheProgramPath() throws {
    #expect(try reason([], program: "/tmp/g\u{200b}h") .contains("Program: /tmp/g\\xe2\\x80\\x8bh\n\n"))
}

@Test func escapesALinkAndItsTargetSeparately() throws {
    let text = try Access.run(
        try names(["a"]), program: "/tmp/tool", target: "/usr/bin/ls", arguments: []
    ).reason()

    #expect(text.contains("Program: /tmp/tool -> /usr/bin/ls\n\n"))
}

@Test func anArrowInTheProgramPathCannotImitateALink() throws {
    let text = try Access.run(
        try names(["a"]), program: "/tmp/x -> ", target: "/usr/bin/ls", arguments: []
    ).reason()

    #expect(text.contains("Program: \"/tmp/x -> \" -> /usr/bin/ls\n\n"))
}

@Test func shortensOnlyArgumentsAndSaysSo() throws {
    let text = try reason([String(repeating: "x", count: 2000)])

    #expect(text.count <= Access.reasonLimit)
    #expect(text.hasPrefix("run a program with this secret:\n\nGITHUB_TOKEN\n\nProgram: /opt/bin/gh\nArguments: xxx"))
    #expect(text.hasSuffix(" more characters not shown]\n\nThe program receives the value"))
}

@Test func rejectsNamesThatDoNotFit() throws {
    let many = try names((0..<5).map { "n\($0)" + String(repeating: "n", count: 119) })

    #expect(throws: AskKeyError.self) {
        try Access.run(many, program: "/bin/ls", target: nil, arguments: []).reason()
    }
}

@Test(arguments: [
    (LAError.Code.userCancel, AskKeyError.Status.refused),
    (.userFallback, .refused),
    (.authenticationFailed, .other),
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
    let access = Access.run([try SecretName("a")], program: "/bin/ls", target: nil, arguments: ["x   y"])

    #expect(try access.reason().contains("\"x \\x20\\x20y\"\n\n"))
}
