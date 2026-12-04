import SwiftUI

enum Theme {
    static let accent = Color(red: 0xC2 / 255, green: 0x41 / 255, blue: 0x0C / 255)
    static let brand = Color(red: 0xFF / 255, green: 0x6B / 255, blue: 0x00 / 255)
    static let ink = Color(red: 0x17 / 255, green: 0x17 / 255, blue: 0x1A / 255)
    static let ink2 = Color(red: 0x6E / 255, green: 0x6E / 255, blue: 0x73 / 255)
    static let ink3 = Color(red: 0xA1 / 255, green: 0xA1 / 255, blue: 0xA6 / 255)
    static let line = Color(red: 0xED / 255, green: 0xED / 255, blue: 0xF0 / 255)
    static let canvas = Color(red: 0xFB / 255, green: 0xFA / 255, blue: 0xF7 / 255)
    static let chatBackground = Color(red: 0xF6 / 255, green: 0xF6 / 255, blue: 0xF8 / 255)
}

enum AppBrand {
    static let name = "小花心选"
    /// Brand identifier sent by login requests.
    static let loginParameter = name
    /// Brand identifier used for server-managed configuration lookups.
    static let configParameter = name
    /// Configuration key used by the third-party loan service.
    static let agreementConfigKey = configParameter
    /// Configuration key for server-managed loan-module copy.
    static let borrowModuleCopyConfigKey = "\(configParameter)_BORROW_MODULE_COPY"
}

enum AppVersion {
    static var current: String {
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0.2"
    }
}

enum AppConfig {
    /// 小花心选主张「不显示价格」；接真实商城数据时先打开便于核对
    static let showsPrice = true
}
