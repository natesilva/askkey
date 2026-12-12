import Foundation
import LocalAuthentication
import Security

public func makeAccessControl() throws -> SecAccessControl {
    var error: Unmanaged<CFError>?
    guard
        let control = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, [.userPresence], &error)
    else {
        let reason = error.map { String(describing: $0.takeRetainedValue()) } ?? AskKeyError.unknownReason
        throw AskKeyError(.approvalNotPossible, localized: "cannot protect the secret: \(reason)")
    }
    return control
}
