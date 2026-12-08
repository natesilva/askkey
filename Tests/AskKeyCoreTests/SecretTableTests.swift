import Testing

@testable import AskKeyCore

@Test func listsSecretsInAlignedColumnsUnderAHeader() throws {
    let lines = SecretTable.lines(for: [
        (try SecretName("api"), .standard),
        (try SecretName("github-token"), .biometryOnly),
        (try SecretName("old"), nil),
    ])
    #expect(
        lines == [
            "NAME          APPROVAL",
            "api           default",
            "github-token  biometry-only",
            "old           unknown",
        ])
}

@Test func printsNoHeaderForAnEmptyList() {
    #expect(SecretTable.lines(for: []).isEmpty)
}
