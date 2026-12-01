import Foundation

struct ProductDetail: Decodable, Identifiable {
    let spuId: Int
    let shopId: Int?
    let spuName: String
    let sellingPoint: String?
    let categoryId: Int?
    let mainImgUrl: String?
    /// 逗号分隔的多图
    let imgUrls: String?
    let video: String?
    /// 单位：分
    let priceFee: Int?
    let marketPriceFee: Int?
    /// HTML 富文本
    let detail: String?
    let totalStock: Int?
    var skus: [Sku]?
    let supplierDeliveryType: Int?
    /// JSON 字符串，需要二次解析
    let deliveryMode: String?
    let spuType: Int?
    let spuMold: Int?
    let saleNum: Int?
    let status: Int?
    let isDelivery: Bool?
    /// 接口实际返回的是 0/1，不是 Bool
    let isInstallment: Int?

    var id: Int { spuId }

    var priceYuan: Double? {
        priceFee.map { Double($0) / 100 }
    }

    var marketPriceYuan: Double? {
        marketPriceFee.map { Double($0) / 100 }
    }

    var hasDiscount: Bool {
        (marketPriceFee ?? 0) > (priceFee ?? 0)
    }

    var galleryURLs: [URL] {
        let paths = (imgUrls ?? "")
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let urls = paths.compactMap { APIConfig.imageURL($0) }
        if !urls.isEmpty { return urls }
        return [APIConfig.imageURL(mainImgUrl)].compactMap { $0 }
    }

    var delivery: DeliveryMode? {
        guard let deliveryMode, let data = deliveryMode.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(DeliveryMode.self, from: data)
    }

    var stockText: String {
        if skus?.isEmpty == false {
            guard (skus ?? []).contains(where: {
                $0.isAvailable(supplierDeliveryType: supplierDeliveryType)
            }) else { return "缺货" }
            if let totalStock, totalStock > 0 { return "\(totalStock)" }
            return "有货"
        }
        if let totalStock, totalStock > 0 { return "\(totalStock)" }
        return "—"
    }

    var hasAvailableSku: Bool {
        (skus ?? []).contains {
            $0.isAvailable(supplierDeliveryType: supplierDeliveryType)
        }
    }

    /// 原项目会用当前配送方式的 sku_list 覆盖详情页基础库存。
    mutating func mergeStock(from liveSkus: [Sku]) {
        guard let current = skus else { return }
        skus = current.map { base in
            guard var live = liveSkus.first(where: { $0.skuId == base.skuId }) else {
                return base
            }
            live.priceFee = live.priceFee ?? base.priceFee
            live.marketPriceFee = live.marketPriceFee ?? base.marketPriceFee
            live.skuName = live.skuName ?? base.skuName
            live.mainImgUrl = live.mainImgUrl ?? base.mainImgUrl
            live.imgUrl = live.imgUrl ?? base.imgUrl
            live.properties = live.properties ?? base.properties
            return live
        }
    }

    /// 图文详情里的图片（接口返回的是 HTML，图片是绝对地址）
    var detailImageURLs: [URL] {
        guard let detail, !detail.isEmpty else { return [] }
        guard let regex = try? NSRegularExpression(
            pattern: "<img[^>]+src=[\"']([^\"']+)[\"']",
            options: .caseInsensitive
        ) else { return [] }
        let source = detail as NSString
        return regex
            .matches(in: detail, range: NSRange(location: 0, length: source.length))
            .compactMap { match in
                guard match.numberOfRanges > 1 else { return nil }
                return APIConfig.imageURL(source.substring(with: match.range(at: 1)))
            }
    }

    /// HTML 去掉图片后的纯文字部分
    var detailPlainText: String {
        guard let detail else { return "" }
        let withoutImages = detail.replacingOccurrences(
            of: "<img[^>]*>",
            with: "",
            options: .regularExpression
        )
        return HTMLText.plain(from: withoutImages)
    }
}

struct Sku: Decodable, Identifiable, Hashable {
    let skuId: Int
    let spuId: Int?
    var skuName: String?
    var mainImgUrl: String?
    var imgUrl: String?
    var priceFee: Int?
    var marketPriceFee: Int?
    var stock: Int?
    var stocks: Int?
    var seckillStocks: Int?
    var supplierStock: Int?
    let totalStock: Int?
    var hasStock: FlexBool?
    /// 形如 "颜色:天青;容量:90ml"
    var properties: String?

    var id: Int { skuId }

    var priceYuan: Double? {
        priceFee.map { Double($0) / 100 }
    }

    func availableStock(supplierDeliveryType: Int? = nil) -> Int {
        let candidates = supplierDeliveryType == 1
            ? [supplierStock, stock, stocks, seckillStocks]
            : [stock, stocks, seckillStocks]
        return candidates
            .compactMap { $0 }
            .first(where: { $0 > 0 }) ?? 0
    }

    func isAvailable(supplierDeliveryType: Int? = nil) -> Bool {
        guard hasStock?.value != false else { return false }
        return availableStock(supplierDeliveryType: supplierDeliveryType) > 0
    }

    var propertyPairs: [(String, String)] {
        guard let properties, !properties.isEmpty else { return [] }
        return properties.split(separator: ";").compactMap { pair in
            let parts = pair.split(separator: ":", maxSplits: 1).map {
                String($0).trimmingCharacters(in: .whitespaces)
            }
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
            return (parts[0], parts[1])
        }
    }
}

struct DeliveryMode: Decodable {
    let hasShopDelivery: Bool?
    let hasUserPickUp: Bool?
    let hasCityDelivery: Bool?

    var titles: [String] {
        var result: [String] = []
        if hasShopDelivery == true { result.append("快递配送") }
        if hasUserPickUp == true { result.append("到店自提") }
        if hasCityDelivery == true { result.append("同城配送") }
        return result
    }
}
