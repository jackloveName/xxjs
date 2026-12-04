import SwiftUI

struct SearchView: View {
    let primaryCategoryId: Int

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [Spu] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var failedImageProductIDs: Set<Int> = []
    @FocusState private var isFocused: Bool

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var visibleResults: [Spu] {
        results.filter { !failedImageProductIDs.contains($0.spuId) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                Rectangle().fill(Theme.line).frame(height: 1)
                content
            }
            .background(Theme.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Spu.self) { spu in
                ProductDetailView(spu: spu)
            }
        }
        .task(id: query) { await search() }
        .onAppear { isFocused = true }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.ink3)
                TextField("搜索商品、工艺", text: $query)
                    .font(.system(size: 14.5))
                    .focused($isFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.ink3)
                            .appTouchTarget()
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }
            }
            .padding(.horizontal, 11)
            .frame(height: 44)
            .background(Color(white: 0.95))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Button("取消") { dismiss() }
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink2)
                .appTouchTarget()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.white)
    }

    @ViewBuilder
    private var content: some View {
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            VStack(spacing: 14) {
                Text("试试这些")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                FlowChips(items: ["耳机", "蓝牙", "礼盒", "家居", "文创"]) { value in
                    query = value
                }
                Spacer()
            }
            .padding(18)
        } else if isLoading && results.isEmpty {
            ProgressView().padding(.top, 60)
            Spacer()
        } else if let errorMessage {
            EmptyStateView(
                icon: "wifi.exclamationmark",
                title: "搜索失败",
                message: errorMessage
            )
        } else if visibleResults.isEmpty {
            EmptyStateView(
                icon: "magnifyingglass",
                title: "没有找到「\(query)」",
                message: "换个关键词试试，比如商品品类或工艺名称。"
            )
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(visibleResults) { spu in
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
                }
                .padding(16)
            }
        }
    }

    private func search() async {
        let keyword = query.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else {
            results = []
            failedImageProductIDs.removeAll()
            errorMessage = nil
            isLoading = false
            return
        }

        try? await Task.sleep(nanoseconds: 320_000_000)
        guard !Task.isCancelled else { return }

        isLoading = true
        errorMessage = nil
        do {
            let data = try await MallAPI.search(
                page: 1,
                pageSize: 20,
                primaryCategoryId: primaryCategoryId,
                keyword: keyword
            )
            results = ShopOrdering.inStockFirst(data.allSpus.shuffled())
            failedImageProductIDs.removeAll()
            isLoading = false
        } catch {
            if error is CancellationError {
                return
            }
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}

/// 简单的自动换行标签
struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button {
                    onTap(item)
                } label: {
                    Text(item)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.ink2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Color.white)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(AppPressableButtonStyle())
            }
        }
    }
}

#Preview {
    SearchView(primaryCategoryId: 2)
}
