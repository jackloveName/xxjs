import Combine
import Foundation

@MainActor
final class CartStore: ObservableObject {
    @Published private(set) var products: [CartProduct] = []
    @Published private(set) var shops: [CartShop] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var needsLogin = false

    private(set) var shopId = 0
    private var loadTask: Task<Void, Never>?
    private var loadGeneration = 0

    var isLoggedIn: Bool {
        APIConfig.token?.isEmpty == false
    }

    var selectedProducts: [CartProduct] {
        products.filter(\.isCheckedValue)
    }

    var selectedDeliveryOptions: [OrderDeliveryType] {
        shops.compactMap { shop in
            let selected = (shop.shopCartItemDiscounts ?? [])
                .flatMap { $0.shopCartItems ?? [] }
                .filter(\.isCheckedValue)
            guard !selected.isEmpty else { return nil }

            let station = shop.stationSearchVO
                ?? selected.compactMap(\.stationSearchVO).first
            let stationId = shop.stationId
                ?? selected.compactMap(\.stationId).first
                ?? station?.stationId
                ?? 0

            let supportsCityDelivery = station?.sameCityDelivery?.value == true
                && selected.contains {
                    $0.effectiveDeliveryMode?.hasCityDelivery?.value == true
                }
            let deliveryType: Int
            if stationId == 0 {
                deliveryType = 1
            } else {
                deliveryType = supportsCityDelivery ? 4 : 2
            }
            return OrderDeliveryType(
                shopId: shop.shopId ?? selected.first?.shopId ?? 0,
                stationId: stationId,
                dvyType: deliveryType
            )
        }
    }

    func deliveryOption(for product: CartProduct) -> OrderDeliveryType? {
        let productStationId = product.stationSearchVO?.stationId
            ?? product.stationId
            ?? 0
        return selectedDeliveryOptions.first {
            $0.shopId == product.shopId
                && ((productStationId == 0) || (($0.stationId ?? 0) == productStationId))
        } ?? selectedDeliveryOptions.first {
            $0.shopId == product.shopId
        }
    }

    var selectedCount: Int {
        selectedProducts.reduce(0) { $0 + $1.countValue }
    }

    var totalQuantity: Int {
        products.reduce(0) { $0 + $1.countValue }
    }

    var selectedTotal: Double {
        selectedProducts.reduce(0) { $0 + $1.lineTotal }
    }

    var allChecked: Bool {
        !products.isEmpty && products.allSatisfy(\.isCheckedValue)
    }

    func load() async {
        loadTask?.cancel()
        loadGeneration += 1
        let generation = loadGeneration

        guard isLoggedIn else {
            needsLogin = true
            products = []
            shops = []
            isLoading = false
            errorMessage = nil
            return
        }
        needsLogin = false
        isLoading = true
        errorMessage = nil

        let task = Task { [weak self] in
            guard let self else { return }
            await self.performLoad(generation: generation)
        }
        loadTask = task
        await task.value
    }

    func reset() {
        loadTask?.cancel()
        loadTask = nil
        loadGeneration += 1
        products = []
        shops = []
        shopId = 0
        isLoading = false
        errorMessage = nil
        needsLogin = true
    }

    private func performLoad(generation: Int) async {
        do {
            let response: CartResponse = try await APIClient.shared.get(
                "/mall_product/shop_cart/info",
                query: ["type": "0"]
            )
            guard generation == loadGeneration, !Task.isCancelled else { return }
            let shops = response.shopCarts ?? []
            self.shops = shops
            shopId = shops.first?.shopId ?? 0
            products = shops
                .flatMap { $0.shopCartItemDiscounts ?? [] }
                .flatMap { $0.shopCartItems ?? [] }
            isLoading = false
        } catch {
            guard generation == loadGeneration, !Task.isCancelled else { return }
            isLoading = false
            if Self.isCancellation(error) { return }
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError {
            return true
        }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain
            && nsError.code == NSURLErrorCancelled
    }

    /// 加入购物车（count 为增量）
    func add(spuId: Int, skuId: Int, count: Int, deliveryType: Int = 1) async throws {
        try await APIClient.shared.sendVoid(
            path: "/mall_product/shop_cart/change_item",
            method: "POST",
            body: [
                "spuId": spuId,
                "skuId": skuId,
                "count": count,
                "deliveryType": deliveryType,
                "oldSkuId": "",
                "stationId": 0
            ]
        )
        await load()
    }

    /// 数量增减（delta 为 +1 / -1）
    func changeCount(_ product: CartProduct, delta: Int) async {
        guard let spuId = product.spuId, let skuId = product.skuId else { return }
        do {
            var body: [String: Any] = [
                "count": delta,
                "shopCartItemId": product.id,
                "skuId": skuId,
                "spuId": spuId
            ]
            if let stationId = product.stationSearchVO?.stationId
                ?? product.stationId,
               stationId != 0 {
                body["stationId"] = stationId
                body["deliveryType"] = product.deliveryType
                    ?? (product.stationSearchVO?.sameCityDelivery?.value == true ? 4 : 2)
            }
            try await APIClient.shared.sendVoid(
                path: "/mall_product/shop_cart/change_item",
                method: "POST",
                body: body
            )
            await load()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func toggle(_ product: CartProduct) async {
        await setChecked([product], isChecked: !product.isCheckedValue)
    }

    func toggleAll() async {
        let target = !allChecked
        await setChecked(products, isChecked: target)
    }

    func remove(_ product: CartProduct) async {
        do {
            try await APIClient.shared.sendVoid(
                path: "/mall_product/shop_cart/delete_item",
                method: "PUT",
                body: [product.id]
            )
            await load()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    /// 提交订单，返回订单号数组
    func submitOrder(
        remarks: String,
        deliveries: [OrderDeliveryType],
        pickupContact: (name: String?, mobile: String?)?
    ) async throws -> [String] {
        let orderShops = deliveries.map { delivery in
            [
                "remarks": remarks,
                "shopId": delivery.shopId ?? 0,
                "stationId": delivery.stationId ?? 0
            ] as [String: Any]
        }
        var selfStation: [String: Any] = [:]
        if deliveries.contains(where: { $0.dvyType == 2 }),
           let pickupContact {
            selfStation["stationUserName"] = pickupContact.name ?? ""
            selfStation["stationUserMobile"] = pickupContact.mobile ?? ""
        }
        let body: [String: Any] = [
            "orderSelfStationDto": selfStation,
            "orderShopParam": orderShops,
            "orderInvoiceList": NSNull(),
            "virtualRemarkList": []
        ]
        let value = try await APIClient.shared.postValue(
            path: "/mall_order/order/submit",
            body: body
        )
        if let list = value as? [Any] {
            return list.map { "\($0)" }
        }
        if let single = value as? String, !single.isEmpty {
            return [single]
        }
        throw APIError.decoding("下单返回格式异常")
    }

    private func setChecked(_ items: [CartProduct], isChecked: Bool) async {
        let payload = items.map { item -> [String: Any] in
            ["isChecked": isChecked ? 1 : 0, "shopCartItemId": item.id]
        }
        guard !payload.isEmpty else { return }
        do {
            try await APIClient.shared.sendVoid(
                path: "/mall_product/shop_cart/check_items",
                method: "POST",
                body: payload
            )
            await load()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
