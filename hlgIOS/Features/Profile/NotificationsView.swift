import SwiftUI

struct NotificationsView: View {
    @State private var items: [NotificationItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        content
            .background(Theme.canvas)
            .navigationTitle("消息通知")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
            .task { await load() }
            .refreshable { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && items.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage, items.isEmpty {
            EmptyStateView(
                icon: "wifi.exclamationmark",
                title: "消息加载失败",
                message: errorMessage,
                actionTitle: "重试",
                action: { Task { await load() } }
            )
        } else if items.isEmpty {
            EmptyStateView(
                icon: "bell",
                title: "暂无消息",
                message: "订单进度、支付结果和售后提醒会出现在这里。"
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(items) { item in
                        notificationCard(item)
                    }
                }
                .padding(16)
            }
        }
    }

    private func notificationCard(_ item: NotificationItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 17))
                .foregroundStyle(Theme.accent)
                .frame(width: 36, height: 36)
                .background(Theme.accent.opacity(0.10))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 6) {
                Text(item.displayTitle)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(item.displayContent)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink2)
                    .lineSpacing(3)
                if !item.timeText.isEmpty {
                    Text(item.timeText)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.ink3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            items = try await MallAPI.notifications().list
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }
}
