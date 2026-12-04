import SwiftUI

struct CategoryView: View {
    @StateObject private var viewModel = CatalogViewModel()
    @State private var failedImageProductIDs: Set<Int> = []

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    private var visibleProducts: [Spu] {
        viewModel.products.filter { !failedImageProductIDs.contains($0.spuId) }
    }

    private var visibleProductTotal: Int {
        max(viewModel.total - failedImageProductIDs.count, visibleProducts.count)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                Rectangle().fill(Theme.line).frame(height: 1)
                HStack(alignment: .top, spacing: 0) {
                    categoryRail
                    Rectangle().fill(Theme.line).frame(width: 1)
                    productPane
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .background(Theme.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Spu.self) { spu in
                ProductDetailView(spu: spu)
            }
        }
        .task { await viewModel.start() }
        .onChange(of: viewModel.selectedCategoryId) {
            failedImageProductIDs.removeAll()
        }
    }

    private var header: some View {
        HStack {
            Text("分类")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(viewModel.total > 0 ? "共 \(visibleProductTotal) 件" : "")
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink3)
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background(Color.white)
    }

    private var categoryRail: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(viewModel.categories) { category in
                    let selected = category.categoryId == viewModel.selectedCategoryId
                    Button {
                        Task { await viewModel.select(categoryId: category.categoryId) }
                    } label: {
                        HStack {
                            Text(category.name)
                                .font(.system(size: 13.5, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Theme.accent : Theme.ink2)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 50)
                        .background(selected ? Color.white : Color.clear)
                        .overlay(alignment: .leading) {
                            if selected {
                                Rectangle()
                                    .fill(Theme.accent)
                                    .frame(width: 3, height: 18)
                            }
                        }
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }
            }
        }
        .frame(width: 92)
        .frame(maxHeight: .infinity)
        .background(Color(white: 0.97))
    }

    @ViewBuilder
    private var productPane: some View {
        if viewModel.isLoading && viewModel.products.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = viewModel.errorMessage, visibleProducts.isEmpty {
            EmptyStateView(
                icon: "wifi.exclamationmark",
                title: "分类商品加载失败",
                message: error,
                actionTitle: "重试",
                action: { Task { await viewModel.retry() } }
            )
        } else if visibleProducts.isEmpty {
            EmptyStateView(
                icon: "shippingbox",
                title: "暂无商品",
                message: "换一个分类看看。"
            )
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(visibleProducts) { spu in
                        NavigationLink(value: spu) {
                            ProductCard(
                                spu: spu,
                                onImageFailure: {
                                    failedImageProductIDs.insert(spu.spuId)
                                }
                            )
                        }
                        .buttonStyle(AppPressableButtonStyle())
                        .contentShape(Rectangle())
                    }

                    paginationFooter
                        .gridCellColumns(2)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var paginationFooter: some View {
        if viewModel.loadMoreErrorMessage != nil {
            Button {
                Task { await viewModel.retryLoadingMore() }
            } label: {
                VStack(spacing: 5) {
                    Text("加载更多失败")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.ink3)
                    Text("点击重试")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.accent)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            .buttonStyle(AppPressableButtonStyle())
        } else if viewModel.isLoadingMore {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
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
                .padding(.vertical, 18)
        }
    }
}

#Preview {
    CategoryView()
}
