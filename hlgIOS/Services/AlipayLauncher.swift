import UIKit

enum AlipayLauncher {
    static let appId = "20000067"

    /// 用 orderInfo 拼出支付宝 App 的启动 URL
    static func urls(for orderInfo: String) -> [URL] {
        let encoded = orderInfo.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        let candidates = [
            "alipay://platformapi/startapp?appId=\(appId)&url=\(encoded)",
            "alipays://platformapi/startapp?appId=\(appId)&url=\(encoded)"
        ]
        return candidates.compactMap { URL(string: $0) }
    }

    /// 依次尝试 alipay:// 与 alipays://，全部失败回调 false
    static func open(orderInfo: String, completion: ((Bool) -> Void)? = nil) {
        let candidates = urls(for: orderInfo)
        func attempt(_ index: Int) {
            guard index < candidates.count else {
                completion?(false)
                return
            }
            UIApplication.shared.open(candidates[index], options: [:]) { success in
                if success {
                    completion?(true)
                } else {
                    attempt(index + 1)
                }
            }
        }
        attempt(0)
    }
}
