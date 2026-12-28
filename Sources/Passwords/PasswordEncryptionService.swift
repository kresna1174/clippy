// Sources/Passwords/PasswordEncryptionService.swift
import Foundation
import CryptoKit
import Security

final class PasswordEncryptionService {
    static let shared = PasswordEncryptionService()
    private let key: SymmetricKey

    private init() {
        self.key = Self.resolveOrGenerateKey()
    }

    // MARK: - Key Management

    private static func resolveOrGenerateKey() -> SymmetricKey {
        let tag = "com.clippy.app.vault.key"

        // 1. Try Keychain
        if let existingKeyData = loadFromKeychain(tag: tag) {
            return SymmetricKey(data: existingKeyData)
        }

        // 2. Try App Support local protected key file
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first!
        let dir = appSupport.appendingPathComponent("Clippy")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let keyFileURL = dir.appendingPathComponent(".vault.key")

        if let fileData = try? Data(contentsOf: keyFileURL), fileData.count == 32 {
            // Also try to mirror into Keychain if possible
            _ = saveToKeychain(tag: tag, data: fileData)
            return SymmetricKey(data: fileData)
        }

        // 3. Generate new 256-bit symmetric key
        let newKey = SymmetricKey(size: .bits256)
        let keyData = newKey.withUnsafeBytes { Data($0) }

        // Attempt Keychain save
        let savedToKeychain = saveToKeychain(tag: tag, data: keyData)

        // Always write to protected file as backup (or primary if keychain unavailable in dev)
        try? keyData.write(to: keyFileURL, options: .completeFileProtection)
        keyFileURL.path.withCString { chmod($0, 0o600) }

        _ = savedToKeychain
        return newKey
    }

    private static func saveToKeychain(tag: String, data: Data) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: tag,
            kSecAttrService as String: "com.clippy.app.vault",
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    private static func loadFromKeychain(tag: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: tag,
            kSecAttrService as String: "com.clippy.app.vault",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return data
    }

    // MARK: - Encryption / Decryption

    func encrypt(_ text: String) throws -> Data {
        let data = Data(text.utf8)
        let sealed = try AES.GCM.seal(data, using: key)
        guard let combined = sealed.combined else {
            throw NSError(
                domain: "VaultSecurity",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to combine AES.GCM sealed box"]
            )
        }
        return combined
    }

    func decrypt(_ cipherData: Data) throws -> String {
        let box = try AES.GCM.SealedBox(combined: cipherData)
        let opened = try AES.GCM.open(box, using: key)
        guard let str = String(data: opened, encoding: .utf8) else {
            throw NSError(
                domain: "VaultSecurity",
                code: -2,
                userInfo: [NSLocalizedDescriptionKey: "Decrypted data is not valid UTF-8"]
            )
        }
        return str
    }
}
