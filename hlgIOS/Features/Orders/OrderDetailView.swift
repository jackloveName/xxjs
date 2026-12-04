import SwiftUI

struct OrderDetailView: View {
    let orderId: Int

    @EnvironmentObject private var session: SessionStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var detail: OrderDetail?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var showsPayment = false
    @State private var showsActionDialog = false
    @State private var action: Action = .cancel
    @State private var refundItem: OrderDetailItem?

    enum Action {
        case cancel
        case receipt

        var title: String {
            switch self {
            case .cancel: return "取消订单"
            case .receipt: return "确认收货"
            }
        }

        var message: String {
            switch self {
            case .cancel: return "确定要取消这笔订单吗？取消后不可恢复。"
            case .receipt: return "请确认已收到商品，确认后订单将完成。"
            }
        }
    }

    var body: some View {
        Group {
            if isLoading && detail == nil {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, detail == nil {
                EmptyStateView(
                    icon: "wifi.exclamationmark",
                    title: "订单加载失败",
                    message: errorMessage,
                    actionTitle: "重试",
                    action: { Task { await load() } }
                )
            } else if let detail {
                content(detail)
            } else {
                EmptyStateView(
                    icon: "doc.text.magnifyingglass",
                    title: "订单详情暂不可用",
                    message: "请稍后重试。",
                    actionTitle: "重试",
                    action: { Task { await load() } }
                )
            }
        }
        .background(Theme.canvas)
        .navigationTitle("订单详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { await load() }
        .task(id: autoCancelTaskID) {
            await waitForAutomaticCancellation()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active,
                  detail?.status == 1,
                  let deadline = detail?.autoCancelDate,
                  OrderDeadline.isExpired(deadline) else { return }
            Task { await load() }
        }
        .sheet(isPresented: $showsPayment, onDismiss: {
            Task { await load() }
        }) {
            PaymentView(
                orderIds: "\(orderId)",
                amount: detail?.totalYuan ?? 0
            )
        }
        .sheet(item: $refundItem) { item in
            RefundApplyView(
                orderId: detail?.orderId ?? orderId,
                item: item,
                defaultMobile: detail?.orderAddr?.mobile ?? ""
            )
        }
        .alert(action.title, isPresented: $showsActionDialog) {
            Button("取消", role: .cancel) {}
            Button(action == .cancel ? "确定取消" : "确认收货", role: action == .cancel ? .destructive : nil) {
                Task { await perform(action) }
            }
        } message: {
            Text(action.message)
        }
    }

    private func content(_ detail: OrderDetail) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                statusCard(detail)
                if detail.deliveryType != 3, let addr = detail.orderAddr {
                    addressCard(addr)
                }
                itemsCard(detail)
                amountCard(detail)
                infoCard(detail)
                if detail.remarks?.isEmpty == false {
                    remarksCard(detail.remarks ?? "")
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            actionBar(detail)
        }
    }

    private func statusCard(_ detail: OrderDetail) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(detail.statusText)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("订单号 \(detail.orderId ?? orderId)")
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink2)
            if let time = detail.createTime {
                Text("下单时间 \(time)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
            }
            if detail.status == 1, let deadline = detail.autoCancelDate {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    if let remaining = OrderDeadline.remainingText(
                        until: deadline,
                        now: context.date
                    ) {
                        Label("剩余支付时间 \(remaining)", systemImage: "clock.fill")
                            .foregroundStyle(Theme.accent)
                    } else {
                        Label(
                            "支付时间已到，正在更新订单状态",
                            systemImage: "clock.badge.exclamationmark"
                        )
                        .foregroundStyle(Theme.ink2)
                    }
                }
                .font(.system(size: 13, weight: .medium))
                .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func addressCard(_ addr: OrderAddr) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(addr.consignee ?? "-")
                        .font(.system(size: 14, weight: .medium))
                    Text(addr.mobile ?? "")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.ink2)
                }
                Text(addr.full)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink2)
                    .lineSpacing(3)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func itemsCard(_ detail: OrderDetail) -> some View {
        VStack(spacing: 0) {
            ForEach(detail.orderItems ?? []) { item in
                HStack(spacing: 12) {
                    Color(white: 0.96)
                        .frame(width: 62, height: 62)
                        .overlay { RemoteImage(path: item.pic) }
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.spuName ?? "商品")
                            .font(.system(size: 13.5))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(2)
                        Text(item.specText + " × \(item.count ?? 0)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.ink3)
                        if detail.canRefund?.value == true, (item.refundStatus ?? 0) == 0 {
                            Button("申请售后") {
                                refundItem = item
                            }
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .padding(.top, 2)
                        }
                    }
                    Spacer()
                    if AppConfig.showsPrice {
                        Text("¥" + String(format: "%.2f", item.priceYuan * Double(item.count ?? 0)))
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(Theme.ink)
                    }
                }
                .padding(.vertical, 8)
                if item.id != detail.orderItems?.last?.id {
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func amountCard(_ detail: OrderDetail) -> some View {
        VStack(spacing: 8) {
            row("商品总额", "¥" + String(format: "%.2f", detail.goodsYuan))
            row("运费", detail.freightYuan == 0 ? "免运费" : "¥" + String(format: "%.2f", detail.freightYuan))
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack {
                Text("实付款").font(.system(size: 13.5)).foregroundStyle(Theme.ink)
                Spacer()
                Text("¥" + String(format: "%.2f", detail.totalYuan))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func infoCard(_ detail: OrderDetail) -> some View {
        VStack(spacing: 8) {
            row("配送方式", detail.deliveryType == 2 ? "到店自提" : "快递配送")
            row("支付方式", detail.payType == nil ? "未支付" : "支付宝")
            if let shop = detail.shopName, !shop.isEmpty {
                row("店铺", shop)
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func remarksCard(_ remarks: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("订单备注")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.ink2)
            Text(remarks)
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 13)).foregroundStyle(Theme.ink2)
            Spacer()
            Text(value).font(.system(size: 13)).foregroundStyle(Theme.ink)
        }
    }

    @ViewBuilder
    private func actionBar(_ detail: OrderDetail) -> some View {
        Group {
            if detail.status == 1, let deadline = detail.autoCancelDate {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    actionButtons(detail, now: context.date, deadline: deadline)
                }
            } else {
                actionButtons(detail, now: .now, deadline: nil)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    @ViewBuilder
    private func actionButtons(
        _ detail: OrderDetail,
        now: Date,
        deadline: Date?
    ) -> some View {
        let isExpired = deadline.map { OrderDeadline.isExpired($0, now: now) } ?? false

        HStack(spacing: 10) {
            if isExpired {
                Label(
                    "支付已超时，正在同步取消状态",
                    systemImage: "clock.badge.exclamationmark"
                )
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.ink2)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Color(white: 0.95))
                .clipShape(Capsule())
            } else {
                if detail.canCancel {
                    Button {
                        action = .cancel
                        showsActionDialog = true
                    } label: {
                        Text("取消订单")
                            .font(.system(size: 14.5))
                            .foregroundStyle(Theme.ink2)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color(white: 0.95))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }

                if detail.status == 1 {
                    Button {
                        showsPayment = true
                    } label: {
                        Text("去支付")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Theme.accent)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }

                if detail.canConfirmReceipt {
                    Button {
                        action = .receipt
                        showsActionDialog = true
                    } label: {
                        Text("确认收货")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Theme.accent)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }
            }
        }
    }

    private var autoCancelTaskID: String {
        guard detail?.status == 1, let time = detail?.autoCancelTime else {
            return "inactive"
        }
        return time
    }

    private func waitForAutomaticCancellation() async {
        guard detail?.status == 1, let deadline = detail?.autoCancelDate else {
            return
        }
        let delay = max(deadline.timeIntervalSinceNow, 0) + 0.5
        do {
            try await Task.sleep(for: .seconds(delay))
        } catch {
            return
        }
        guard !Task.isCancelled else { return }
        await load()
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            detail = try await MallAPI.orderDetail(orderId: orderId)
            isLoading = false
        } catch {
            if error is CancellationError {
                return
            }
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func perform(_ action: Action) async {
        do {
            switch action {
            case .cancel:
                try await MallAPI.cancelOrder(orderId: orderId)
            case .receipt:
                try await MallAPI.confirmReceipt(orderId: orderId)
            }
            await load()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
