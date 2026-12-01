import Foundation

struct RefundPage: Decodable {
    let list: [RefundItem]
    let pages: Int?
    let total: Int?
}

struct RefundItem: Decodable, Identifiable {
    let refundId: Int?
    let orderId: Int?
    let returnMoneySts: Int?
    let applyType: Int?
    let closeType: Int?
    let refundCount: Int?
    let orderItems: [RefundOrderItem]?

    var id: Int { refundId ?? 0 }

    var statusText: String {
        switch returnMoneySts {
        case 1: return "申请中"
        case 2: return "商家处理中"
        case 3: return "待商家收货"
        case 4: return "商家已收货"
        case 5: return "退款成功"
        case -1: return "已关闭"
        default: return "处理中"
        }
    }
}

struct RefundOrderItem: Decodable, Identifiable {
    let orderItemId: Int?
    let spuName: String?
    let skuName: String?
    let pic: String?
    let count: Int?
    let price: FlexDouble?

    var id: Int { orderItemId ?? 0 }
    var specText: String { (skuName?.isEmpty == false) ? skuName! : "默认规格" }
    var priceYuan: Double { (price?.value ?? 0) / 100 }
}

struct RefundDetail: Decodable {
    let refundId: Int?
    let orderId: Int?
    let returnMoneySts: Int?
    let applyType: Int?
    let closeType: Int?
    let refundCount: Int?
    let isReceived: FlexBool?
    let refundAmount: FlexDouble?
    let buyerDesc: String?
    let buyerReason: Int?
    let buyerMobile: String?
    let imgUrls: String?
    let orderItems: [RefundOrderItem]?

    var amountYuan: Double { (refundAmount?.value ?? 0) / 100 }

    var statusText: String {
        switch returnMoneySts {
        case 1: return "申请中"
        case 2: return "商家处理中"
        case 3: return "待商家收货"
        case 4: return "商家已收货"
        case 5: return "退款成功"
        case -1: return "已关闭"
        default: return "处理中"
        }
    }

    var canCancel: Bool { returnMoneySts == 1 || returnMoneySts == 2 }

    var imageURLs: [URL] {
        (imgUrls ?? "")
            .split(separator: ",")
            .compactMap { APIConfig.imageURL(String($0).trimmingCharacters(in: .whitespaces)) }
    }
}
