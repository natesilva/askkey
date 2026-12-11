import Foundation
import LocalAuthentication
import Security

let group = "K3E5T8BDA7.com.natesilva.askkey.spike"
let service = "com.natesilva.askkey.spike"
let indexService = service + ".index"

func query(_ service: String, name: String?) -> [String: Any] {
    var q: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecUseDataProtectionKeychain as String: true,
        kSecAttrAccessGroup as String: group,
        kSecAttrService as String: service,
    ]
    if let name { q[kSecAttrAccount as String] = name }
    return q
}

func makeControl() throws -> SecAccessControl {
    var error: Unmanaged<CFError>?
    guard let control = SecAccessControlCreateWithFlags(
        nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, [.userPresence], &error)
    else {
        let reason = error.map { String(describing: $0.takeRetainedValue()) } ?? "unknown"
        throw NSError(domain: "kcspike", code: -1, userInfo: [NSLocalizedDescriptionKey: reason])
    }
    return control
}

func add(_ q: [String: Any]) -> Int32 {
    let status = SecItemAdd(q as CFDictionary, nil)
    print("add status:", status, status == errSecSuccess ? "ok" : status == errSecDuplicateItem ? "duplicate" : "FAIL")
    return status
}

func addStatus(_ q: [String: Any]) -> OSStatus {
    SecItemAdd(q as CFDictionary, nil)
}

func statusName(_ status: OSStatus) -> String {
    switch status {
    case errSecSuccess: return "success"
    case errSecItemNotFound: return "itemNotFound"
    case errSecInteractionNotAllowed: return "interactionNotAllowed"
    case errSecUserCanceled: return "userCanceled"
    case errSecAuthFailed: return "authFailed"

    case errSecMissingEntitlement: return "missingEntitlement"
    default:
        let message = SecCopyErrorMessageString(status, nil) as String? ?? ""
        return "other(\(status)) \(message)"
    }
}

// Mirrors askkey: an index item without an access control, and a value item with
// userPresence on kSecAttrAccessibleWhenUnlockedThisDeviceOnly.
func store(_ name: String, _ value: String) {
    let indexQuery = query(indexService, name: name)
    var indexAdd = indexQuery
    indexAdd[kSecValueData as String] = Data(ISO8601DateFormatter().string(from: Date()).utf8)
    indexAdd[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    _ = add(indexAdd)

    let valueQuery = query(service, name: name)
    var valueAdd = valueQuery
    valueAdd[kSecValueData as String] = Data(value.utf8)
    valueAdd[kSecAttrAccessControl as String] = try! makeControl()
    _ = add(valueAdd)
}

func storeControl(_ name: String, _ value: String) {
    var q = query(service + ".control", name: name)
    q[kSecValueData as String] = Data(value.utf8)
    q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    _ = add(q)
}

// Silent read of the control item: no dialog, proves the class decrypts.
func readPlain(_ name: String) {
    var q = query(service + ".control", name: name)
    q[kSecReturnData as String] = true
    var result: CFTypeRef?
    let status = SecItemCopyMatching(q as CFDictionary, &result)
    if status == errSecSuccess, let data = result as? Data {
        print("read-plain \(name): \(statusName(status)) value=\(String(decoding: data, as: UTF8.self))")
    } else {
        print("read-plain \(name): \(statusName(status))")
    }
}

// Silent read attempt of the protected item with a non-interactive context:
// distinguishes found from gone, without approval.
func peek(_ name: String) {
    let context = LAContext()
    context.interactionNotAllowed = true
    var q = query(service, name: name)
    q[kSecReturnData as String] = true
    q[kSecUseAuthenticationContext as String] = context
    var result: CFTypeRef?
    let status = SecItemCopyMatching(q as CFDictionary, &result)
    if status == errSecSuccess, let data = result as? Data {
        print("peek \(name): \(statusName(status)) value=\(String(decoding: data, as: UTF8.self))")
    } else {
        print("peek \(name): \(statusName(status))")
    }
}

// Approved read: evaluates userPresence, then reads. Shows the password dialog
// when the system has no biometry.
func read(_ name: String) throws {
    let context = LAContext()
    context.touchIDAuthenticationAllowableReuseDuration = 0
    let control = try makeControl()
    let answered = DispatchSemaphore(value: 0)
    var approved = false
    var evaluateError: String?
    context.evaluateAccessControl(control, operation: .useItem,
        localizedReason: "kcspike wants to read \(name)") { done, error in
        approved = done
        if let error { evaluateError = String(describing: error) }
        answered.signal()
    }
    // The approval is interactive; wait up to 90 seconds for the dialog to be answered.
    if answered.wait(timeout: .now() + 90) == .timedOut {
        print("read \(name): evaluate timed out")
        return
    }
    guard approved else {
        print("read \(name): not approved \(evaluateError ?? "")")
        return
    }
    context.interactionNotAllowed = true
    var q = query(service, name: name)
    q[kSecReturnData as String] = true
    q[kSecUseAuthenticationContext as String] = context
    var result: CFTypeRef?
    let status = SecItemCopyMatching(q as CFDictionary, &result)
    if status == errSecSuccess, let data = result as? Data {
        print("read \(name): \(statusName(status)) value=\(String(decoding: data, as: UTF8.self))")
    } else {
        print("read \(name): \(statusName(status))")
    }
}

func list() {
    let context = LAContext()
    context.interactionNotAllowed = true
    var q = query(indexService, name: nil)
    q[kSecMatchLimit as String] = kSecMatchLimitAll
    q[kSecReturnAttributes as String] = true
    q[kSecUseAuthenticationContext as String] = context
    var result: CFTypeRef?
    let status = SecItemCopyMatching(q as CFDictionary, &result)
    guard status == errSecSuccess, let items = result as? [[String: Any]] else {
        print("list: \(statusName(status))")
        return
    }
    let names = items.compactMap { $0[kSecAttrAccount as String] as? String }.sorted()
    print("list: \(statusName(status)) count=\(items.count) \(names.joined(separator: ", "))")
}

func deleteAll() {
    for s in [indexService, service, service + ".control"] {
        var q = query(s, name: nil)
        q[kSecMatchLimit as String] = kSecMatchLimitAll
        q[kSecReturnAttributes as String] = true
        var items: CFTypeRef?
        if SecItemCopyMatching(q as CFDictionary, &items) == errSecSuccess,
           let dict = items as? [[String: Any]] {
            for item in dict {
                if let account = item[kSecAttrAccount as String] as? String {
                    SecItemDelete(query(s, name: account) as CFDictionary)
                }
            }
        }
    }
    print("delete-all done")
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    print("usage: kcspike store|store-control|read|read-plain|peek|list|delete-all NAME [VALUE]")
    exit(64)
}
switch args[1] {
case "store": store(args[2], args.count > 3 ? args[3] : "spike-value")
case "store-control": storeControl(args[2], args.count > 3 ? args[3] : "spike-control-value")
case "read": try read(args[2])
case "read-plain": readPlain(args[2])
case "peek": peek(args[2])
case "list": list()
case "delete-all": deleteAll()
default:
    print("unknown command \(args[1])")
    exit(64)
}
