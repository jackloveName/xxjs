import Foundation

struct APIDebugInfo: Identifiable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    let method: String
    let url: String
    let statusCode: Int?
    let businessCode: String?
    let message: String
    let token: String?
    let requestBody: String?
    let responseBody: String?

    init(
        method: String,
        url: String,
        statusCode: Int? = nil,
        businessCode: String? = nil,
        message: String,
        token: String? = nil,
        requestBody: String? = nil,
        responseBody: String? = nil
    ) {
        id = UUID()
        createdAt = Date()
        self.method = method
        self.url = url
        self.statusCode = statusCode
        self.businessCode = businessCode
        self.message = message
        self.token = token
        self.requestBody = requestBody
        self.responseBody = responseBody
    }

    var interfaceText: String {
        "\(method) \(url)"
    }

    var statusText: String {
        var values: [String] = []
        if let statusCode { values.append("HTTP \(statusCode)") }
        if let businessCode, !businessCode.isEmpty { values.append("业务码 \(businessCode)") }
        return values.joined(separator: " · ")
    }

    var copyText: String {
        [
            interfaceText,
            statusText,
            "错误：\(message)",
            token.map { _ in "当前 Token：***" },
            requestBody.map { "请求参数：\n\($0)" },
            responseBody.map { "响应内容：\n\($0)" }
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        .joined(separator: "\n\n")
    }

    func updating(
        statusCode: Int? = nil,
        businessCode: String? = nil,
        message: String? = nil,
        responseBody: String? = nil
    ) -> APIDebugInfo {
        APIDebugInfo(
            method: method,
            url: url,
            statusCode: statusCode ?? self.statusCode,
            businessCode: businessCode ?? self.businessCode,
            message: message ?? self.message,
            token: token,
            requestBody: requestBody,
            responseBody: responseBody ?? self.responseBody
        )
    }
}

struct APIRequestError: LocalizedError {
    let info: APIDebugInfo

    /// 后端返回了业务文案时优先原样展示，不能被通用 HTTP/服务异常文案覆盖。
    var displayMessage: String {
        let value = Self.sanitized(info.message)
        guard !value.isEmpty else {
            return "请求失败，请稍后重试"
        }
        let technicalMarkers = [
            "nsurlerrordomain",
            "error domain=",
            "request url",
            "接口地址",
            "请求地址",
            "请求路径",
            "业务码"
        ]
        if technicalMarkers.contains(where: { value.lowercased().contains($0) }) {
            return "请求失败，请稍后重试"
        }
        return value
    }

    var errorDescription: String? {
        return displayMessage
    }

    private static func sanitized(_ message: String) -> String {
        var text = message
        let patterns = [
            #"https?://[^\s，。；、）)]+"#,
            #"(?i)\b(GET|POST|PUT|PATCH|DELETE)\s+/[^\s，。；、）)]*"#,
            #"(?i)(接口地址|请求地址|请求路径|接口|Request URL|URL)\s*[：:]\s*[^\n]+"#,
            #"(?<!\w)/(?:mall[-_][A-Za-z0-9_]+)(?:/[A-Za-z0-9_{}?=&.%~-]+)+"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else {
                continue
            }
            let range = NSRange(text.startIndex..., in: text)
            text = regex.stringByReplacingMatches(
                in: text,
                range: range,
                withTemplate: ""
            )
        }

        return text
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

