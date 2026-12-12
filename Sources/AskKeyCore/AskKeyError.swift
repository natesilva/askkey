import Foundation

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

    public init(_ status: Status, localized message: String.LocalizationValue) {
        self.init(status, String(localized: message, bundle: .app))
    }
}

extension AskKeyError {
    static var unknownReason: String { String(localized: "unknown error", bundle: .app) }

    static func nameExists(_ name: SecretName) -> AskKeyError {
        AskKeyError(
            .nameExists,
            localized: "'\(name.description)' already exists")
    }
}
