import Foundation

enum WebURLPolicy {
    static func safeURL(from value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isSafe(trimmed),
              let components = URLComponents(string: trimmed),
              components.host?.isEmpty == false else {
            return nil
        }
        return components.url
    }

    static func isSafe(_ value: String) -> Bool {
        guard let components = URLComponents(
            string: value.trimmingCharacters(in: .whitespacesAndNewlines)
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
}
