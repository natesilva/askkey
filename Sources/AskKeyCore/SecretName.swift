public struct SecretName: Hashable, Sendable, CustomStringConvertible {
    public static let maximumLength = 128

    public let description: String

    public init(_ raw: String) throws {
        guard raw.wholeMatch(of: /[A-Za-z_][A-Za-z0-9_]*/) != nil,
            (1...Self.maximumLength).contains(raw.utf8.count)
        else {
            throw AskKeyError(
                .invalidInput,
                localized:
                    "a name has 1 to \(Self.maximumLength) characters: an ASCII letter or '_' first, then ASCII letters, digits, or '_'"
            )
        }
        description = raw
    }
}
