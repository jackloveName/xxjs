import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [FavoriteItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showsLogin = false
    @State private var failedImageProductIDs: Set<Int> = []

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var visibleItems: [FavoriteItem] {
        items.filter { !failedImageProductIDs.contains($0.id) }
    }

    var body: some View {
        Group {
            if !session.isLoggedIn {
                EmptyStateView(
                    icon: "heart",
                    title: "登录后查看收藏",
                    message: "收藏保存在账号下，登录即可同步。",
                    actionTitle: "去登录",
                    action: { showsLogin = true }
                )
            } else if isLoading && items.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, items.isEmpty {
                EmptyStateView(
                    icon: "wifi.exclamationmark",
                    title: "收藏加载失败",
                    message: errorMessage,
                    actionTitle: "重试",
                    action: { Task { await load() } }
                )
            } else if visibleItems.isEmpty {
                EmptyStateView(
                    icon: "heart",
                    title: "还没有收藏",
                    message: "在商品详情页点「收藏」，之后可以在这里找到。"
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(visibleItems) { item in
                            card(item)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .background(Theme.canvas)
        .navigationTitle("我的收藏")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { if session.isLoggedIn { await load() } }
        .navigationDestination(isPresented: $showsLogin) {
            LoginView().environmentObject(session)
        }
    }

    private func card(_ item: FavoriteItem) -> some View {
        ZStack(alignment: .topTrailing) {
            NavigationLink {
                ProductDetailView(spu: item.asSpu)
            } label: {
                cardContent(item)
            }
            .buttonStyle(AppPressableButtonStyle())
            .contentShape(Rectangle())

            Button {
                Task { await remove(item) }
            } label: {
                Image(systemName: "heart.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
                    .appTouchTarget()
            }
            .buttonStyle(AppPressableButtonStyle())
            .accessibilityLabel("取消收藏")
            .padding(6)
        }
    }

    private func cardContent(_ item: FavoriteItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Color(white: 0.96)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    RemoteImage(
                        path: item.mainImgUrl,
                        onFailure: {
                            failedImageProductIDs.insert(item.id)
                        }
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text(item.spuName ?? "商品")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let point = item.sellingPoint, !point.isEmpty {
                Text(point)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
            }

            if AppConfig.showsPrice {
                Text("¥" + String(format: "%.2f", item.priceYuan))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .contentShape(Rectangle())
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            let response = try await MallAPI.favorites()
            items = response.list
            failedImageProductIDs.removeAll()
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func remove(_ item: FavoriteItem) async {
        guard let spuId = item.spuId else { return }
        do {
            try await MallAPI.uncollect(spuId: spuId)
            items.removeAll { $0.id == item.id }
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}

private extension FavoriteItem {
    var asSpu: Spu {
        Spu(
            spuId: spuId ?? 0,
            spuName: spuName ?? "商品",
            sellingPoint: sellingPoint,
            shopId: nil,
            shopName: nil,
            categoryId: nil,
            priceFee: Int(priceFee?.value ?? 0),
            marketPriceFee: nil,
            hasStock: nil,
            stock: nil,
            saleNum: nil,
            commentNum: nil,
            mainImgUrl: mainImgUrl,
            spuType: nil,
            spuMold: nil,
            shopType: nil
        )
    }
}
