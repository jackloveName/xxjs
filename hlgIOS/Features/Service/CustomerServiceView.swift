import SwiftUI

struct CustomerServiceView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status: Status = .idle
    @State private var channelId: String?
    @State private var errorMessage: String?
    @State private var showsLogin = false

    enum Status {
        case idle
        case connecting
        case ready
        case failed
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(Theme.line).frame(height: 1)
            messages
            fallbackBar
            composer
        }
        .background(Theme.chatBackground)
        .navigationTitle("专属客服")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { await connect() }
        .navigationDestination(isPresented: $showsLogin) {
            LoginView().environmentObject(session)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(Theme.accent.opacity(0.12))
                Text("心")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(AppBrand.name)客服")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Text(statusText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(status == .failed ? Theme.accent : Theme.ink3)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.white)
    }

    private var messages: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                bubble("您好，我是\(AppBrand.name)的专属客服。可以帮您确认商品细节、订单进度和售后问题。")

                if let channelId {
                    Text("会话已就绪 · \(channelId)")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.ink2)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Text("实时消息需要接入 WuKongIM iOS SDK；当前已完成账号与客服会话的接口握手。紧急问题可先拨打电话。")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink3)
                    .lineSpacing(4)
                    .padding(.top, 4)
            }
            .padding(16)
        }
    }

    private func bubble(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink)
                .lineSpacing(5)
                .padding(.horizontal, 13)
                .padding(.vertical, 11)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            Spacer(minLength: 40)
        }
    }

    private var fallbackBar: some View {
        HStack(spacing: 10) {
            Button {
                if let url = URL(string: "tel://4008880000") {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("拨打客服电话", systemImage: "phone")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Theme.accent.opacity(0.10))
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())

            Button {
                Task { await connect() }
            } label: {
                Label("重新连接", systemImage: "arrow.clockwise")
                    .font(.system(size: 13.5))
                    .foregroundStyle(Theme.ink2)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Color(white: 0.95))
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var composer: some View {
        HStack(spacing: 10) {
            Text("实时会话待接入")
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color(white: 0.95))
                .clipShape(Capsule())
            Image(systemName: "paperplane.fill")
                .font(.system(size: 15))
                .foregroundStyle(Color(white: 0.75))
                .frame(width: 44, height: 44)
                .background(Color(white: 0.95))
                .clipShape(Circle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white)
    }

    private var statusText: String {
        switch status {
        case .idle: return "准备中"
        case .connecting: return "连接中…"
        case .ready: return "已连接"
        case .failed: return "连接失败"
        }
    }

    private func connect() async {
        guard session.isLoggedIn else {
            showsLogin = true
            return
        }
        status = .connecting
        errorMessage = nil
        do {
            _ = try await MallAPI.imRegisterOrLogin()
            var channel: ShopChannel?
            if let fetched = try? await MallAPI.shopChannel(shopId: 0) {
                channel = fetched
            }
            if channel == nil, let created = try? await MallAPI.createShopChannel(shopId: 0) {
                channel = created
            }
            channelId = channel?.channelId
            status = channelId == nil ? .failed : .ready
            if channelId == nil {
                errorMessage = "客服会话创建失败，请稍后重试或直接拨打电话。"
            }
        } catch {
            status = .failed
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
