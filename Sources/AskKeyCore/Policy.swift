import Security

public enum Policy: String, CaseIterable, Comparable, Sendable {
    case standard = "default"
    case watch
    case biometryOnly = "biometry-only"

    public init(watch: Bool, biometryOnly: Bool) throws {
        switch (watch, biometryOnly) {
        case (false, false): self = .standard
        case (true, false): self = .watch
        case (false, true): self = .biometryOnly
        case (true, true):
            throw AskKeyError(.invalidInput, "--watch and --biometry-only cannot be used together")
        }
    }

    public static func < (lhs: Policy, rhs: Policy) -> Bool {
        lhs.strictness < rhs.strictness
    }

    private var strictness: Int {
        switch self {
        case .watch: 0
        case .standard: 1
        case .biometryOnly: 2
        }
    }

    var accessControlFlags: SecAccessControlCreateFlags {
        switch self {
        case .standard: [.biometryAny, .or, .devicePasscode]
        case .watch: [.biometryAny, .or, .devicePasscode, .companion]
        case .biometryOnly: [.biometryCurrentSet]
        }
    }
}
