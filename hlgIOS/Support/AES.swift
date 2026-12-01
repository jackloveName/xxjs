import CommonCrypto
import Foundation

enum AES {
    /// 与 jkg-uniapp 的 utils/crypto.js 保持一致：
    /// AES-128-ECB + PKCS7，密钥 -mall--password-
    static func encryptECB(_ plaintext: String, key: String) -> String? {
        guard let data = plaintext.data(using: .utf8),
              let keyData = key.data(using: .utf8) else { return nil }

        var keyBytes = [UInt8](repeating: 0, count: kCCKeySizeAES128)
        for (index, byte) in keyData.prefix(kCCKeySizeAES128).enumerated() {
            keyBytes[index] = byte
        }

        let bufferSize = data.count + kCCBlockSizeAES128
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        var encryptedBytes = 0

        let status = CCCrypt(
            CCOperation(kCCEncrypt),
            CCAlgorithm(kCCAlgorithmAES),
            CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
            keyBytes,
            kCCKeySizeAES128,
            nil,
            [UInt8](data),
            data.count,
            &buffer,
            bufferSize,
            &encryptedBytes
        )

        guard status == kCCSuccess else { return nil }
        return Data(buffer.prefix(encryptedBytes)).base64EncodedString()
    }

    static func loginPassword(_ password: String) -> String? {
        let timestamp = Int(Date().timeIntervalSince1970 * 1000)
        return encryptECB("\(timestamp)\(password)", key: "-mall--password-")
    }
}
