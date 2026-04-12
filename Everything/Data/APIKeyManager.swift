import Foundation
import Security

enum APIService: String {
    case nasa = "nasa_api_key"
    case celestrak = "celestrak_api_key"
}

class APIKeyManager {
    static let shared = APIKeyManager()
    
    private init() {}
    
    func setKey(_ key: String, for service: APIService) throws {
        guard let data = key.data(using: .utf8) else { return }
        
        // Remove existing if any
        try? deleteKey(for: service)
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: service.rawValue,
            kSecValueData as String: data
        ]
        
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: "APIKeyManager", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Failed to save key"])
        }
    }
    
    func getKey(for service: APIService) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: service.rawValue,
            kSecReturnData as String: kCFBooleanTrue,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var dataTypeRef: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)
        
        if status == errSecSuccess, let data = dataTypeRef as? Data, let key = String(data: data, encoding: .utf8) {
            return key
        }
        
        if service == .nasa {
            return "DEMO_KEY"
        }
        return ""
    }
    
    func deleteKey(for service: APIService) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: service.rawValue
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw NSError(domain: "APIKeyManager", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Failed to delete key"])
        }
    }
}
