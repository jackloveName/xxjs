import Foundation

/// 服务端统一返回 `{ code, msg, data }`，code == "00000" 表示成功
private struct APIEnvelope<T: Decodable>: Decodable {
    let code: String?
    let msg: String?
    let data: T?
}

private struct APIEnvelopeMeta: Decodable {
    let code: String?
    let msg: String?
}

struct APIClient {
    static let shared = APIClient()

    private struct PerformedResponse {
        let data: Data
        let debug: APIDebugInfo
    }

    private let session: URLSession
    private let decoder = JSONDecoder()

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.default
            configuration.timeoutIntervalForRequest = 20
            configuration.timeoutIntervalForResource = 30
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: configuration)
        }
    }

    func get<T: Decodable>(
        _ path: String,
        query: [String: String] = [:],
        authenticated: Bool = true
    ) async throws -> T {
        let response = try await perform(
            path: path,
            method: "GET",
            query: query,
            body: nil,
            authenticated: authenticated
        )
        return try decode(response.data, debug: response.debug)
    }

    func getValue(
        _ path: String,
        query: [String: String] = [:],
        authenticated: Bool = true
    ) async throws -> Any {
        let response = try await perform(
            path: path,
            method: "GET",
            query: query,
            body: nil,
            authenticated: authenticated
        )
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: response.data)
        } catch {
            throw report(
                response.debug.updating(
                    message: "数据解析失败：\(error.localizedDescription)"
                )
            )
        }
        if let dictionary = object as? [String: Any],
           let code = dictionary["code"] as? String {
            guard code == "00000" else {
                throw report(
                    response.debug.updating(
                        businessCode: code,
                        message: dictionary["msg"] as? String
                            ?? "请求失败（\(code)）"
                    )
                )
            }
            return dictionary["data"] as Any
        }
        return object
    }

    func post<T: Decodable>(_ path: String, body: [String: Any]) async throws -> T {
        let response = try await perform(path: path, method: "POST", query: [:], body: body)
        return try decode(response.data, debug: response.debug)
    }

    func put<T: Decodable>(_ path: String, body: [String: Any]) async throws -> T {
        let response = try await perform(path: path, method: "PUT", query: [:], body: body)
        return try decode(response.data, debug: response.debug)
    }

    func delete<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> T {
        let response = try await perform(path: path, method: "DELETE", query: query, body: nil)
        return try decode(response.data, debug: response.debug)
    }

    /// OSS 预签名地址等第三方 PUT 请求也进入同一套开发诊断。
    func putData(to url: URL, contentType: String, body: Data) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let requestText = "<\(contentType), \(body.count) bytes>"
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            if Self.isCancellation(error) {
                throw CancellationError()
            }
            throw report(
                APIDebugInfo(
                    method: "PUT",
                    url: url.absoluteString,
                    message: "网络异常：\(error.localizedDescription)",
                    token: APIConfig.token,
                    requestBody: requestText
                )
            )
        }

        let http = response as? HTTPURLResponse
        let debug = APIDebugInfo(
            method: "PUT",
            url: url.absoluteString,
            statusCode: http?.statusCode,
            message: "上传请求失败",
            token: APIConfig.token,
            requestBody: requestText,
            responseBody: Self.prettyJSON(data)
        )
        if let http, !(200...299).contains(http.statusCode) {
            let envelope = Self.errorEnvelope(from: data)
            throw report(
                debug.updating(
                    businessCode: envelope?.code,
                    message: envelope?.message ?? "服务器返回 HTTP \(http.statusCode)"
                )
            )
        }
        return data
    }

    /// 只关心成功与否的接口（data 可能为 null）
    func sendVoid(
        path: String,
        method: String,
        query: [String: String] = [:],
        body: Any? = nil
    ) async throws {
        let response = try await perform(path: path, method: method, query: query, body: body)
        if let meta = try? decoder.decode(APIEnvelopeMeta.self, from: response.data),
           let code = meta.code, code != "00000" {
            throw report(
                response.debug.updating(
                    businessCode: code,
                    message: meta.msg ?? "请求失败（\(code)）"
                )
            )
        }
    }

    /// 支付接口返回的是 orderInfo 字符串（可能直接是文本，也可能是 JSON 里的 data/order_info）
    func postRawString(path: String, body: [String: Any]) async throws -> String {
        let response = try await perform(path: path, method: "POST", query: [:], body: body)
        let data = response.data

        if let object = try? JSONSerialization.jsonObject(with: data) {
            if let text = object as? String {
                return text
            }
            if let dict = object as? [String: Any] {
                if let code = dict["code"] as? String, code != "00000" {
                    throw report(
                        response.debug.updating(
                            businessCode: code,
                            message: dict["msg"] as? String ?? "请求失败（\(code)）"
                        )
                    )
                }
                if let info = dict["order_info"] as? String { return info }
                if let info = dict["orderInfo"] as? String { return info }
                if let info = dict["data"] as? String { return info }
                if let payload = dict["data"] as? [String: Any] {
                    if let info = payload["order_info"] as? String { return info }
                    if let info = payload["orderInfo"] as? String { return info }
                }
            }
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    /// 返回未定型 JSON（数组 / 字典），用于后端返回结构不固定的接口
    func postValue(path: String, body: [String: Any]) async throws -> Any {
        let response = try await perform(path: path, method: "POST", query: [:], body: body)
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: response.data)
        } catch {
            throw report(
                response.debug.updating(
                    message: "数据解析失败：\(error.localizedDescription)"
                )
            )
        }
        if let dict = object as? [String: Any], let code = dict["code"] as? String {
            guard code == "00000" else {
                throw report(
                    response.debug.updating(
                        businessCode: code,
                        message: dict["msg"] as? String ?? "请求失败（\(code)）"
                    )
                )
            }
            return dict["data"] as Any
        }
        return object
    }

    private func perform(
        path: String,
        method: String,
        query: [String: String],
        body: Any?,
        authenticated: Bool = true
    ) async throws -> PerformedResponse {
        let requestText = Self.prettyJSON(body)
        guard var components = URLComponents(string: APIConfig.baseURL.absoluteString + path) else {
            throw report(
                APIDebugInfo(
                    method: method,
                    url: APIConfig.baseURL.absoluteString + path,
                    message: "请求地址不合法",
                    token: APIConfig.token,
                    requestBody: requestText
                )
            )
        }
        if !query.isEmpty {
            components.queryItems = query
                .sorted { $0.key < $1.key }
                .map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else {
            throw report(
                APIDebugInfo(
                    method: method,
                    url: components.string ?? path,
                    message: "请求地址不合法",
                    token: APIConfig.token,
                    requestBody: requestText
                )
            )
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(APIConfig.locale, forHTTPHeaderField: "locale")
        request.setValue(APIConfig.deviceInfo, forHTTPHeaderField: "Device-Info")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if authenticated, let token = APIConfig.token, !token.isEmpty {
            request.setValue(token, forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            do {
                request.httpBody = try JSONSerialization.data(
                    withJSONObject: body,
                    options: [.fragmentsAllowed]
                )
            } catch {
                throw report(
                    APIDebugInfo(
                        method: method,
                        url: url.absoluteString,
                        message: "请求参数无法序列化：\(error.localizedDescription)",
                        token: APIConfig.token,
                        requestBody: requestText
                    )
                )
            }
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            if Self.isCancellation(error) {
                throw CancellationError()
            }
            throw report(
                APIDebugInfo(
                    method: method,
                    url: url.absoluteString,
                    message: "网络异常：\(error.localizedDescription)",
                    token: APIConfig.token,
                    requestBody: requestText
                )
            )
        }

        let http = response as? HTTPURLResponse
        let responseText = Self.prettyJSON(data)
        let debug = APIDebugInfo(
            method: method,
            url: url.absoluteString,
            statusCode: http?.statusCode,
            message: "接口请求失败",
            token: APIConfig.token,
            requestBody: requestText,
            responseBody: responseText
        )
        if let http, !(200...299).contains(http.statusCode) {
            let envelope = Self.errorEnvelope(from: data)
            throw report(
                debug.updating(
                    businessCode: envelope?.code,
                    message: envelope?.message ?? "服务器返回 HTTP \(http.statusCode)"
                )
            )
        }
        return PerformedResponse(data: data, debug: debug)
    }

    private func decode<T: Decodable>(_ data: Data, debug: APIDebugInfo) throws -> T {
        if let envelope = try? decoder.decode(APIEnvelope<T>.self, from: data) {
            if let code = envelope.code {
                guard code == "00000" else {
                    throw report(
                        debug.updating(
                            businessCode: code,
                            message: envelope.msg ?? "请求失败（\(code)）"
                        )
                    )
                }
                guard let payload = envelope.data else {
                    throw report(debug.updating(message: "数据解析失败：data 为空"))
                }
                return payload
            }
            if let payload = envelope.data {
                return payload
            }
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw report(
                debug.updating(message: "数据解析失败：\(error.localizedDescription)")
            )
        }
    }

    private func report(_ info: APIDebugInfo) -> APIRequestError {
#if DEBUG
        print("\n--- API ERROR ---\n\(info.copyText)\n")
#endif
        return APIRequestError(info: info)
    }

    private static func prettyJSON(_ value: Any?) -> String? {
        guard let value else { return nil }
        guard JSONSerialization.isValidJSONObject(value) || value is String else {
            return redact(String(describing: value))
        }
        guard let data = try? JSONSerialization.data(
            withJSONObject: value,
            options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed]
        ) else {
            return redact(String(describing: value))
        }
        return prettyJSON(data)
    }

    private static func prettyJSON(_ data: Data) -> String {
        let raw: String
        if let object = try? JSONSerialization.jsonObject(with: data),
           let formatted = try? JSONSerialization.data(
               withJSONObject: object,
               options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed]
           ),
           let text = String(data: formatted, encoding: .utf8) {
            raw = text
        } else {
            raw = String(data: data, encoding: .utf8)
                ?? "<\(data.count) bytes binary response>"
        }
        let limited = raw.count > 60_000
            ? String(raw.prefix(60_000)) + "\n… response truncated"
            : raw
        return redact(limited)
    }

    private static func redact(_ text: String) -> String {
        let keys = "token|accessToken|refreshToken|password|passWord"
        guard let regex = try? NSRegularExpression(
            pattern: "\"(\(keys))\"\\s*:\\s*\"[^\"]*\"",
            options: .caseInsensitive
        ) else {
            return text
        }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(
            in: text,
            range: range,
            withTemplate: "\"$1\":\"***\""
        )
    }

    private static func errorEnvelope(from data: Data) -> (code: String?, message: String?)? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any] else {
            return nil
        }
        let code = dictionary["code"] as? String
        let message = dictionary["msg"] as? String
        guard code != nil || message != nil else { return nil }
        return (code, message)
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError {
            return true
        }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain
            && nsError.code == NSURLErrorCancelled
    }
}
