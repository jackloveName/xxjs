import Foundation

enum BorrowAPIError: Error {
    case notEligible
    case entryUnavailable
    case configurationInvalid
    case moduleCopyInvalid
}

/// Central entry point for every loan-related request.
/// The eligibility guard runs before `APIClient`, so a user without
/// `borrowFlag == 1` never sends a loan-network request.
enum BorrowAPI {
    static func verificationSteps(for profile: UserProfile?) async throws -> [BorrowVerificationStep] {
        guard profile?.borrowFlag == 1 else {
            throw BorrowAPIError.notEligible
        }
        return try await APIClient.shared.get("/mall-connect/kyc/enterDataSortList")
    }

    static func moduleCopy(for profile: UserProfile?) async throws -> BorrowModuleCopy {
        guard profile?.borrowFlag == 1 else {
            throw BorrowAPIError.notEligible
        }
        let encodedKey = AppBrand.borrowModuleCopyConfigKey.addingPercentEncoding(
            withAllowedCharacters: .urlPathAllowed
        ) ?? AppBrand.borrowModuleCopyConfigKey
        let value = try await APIClient.shared.getValue(
            "/mall_admin/ua/app/sys_config/get/value/config/\(encodedKey)"
        )
        return try BorrowModuleCopy.decode(from: value)
    }

    static func agreementEntryURL(for profile: UserProfile?) async throws -> URL {
        guard profile?.borrowFlag == 1 else {
            throw BorrowAPIError.notEligible
        }

        let encodedKey = AppBrand.agreementConfigKey.addingPercentEncoding(
            withAllowedCharacters: .urlPathAllowed
        ) ?? AppBrand.agreementConfigKey
        let value = try await APIClient.shared.getValue(
            "/mall_admin/ua/app/sys_config/get/value/config/\(encodedKey)"
        )
        let config = try configDictionary(from: value)
        guard let rawURL = (config["h5DownloadUrl"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              let safeURL = WebURLPolicy.safeURL(from: rawURL),
              let url = WebURLPolicy.appendingClientContext(to: safeURL) else {
            throw BorrowAPIError.entryUnavailable
        }
        return url
    }

    private static func configDictionary(from value: Any) throws -> [String: Any] {
        if value is NSNull {
            throw BorrowAPIError.entryUnavailable
        }
        if let dictionary = value as? [String: Any] {
            return dictionary
        }
        if let text = value as? String,
           let data = text.data(using: .utf8),
           let dictionary = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return dictionary
        }
        throw BorrowAPIError.configurationInvalid
    }

}
