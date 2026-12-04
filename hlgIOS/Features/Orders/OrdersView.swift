import SwiftUI

struct OrdersView: View {
    private let startsUnpaid: Bool

    private enum Filter: Int, CaseIterable {
        case all = 0
        case unpaid = 1
        case paid = 2
        case consignment = 3
        case done = 5

        var title: String {
            switch self {
            case .all: return "全部"
            case .unpaid: return "待付款"
            case .paid: return "待发货"
            case .consignment: return "待收货"
            case .done: return "已完成"
            }
        }
    }

    @State private var filter: Filter = .all
    @State private var orders: [OrderListItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var payTarget: OrderListItem?
    @State private var showsLogin = false
    @State private var autoCancelDeadlines: [Int: Date] = [:]
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.scenePhase) private var scenePhase

    init(startsUnpaid: Bool = false) {
        self.startsUnpaid = startsUnpaid
        _filter = State(initialValue: startsUnpaid ? .unpaid : .all)
    }

    var body: some View {
        Group {
            if !session.isLoggedIn {
                EmptyStateView(
                    icon: "person.crop.circle.badge.exclamationmark",
                    title: "登录后查看订单",
                    message: "订单与物流状态保存在账号下。",
                    actionTitle: "去登录",
                    action: { showsLogin = true }
                )
            } else {
                VStack(spacing: 0) {
                    segments
                    if startsUnpaid {
                        pendingNotice
                    }
                    Rectangle().fill(Theme.line).frame(height: 1)
                    content
                }
            }
        }
        .background(Theme.canvas)
        .navigationTitle("我的订单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task(id: filter) { await load() }
        .task(id: autoCancelTaskID) {
            await waitForAutomaticCancellation()
        }
        .refreshable { await load() }
        .sheet(item: $payTarget, onDismiss: {
            Task { await load() }
        }) { order in
            PaymentView(
                orderIds: "\(order.orderId ?? 0)",
                amount: order.totalYuan,
                onPaymentResult: { succeeded in
                    if succeeded {
                        filter = .all
                    }
                }
            )
        }
        .navigationDestination(isPresented: $showsLogin) {
            LoginView().environmentObject(session)
        }
        .onChange(of: session.isLoggedIn) { _, loggedIn in
            if loggedIn { Task { await load() } }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active,
                  let deadline = nextAutoCancelDeadline,
                  OrderDeadline.isExpired(deadline) else { return }
            Task { await load() }
        }
    }

    private var pendingNotice: some View {
        HStack(spacing: 10) {
            Image(systemName: "clock.badge.exclamationmark")
                .foregroundStyle(Theme.accent)
            Text("订单创建后请在倒计时结束前完成支付，超时后系统会自动取消。")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("返回首页") {
                router.returnHome(resetNavigation: true)
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.accent.opacity(0.07))
    }

    private var segments: some View {
        HStack(spacing: 6) {
            ForEach(Filter.allCases, id: \.rawValue) { item in
                Button {
                    filter = item
                } label: {
                    Text(item.title)
                        .font(.system(size: 13, weight: filter == item ? .medium : .regular))
                        .foregroundStyle(filter == item ? Color.white : Theme.ink2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(filter == item ? Theme.ink : Color(white: 0.95))
                        .clipShape(Capsule())
                }
                .buttonStyle(AppPressableButtonStyle())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white)
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && orders.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage, orders.isEmpty {
            EmptyStateView(
                icon: "wifi.exclamationmark",
                title: "订单加载失败",
                message: errorMessage,
                actionTitle: "重试",
                action: { Task { await load() } }
            )
        } else if orders.isEmpty {
            EmptyStateView(
                icon: "shippingbox",
                title: "这里还没有订单",
                message: "下单后可以在这里查看订单状态。"
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(orders) { order in
                        card(order)
                    }
                }
                .padding(16)
            }
        }
    }

    @ViewBuilder
    private func card(_ order: OrderListItem) -> some View {
        if order.status == 1,
           let orderId = order.orderId,
           let deadline = autoCancelDeadlines[orderId] {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                cardContent(order, now: context.date, deadline: deadline)
            }
        } else {
            cardContent(order, now: .now, deadline: nil)
        }
    }

    private func cardContent(
        _ order: OrderListItem,
        now: Date,
        deadline: Date?
    ) -> some View {
        let isExpired = deadline.map { OrderDeadline.isExpired($0, now: now) } ?? false

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("订单号 \(order.orderId ?? 0)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.ink2)
                Spacer()
                Text(isExpired ? "已超时" : order.statusText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(order.status == 1 ? Theme.accent : Theme.ink2)
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .background((order.status == 1 ? Theme.accent : Theme.ink2).opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            if let deadline {
                if let remaining = OrderDeadline.remainingText(
                    until: deadline,
                    now: now
                ) {
                    Label("剩余支付时间 \(remaining)", systemImage: "clock.fill")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.accent)
                } else {
                    Label(
                        "支付时间已到，正在同步取消状态",
                        systemImage: "clock.badge.exclamationmark"
                    )
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Theme.ink2)
                }
            }

            HStack(spacing: 8) {
                ForEach((order.orderItems ?? []).prefix(3)) { item in
                    Color(white: 0.96)
                        .frame(width: 62, height: 62)
                        .overlay { RemoteImage(path: item.pic) }
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("¥" + String(format: "%.2f", order.totalYuan))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("共 \(order.itemCount) 件")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.ink3)
                }
            }

            HStack(spacing: 10) {
                Spacer()
                NavigationLink {
                    OrderDetailView(orderId: order.orderId ?? 0)
                } label: {
                    Text("订单详情")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Theme.ink2)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .overlay(Capsule().stroke(Color(white: 0.88), lineWidth: 1))
                }
                .buttonStyle(AppPressableButtonStyle())

                if order.status == 1, !isExpired {
                    Button {
                        payTarget = order
                    } label: {
                        Text("去支付")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .frame(height: 44)
                            .background(Theme.accent)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }
            }
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var nextAutoCancelDeadline: Date? {
        orders
            .filter { $0.status == 1 }
            .compactMap { order in
                order.orderId.flatMap { autoCancelDeadlines[$0] }
            }
            .min()
    }

    private var autoCancelTaskID: String {
        guard let deadline = nextAutoCancelDeadline else { return "inactive" }
        return String(deadline.timeIntervalSince1970)
    }

    private func waitForAutomaticCancellation() async {
        guard let deadline = nextAutoCancelDeadline else { return }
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
        guard session.isLoggedIn else { return }
        isLoading = true
        errorMessage = nil
        do {
            var query = [
                "status": "",
                "pageNum": "1",
                "pageSize": "20",
                "spuName": ""
            ]
            if filter != .all {
                query["status"] = "\(filter.rawValue)"
            }
            let response: OrderListResponse = try await APIClient.shared.get(
                "/mall_order/my_order/search_order",
                query: query
            )
            orders = response.list
            let pendingOrderIDs = Set(
                response.list
                    .filter { $0.status == 1 }
                    .compactMap(\.orderId)
            )
            autoCancelDeadlines = autoCancelDeadlines.filter {
                pendingOrderIDs.contains($0.key)
            }
            await loadAutoCancelDeadlines(for: response.list)
            isLoading = false
        } catch {
            if error is CancellationError {
                return
            }
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func loadAutoCancelDeadlines(for orders: [OrderListItem]) async {
        var deadlines: [Int: Date] = [:]
        for order in orders where order.status == 1 {
            guard !Task.isCancelled, let orderId = order.orderId else { return }
            guard let detail = try? await MallAPI.orderDetail(orderId: orderId),
                  let deadline = detail.autoCancelDate else { continue }
            deadlines[orderId] = deadline
        }
        guard !Task.isCancelled else { return }
        autoCancelDeadlines = deadlines
    }
}
