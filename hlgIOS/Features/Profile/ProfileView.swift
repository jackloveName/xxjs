import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var serviceConfig: CustomerServiceConfigStore
    @EnvironmentObject private var router: AppRouter

    @State private var showsLogin = false
    @State private var showsEdit = false
    @State private var showsLogoutConfirmation = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    header

                    group {
                        NavigationLink {
                            OrdersView()
                        } label: {
                            row("我的订单", value: "", icon: "shippingbox")
                        }
                        .buttonStyle(AppPressableButtonStyle())

                        NavigationLink {
                            RefundListView()
                        } label: {
                            row("退款 / 售后", value: "", icon: "arrow.uturn.backward")
                        }
                        .buttonStyle(AppPressableButtonStyle())

                        NavigationLink {
                            FavoritesView()
                        } label: {
                            row("我的收藏", value: "", icon: "heart")
                        }
                        .buttonStyle(AppPressableButtonStyle())

                        NavigationLink {
                            NotificationsView()
                        } label: {
                            row("消息通知", value: "", icon: "bell")
                        }
                        .buttonStyle(AppPressableButtonStyle())
                    }

                    group {
                        if let serviceURL = serviceConfig.serviceURL {
                            NavigationLink {
                                CustomerServiceWebView(url: serviceURL)
                            } label: {
                                row("专属客服", value: "", icon: "message")
                            }
                            .buttonStyle(AppPressableButtonStyle())
                        }

                        NavigationLink {
                            AddressListView()
                        } label: {
                            row("收货地址", value: "", icon: "mappin.and.ellipse")
                        }
                        .buttonStyle(AppPressableButtonStyle())

                        NavigationLink {
                            SettingsView()
                        } label: {
                            row("设置", value: "", icon: "gearshape")
                        }
                        .buttonStyle(AppPressableButtonStyle())
                    }

                    if session.isLoggedIn {
                        Button {
                            showsLogoutConfirmation = true
                        } label: {
                            Text("退出登录")
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.ink2)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Color(white: 0.95))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(AppPressableButtonStyle())
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                    }

                    Text("\(AppBrand.name) v\(AppVersion.current)\n本应用由\(AppBrand.name)直营，商品与售后由平台统一提供。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.ink3)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .padding(.top, 16)
                }
                .padding(.bottom, 30)
            }
            .background(Theme.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showsLogin) {
                LoginView()
                    .environmentObject(session)
            }
            .sheet(isPresented: $showsEdit) {
                ProfileEditView()
                    .environmentObject(session)
            }
            .alert("确认退出登录？", isPresented: $showsLogoutConfirmation) {
                Button("取消", role: .cancel) {}
                Button("退出登录", role: .destructive) {
                    session.signOut()
                    router.returnHome(resetNavigation: true)
                }
            } message: {
                Text("退出后需要重新登录才能查看订单、收藏和收货地址。")
            }
            .task {
                await session.refreshProfile()
            }
        }
        .id(router.profileNavigationID)
    }

    private var header: some View {
        Button {
            if session.isLoggedIn {
                showsEdit = true
            } else {
                showsLogin = true
            }
        } label: {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    ZStack(alignment: .bottomTrailing) {
                        ZStack {
                            Circle().fill(Color.white)
                            if session.isLoggedIn, let avatarPath = session.profile?.avatarPath {
                                RemoteImage(path: avatarPath)
                            } else {
                                Text(session.isLoggedIn ? String(session.profile?.displayName.prefix(1) ?? "心") : "心")
                                    .font(.system(size: 23, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .frame(width: 66, height: 66)
                        .clipShape(Circle())
                        .overlay {
                            Circle().stroke(Theme.accent.opacity(0.5), lineWidth: 2)
                        }

                        if session.isLoggedIn {
                            Circle()
                                .fill(Color(red: 0.20, green: 0.70, blue: 0.35))
                                .frame(width: 17, height: 17)
                                .overlay {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                .overlay {
                                    Circle().stroke(Color.white, lineWidth: 2)
                                }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(session.isLoggedIn ? (session.profile?.displayName ?? "小花心选用户") : "点击登录 / 注册")
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            if session.isLoggedIn {
                                Text("已登录")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(Color(red: 0.16, green: 0.55, blue: 0.33))
                                    .padding(.horizontal, 7)
                                    .frame(height: 20)
                                    .background(Color.green.opacity(0.10))
                                    .clipShape(Capsule())
                            }
                        }
                        Text(session.isLoggedIn
                             ? (session.profile?.mobile.map { masked($0) } ?? "账号资料已同步")
                             : "登录后可查看购物车、订单和收货地址")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.ink2)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink3)
                }

                if session.isLoggedIn {
                    HStack(spacing: 7) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(red: 0.20, green: 0.70, blue: 0.35))
                        Text("账号已登录，购物车、订单和收货地址已同步")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.ink2)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Color.white.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
            .padding(20)
            .background(
                LinearGradient(
                    colors: [
                        Theme.accent.opacity(session.isLoggedIn ? 0.18 : 0.08),
                        Color(red: 0xFD / 255, green: 0xF6 / 255, blue: 0xF0 / 255)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.accent.opacity(0.12), lineWidth: 1)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .buttonStyle(AppPressableButtonStyle())
    }

    private func masked(_ mobile: String) -> String {
        guard mobile.count == 11 else { return mobile }
        return mobile.prefix(3) + "****" + mobile.suffix(4)
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 8) { content() }
            .padding(.horizontal, 16)
    }

    private func row(_ title: String, value: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(Theme.accent)
                .frame(width: 32, height: 32)
                .background(Theme.accent.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink)
            Spacer()
            if !value.isEmpty {
                Text(value)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink3)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(white: 0.8))
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 56)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
