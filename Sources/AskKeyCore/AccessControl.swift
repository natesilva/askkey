import LocalAuthentication
import Security

public func makeAccessControl(for policy: Policy) throws -> SecAccessControl {
    if policy == .biometryOnly {
        try requireEnrolledBiometry()
    }
    var error: Unmanaged<CFError>?
    guard
        let control = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, policy.accessControlFlags, &error)
    else {
        let reason = error.map { String(describing: $0.takeRetainedValue()) } ?? "unknown error"
        throw AskKeyError(.approvalNotPossible, "cannot protect the secret: \(reason)")
    }
    return control
}

private func requireEnrolledBiometry() throws {
    let context = LAContext()
    var error: NSError?
    if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
        return
    }
    let notEnrolled = error?.code == LAError.biometryNotEnrolled.rawValue
    let noSensor = error?.code == LAError.biometryNotAvailable.rawValue && context.biometryType == .none
    if notEnrolled || noSensor {
        throw AskKeyError(.approvalNotPossible, "--biometry-only needs enrolled biometry on this Mac")
    }
}
