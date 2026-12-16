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
    case moments
    case build
    case chat
    case me

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .moments: return "Moments"
        case .build: return "Build"
        case .chat: return "Chat"
        case .me: return "Me"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .home: return .house
        case .moments: return .play
        case .build: return .studio
        case .chat: return .chat
        case .me: return .person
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
        case .moments:
            MomentsView(showsBack: false)
        case .build:
            CreateHubView(showsBack: false)
        case .chat:
            ChatListView()
        case .me:
            ProfileView(subject: .me, showsBack: false)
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
    @EnvironmentObject private var store: AppStore
    @Binding var selection: AppTab
    var onReselect: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { item in
                Button {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        if selection == item {
                            onReselect()
                        } else {
                            selection = item
                        }
                    }
                } label: {
                    VStack(spacing: 4) {
                        tabIcon(item)
                            .frame(height: 26)
                        Text(item.title)
                            .font(RobloxFont.medium(10))
                            .foregroundStyle(selection == item ? RobloxColor.text : RobloxColor.tertiaryText)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(
            Rectangle()
                .fill(RobloxColor.surface)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            DividerLine()
        }
    }

    @ViewBuilder
    private func tabIcon(_ item: AppTab) -> some View {
        if item == .me {
            AvatarView(
                url: store.myHeadshotURL,
                configuration: store.me.appearance,
                customImageData: store.me.customAvatarData,
                size: 24,
                cornerRadius: 12
            )
            .overlay(alignment: .bottomTrailing) {
                Circle()
                    .fill(Color(hex: 0x2F6BFF))
                    .frame(width: 8, height: 8)
                    .overlay(Circle().strokeBorder(RobloxColor.surface, lineWidth: 1.5))
            }
        } else {
            RobloxIcon(
                icon: item.icon,
                size: 22,
                filled: selection == item,
                color: selection == item ? RobloxColor.text : RobloxColor.tertiaryText
            )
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
        case .marketplace:
            MarketplaceView(showsBack: true)
        }
    }
}

// MARK: - More

struct MoreView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(title: "More", subtitle: "The rest of your local Roblox")

                VStack(spacing: 0) {
                    moreRow(.marketplace, "Marketplace", "Browse the public catalog") {
                        router.push(.marketplace)
                    }
                    DividerLine().padding(.leading, 58)
                    moreRow(.robux, "Robux", "\(store.me.robux) on this device") {
                        router.push(.robux)
                    }
                    DividerLine().padding(.leading, 58)
                    moreRow(.hanger, "Inventory", "Saved looks and local items") {
                        router.push(.inventory)
                    }
                    DividerLine().padding(.leading, 58)
                    moreRow(.person, "Avatar editor", "Colors, scales, and equipped items") {
                        router.push(.appearance)
                    }
                    DividerLine().padding(.leading, 58)
                    moreRow(.studio, "Create", "Local tools") {
                        router.push(.create)
                    }
                    DividerLine().padding(.leading, 58)
                    moreRow(.personPlus, "Import profile", "Load a public username") {
                        router.present(.importProfile)
                    }
                    DividerLine().padding(.leading, 58)
                    moreRow(.settings, "Settings", "Cache, proxy, and local data") {
                        router.push(.settings)
                    }
                }
                .background(RobloxColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                        .strokeBorder(RobloxColor.border, lineWidth: 1)
                )
                .padding(.horizontal, Spacing.md)

                LocalOnlyNotice(
                    text: "Imported looks are visual copies stored on this device. They do not change a Roblox account or claim ownership of items."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
    }

    private func moreRow(_ icon: BuilderIcon, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                IconBadge(icon: icon, size: 36, background: RobloxColor.field, foreground: RobloxColor.text)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(RobloxFont.bold(15))
                        .foregroundStyle(RobloxColor.text)
                    Text(subtitle)
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                RobloxIcon(icon: .chevronRight, size: 14, color: RobloxColor.tertiaryText)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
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
