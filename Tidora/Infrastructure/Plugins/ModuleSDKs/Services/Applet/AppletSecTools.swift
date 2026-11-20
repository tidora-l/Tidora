//
//  AppletSecTools.swift
//  Tidora
//
//  Swift port of reference KFSecTools + NSData+KFAES (AES-ECB, PKCS7, Base64 envelope).
//

import CommonCrypto
import Foundation

enum AppletSecTools {
    /// Returns Base64 text as UTF-8 data. Empty input is returned unchanged (reference behavior).
    static func encrypt(_ originalData: Data, key: String) -> Data? {
        if originalData.isEmpty {
            return originalData
        }
        // Reference encodes the key as ASCII on encrypt and UTF-8 on decrypt.
        guard let keyData = key.data(using: .ascii),
              let encrypted = aesECB(operation: CCOperation(kCCEncrypt), data: originalData, key: keyData) else {
            return nil
        }
        return Data(encrypted.base64EncodedString().utf8)
    }

    static func decrypt(_ encryptedData: Data, key: String) -> Data? {
        guard let text = String(data: encryptedData, encoding: .utf8),
              let decoded = Data(base64Encoded: text) else {
            return nil
        }
        return aesECB(operation: CCOperation(kCCDecrypt), data: decoded, key: Data(key.utf8))
    }

    /// Port of KFUtil fc_jsonStringWithObject: wraps in an array so fragments serialize too.
    static func jsonString(with object: Any?) -> String {
        let wrapped: [Any] = [object ?? NSNull()]
        guard JSONSerialization.isValidJSONObject(wrapped),
              let data = try? JSONSerialization.data(withJSONObject: wrapped, options: []),
              let json = String(data: data, encoding: .utf8),
              !json.isEmpty else {
            return ""
        }
        guard json.count > 2 else { return json }
        return String(json.dropFirst().dropLast())
    }

    private static func aesECB(operation: CCOperation, data: Data, key: Data) -> Data? {
        let bufferSize = data.count + kCCBlockSizeAES128
        var buffer = Data(count: bufferSize)
        var numBytes = 0
        let status = buffer.withUnsafeMutableBytes { bufferPtr in
            data.withUnsafeBytes { dataPtr in
                key.withUnsafeBytes { keyPtr in
                    CCCrypt(
                        operation,
                        CCAlgorithm(kCCAlgorithmAES128),
                        CCOptions(kCCOptionPKCS7Padding | kCCOptionECBMode),
                        keyPtr.baseAddress, key.count,
                        nil,
                        dataPtr.baseAddress, data.count,
                        bufferPtr.baseAddress, bufferSize,
                        &numBytes
                    )
                }
            }
        }
        guard status == CCCryptorStatus(kCCSuccess) else { return nil }
        return Data(buffer.prefix(numBytes))
    }
}
