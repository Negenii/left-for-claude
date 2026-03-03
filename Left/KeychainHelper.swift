import Foundation
import Security

enum KeychainHelper {
    private static let service = "me.negenii.Left"
    private static let account = "claude.ai-session"

    static func saveCookie(_ cookie: HTTPCookie) throws {
        guard let props = cookie.properties else {
            throw KeychainError.invalidCookie
        }
        // Serialize cookie properties as JSON-safe dictionary
        var jsonDict: [String: Any] = [:]
        for (key, value) in props {
            switch value {
            case let s as String: jsonDict[key.rawValue] = s
            case let n as NSNumber: jsonDict[key.rawValue] = n
            case let d as Date: jsonDict[key.rawValue] = d.timeIntervalSince1970
            case let u as URL: jsonDict[key.rawValue] = u.absoluteString
            default: break
            }
        }
        let data = try JSONSerialization.data(withJSONObject: jsonDict)

        // Delete any existing item first
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.saveFailed(status)
        }
    }

    static func loadCookie() -> HTTPCookie? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        // Try JSON format first (new), fall back to NSKeyedArchiver (legacy)
        if let jsonDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            var props: [HTTPCookiePropertyKey: Any] = [:]
            for (key, value) in jsonDict {
                let propKey = HTTPCookiePropertyKey(key)
                // Restore Date values for known date keys
                if propKey == .expires, let ts = value as? TimeInterval {
                    props[propKey] = Date(timeIntervalSince1970: ts)
                } else {
                    props[propKey] = value
                }
            }
            return HTTPCookie(properties: props)
        }
        // Legacy: NSKeyedArchiver format — read once, will be re-saved as JSON on next write
        guard let props = try? NSKeyedUnarchiver.unarchivedObject(
            ofClasses: [NSDictionary.self, NSString.self, NSNumber.self, NSDate.self, NSURL.self],
            from: data
        ) as? [HTTPCookiePropertyKey: Any] else {
            return nil
        }
        return HTTPCookie(properties: props)
    }

    static func deleteCookie() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum KeychainError: LocalizedError {
    case invalidCookie
    case saveFailed(OSStatus)

    var errorDescription: String? {
        switch self {
        case .invalidCookie: "Cookie has no properties"
        case .saveFailed(let s): "Keychain save failed: \(s)"
        }
    }
}
