import Foundation

struct CustomerServiceConfig {
    let serviceSwitch: Bool
    let serviceLink: String?

    var serviceURL: URL? {
        guard serviceSwitch, let serviceLink else { return nil }
        guard let url = WebURLPolicy.safeURL(from: serviceLink) else {
            return nil
        }
        return WebURLPolicy.appendingClientContext(to: url)
    }
}

enum CustomerServiceConfigAPI {
    static func fetch() async throws -> CustomerServiceConfig {
        let encodedName = AppBrand.configParameter.addingPercentEncoding(
            withAllowedCharacters: .urlPathAllowed
        ) ?? AppBrand.configParameter
        let value = try await APIClient.shared.getValue(
            "/mall_admin/ua/app/sys_config/get/value/config/\(encodedName)",
            authenticated: false
        )
        let payload = try payloadDictionary(from: value)
        return CustomerServiceConfig(
            serviceSwitch: boolValue(payload["serviceSwitch"]) ?? false,
            serviceLink: stringValue(payload["serviceLink"])
        )
    }

    private static func payloadDictionary(from value: Any) throws -> [String: Any] {
        if let dictionary = value as? [String: Any] {
            return dictionary
        }
        if let text = value as? String,
           let data = text.data(using: .utf8),
           let dictionary = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return dictionary
        }
        throw APIError.decoding("客服配置格式无效")
    }

    private static func boolValue(_ value: Any?) -> Bool? {
        if let value = value as? Bool {
            return value
        }
        if let value = value as? NSNumber {
            return value.boolValue
        }
        if let value = value as? String {
            switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "true", "1":
                return true
            case "false", "0":
                return false
            default:
                return nil
            }
        }
        return nil
    }

    private static func stringValue(_ value: Any?) -> String? {
        guard let value = value as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
