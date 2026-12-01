import Foundation

struct BorrowModuleStateCopy: Equatable {
    let amountLabel: String
    let amountText: String
    let quotaAmount: Int?
    let verificationText: String
    let ctaText: String
}

struct BorrowInterfaceCopy: Equatable {
    let entryLoadingTitle: String
    let entryLoadingMessage: String
    let entryUnavailableTitle: String
    let webLoadingTitle: String
    let invalidLinkMessage: String
    let configurationUnavailableMessage: String
    let configurationInvalidMessage: String
    let accessibilityHint: String

    static let empty = BorrowInterfaceCopy(
        entryLoadingTitle: "",
        entryLoadingMessage: "",
        entryUnavailableTitle: "",
        webLoadingTitle: "",
        invalidLinkMessage: "",
        configurationUnavailableMessage: "",
        configurationInvalidMessage: "",
        accessibilityHint: ""
    )
}

struct BorrowModuleCopy: Equatable {
    let serviceBadgeText: String
    let supportingText: String
    let taglineText: String
    let currencyUnit: String
    let legalText: String
    let reassuranceText: String
    let unverified: BorrowModuleStateCopy
    let loading: BorrowModuleStateCopy
    let verified: BorrowModuleStateCopy
    let interfaceCopy: BorrowInterfaceCopy

    static let empty = BorrowModuleCopy(
        serviceBadgeText: "",
        supportingText: "",
        taglineText: "",
        currencyUnit: "",
        legalText: "",
        reassuranceText: "",
        unverified: BorrowModuleStateCopy(
            amountLabel: "",
            amountText: "",
            quotaAmount: nil,
            verificationText: "",
            ctaText: ""
        ),
        loading: BorrowModuleStateCopy(
            amountLabel: "",
            amountText: "",
            quotaAmount: nil,
            verificationText: "",
            ctaText: ""
        ),
        verified: BorrowModuleStateCopy(
            amountLabel: "",
            amountText: "",
            quotaAmount: nil,
            verificationText: "",
            ctaText: ""
        ),
        interfaceCopy: .empty
    )

    static func decode(from value: Any) throws -> BorrowModuleCopy {
        let payload: [String: Any]
        if let dictionary = value as? [String: Any] {
            payload = dictionary
        } else if let text = value as? String,
                  let data = text.data(using: .utf8),
                  let dictionary = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            payload = dictionary
        } else {
            throw BorrowAPIError.moduleCopyInvalid
        }

        let fallback = Self.empty
        return BorrowModuleCopy(
            serviceBadgeText: string(
                payload,
                "serviceBadgeText",
                fallback.serviceBadgeText
            ),
            supportingText: string(
                payload,
                "supportingText",
                fallback.supportingText
            ),
            taglineText: string(
                payload,
                "taglineText",
                fallback.taglineText
            ),
            currencyUnit: string(
                payload,
                "currencyUnit",
                fallback.currencyUnit
            ),
            legalText: string(
                payload,
                "legalText",
                fallback.legalText
            ),
            reassuranceText: string(
                payload,
                "reassuranceText",
                fallback.reassuranceText
            ),
            unverified: state(
                payload,
                key: "unverified",
                fallback: fallback.unverified
            ),
            loading: state(
                payload,
                key: "loading",
                fallback: fallback.loading
            ),
            verified: state(
                payload,
                key: "verified",
                fallback: fallback.verified
            ),
            interfaceCopy: interfaceCopy(payload["interface"] as? [String: Any] ?? [:])
        )
    }

    private static func state(
        _ payload: [String: Any],
        key: String,
        fallback: BorrowModuleStateCopy
    ) -> BorrowModuleStateCopy {
        guard let state = payload[key] as? [String: Any] else {
            return fallback
        }
        return BorrowModuleStateCopy(
            amountLabel: string(state, "amountLabel", fallback.amountLabel),
            amountText: string(state, "amountText", fallback.amountText),
            quotaAmount: integer(state, "quotaAmount", fallback.quotaAmount),
            verificationText: string(
                state,
                "verificationText",
                fallback.verificationText
            ),
            ctaText: string(state, "ctaText", fallback.ctaText)
        )
    }

    private static func string(
        _ payload: [String: Any],
        _ key: String,
        _ fallback: String
    ) -> String {
        guard let value = payload[key] as? String else { return fallback }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }

    private static func interfaceCopy(_ payload: [String: Any]) -> BorrowInterfaceCopy {
        let fallback = BorrowInterfaceCopy.empty
        return BorrowInterfaceCopy(
            entryLoadingTitle: string(
                payload,
                "entryLoadingTitle",
                fallback.entryLoadingTitle
            ),
            entryLoadingMessage: string(
                payload,
                "entryLoadingMessage",
                fallback.entryLoadingMessage
            ),
            entryUnavailableTitle: string(
                payload,
                "entryUnavailableTitle",
                fallback.entryUnavailableTitle
            ),
            webLoadingTitle: string(
                payload,
                "webLoadingTitle",
                fallback.webLoadingTitle
            ),
            invalidLinkMessage: string(
                payload,
                "invalidLinkMessage",
                fallback.invalidLinkMessage
            ),
            configurationUnavailableMessage: string(
                payload,
                "configurationUnavailableMessage",
                fallback.configurationUnavailableMessage
            ),
            configurationInvalidMessage: string(
                payload,
                "configurationInvalidMessage",
                fallback.configurationInvalidMessage
            ),
            accessibilityHint: string(
                payload,
                "accessibilityHint",
                fallback.accessibilityHint
            )
        )
    }

    private static func integer(
        _ payload: [String: Any],
        _ key: String,
        _ fallback: Int?
    ) -> Int? {
        if let value = payload[key] as? Int {
            return value
        }
        if let value = payload[key] as? NSNumber {
            return value.intValue
        }
        if let value = payload[key] as? String {
            let normalized = value.replacingOccurrences(of: ",", with: "")
            if let parsed = Int(normalized) {
                return parsed
            }
        }
        return fallback
    }
}
