import Foundation

struct OrderListResponse: Decodable {
    let list: [OrderListItem]
    let pages: Int?
    let total: Int?
}

struct OrderListItem: Decodable, Identifiable {
    let orderId: Int?
    let status: Int?
    let actualTotal: FlexDouble?
    let shopName: String?
    let deliveryType: Int?
    let orderItems: [OrderProduct]?

    var id: Int { orderId ?? 0 }
    var totalYuan: Double { (actualTotal?.value ?? 0) / 100 }
    var itemCount: Int { (orderItems ?? []).reduce(0) { $0 + ($1.count ?? 0) } }

    var statusText: String {
        switch status {
        case 1: return "待付款"
        case 2: return "待发货"
        case 3: return "待收货"
        case 5: return "已完成"
        case 6: return "已取消"
        default: return "处理中"
        }
    }
}

struct OrderProduct: Decodable, Identifiable, Hashable {
    let orderItemId: Int?
    let spuName: String?
    let skuName: String?
    let pic: String?
    let count: Int?

    var id: Int { orderItemId ?? 0 }
    var specText: String { (skuName?.isEmpty == false) ? skuName! : "默认规格" }
}

/// 与原商城一致：1 快递、2 门店自提、3 无需配送、4 同城配送。
struct OrderDeliveryType: Decodable, Hashable {
    let shopId: Int?
    let stationId: Int?
    let dvyType: Int?
}

struct OrderConfirmResult: Decodable {
    let dvyTypes: [OrderDeliveryType]?
    let isDelivery: FlexBool?
    let actualTotal: FlexDouble?
}
