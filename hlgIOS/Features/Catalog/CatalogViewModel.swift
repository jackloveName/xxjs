import Combine
import Foundation

@MainActor
final class CatalogViewModel: ObservableObject {
    @Published private(set) var categories: [Category] = []
    @Published private(set) var products: [Spu] = []
    @Published private(set) var heroProducts: [Spu] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var isHeroLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var loadMoreErrorMessage: String?
    @Published private(set) var total = 0
    @Published var selectedCategoryId: Int?

    private var page = 1
    private var pages = 1
    private var loadedProductIDs = Set<Int>()
    private let productPageSize = 10

    var hasMoreProducts: Bool {
        page < pages
    }

    var selectedCategoryName: String {
        categories.first { $0.categoryId == selectedCategoryId }?.name ?? "全部"
    }

    func start() async {
        guard categories.isEmpty else { return }
        await loadCategories()
    }

    func loadCategories() async {
        isLoading = true
        errorMessage = nil
        do {
            let list = try await MallAPI.categories()
            categories = list.filter(\.isEnabled)
            if selectedCategoryId == nil {
                selectedCategoryId = categories.first?.categoryId
            }
            isLoading = false
            await loadProducts(reset: true)
        } catch {
            isLoading = false
            errorMessage = message(for: error)
        }
    }

    func select(categoryId: Int) async {
        guard categoryId != selectedCategoryId else { return }
        selectedCategoryId = categoryId
        await loadProducts(reset: true)
    }

    func retry() async {
        if categories.isEmpty {
            await loadCategories()
        } else {
            await loadProducts(reset: true)
        }
    }

    /// 每次重新进入首页/分类页时重新打乱，增强浏览探索感。
    func shuffleForEntry() {
        products = ShopOrdering.inStockFirst(products.shuffled())
        syncHeroProducts()
    }

    func loadProducts(reset: Bool) async {
        guard let categoryId = selectedCategoryId else { return }
        if reset {
            page = 1
            pages = 1
            loadedProductIDs.removeAll()
            products = []
            heroProducts = []
            total = 0
            loadMoreErrorMessage = nil
        }
        if reset {
            isLoading = true
            isHeroLoading = true
        } else {
            isLoadingMore = true
        }
        errorMessage = nil

        do {
            let data = try await MallAPI.search(
                page: page,
                pageSize: productPageSize,
                primaryCategoryId: categoryId
            )
            let items = ShopOrdering.inStockFirst(data.allSpus.shuffled()).filter {
                loadedProductIDs.insert($0.spuId).inserted
            }
            if reset {
                products = items
            } else {
                products.append(contentsOf: items)
            }
            syncHeroProducts()
            pages = max(data.pages ?? 1, 1)
            total = data.total ?? products.count
            isLoading = false
            isLoadingMore = false
            isHeroLoading = false
            loadMoreErrorMessage = nil
        } catch {
            isLoading = false
            isLoadingMore = false
            isHeroLoading = false
            if products.isEmpty {
                errorMessage = message(for: error)
            } else {
                loadMoreErrorMessage = message(for: error)
                page = max(page - 1, 1)
            }
        }
    }

    func loadNextPage() async {
        guard !isLoading, !isLoadingMore, page < pages else { return }
        page += 1
        await loadProducts(reset: false)
    }

    func retryLoadingMore() async {
        loadMoreErrorMessage = nil
        await loadNextPage()
    }

    private func syncHeroProducts() {
        heroProducts = products
    }

    private func message(for error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}

enum ShopOrdering {
    static func inStockFirst(_ products: [Spu]) -> [Spu] {
        products.filter(\.isAvailableForPurchase)
            + products.filter { !$0.isAvailableForPurchase }
    }
}
