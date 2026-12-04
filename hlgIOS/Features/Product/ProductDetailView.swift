import SwiftUI

struct ProductDetailView: View {
    let spu: Spu

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var cart: CartStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var serviceConfig: CustomerServiceConfigStore
    @EnvironmentObject private var router: AppRouter
    @StateObject private var viewModel: ProductDetailViewModel
    @State private var pickerMode: SkuPickerMode?
    @State private var toastText: String?
    @State private var showsServiceAlert = false
    @State private var showsLogin = false
    @State private var showsService = false
    @State private var isFavorite = false
    @State private var failedRecommendationIDs: Set<Int> = []

    init(spu: Spu) {
        self.spu = spu
        _viewModel = StateObject(
            wrappedValue: ProductDetailViewModel(spuId: spu.spuId, fallback: spu)
        )
    }

    private var galleryURLs: [URL] {
        if let urls = viewModel.detail?.galleryURLs, !urls.isEmpty {
            return urls
        }
        return [APIConfig.imageURL(spu.mainImgUrl)].compactMap { $0 }
    }

    private var visibleRecommendations: [Spu] {
        viewModel.recommendations.filter { !failedRecommendationIDs.contains($0.spuId) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                gallery
                priceBlock
                serviceRow
                optionRows
                detailSection
                recommendationSection
                Color.clear.frame(height: 12)
            }
        }
        .background(Theme.canvas)
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task {
            await viewModel.load()
            await loadFavorite()
        }
        .onChange(of: viewModel.recommendations) {
            failedRecommendationIDs.removeAll()
        }
        .sheet(item: $pickerMode) { mode in
            if let detail = viewModel.detail {
                SkuSelectorSheet(detail: detail, mode: mode) { spuId, skuId, count in
                    Task {
                        do {
                            try await cart.add(spuId: spuId, skuId: skuId, count: count)
                            if mode == .buyNow {
                                router.select(.cart)
                            } else {
                                showToast("已加入购物车")
                            }
                        } catch {
                            showToast((error as? LocalizedError)?.errorDescription ?? "加入购物车失败")
                        }
                    }
                }
            }
        }
        .navigationDestination(isPresented: $showsLogin) {
            LoginView().environmentObject(session)
        }
        .sheet(isPresented: $showsService) {
            if let serviceURL = serviceConfig.serviceURL {
                NavigationStack {
                    CustomerServiceWebView(url: serviceURL)
                }
            }
        }
        .overlay(alignment: .bottom) { toastView }
        .alert("客服", isPresented: $showsServiceAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("客服会话接口待接入。")
        }
    }

    // MARK: - 相册

    private var gallery: some View {
        TabView {
            ForEach(Array(galleryURLs.enumerated()), id: \.offset) { _, url in
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fill)
                    default:
                        ZStack {
                            Color(white: 0.95)
                            ProgressView()
                        }
                    }
                }
                .clipped()
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .frame(height: 360)
        .background(Color(white: 0.95))
        .overlay(alignment: .topLeading) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .buttonStyle(AppPressableButtonStyle())
            .padding(.leading, 14)
            .padding(.top, 10)
            .accessibilityLabel("返回")
        }
    }

    // MARK: - 价格与标题

    private var priceBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if AppConfig.showsPrice, let price = viewModel.priceYuan {
                    Text("¥")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text(String(format: "%.2f", price))
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    if let market = viewModel.detail?.marketPriceYuan,
                       viewModel.detail?.hasDiscount == true {
                        Text("¥" + String(format: "%.2f", market))
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.ink3)
                            .strikethrough()
                    }
                }
                Spacer()
                let sold = viewModel.detail?.saleNum ?? spu.saleNum ?? 0
                let stock = viewModel.detail?.stockText ?? "—"
                let stockSummary = stock == "缺货"
                    ? "暂时缺货"
                    : (stock == "有货" ? "有货" : "库存 \(stock)")
                Text("已售 \(sold) · \(stockSummary)")
                    .font(.system(size: 12))
                    .foregroundStyle(stock == "缺货" ? Theme.accent : Theme.ink3)
            }

            Text(viewModel.title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)

            if let point = viewModel.sellingPoint, !point.isEmpty {
                Text(point)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.ink2)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
    }

    private var serviceRow: some View {
        HStack(spacing: 18) {
            serviceItem("正品保障", "checkmark.seal")
            serviceItem("极速发货", "shippingbox")
            serviceItem("售后无忧", "arrow.uturn.backward")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1).padding(.horizontal, 20)
        }
        .padding(.bottom, 10)
    }

    private func serviceItem(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .light))
                .foregroundStyle(Theme.accent)
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink2)
        }
    }

    // MARK: - 规格 / 配送 / 店铺

    private var optionRows: some View {
        VStack(spacing: 0) {
            Button {
                openPicker(.cart)
            } label: {
                optionRow(
                    title: "选择",
                    value: selectedSpecText,
                    showsChevron: true
                )
            }
            .buttonStyle(AppPressableButtonStyle())

            Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 18)

            optionRow(
                title: "配送",
                value: viewModel.detail?.delivery?.titles.first ?? "快递配送",
                showsChevron: false
            )
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private var selectedSpecText: String {
        guard let first = viewModel.detail?.skus?.first else { return "请选择规格" }
        let pairs = first.propertyPairs.map { "\($0.0)：\($0.1)" }
        return pairs.isEmpty ? (first.skuName ?? "默认规格") : pairs.joined(separator: " · ")
    }

    private func optionRow(title: String, value: String, showsChevron: Bool) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(Theme.ink2)
                .frame(width: 40, alignment: .leading)
            Text(value)
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            Spacer()
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(white: 0.8))
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
    }

    // MARK: - 图文详情

    @ViewBuilder
    private var detailSection: some View {
        let detail = viewModel.detail
        let images = detail?.detailImageURLs ?? []
        let text = detail?.detailPlainText ?? ""

        if !images.isEmpty || !text.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("商品详情")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)

                if !text.isEmpty {
                    Text(text)
                        .font(.system(size: 14))
                        .lineSpacing(6)
                        .foregroundStyle(Theme.ink2)
                        .padding(.horizontal, 18)
                        .padding(.bottom, 12)
                }

                ForEach(Array(images.enumerated()), id: \.offset) { _, url in
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().aspectRatio(contentMode: .fit)
                        default:
                            Color(white: 0.96).frame(height: 180)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
        }
    }

    // MARK: - 推荐

    @ViewBuilder
    private var recommendationSection: some View {
        if !visibleRecommendations.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("同类推荐")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(visibleRecommendations) { item in
                            NavigationLink(value: item) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Color(white: 0.96)
                                        .frame(width: 124, height: 124)
                                        .overlay {
                                            RemoteImage(
                                                path: item.mainImgUrl,
                                                onFailure: {
                                                    failedRecommendationIDs.insert(item.spuId)
                                                }
                                            )
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    Text(item.spuName)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(2)
                                        .frame(width: 124, alignment: .leading)
                                    if AppConfig.showsPrice, let price = item.priceYuan {
                                        Text("¥" + String(format: "%.2f", price))
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                            }
                            .buttonStyle(AppPressableButtonStyle())
                        }
                    }
                    .padding(.horizontal, 18)
                }
            }
            .padding(.top, 16)
        }
    }

    // MARK: - 底部栏

    private var bottomBar: some View {
        HStack(spacing: 10) {
            if serviceConfig.serviceURL != nil {
                iconButton("message", "客服") { showsService = true }
            }
            iconButton(isFavorite ? "heart.fill" : "heart", "收藏") {
                toggleFavorite()
            }

            Button {
                openPicker(.cart)
            } label: {
                Text(isSoldOut ? "暂时缺货" : "加入购物车")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(isSoldOut ? Theme.ink3 : Theme.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(isSoldOut ? Color(white: 0.92) : Theme.accent.opacity(0.10))
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
            .disabled(isSoldOut)

            Button {
                openPicker(.buyNow)
            } label: {
                Text(isSoldOut ? "暂时缺货" : "立即购买")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(isSoldOut ? Theme.ink3 : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(isSoldOut ? Color(white: 0.92) : Theme.accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
            .disabled(isSoldOut)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    private func iconButton(_ systemName: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemName)
                    .font(.system(size: 19, weight: .light))
                Text(title)
                    .font(.system(size: 10))
            }
            .foregroundStyle(Theme.ink2)
            .frame(width: 44)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableButtonStyle())
    }

    @ViewBuilder
    private var toastView: some View {
        if let toastText {
            Text(toastText)
                .font(.system(size: 13.5))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .background(Color.black.opacity(0.86))
                .clipShape(Capsule())
                .padding(.bottom, 12)
                .transition(.opacity)
        }
    }

    // MARK: - 行为

    private var isSoldOut: Bool {
        guard let detail = viewModel.detail else { return false }
        return !detail.hasAvailableSku
    }

    private func openPicker(_ mode: SkuPickerMode) {
        guard APIConfig.token?.isEmpty == false else {
            showsLogin = true
            return
        }
        guard viewModel.detail != nil else {
            showToast("详情还在加载")
            return
        }
        if let detail = viewModel.detail, !detail.hasAvailableSku {
            showToast("该商品暂时缺货")
            return
        }
        pickerMode = mode
    }

    private func loadFavorite() async {
        guard APIConfig.token?.isEmpty == false else { return }
        isFavorite = (try? await MallAPI.isCollected(spuId: spu.spuId)) ?? false
    }

    private func toggleFavorite() {
        guard APIConfig.token?.isEmpty == false else {
            showsLogin = true
            return
        }
        Task {
            do {
                if isFavorite {
                    try await MallAPI.uncollect(spuId: spu.spuId)
                    isFavorite = false
                    showToast("已取消收藏")
                } else {
                    let result = try await MallAPI.toggleCollection(spuId: spu.spuId)
                    isFavorite = result
                    showToast(result ? "已收藏" : "收藏失败")
                }
            } catch {
                showToast((error as? LocalizedError)?.errorDescription ?? "操作失败")
            }
        }
    }

    private func showToast(_ text: String) {
        withAnimation { toastText = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation { toastText = nil }
        }
    }
}
