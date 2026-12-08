public struct SecretName: Hashable, Sendable, CustomStringConvertible {
    public static let maximumLength = 128

    public let description: String

    public init(_ raw: String) throws {
        let allowed = raw.unicodeScalars.allSatisfy { scalar in
            switch scalar {
            case "a"..."z", "A"..."Z", "0"..."9", ".", "_", "/", "-": true
            default: false
            }
        }
        guard allowed, (1...Self.maximumLength).contains(raw.utf8.count), !raw.hasPrefix("-") else {
            throw AskKeyError(
                .invalidInput,
                "a name has 1 to \(Self.maximumLength) ASCII letters, digits, '.', '_', '/', or '-', and does not start with '-'")
        }
        description = raw
    }
}
