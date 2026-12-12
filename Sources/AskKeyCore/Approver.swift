import Foundation
import LocalAuthentication
import Security

public protocol Approver: Sendable {
    /// Returns a context that can use the keychain items and can no longer show a dialog.
    func approve(reason: String) throws -> LAContext
}

public struct LocalApprover: Approver {
    private static let timeLimit: DispatchTimeInterval = .seconds(60)

    public init() {}

    public func approve(reason: String) throws -> LAContext {
        let context = LAContext()
        context.touchIDAuthenticationAllowableReuseDuration = 0
        let control = try makeAccessControl()

        let answered = DispatchSemaphore(value: 0)
        let outcome = Outcome()
        context.evaluateAccessControl(control, operation: .useItem, localizedReason: reason) { approved, error in
            outcome.approved = approved
            outcome.error = error
            answered.signal()
        }
        if answered.wait(timeout: .now() + Self.timeLimit) == .timedOut {
            context.invalidate()
            _ = answered.wait(timeout: .now() + .seconds(1))
            throw AskKeyError(.timeLimit, localized: "there was no answer within the time limit")
        }
        guard outcome.approved else {
            throw Self.failure(outcome.error)
        }
        context.interactionNotAllowed = true
        return context
    }

    static func failure(_ error: (any Error)?) -> AskKeyError {
        guard let error = error as? LAError else {
            return AskKeyError(.other, localized: "approval failed: \(error?.localizedDescription ?? AskKeyError.unknownReason)")
        }
        switch error.code {
        case .userCancel, .userFallback, .authenticationFailed:
            return AskKeyError(.refused, localized: "the request was not approved")
        case .notInteractive, .systemCancel, .passcodeNotSet, .biometryNotAvailable,
            .biometryNotEnrolled, .biometryLockout, .companionNotAvailable:
            return AskKeyError(.approvalNotPossible, localized: "approval is not possible: \(error.localizedDescription)")
        default:
            return AskKeyError(.other, localized: "approval failed: \(error.localizedDescription)")
        }
    }
}

// The semaphore orders the write in the reply before the reads that follow it.
private final class Outcome: @unchecked Sendable {
    var approved = false
    var error: (any Error)?
}
