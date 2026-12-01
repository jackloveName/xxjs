import SwiftUI

struct CatalogView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var borrow: BorrowStore
    @EnvironmentObject private var router: AppRouter
    @StateObject private var viewModel = CatalogViewModel()
    @State private var showsSearch = false
    @State private var failedProductImageIDs: Set<Int> = []
    @State private var failedHeroImageIDs: Set<Int> = []
    @State private var heroScrollID: Int?
    @State private var showsBackToTop = false
    @State private var showsBorrowAgreement = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var visibleProducts: [Spu] {
        viewModel.products.filter { !failedProductImageIDs.contains($0.spuId) }
    }

    private var visibleHeroProducts: [Spu] {
        viewModel.heroProducts.filter { !failedHeroImageIDs.contains($0.spuId) }
    }

    private var visibleProductTotal: Int {
        max(viewModel.total - failedProductImageIDs.count, visibleProducts.count)
    }

    private var showsBorrowFeature: Bool {
        session.isBorrowEnabled
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        header
                        if showsBorrowFeature {
                            if let moduleCopy = borrow.moduleCopy {
                                BorrowFeatureCard(
                                    quotaAmount: borrow.quotaAmount,
                                    isVerificationLoading: borrow.isLoading,
                                    moduleCopy: moduleCopy
                                ) {
                                    showsBorrowAgreement = true
                                }
                            } else {
                                borrowPlaceholder
                            }
                        } else {
                            banner
                        }
                        categoryBar
                        sectionHeader
                        content
                    }
                    .id("catalog-top")
                    .padding(.bottom, 20)
                }
                .background(Theme.canvas)
                .scrollIndicators(.hidden)
                .refreshable {
                    await session.refreshProfile()
                    async let products: Void = viewModel.loadProducts(reset: true)
                    async let verification: Void = borrow.refresh(profile: session.profile)
                    _ = await (products, verification)
                }
                .overlay(alignment: .bottomTrailing) {
                    if showsBackToTop {
                        Button {
                            showsBackToTop = false
                            withAnimation(.easeInOut(duration: 0.35)) {
                                proxy.scrollTo("catalog-top", anchor: .top)
                            }
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 46, height: 46)
                                .background(.regularMaterial)
                                .clipShape(Circle())
                                .overlay {
                                    Circle()
                                        .stroke(Theme.line, lineWidth: 1)
                                }
                                .shadow(
                                    color: .black.opacity(0.14),
                                    radius: 12,
                                    y: 5
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("回到顶部")
                        .padding(.trailing, 18)
                        .padding(.bottom, 20)
                        .transition(
                            .scale(scale: 0.85)
                                .combined(with: .opacity)
                        )
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Spu.self) { spu in
                ProductDetailView(spu: spu)
            }
            .navigationDestination(isPresented: $showsBorrowAgreement) {
                BorrowAgreementView()
            }
        }
        .id(router.homeNavigationID)
        .task { await viewModel.start() }
        .onAppear {
            heroScrollID = nil
            viewModel.shuffleForEntry()
        }
        .onChange(of: viewModel.selectedCategoryId) {
            failedProductImageIDs.removeAll()
            failedHeroImageIDs.removeAll()
        }
        .sheet(isPresented: $showsSearch) {
            SearchView(primaryCategoryId: viewModel.selectedCategoryId ?? 0)
        }
    }

    // MARK: - 顶部

    private var borrowPlaceholder: some View {
        ProgressView()
            .tint(Theme.accent)
            .frame(maxWidth: .infinity)
            .frame(height: 180)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
    }

    private var header: some View {
        HStack(alignment: .center) {
            HStack(spacing: 9) {
                Image("BrandLogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text(AppBrand.name)
                    .font(.system(size: 16, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.ink)
            }

            Spacer()

            Button {
                showsSearch = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(Color.white)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Theme.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索商品")
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    // MARK: - 头图

    private var banner: some View {
        Group {
            if visibleHeroProducts.isEmpty {
                heroPlaceholder
            } else {
                GeometryReader { proxy in
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 0) {
                            ForEach(visibleHeroProducts) { product in
                                NavigationLink(value: product) {
                                    heroPage(product, width: proxy.size.width)
                                }
                                .buttonStyle(.plain)
                                .id(product.spuId)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $heroScrollID)
                    .scrollIndicators(.hidden)
                }
            }
        }
        .frame(height: 200)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .task(id: visibleHeroProducts.map(\.spuId)) {
            await runHeroCarousel()
        }
    }

    private func heroPage(_ product: Spu, width: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            Color(white: 0.94)
                .overlay {
                    RemoteImage(
                        path: product.mainImgUrl,
                        onFailure: {
                            failedHeroImageIDs.insert(product.spuId)
                            failedProductImageIDs.insert(product.spuId)
                        }
                    )
                }

            LinearGradient(
                colors: [.black.opacity(0.02), .black.opacity(0.74)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 6) {
                if let point = product.sellingPoint, !point.isEmpty {
                    Text(point)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                }
                Text(product.spuName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 1)

                HStack {
                    Text("查看商品")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                    Spacer()
                    if let index = visibleHeroProducts.firstIndex(where: { $0.spuId == product.spuId }) {
                        Text("\(index + 1) / \(visibleHeroProducts.count)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
                .foregroundStyle(.white)
            }
            .padding(18)
        }
        .frame(width: width, height: 200)
        .clipped()
        .contentShape(Rectangle())
    }

    private var heroPlaceholder: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [
                    Color(red: 0.86, green: 0.74, blue: 0.62),
                    Color(red: 0.55, green: 0.42, blue: 0.32)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(alignment: .leading, spacing: 6) {
                Text("线上臻选 · 线下悦享")
                    .font(.system(size: 17, weight: .semibold))
                Text(viewModel.isHeroLoading ? "正在加载精选商品" : "精选商品")
                    .font(.system(size: 12))
                    .opacity(0.82)
            }
            .foregroundStyle(.white)
            .padding(18)
        }
    }

    private func runHeroCarousel() async {
        let productIDs = visibleHeroProducts.map(\.spuId)
        guard productIDs.count > 1 else {
            heroScrollID = productIDs.first
            return
        }
        if heroScrollID == nil || !productIDs.contains(heroScrollID!) {
            heroScrollID = productIDs[0]
        }

        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(4))
            } catch {
                return
            }
            let currentIDs = visibleHeroProducts.map(\.spuId)
            guard currentIDs.count > 1 else { continue }
            let currentIndex = heroScrollID
                .flatMap { currentIDs.firstIndex(of: $0) } ?? 0
            let nextID = currentIDs[(currentIndex + 1) % currentIDs.count]
            withAnimation(.easeInOut(duration: 0.45)) {
                heroScrollID = nextID
            }
        }
    }

    // MARK: - 分类

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if viewModel.categories.isEmpty && viewModel.isLoading {
                    ForEach(0..<5, id: \.self) { _ in
                        Capsule().fill(Color(white: 0.93)).frame(width: 66, height: 32)
                    }
                } else {
                    ForEach(viewModel.categories) { category in
                        let selected = category.categoryId == viewModel.selectedCategoryId
                        Button {
                            Task { await viewModel.select(categoryId: category.categoryId) }
                        } label: {
                            Text(category.name)
                                .font(.system(size: 13.5, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Color.white : Theme.ink2)
                                .lineLimit(1)
                                .padding(.horizontal, 14)
                                .frame(height: 32)
                                .background(selected ? Theme.accent : Color.white)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule().stroke(selected ? Color.clear : Theme.line, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
    }

    private var sectionHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("臻选臻品")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(viewModel.total > 0 ? "共 \(visibleProductTotal) 件" : "")
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink3)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    // MARK: - 商品流

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.products.isEmpty {
            skeletonGrid
        } else if let error = viewModel.errorMessage, viewModel.products.isEmpty {
            errorCard(error)
        } else if visibleProducts.isEmpty {
            EmptyStateView(
                icon: "shippingbox",
                title: "这个分类还没有商品",
                message: "换一个分类看看，或下拉刷新。"
            )
            .frame(height: 300)
        } else {
            LazyVGrid(columns: columns, spacing: 18) {
                ForEach(Array(visibleProducts.enumerated()), id: \.element.id) { index, spu in
                    NavigationLink(value: spu) {
                        ProductCard(
                            spu: spu,
                            onImageFailure: {
                                failedProductImageIDs.insert(spu.spuId)
                                failedHeroImageIDs.insert(spu.spuId)
                            }
                        )
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        if index >= 6 {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showsBackToTop = true
                            }
                        } else if index == 0 {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showsBackToTop = false
                            }
                        }
                    }
                }

                paginationFooter
                    .gridCellColumns(2)
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private var paginationFooter: some View {
        if let error = viewModel.loadMoreErrorMessage {
            VStack(spacing: 8) {
                Text("加载更多失败")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink2)
                Button {
                    Task { await viewModel.retryLoadingMore() }
                } label: {
                    Text("重试")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 22)
                        .frame(height: 36)
                        .overlay(Capsule().stroke(Theme.accent, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        } else if viewModel.isLoadingMore {
            HStack(spacing: 8) {
                ProgressView()
                Text("正在加载更多")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink3)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
        } else if viewModel.hasMoreProducts {
            Color.clear
                .frame(height: 1)
                .onAppear {
                    Task { await viewModel.loadNextPage() }
                }
        } else if !viewModel.products.isEmpty {
            Text("已经到底了")
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink3)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
        }
    }

    private var skeletonGrid: some View {
        LazyVGrid(columns: columns, spacing: 18) {
            ForEach(0..<6, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(white: 0.94))
                        .aspectRatio(1, contentMode: .fit)
                    RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.94)).frame(height: 12)
                    RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.96)).frame(width: 90, height: 10)
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func errorCard(_ message: String) -> some View {
        VStack(spacing: 10) {
            Text("没有加载出来")
                .font(.system(size: 15, weight: .semibold))
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center)
            Button {
                Task { await viewModel.retry() }
            } label: {
                Text("重试")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 24)
                    .frame(height: 38)
                    .overlay(Capsule().stroke(Theme.accent, lineWidth: 1))
            }
            .padding(.top, 4)
        }
        .padding(30)
        .frame(maxWidth: .infinity)
    }
}

struct ProductCard: View {
    let spu: Spu
    var onImageFailure: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Color(white: 0.96)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    RemoteImage(path: spu.mainImgUrl, onFailure: onImageFailure)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if !spu.isAvailableForPurchase {
                        Text("已售罄")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .frame(height: 22)
                            .background(Color.black.opacity(0.58))
                            .clipShape(Capsule())
                            .padding(8)
                    }
                }

            Text(spu.spuName)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let point = spu.sellingPoint, !point.isEmpty {
                Text(point)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
            }

            if AppConfig.showsPrice, let price = spu.priceYuan {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("¥").font(.system(size: 11, weight: .semibold))
                    Text(String(format: "%.2f", price)).font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(spu.isAvailableForPurchase ? 1 : 0.58)
    }
}

#Preview {
    CatalogView()
        .environmentObject(SessionStore())
        .environmentObject(BorrowStore())
        .environmentObject(AppRouter())
}
