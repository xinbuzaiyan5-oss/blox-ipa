import SwiftUI

// MARK: - Routing

enum AppSheet: String, Identifiable {
    case search
    case account
    case importProfile

    var id: String { rawValue }
}

final class Router: ObservableObject {
    @Published var path: [Route] = []
    @Published var sheet: AppSheet?

    func push(_ route: Route) {
        path.append(route)
    }

    func popToRoot() {
        path.removeAll()
    }

    func present(_ sheet: AppSheet) {
        self.sheet = sheet
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case marketplace
    case create
    case robux
    case chat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .marketplace: return "Marketplace"
        case .create: return "Create"
        case .robux: return "Robux"
        case .chat: return "Chat"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .home: return .house
        case .marketplace: return .marketplace
        case .create: return .studio
        case .robux: return .robux
        case .chat: return .chat
        }
    }
}

// MARK: - Root

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var router = Router()
    @State private var tab: AppTab = .home

    var body: some View {
        NavigationStack(path: $router.path) {
            tabContent
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                }
        }
        .environmentObject(router)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if router.path.isEmpty {
                TabBar(selection: $tab) {
                    router.popToRoot()
                }
            }
        }
        .background(RobloxColor.background.ignoresSafeArea())
        .sheet(item: $router.sheet) { sheet in
            sheetContent(sheet)
        }
        .overlay(alignment: .top) {
            if let banner = store.banner {
                BannerView(banner: banner) {
                    withAnimation(.easeOut(duration: 0.18)) {
                        store.banner = nil
                    }
                }
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay {
            if store.globalLoading {
                GlobalLoadingView(text: store.globalLoadingText)
            }
        }
        .alert(
            store.error?.title ?? "Something went wrong",
            isPresented: Binding(
                get: { store.error != nil },
                set: { newValue in
                    if !newValue { store.error = nil }
                }
            ),
            presenting: store.error
        ) { error in
            if let retry = error.retry {
                Button("Try again") { retry() }
            }
            Button("OK", role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
        .task {
            await store.bootstrap()
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .home:
            HomeView()
        case .marketplace:
            MarketplaceView()
        case .create:
            CreateHubView()
        case .robux:
            RobuxView()
        case .chat:
            ChatListView()
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: AppSheet) -> some View {
        switch sheet {
        case .search:
            SheetNavigation { SearchView() }
        case .account:
            SheetNavigation { AccountMenuView() }
        case .importProfile:
            SheetNavigation { ImportView() }
        }
    }
}

struct SheetNavigation<Content: View>: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var router = Router()
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            content
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                }
        }
        .environmentObject(router)
        .presentationDragIndicator(.visible)
        .overlay(alignment: .top) {
            if let banner = store.banner {
                BannerView(banner: banner) {
                    withAnimation(.easeOut(duration: 0.18)) {
                        store.banner = nil
                    }
                }
                .padding(.top, 10)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}

// MARK: - Tab bar

struct TabBar: View {
    @Binding var selection: AppTab
    var onReselect: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { item in
                Button {
                    if selection == item {
                        onReselect()
                    } else {
                        selection = item
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack {
                            if selection == item {
                                Capsule()
                                    .fill(RobloxColor.field)
                                    .frame(width: 48, height: 26)
                            }
                            RobloxIcon(
                                icon: item.icon,
                                size: 20,
                                filled: selection == item,
                                color: selection == item ? RobloxColor.text : RobloxColor.tertiaryText
                            )
                        }
                        .frame(height: 26)
                        Text(item.title)
                            .font(RobloxFont.bold(9.5))
                            .foregroundStyle(selection == item ? RobloxColor.text : RobloxColor.tertiaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 7)
        .padding(.bottom, 2)
        .background(
            Rectangle()
                .fill(.regularMaterial)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            DividerLine()
        }
    }
}

// MARK: - Route destination

struct RouteView: View {
    let route: Route

    @ViewBuilder
    var body: some View {
        switch route {
        case .profile(let subject):
            ProfileView(subject: subject)
        case .friends:
            FriendsView()
        case .inventory:
            InventoryView()
        case .appearance:
            AppearanceEditorView()
        case .editProfile:
            EditProfileView()
        case .robux:
            RobuxView(showsBack: true)
        case .transactions:
            TransactionsView()
        case .notifications:
            NotificationsView()
        case .trades:
            TradesView()
        case .communities:
            CommunitiesView()
        case .moments:
            MomentsView()
        case .learn:
            LearnView()
        case .create:
            CreateHubView(showsBack: true)
        case .settings:
            SettingsView()
        case .game(let game):
            GameDetailView(game: game)
        case .catalog(let item):
            ItemDetailView(item: item)
        case .catalogID(let id):
            CatalogLoaderView(id: id)
        case .outfit(let outfit):
            OutfitDetailView(outfit: outfit)
        case .chat(let id):
            ChatThreadView(threadID: id)
        case .importProfile:
            ImportView(showsBack: true)
        }
    }
}

struct CatalogLoaderView: View {
    let id: Int

    @EnvironmentObject private var store: AppStore
    @State private var item: CatalogItem?
    @State private var failed = false

    var body: some View {
        Group {
            if let item {
                ItemDetailView(item: item)
            } else if failed {
                VStack {
                    ScreenHeader(title: "Item", showBack: true)
                    ErrorStateView(message: "This catalog item couldn't be loaded.") {
                        Task { await load(force: true) }
                    }
                    Spacer()
                }
                .screenBackground()
            } else {
                VStack {
                    ScreenHeader(title: "Item", showBack: true)
                    ProgressView().tint(RobloxColor.text)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .screenBackground()
            }
        }
        .task { await load(force: false) }
    }

    private func load(force: Bool) async {
        failed = false
        if let loaded = await store.loadCatalogItem(id: id, force: force) {
            item = loaded
        } else {
            failed = true
        }
    }
}
