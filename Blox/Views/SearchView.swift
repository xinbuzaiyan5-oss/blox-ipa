import SwiftUI
import UIKit

struct SearchView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var trimmed: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasResults: Bool {
        !store.searchResultsUsers.isEmpty
            || !store.searchResultsGames.isEmpty
            || !store.searchResultsCatalog.isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            SearchTextField(placeholder: "People, experiences, items", text: $query, autoFocus: true) {
                search()
            }
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    if trimmed.count < 2 {
                        discovery
                    } else if store.searchLoading {
                        loadingState
                    } else if hasResults {
                        results
                    } else if let error = store.searchError {
                        EmptyStateView(
                            icon: .search,
                            title: "No results",
                            message: error,
                            actionTitle: "Clear search",
                            action: { query = "" }
                        )
                        .padding(.top, Spacing.lg)
                    } else {
                        EmptyStateView(
                            icon: .search,
                            title: "Search Roblox",
                            message: "Type at least two characters to find public people, experiences, and Marketplace items.",
                            actionTitle: nil,
                            action: nil
                        )
                        .padding(.top, Spacing.lg)
                    }
                    Spacer(minLength: Spacing.xxl)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(RobloxColor.background.ignoresSafeArea())
        .task(id: trimmed) {
            guard trimmed.count >= 2 else { return }
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            await store.search(trimmed)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("Search")
                    .font(RobloxFont.extraBold(24))
                    .foregroundStyle(RobloxColor.text)
                Text("Public Roblox data")
                    .font(RobloxFont.regular(11.5))
                    .foregroundStyle(RobloxColor.secondaryText)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                ZStack {
                    Circle().fill(RobloxColor.field)
                    RobloxIcon(icon: .close, size: 13, color: RobloxColor.text)
                }
                .frame(width: 36, height: 36)
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Close search")
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.md)
        .padding(.bottom, Spacing.sm)
    }

    private var discovery: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            if !store.searchHistory.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("Recent searches")
                            .font(RobloxFont.bold(14))
                            .foregroundStyle(RobloxColor.text)
                        Spacer()
                        Button("Clear") {
                            store.searchHistory.removeAll()
                        }
                        .font(RobloxFont.bold(11.5))
                        .foregroundStyle(RobloxColor.blue)
                    }
                    .padding(.horizontal, Spacing.md)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.searchHistory, id: \.self) { term in
                                Button {
                                    query = term
                                    search()
                                } label: {
                                    HStack(spacing: 6) {
                                        RobloxIcon(icon: .clock, size: 12, color: RobloxColor.secondaryText)
                                        Text(term)
                                            .font(RobloxFont.medium(12.5))
                                            .foregroundStyle(RobloxColor.text)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(RobloxColor.surface)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().strokeBorder(RobloxColor.border, lineWidth: 1))
                                }
                                .buttonStyle(PressableButtonStyle())
                            }
                        }
                        .padding(.horizontal, Spacing.md)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Browse", subtitle: "Jump straight in")
                LazyVGrid(columns: columns, spacing: 11) {
                    browseCard(.person, "People", "Find public profiles", RobloxColor.blue) {
                        query = "Roblox"
                        search()
                    }
                    browseCard(.games, "Experiences", "Popular public worlds", RobloxColor.orange) {
                        query = "Adventure"
                        search()
                    }
                    browseCard(.tshirt, "Clothing", "Avatar items", RobloxColor.pink) {
                        query = "Classic"
                        search()
                    }
                    browseCard(.hat, "Accessories", "Hats, hair, and more", RobloxColor.purple) {
                        query = "Hat"
                        search()
                    }
                }
                .padding(.horizontal, Spacing.md)
            }

            LocalOnlyNotice(
                text: "Search uses Roblox's public endpoints. Opening a profile or item loads public data; nothing is sent to your Roblox account."
            )
            .padding(.horizontal, Spacing.md)
        }
        .padding(.top, Spacing.sm)
    }

    private func browseCard(
        _ icon: BuilderIcon,
        _ title: String,
        _ subtitle: String,
        _ tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                IconBadge(icon: icon, size: 34, background: tint.opacity(0.12), foreground: tint)
                Text(title)
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.text)
                Text(subtitle)
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.sm)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }

    private var loadingState: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            HStack(spacing: 9) {
                ProgressView().controlSize(.small)
                Text("Searching Roblox…")
                    .font(RobloxFont.medium(12.5))
                    .foregroundStyle(RobloxColor.secondaryText)
            }
            .padding(.horizontal, Spacing.md)

            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    SkeletonBlock(height: 15, width: 110)
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 11) {
                            SkeletonBlock(height: 44, width: 44, radius: 12)
                            VStack(alignment: .leading, spacing: 5) {
                                SkeletonBlock(height: 11, width: 140)
                                SkeletonBlock(height: 9, width: 90)
                            }
                        }
                    }
                }
                .padding(Spacing.sm)
                .background(RobloxColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                .padding(.horizontal, Spacing.md)
            }
        }
        .padding(.top, Spacing.md)
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            if !store.searchResultsUsers.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "People", subtitle: "\(store.searchResultsUsers.count) public profiles")
                    VStack(spacing: 0) {
                        ForEach(store.searchResultsUsers.prefix(12)) { user in
                            UserRow(
                                name: user.displayName,
                                username: user.name,
                                avatarURL: nil,
                                subtitle: nil,
                                isVerified: user.hasVerifiedBadge
                            ) {
                                router.push(.profile(.roblox(user.id)))
                            }
                            if user.id != store.searchResultsUsers.prefix(12).last?.id {
                                DividerLine().padding(.leading, 68)
                            }
                        }
                    }
                    .background(RobloxColor.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                            .strokeBorder(RobloxColor.border, lineWidth: 1)
                    )
                    .padding(.horizontal, Spacing.md)
                }
            }

            if !store.searchResultsGames.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Experiences", subtitle: "\(store.searchResultsGames.count) found")
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(store.searchResultsGames.prefix(10)) { game in
                            GameGridCard(game: game) {
                                router.push(.game(game))
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }

            if !store.searchResultsCatalog.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Marketplace", subtitle: "\(store.searchResultsCatalog.count) public items")
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(store.searchResultsCatalog.prefix(12)) { item in
                            CatalogTile(item: item) {
                                router.push(.catalog(item))
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }

            LocalOnlyNotice(text: "People and items found here are public Roblox records. Nothing is modified on Roblox.")
                .padding(.horizontal, Spacing.md)
        }
        .padding(.top, Spacing.sm)
    }

    private func search() {
        let term = trimmed
        guard term.count >= 2 else { return }
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
        Task { await store.search(term) }
    }
}
