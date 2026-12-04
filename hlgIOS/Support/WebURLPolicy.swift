import Foundation

enum WebURLPolicy {
    static func safeURL(from value: String) -> URL? {
        guard let normalized = normalizedURLString(value),
              isSafe(normalized),
              let components = URLComponents(string: normalized),
              components.host?.isEmpty == false else {
            return nil
        }
        return components.url
    }

    static func isSafe(_ value: String) -> Bool {
        let normalized = normalizedURLString(value) ?? value
        guard let components = URLComponents(
            string: normalized
        ),
              let scheme = components.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else {
            return false
        }
        return components.host?.isEmpty == false
    }

    static func appendingClientContext(to url: URL) -> URL? {
        guard var components = URLComponents(
            url: url,
            resolvingAgainstBaseURL: false
        ) else {
            return nil
        }

        var queryItems = components.queryItems ?? []
        let managedKeys = Set(["token", "appName", "statusHeight"])
        queryItems.removeAll { managedKeys.contains($0.name) }
        if let token = APIConfig.token, !token.isEmpty {
            queryItems.append(URLQueryItem(name: "token", value: token))
        }
        queryItems.append(URLQueryItem(name: "appName", value: AppBrand.name))
        queryItems.append(URLQueryItem(name: "statusHeight", value: "0"))
        components.queryItems = queryItems
        return components.url
    }

    /// Server-provided H5 links sometimes contain JSON-escaped slashes,
    /// URL-encoded schemes, quotes, or HTML entities.
    static func normalizedURLString(_ value: String) -> String? {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        text = text
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&#38;", with: "&")
            .replacingOccurrences(of: "&#x2F;", with: "/", options: .caseInsensitive)
            .replacingOccurrences(of: "&#47;", with: "/")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "\\/", with: "/")
            .replacingOccurrences(of: "\\:", with: ":")

        if text.count >= 2,
           let first = text.first,
           let last = text.last,
           first == last,
           first == "\"" || first == "'" {
            text.removeFirst()
            text.removeLast()
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if text.range(
            of: #"^https?%3A%2F%2F"#,
            options: [.regularExpression, .caseInsensitive]
        ) != nil,
           let decoded = text.removingPercentEncoding {
            text = decoded
        }

        text = text.replacingOccurrences(
            of: #"^(https?):(?!/)"#,
            with: "$1://",
            options: [.regularExpression, .caseInsensitive]
        )

        guard !text.isEmpty else { return nil }
        return text
    }
}
