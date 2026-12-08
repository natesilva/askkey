public struct AskKeyError: Error, Equatable, CustomStringConvertible {
    public enum Status: Int32, Sendable {
        case other = 1
        case invalidInput = 64
        case unreadable = 65
        case unknownName = 66
        case approvalNotPossible = 69
        case nameExists = 73
        case timeLimit = 75
        case refused = 77
    }

    public let status: Status
    public let message: String

    public var description: String { message }

    public init(_ status: Status, _ message: String) {
        self.status = status
        self.message = message
    }
}

extension AskKeyError {
    static func nameExists(_ name: SecretName, policy: Policy?) -> AskKeyError {
        AskKeyError(
            .nameExists,
            """
            '\(name)' already exists with the \(policy?.rawValue ?? "unknown") policy. \
            If you did not add it, run 'askkey remove \(name)', then add it again. \
            To set its value and keep the policy, run 'askkey add --replace \(name)'
            """)
    }
}
