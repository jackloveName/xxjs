import SwiftUI

struct RefundListView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [RefundItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if !session.isLoggedIn {
                EmptyStateView(
                    icon: "arrow.uturn.backward",
                    title: "登录后查看售后",
                    message: "退款与售后进度保存在账号下。"
                )
            } else if isLoading && items.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, items.isEmpty {
                EmptyStateView(
                    icon: "wifi.exclamationmark",
                    title: "售后记录加载失败",
                    message: errorMessage,
                    actionTitle: "重试",
                    action: { Task { await load() } }
                )
            } else if items.isEmpty {
                EmptyStateView(
                    icon: "arrow.uturn.backward",
                    title: "还没有售后记录",
                    message: "在订单详情里可以对商品申请退款或退货。"
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(items) { item in
                            NavigationLink {
                                RefundDetailView(refundId: item.refundId ?? 0)
                            } label: {
                                card(item)
                            }
                            .buttonStyle(AppPressableButtonStyle())
                        }
                    }
                    .padding(16)
                }
            }
        }
        .background(Theme.canvas)
        .navigationTitle("退款 / 售后")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { if session.isLoggedIn { await load() } }
    }

    private func card(_ item: RefundItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("退款单 \(item.refundId ?? 0)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.ink2)
                Spacer()
                Text(item.statusText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .background(Theme.accent.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            HStack(spacing: 8) {
                ForEach(Array((item.orderItems ?? []).prefix(3))) { product in
                    Color(white: 0.96)
                        .frame(width: 58, height: 58)
                        .overlay { RemoteImage(path: product.pic) }
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                Spacer()
                Text("共 \(item.refundCount ?? 0) 件")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            items = try await MallAPI.refunds().list
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
