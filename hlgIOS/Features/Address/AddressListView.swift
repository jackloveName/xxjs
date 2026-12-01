import SwiftUI

struct AddressListView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var addresses: [Address] = []
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var showsLogin = false
    @State private var showsEditor = false
    @State private var editing: Address?

    var body: some View {
        Group {
            if session.isLoggedIn {
                content
            } else {
                EmptyStateView(
                    icon: "person.crop.circle.badge.exclamationmark",
                    title: "登录后管理收货地址",
                    message: "地址保存在账号下，登录即可同步。",
                    actionTitle: "去登录",
                    action: { showsLogin = true }
                )
            }
        }
        .background(Theme.canvas)
        .navigationTitle("收货地址")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { if session.isLoggedIn { await load() } }
        .navigationDestination(isPresented: $showsLogin) { LoginView() }
        .navigationDestination(isPresented: $showsEditor) {
            AddressEditView(address: editing)
                .environmentObject(session)
        }
        .onChange(of: showsEditor) {
            if !showsEditor {
                Task { await load() }
            }
        }
        .toolbar {
            if session.isLoggedIn {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("新增") {
                        editing = nil
                        showsEditor = true
                    }
                    .foregroundStyle(Theme.accent)
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && addresses.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorText, addresses.isEmpty {
            EmptyStateView(
                icon: "wifi.exclamationmark",
                title: "地址加载失败",
                message: errorText,
                actionTitle: "重试",
                action: { Task { await load() } }
            )
        } else if addresses.isEmpty {
            EmptyStateView(
                icon: "mappin.and.ellipse",
                title: "还没有收货地址",
                message: "添加一个地址，下单时可以直接使用。",
                actionTitle: "新增地址",
                action: { editing = nil; showsEditor = true }
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(addresses) { address in
                        card(address)
                    }
                }
                .padding(16)
            }
        }
    }

    private func card(_ address: Address) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(address.consignee ?? "-")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(address.mobile ?? "")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.ink2)
                Spacer()
                if address.isDefaultValue {
                    Text("默认")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 7)
                        .frame(height: 20)
                        .background(Theme.accent.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }

            Text(address.fullAddress)
                .font(.system(size: 13))
                .foregroundStyle(Theme.ink2)
                .lineSpacing(3)

            HStack(spacing: 16) {
                Spacer()
                Button("编辑") {
                    editing = address
                    showsEditor = true
                }
                .font(.system(size: 13))
                .foregroundStyle(Theme.accent)

                Button("删除") {
                    Task { await remove(address) }
                }
                .font(.system(size: 13))
                .foregroundStyle(Theme.ink3)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func load() async {
        isLoading = true
        errorText = nil
        do {
            addresses = try await MallAPI.addresses()
            addresses.sort { ($0.isDefaultValue ? 0 : 1) < ($1.isDefaultValue ? 0 : 1) }
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        isLoading = false
    }

    private func remove(_ address: Address) async {
        guard let id = address.addrId else { return }
        do {
            try await MallAPI.deleteAddress(addrId: id)
            await load()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }
}
