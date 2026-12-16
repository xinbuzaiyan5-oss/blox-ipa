import SwiftUI

struct MarketplaceView: View {
    var showsBack: Bool = false

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var query = ""
    @State private var filter: MarketFilter = .all
    @State private var sort: CatalogSort = .relevance
    @State private var showSort = false
    @State private var hasLoaded = false
    @FocusState private var searchFocused: Bool

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                ScreenHeader(title: "Marketplace", subtitle: "Real public catalog · local previews", showBack: showsBack) {
                    Button {
                        router.present(.importProfile)
                    } label: {
                        ZStack {
                            Circle().fill(RobloxColor.field)
                            RobloxIcon(icon: .personPlus, size: 17, color: RobloxColor.text)
                        }
                        .frame(width: 38, height: 38)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Import a profile")
                }

                searchBar
                ChipPicker(items: MarketFilter.allCases, selection: $filter, title: { $0.title }, icon: { $0.icon })

                HStack(spacing: 8) {
                    Text(filter == .all ? "Popular right now" : filter.title)
                        .font(RobloxFont.extraBold(18))
                        .foregroundStyle(RobloxColor.text)
                    Spacer()
                    Button {
                        showSort = true
                    } label: {
                        HStack(spacing: 5) {
                            RobloxIcon(icon: .filter, size: 12, color: RobloxColor.secondaryText)
                            Text(sort.shortTitle)
                                .font(RobloxFont.medium(11.5))
                                .foregroundStyle(RobloxColor.secondaryText)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RobloxColor.field)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                .padding(.horizontal, Spacing.md)

                content

                LocalOnlyNotice(
                    text: "Prices and availability are public Roblox catalog data. Adding an item here saves a local visual preview and never charges or equips anything on Roblox."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xxl)
            }
        }
        .screenBackground()
        .refreshable { await load() }
        .task {
            if !hasLoaded {
                hasLoaded = true
                await load()
            }
        }
        .onChange(of: filter) { _, _ in
            Task { await load() }
        }
        .onChange(of: sort) { _, _ in
            Task { await load() }
        }
        .confirmationDialog("Sort Marketplace", isPresented: $showSort, titleVisibility: .visible) {
            ForEach(CatalogSort.allCases) { option in
                Button(option.title) {
                    sort = option
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var content: some View {
        if store.marketplaceLoading, store.marketplaceResults.isEmpty {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(0..<8, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 7) {
                        SkeletonBlock(height: 150, radius: 12)
                        SkeletonBlock(height: 11, width: 110)
                        SkeletonBlock(height: 9, width: 70)
                    }
                }
            }
            .padding(.horizontal, Spacing.md)
        } else if store.marketplaceResults.isEmpty, let error = store.marketplaceError {
            ErrorStateView(
                title: "Marketplace couldn't load",
                message: error,
                retry: { Task { await load() } }
            )
        } else if store.marketplaceResults.isEmpty {
            EmptyStateView(
                icon: .marketplace,
                title: "No items found",
                message: "Try a different search or category.",
                actionTitle: "Clear search",
                action: {
                    query = ""
                    filter = .all
                    Task { await load() }
                }
            )
        } else {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(store.marketplaceResults) { item in
                    CatalogTile(item: item) {
                        router.push(.catalog(item))
                    }
                }
            }
            .padding(.horizontal, Spacing.md)

            if store.marketplaceLoading {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Updating…")
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            RobloxIcon(icon: .search, size: 15, color: RobloxColor.secondaryText)
            TextField("Search the Marketplace", text: $query)
                .font(RobloxFont.regular(14))
                .foregroundStyle(RobloxColor.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($searchFocused)
                .onSubmit {
                    Task { await load() }
                }
            if !query.isEmpty {
                Button {
                    query = ""
                    Task { await load() }
                } label: {
                    RobloxIcon(icon: .close, size: 12, color: RobloxColor.secondaryText)
                        .padding(5)
                        .background(RobloxColor.fieldStrong)
                        .clipShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(RobloxColor.field)
        .clipShape(Capsule())
        .padding(.horizontal, Spacing.md)
    }

    private func load() async {
        await store.refreshMarketplace(query: query, category: filter.category, sort: sort)
    }
}

private enum MarketFilter: String, CaseIterable, Hashable {
    case all
    case clothing
    case accessories
    case avatars
    case animations

    var title: String {
        switch self {
        case .all: return "All"
        case .clothing: return "Clothing"
        case .accessories: return "Accessories"
        case .avatars: return "Avatar"
        case .animations: return "Animations"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .all: return .grid
        case .clothing: return .tshirt
        case .accessories: return .hat
        case .avatars: return .person
        case .animations: return .personRunning
        }
    }

    var category: InventoryCategory? {
        switch self {
        case .all: return nil
        case .clothing: return .clothing
        case .accessories: return .accessories
        case .avatars: return .avatars
        case .animations: return .animations
        }
    }
}

private extension CatalogSort {
    var shortTitle: String {
        switch self {
        case .relevance: return "Relevance"
        case .favorites: return "Favorites"
        case .recentlyUpdated: return "Recent"
        case .priceLow: return "Price ↑"
        case .priceHigh: return "Price ↓"
        }
    }
}
