import SwiftUI

struct RefundDetailView: View {
    let refundId: Int

    @State private var detail: RefundDetail?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showsCancel = false

    var body: some View {
        Group {
            if isLoading && detail == nil {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, detail == nil {
                EmptyStateView(
                    icon: "wifi.exclamationmark",
                    title: "售后详情加载失败",
                    message: errorMessage,
                    actionTitle: "重试",
                    action: { Task { await load() } }
                )
            } else if let detail {
                content(detail)
            }
        }
        .background(Theme.canvas)
        .navigationTitle("售后详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { await load() }
        .alert("撤销申请", isPresented: $showsCancel) {
            Button("再想想", role: .cancel) {}
            Button("确定撤销", role: .destructive) {
                Task { await cancel() }
            }
        } message: {
            Text("撤销后本次售后申请将关闭。")
        }
    }

    private func content(_ detail: RefundDetail) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(detail.statusText)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("退款单号 \(detail.refundId ?? refundId) · 订单 \(detail.orderId ?? 0)")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(spacing: 0) {
                    ForEach(detail.orderItems ?? []) { item in
                        HStack(spacing: 12) {
                            Color(white: 0.96)
                                .frame(width: 58, height: 58)
                                .overlay { RemoteImage(path: item.pic) }
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.spuName ?? "商品")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(2)
                                Text(item.specText + " × \(item.count ?? 0)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(Theme.ink3)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 8)
                    }
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(spacing: 8) {
                    infoRow("退款金额", "¥" + String(format: "%.2f", detail.amountYuan))
                    infoRow("售后类型", detail.applyType == 2 ? "退货退款" : "仅退款")
                    infoRow("是否收到货", detail.isReceived?.value == true ? "已收到" : "未收到")
                    if let mobile = detail.buyerMobile, !mobile.isEmpty {
                        infoRow("联系电话", mobile)
                    }
                }
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                if let desc = detail.buyerDesc, !desc.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("退款说明")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.ink2)
                        Text(desc)
                            .font(.system(size: 13.5))
                            .lineSpacing(4)
                            .foregroundStyle(Theme.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if detail.canCancel {
                    Button {
                        showsCancel = true
                    } label: {
                        Text("撤销申请")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.ink2)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Color(white: 0.95))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(AppPressableButtonStyle())
                    .padding(.top, 4)
                }
            }
            .padding(16)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 13)).foregroundStyle(Theme.ink2)
            Spacer()
            Text(value).font(.system(size: 13)).foregroundStyle(Theme.ink)
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            detail = try await MallAPI.refundDetail(refundId: refundId)
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func cancel() async {
        do {
            try await MallAPI.cancelRefund(refundId: refundId)
            await load()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
