import Combine
import SwiftUI

enum MainTab: Hashable {
    case home
    case cart
    case profile
}

@MainActor
final class AppRouter: ObservableObject {
    @Published var tab: MainTab = .home
    @Published private(set) var cartNavigationID = UUID()
    @Published private(set) var homeNavigationID = UUID()
    @Published private(set) var profileNavigationID = UUID()

    func select(_ tab: MainTab) {
        resetNavigation(for: tab)
        self.tab = tab
    }

    func returnHome(resetNavigation: Bool = false) {
        if resetNavigation {
            homeNavigationID = UUID()
            cartNavigationID = UUID()
            profileNavigationID = UUID()
        } else {
            homeNavigationID = UUID()
        }
        tab = .home
    }

    private func resetNavigation(for tab: MainTab) {
        switch tab {
        case .home:
            homeNavigationID = UUID()
        case .cart:
            cartNavigationID = UUID()
        case .profile:
            profileNavigationID = UUID()
        }
    }
}

struct MainTabView: View {
    @StateObject private var cart = CartStore()
    @StateObject private var session = SessionStore()
    @StateObject private var borrow = BorrowStore()
    @StateObject private var serviceConfig = CustomerServiceConfigStore()
    @StateObject private var router = AppRouter()
    @StateObject private var appUpdate = AppUpdateCenter.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsLogin = false
    @State private var didOfferInitialLogin = false

    var body: some View {
        TabView(selection: Binding(
            get: { router.tab },
            set: { tab in
                if (tab == .cart || tab == .profile), !session.isLoggedIn {
                    router.returnHome(resetNavigation: true)
                    showsLogin = true
                } else {
                    router.select(tab)
                }
            }
        )) {
            CatalogView()
                .tag(MainTab.home)
                .tabItem { Label("首页", systemImage: "house") }

            CartView {
                router.returnHome()
            }
            .tag(MainTab.cart)
            .tabItem { Label("购物车", systemImage: "cart") }
            .badge(cart.totalQuantity)

            ProfileView()
                .id("\(session.isLoggedIn)-\(router.profileNavigationID)")
                .tag(MainTab.profile)
                .tabItem { Label("我的", systemImage: "person") }
        }
        .tint(Theme.accent)
        .onAppear {
            presentInitialLoginIfNeeded()
        }
        .environmentObject(cart)
        .environmentObject(session)
        .environmentObject(borrow)
        .environmentObject(serviceConfig)
        .environmentObject(router)
        .task { await cart.load() }
        .task {
            await session.refreshProfile()
            await borrow.refresh(profile: session.profile)
        }
        .task { await serviceConfig.refresh() }
        .task { await appUpdate.check() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                await session.refreshProfile()
                await borrow.refresh(profile: session.profile)
                await serviceConfig.refresh()
                await appUpdate.check()
            }
        }
        .onChange(of: router.tab) {
            Task {
                if router.tab == .home {
                    await session.refreshProfile()
                    await borrow.refresh(profile: session.profile)
                }
                await serviceConfig.refresh()
                await appUpdate.check()
            }
        }
        .onChange(of: session.isLoggedIn) { _, loggedIn in
            if !loggedIn {
                showsLogin = false
                router.returnHome(resetNavigation: true)
            }
            if loggedIn {
                Task {
                    await cart.load()
                    await borrow.refresh(profile: session.profile)
                }
            } else {
                cart.reset()
                borrow.reset()
            }
        }
        .fullScreenCover(isPresented: $showsLogin, onDismiss: {
            if session.isLoggedIn {
                router.returnHome(resetNavigation: true)
            }
        }) {
            NavigationStack {
                LoginView()
                    .environmentObject(session)
                    .environmentObject(router)
            }
        }
    }

    private func presentInitialLoginIfNeeded() {
        guard !didOfferInitialLogin else { return }
        didOfferInitialLogin = true
        if !session.isLoggedIn {
            showsLogin = true
        }
    }
}

#Preview {
    MainTabView()
}
