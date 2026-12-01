import Foundation
import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var cacheSize = ""
    @State private var showsClearConfirmation = false
    @State private var showsCleared = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                settingsGroup("协议与隐私") {
                    LegalDocumentLink(document: .privacy) {
                        settingsRow("隐私政策", icon: "hand.raised")
                    }
                    .buttonStyle(.plain)

                    divider

                    LegalDocumentLink(document: .registration) {
                        settingsRow("用户注册协议", icon: "doc.text")
                    }
                    .buttonStyle(.plain)
                }

                settingsGroup("通知与存储") {
                    Button(action: openSystemSettings) {
                        settingsRow("通知权限与系统设置", icon: "gear")
                    }
                    .buttonStyle(.plain)

                    divider

                    Button {
                        showsClearConfirmation = true
                    } label: {
                        settingsRow("清除缓存", icon: "trash", value: cacheSize)
                    }
                    .buttonStyle(.plain)
                }

                if session.isLoggedIn {
                    settingsGroup("账号与安全") {
                        NavigationLink {
                            ChangePasswordView()
                        } label: {
                            settingsRow("修改密码", icon: "lock.rotation")
                        }
                        .buttonStyle(.plain)

                        divider

                        NavigationLink {
                            AccountCancellationView()
                        } label: {
                            settingsRow(
                                "注销账号",
                                icon: "person.crop.circle.badge.xmark",
                                tint: Color(red: 0.78, green: 0.17, blue: 0.12)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                settingsGroup("关于") {
                    settingsRow("应用名称", icon: "heart", value: AppBrand.name, showsChevron: false)
                    divider
                    settingsRow("当前版本", icon: "info.circle", value: "1.0.0", showsChevron: false)
                }

                Text("\(AppBrand.name)会按隐私政策处理账号、订单和收货信息。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.horizontal, 28)
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .background(Theme.canvas)
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear(perform: refreshCacheSize)
        .alert("清除缓存", isPresented: $showsClearConfirmation) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive, action: clearCache)
        } message: {
            Text("将清除图片和网络请求缓存，不会删除账号、订单或收货地址。")
        }
        .alert("已清除", isPresented: $showsCleared) {
            Button("好", role: .cancel) {}
        } message: {
            Text("缓存已清理。")
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
            .padding(.leading, 50)
    }

    private func settingsGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.ink3)
                .padding(.leading, 4)

            VStack(spacing: 0) { content() }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func settingsRow(
        _ title: String,
        icon: String,
        value: String = "",
        showsChevron: Bool = true,
        tint: Color = Theme.accent
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(title)
                .font(.system(size: 14.5))
                .foregroundStyle(Theme.ink)

            Spacer()

            if !value.isEmpty {
                Text(value)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.ink3)
            }

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(white: 0.8))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .contentShape(Rectangle())
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func refreshCacheSize() {
        let bytes = URLCache.shared.currentDiskUsage + URLCache.shared.currentMemoryUsage
        cacheSize = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    private func clearCache() {
        URLCache.shared.removeAllCachedResponses()
        refreshCacheSize()
        showsCleared = true
    }
}
