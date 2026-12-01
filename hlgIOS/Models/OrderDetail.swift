import Foundation

struct OrderDetail: Decodable {
    let orderId: Int?
    let status: Int?
    let actualTotal: FlexDouble?
    let total: FlexDouble?
    let transfee: FlexDouble?
    let createTime: String?
    let autoCancelTime: String?
    let remarks: String?
    let shopName: String?
    let deliveryType: Int?
    let orderAddr: OrderAddr?
    let orderItems: [OrderDetailItem]?
    let canRefund: FlexBool?
    let payType: Int?
    let totalNum: Int?

    var totalYuan: Double { (actualTotal?.value ?? 0) / 100 }
    var goodsYuan: Double { (total?.value ?? 0) / 100 }
    var freightYuan: Double { (transfee?.value ?? 0) / 100 }
    var autoCancelDate: Date? { OrderDeadline.date(from: autoCancelTime) }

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

    var canCancel: Bool { status == 1 }
    var canConfirmReceipt: Bool { status == 3 }
}

enum OrderDeadline {
    private static let backendTimeZone = TimeZone(identifier: "Asia/Shanghai")!
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = backendTimeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    static func date(from value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        if let date = formatter.date(from: value) {
            return date
        }
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoFormatter.date(from: value) {
            return date
        }
        isoFormatter.formatOptions = [.withInternetDateTime]
        return isoFormatter.date(from: value)
    }

    static func remainingText(until deadline: Date, now: Date = .now) -> String? {
        let seconds = max(Int(ceil(deadline.timeIntervalSince(now))), 0)
        guard seconds > 0 else { return nil }

        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let remainingSeconds = seconds % 60
        if hours > 0 {
            return String(
                format: "%02d:%02d:%02d",
                hours,
                minutes,
                remainingSeconds
            )
        }
        return String(format: "%02d:%02d", minutes, remainingSeconds)
    }

    static func isExpired(_ deadline: Date, now: Date = .now) -> Bool {
        deadline <= now
    }
}

struct OrderAddr: Decodable {
    let consignee: String?
    let mobile: String?
    let province: String?
    let city: String?
    let area: String?
    let addr: String?

    var full: String {
        [province, city, area, addr].compactMap { $0 }.joined()
    }
}

struct OrderDetailItem: Decodable, Identifiable {
    let orderItemId: Int?
    let spuId: Int?
    let spuName: String?
    let skuName: String?
    let pic: String?
    let count: Int?
    let price: FlexDouble?
    let refundStatus: Int?

    var id: Int { orderItemId ?? 0 }
    var specText: String { (skuName?.isEmpty == false) ? skuName! : "默认规格" }
    var priceYuan: Double { (price?.value ?? 0) / 100 }
}
