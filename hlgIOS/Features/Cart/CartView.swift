import SwiftUI

struct CartView: View {
    var goHome: () -> Void

    @EnvironmentObject private var cart: CartStore
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var router: AppRouter

    @State private var showsCheckout = false
    @State private var showsLogin = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                Rectangle().fill(Theme.line).frame(height: 1)
                content
            }
            .background(Theme.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showsCheckout) {
                CheckoutView()
            }
            .navigationDestination(isPresented: $showsLogin) {
                LoginView().environmentObject(session)
            }
            .task(id: router.cartNavigationID) {
                guard router.tab == .cart else { return }
                await cart.load()
            }
        }
        .id("\(session.isLoggedIn)-\(router.cartNavigationID)")
    }

    private var header: some View {
        HStack {
            Text("购物车")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
            if !cart.products.isEmpty, session.isLoggedIn {
                Text("\(cart.products.count) 种商品")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.ink3)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background(Color.white)
    }

    @ViewBuilder
    private var content: some View {
        if !session.isLoggedIn {
            EmptyStateView(
                icon: "cart",
                title: "登录后查看购物车",
                message: "购物车保存在账号下，换设备也能同步。",
                actionTitle: "去登录",
                action: { showsLogin = true }
            )
        } else if cart.isLoading && cart.products.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = cart.errorMessage, cart.products.isEmpty {
            EmptyStateView(
                icon: "wifi.exclamationmark",
                title: "购物车加载失败",
                message: error,
                actionTitle: "重试",
                action: { Task { await cart.load() } }
            )
        } else if cart.products.isEmpty {
            EmptyStateView(
                icon: "cart",
                title: "购物车还是空的",
                message: "去首页挑几件喜欢的商品吧。",
                actionTitle: "去逛逛",
                action: goHome
            )
        } else {
            itemList
            checkoutBar
        }
    }

    private var itemList: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(cart.products) { product in
                    row(product)
                }
            }
            .padding(14)
        }
    }

    private func row(_ product: CartProduct) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                Task { await cart.toggle(product) }
            } label: {
                Image(systemName: product.isCheckedValue ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(product.isCheckedValue ? Theme.accent : Color(white: 0.8))
                    .appTouchTarget()
            }
            .buttonStyle(AppPressableButtonStyle())
            .padding(.top, 22)

            Color(white: 0.96)
                .frame(width: 68, height: 68)
                .overlay { RemoteImage(path: product.imgUrl) }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    Text(product.spuName ?? "商品")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Spacer(minLength: 6)
                    Button {
                        Task { await cart.remove(product) }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.ink3)
                            .appTouchTarget()
                    }
                    .buttonStyle(AppPressableButtonStyle())
                }

                Text(product.specText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.ink3)
                    .lineLimit(1)

                HStack {
                    if AppConfig.showsPrice {
                        Text("¥" + String(format: "%.2f", product.priceYuan))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    Spacer()
                    stepper(product)
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .opacity(product.isDisabled ? 0.55 : 1)
    }

    private func stepper(_ product: CartProduct) -> some View {
        HStack(spacing: 0) {
            stepButton("minus") {
                Task { await cart.changeCount(product, delta: -1) }
            }
            Text("\(product.countValue)")
                .font(.system(size: 13.5, weight: .medium))
                .frame(width: 34)
            stepButton("plus") {
                Task { await cart.changeCount(product, delta: 1) }
            }
        }
        .frame(height: 44)
        .background(Color(white: 0.96))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func stepButton(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 38, height: 44)
        }
        .buttonStyle(AppPressableButtonStyle())
    }

    private var checkoutBar: some View {
        HStack(spacing: 14) {
            Button {
                Task { await cart.toggleAll() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: cart.allChecked ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 19))
                        .foregroundStyle(cart.allChecked ? Theme.accent : Color(white: 0.8))
                    Text("全选")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.ink2)
                }
            }
            .buttonStyle(AppPressableButtonStyle())

            Spacer()

            VStack(alignment: .trailing, spacing: 1) {
                Text("合计")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ink3)
                Text("¥" + String(format: "%.2f", cart.selectedTotal))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }

            Button {
                showsCheckout = true
            } label: {
                Text("去结算(\(cart.selectedCount))")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .frame(height: 44)
                    .background(cart.selectedProducts.isEmpty ? Color(white: 0.82) : Theme.accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(AppPressableButtonStyle())
            .disabled(cart.selectedProducts.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }
}
