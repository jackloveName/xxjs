import Foundation
import UIKit

enum APIConfig {
    /// 新环境
    static let baseURL = URL(string: "https://xxjs.makcabxa02y.icu")!
    
//    static let baseURL = URL(string: "http://192.168.1.100:8000")!
    /// 接口返回的是相对路径，统一拼到这个域名上
    static let ossBaseURL = URL(string: "https://mizhenhl.oss-cn-beijing.aliyuncs.com")!

    static let locale = "zh_CN"

    /// 本机或局域网接口属于开发/测试环境，资源服务异常时不能隐藏商品。
    static var isLocalDevelopmentAPI: Bool {
        guard let host = baseURL.host?.lowercased() else { return false }
        if host == "localhost" || host == "127.0.0.1" || host == "::1"
            || host.hasSuffix(".local") {
            return true
        }
        if host.hasPrefix("10.") || host.hasPrefix("192.168.") {
            return true
        }
        let parts = host.split(separator: ".").compactMap { Int($0) }
        return parts.count == 4
            && parts[0] == 172
            && (16...31).contains(parts[1])
    }

    /// 图片失败后隐藏商品的逻辑只对正式接口启用。
    static var hidesProductsWhenImagesFail: Bool {
        !isLocalDevelopmentAPI
    }

    /// 登录后写入即可，当前这三个接口不强制要求
    static var token: String? {
        get { UserDefaults.standard.string(forKey: "cloudToken") }
        set { UserDefaults.standard.set(newValue, forKey: "cloudToken") }
    }

    static var deviceInfo: String {
        "\(UIDevice.current.model) - \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
    }

    /// 把 `/mall/spu/xxx.jpg` 这类相对路径补成完整地址
    static func imageURL(_ path: String?) -> URL? {
        guard var value = path?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        if value.hasPrefix("http://") || value.hasPrefix("https://") {
            return URL(string: value)
        }
        if value.hasPrefix("//") {
            return URL(string: "https:" + value)
        }
        if !value.hasPrefix("/") {
            value = "/" + value
        }
        return URL(string: ossBaseURL.absoluteString + value)
    }
}
