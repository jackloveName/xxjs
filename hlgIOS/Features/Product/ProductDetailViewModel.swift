import Combine
import Foundation

@MainActor
final class ProductDetailViewModel: ObservableObject {
    @Published private(set) var detail: ProductDetail?
    @Published private(set) var recommendations: [Spu] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    let spuId: Int
    private let fallback: Spu?

    init(spuId: Int, fallback: Spu? = nil) {
        self.spuId = spuId
        self.fallback = fallback
    }

    var title: String {
        detail?.spuName ?? fallback?.spuName ?? "商品详情"
    }

    var sellingPoint: String? {
        detail?.sellingPoint ?? fallback?.sellingPoint
    }

    var priceYuan: Double? {
        detail?.priceYuan ?? fallback?.priceYuan
    }

    func load() async {
        guard detail == nil else { return }
        isLoading = true
        errorMessage = nil
        do {
            var loaded = try await MallAPI.productDetail(spuId: spuId)
            if let liveSkus = try? await MallAPI.skuList(
                spuId: spuId,
                stationId: 0,
                deliveryType: 1
            ) {
                loaded.mergeStock(from: liveSkus)
            }
            detail = loaded
            isLoading = false
            await loadRecommendations(categoryId: loaded.categoryId)
        } catch {
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func loadRecommendations(categoryId: Int?) async {
        guard let categoryId else { return }
        do {
            let data = try await MallAPI.search(
                page: 1,
                pageSize: 6,
                primaryCategoryId: categoryId
            )
            recommendations = ShopOrdering.inStockFirst(
                data.allSpus
                    .filter { $0.spuId != spuId }
                    .shuffled()
            )
                .prefix(4)
                .map { $0 }
        } catch {
            recommendations = []
        }
    }

}
