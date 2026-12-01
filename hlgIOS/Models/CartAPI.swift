import Foundation

struct CartResponse: Decodable {
    let shopCarts: [CartShop]?
}

struct CartShop: Decodable, Identifiable {
    let shopId: Int?
    let shopName: String?
    let stationId: Int?
    let stationSearchVO: CartStation?
    let shopCartItemDiscounts: [CartGroup]?

    var id: String {
        "\(shopId ?? 0)-\(stationId ?? 0)"
    }
}

struct CartGroup: Decodable {
    let shopCartItems: [CartProduct]?
}

struct CartStation: Decodable, Hashable {
    let stationId: Int?
    let stationName: String?
    let sameCityDelivery: FlexBool?
    let selfPickup: FlexBool?
}

struct CartDeliveryMode: Decodable, Hashable {
    let hasShopDelivery: FlexBool?
    let hasUserPickUp: FlexBool?
    let hasCityDelivery: FlexBool?
}

struct CartProduct: Decodable, Identifiable, Hashable {
    let cartItemId: Int?
    let spuId: Int?
    let skuId: Int?
    let spuName: String?
    let skuName: String?
    let imgUrl: String?
    let count: Int?
    let isChecked: FlexBool?
    let checked: FlexBool?
    let skuPriceFee: FlexDouble?
    let prodDisabled: FlexBool?
    let shopId: Int?
    let deliveryType: Int?
    let stationId: Int?
    let stationSearchVO: CartStation?
    let deliveryModeBO: CartDeliveryMode?
    let comboDeliveryModeBO: CartDeliveryMode?
    let comboId: Int?
    let mold: Int?

    var id: Int { cartItemId ?? 0 }
    var countValue: Int { max(count ?? 1, 1) }
    var isCheckedValue: Bool { isChecked?.value ?? checked?.value ?? false }
    var isDisabled: Bool { prodDisabled?.value ?? false }
    var priceFee: Int { Int(skuPriceFee?.value ?? 0) }
    var priceYuan: Double { Double(priceFee) / 100 }
    var lineTotal: Double { priceYuan * Double(countValue) }
    var specText: String {
        (skuName?.isEmpty == false) ? skuName! : "默认规格"
    }

    var effectiveDeliveryMode: CartDeliveryMode? {
        mold == 2 ? (comboDeliveryModeBO ?? deliveryModeBO) : deliveryModeBO
    }
}
