import Foundation

struct FavoritePageResponse: Decodable {
    let list: [FavoriteItem]
    let pages: Int?
    let total: Int?
}

struct FavoriteItem: Decodable, Identifiable, Hashable {
    let spuId: Int?
    let spuName: String?
    let mainImgUrl: String?
    let priceFee: FlexDouble?
    let sellingPoint: String?
    let collectionNum: Int?
    let status: Int?

    var id: Int { spuId ?? 0 }
    var priceYuan: Double { (priceFee?.value ?? 0) / 100 }
}

struct ImUser: Decodable {
    let uid: String?
    let token: String?
}

struct ShopChannel: Decodable {
    let channelId: String?
    let imChannel: IMChannel?
}

struct IMChannel: Decodable {
    let shopReadSeq: Int?
}
