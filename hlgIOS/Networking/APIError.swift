import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case httpStatus(Int)
    case business(code: String, message: String?)
    case decoding(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "请求地址不合法"
        case .httpStatus(let code):
            return "服务器返回 \(code)"
        case .business(let code, let message):
            return message?.isEmpty == false ? message : "请求失败（\(code)）"
        case .decoding(let message):
            return "数据解析失败：\(message)"
        case .transport(let message):
            return "网络异常：\(message)"
        }
    }
}
