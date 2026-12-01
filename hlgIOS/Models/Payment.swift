import Foundation

enum PayType: Int {
    case score = 0
    case wechat = 1
    case alipay = 2
    case wechatH5 = 4
    case wechatMP = 5
    case alipayH5 = 6
    case alipayApp = 7
    case balance = 9
}

struct OrderPayInfo: Decodable {
    let totalFee: Double?
    let orderScore: Int?
    let spuNameList: [String]?
    let isInstallment: FlexBool?
    let endTime: String?
}
