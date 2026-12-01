import Foundation

struct Spu: Decodable, Identifiable, Hashable {
    let spuId: Int
    let spuName: String
    let sellingPoint: String?
    let shopId: Int?
    let shopName: String?
    let categoryId: Int?
    /// 单位：分
    let priceFee: Int?
    let marketPriceFee: Int?
    let hasStock: Bool?
    let stock: Int?
    let saleNum: Int?
    let commentNum: Int?
    let mainImgUrl: String?
    let spuType: Int?
    let spuMold: Int?
    let shopType: Int?

    var id: Int { spuId }

    var priceYuan: Double? {
        priceFee.map { Double($0) / 100 }
    }

    /// 搜索索引可能保留 hasStock=true，但实际 SKU 数字库存为 0。
    var isAvailableForPurchase: Bool {
        if hasStock == false { return false }
        if let stock { return stock > 0 }
        return hasStock ?? true
    }
}

struct SearchPageData: Decodable {
    let pages: Int?
    let total: Int?
    let list: [SearchGroup]

    var allSpus: [Spu] {
        list.flatMap { $0.spus }
    }
}

struct SearchGroup: Decodable {
    let spus: [Spu]
}
