import Foundation
import LocalAuthentication
import Security

public struct DataProtectionKeychain: Keychain {
    private let service: String
    private let accessGroup: String
    private var indexService: String { service + ".index" }

    public init() throws {
        guard
            let task = SecTaskCreateFromSelf(nil),
            let identifier = SecTaskCopyValueForEntitlement(
                task, "com.apple.application-identifier" as CFString, nil) as? String,
            let groups = SecTaskCopyValueForEntitlement(
                task, "keychain-access-groups" as CFString, nil) as? [String],
            let accessGroup = groups.first,
            let teamSeparator = identifier.firstIndex(of: ".")
        else {
            throw AskKeyError(.other, localized: "this build is not signed with a keychain access group")
        }
        self.accessGroup = accessGroup
        service = String(identifier[identifier.index(after: teamSeparator)...])
    }

    public func addIndex(_ name: SecretName, data: Data) throws -> AddResult {
        var query = query(service: indexService, name: name)
        query[kSecValueData] = data
        query[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return try add(query)
    }

    public func index() throws -> [Secret] {
        let context = LAContext()
        context.interactionNotAllowed = true
        var query = query(service: indexService)
        query[kSecMatchLimit] = kSecMatchLimitAll
        query[kSecReturnAttributes] = true
        query[kSecUseAuthenticationContext] = context

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return []
        }
        guard status == errSecSuccess, let items = result as? [[String: Any]] else {
            throw Self.failure("cannot read the secret index", status)
        }

        return items.compactMap { item in
            guard let account = item[kSecAttrAccount as String] as? String, let name = try? SecretName(account) else {
                return nil
            }
            return Secret(
                name: name,
                created: item[kSecAttrCreationDate as String] as? Date,
                modified: item[kSecAttrModificationDate as String] as? Date)
        }
    }

    public func updateIndex(_ name: SecretName, data: Data) throws {
        let query = query(service: indexService, name: name)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData: data] as CFDictionary)
        guard status == errSecSuccess else {
            throw Self.failure("cannot update the index entry", status)
        }
    }

    public func deleteIndex(_ name: SecretName) throws {
        let status = SecItemDelete(query(service: indexService, name: name) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw Self.failure("cannot delete the index entry", status)
        }
    }

    public func addProtected(
        _ name: SecretName, value: Data, accessControl: SecAccessControl
    ) throws -> AddResult {
        var query = query(service: service, name: name)
        query[kSecValueData] = value
        query[kSecAttrAccessControl] = accessControl
        return try add(query)
    }

    public func updateProtected(_ name: SecretName, value: Data, context: LAContext) throws -> Bool {
        var query = query(service: service, name: name)
        query[kSecUseAuthenticationContext] = context
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData: value] as CFDictionary)
        if status == errSecItemNotFound {
            return false
        }
        guard status == errSecSuccess else {
            throw Self.failure("cannot replace '\(name.description)'", status)
        }
        return true
    }

    public func readProtected(_ name: SecretName, context: LAContext) throws -> Data? {
        var query = query(service: service, name: name)
        query[kSecReturnData] = true
        query[kSecUseAuthenticationContext] = context

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = result as? Data else {
            throw Self.failure("cannot read '\(name.description)'", status)
        }
        return data
    }

    public func deleteProtected(_ name: SecretName) throws {
        let status = SecItemDelete(query(service: service, name: name) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw Self.failure("cannot delete '\(name.description)'", status)
        }
    }

    private func query(service: String, name: SecretName? = nil) -> [CFString: Any] {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecUseDataProtectionKeychain: true,
            kSecAttrAccessGroup: accessGroup,
            kSecAttrService: service,
        ]
        query[kSecAttrAccount] = name?.description
        return query
    }

    private func add(_ query: [CFString: Any]) throws -> AddResult {
        let status = SecItemAdd(query as CFDictionary, nil)
        switch status {
        case errSecSuccess: return .added
        case errSecDuplicateItem: return .duplicate
        default: throw Self.failure("cannot store the item", status)
        }
    }

    static func failure(_ action: String.LocalizationValue, _ status: OSStatus) -> AskKeyError {
        let reason = SecCopyErrorMessageString(status, nil) as String? ?? AskKeyError.unknownReason
        let message = String(localized: "\(String(localized: action, bundle: .app)): \(reason) (\(status))", bundle: .app)
        guard status == errSecInteractionNotAllowed else {
            return AskKeyError(.other, message)
        }
        return AskKeyError(.approvalNotPossible, localized: "\(message). Log in to this Mac and unlock the screen")
    }
}
