import Security

public enum Policy: String, CaseIterable, Comparable, Sendable {
    case standard = "default"
    case biometryOnly = "biometry-only"

    public static func < (lhs: Policy, rhs: Policy) -> Bool {
        lhs == .standard && rhs == .biometryOnly
    }

    var accessControlFlags: SecAccessControlCreateFlags {
        switch self {
        case .standard: [.userPresence]
        case .biometryOnly: [.biometryCurrentSet]
        }
    }
}
