import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                AppHeader()

                VStack(alignment: .leading, spacing: 2) {
                    Text(greeting)
                        .font(RobloxFont.extraBold(27))
                        .foregroundStyle(RobloxColor.text)
                    Text("Jump into something new — or pick up where you left off.")
                        .font(RobloxFont.regular(13))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.top, 2)

                if let recent = store.recentGames.first {
                    ContinuePlayingCard(game: recent) {
                        router.push(.game(recent))
                    }
                }

                if !store.friendProfiles.isEmpty {
                    FriendsStrip(entries: store.friendProfiles) { profile in
                        router.push(.profile(.roblox(profile.id)))
                    } onSeeAll: {
                        router.push(.friends)
                    }
                }

                if store.homeSections.isEmpty, store.homeLoading {
                    HomeSkeleton()
                } else if store.homeSections.isEmpty, let error = store.homeError {
                    ErrorStateView(
                        title: "Experiences couldn't load",
                        message: error,
                        retry: { Task { await store.refreshHome(force: true) } }
                    )
                    .padding(.horizontal, Spacing.md)
                } else if store.homeSections.isEmpty {
                    VStack(spacing: Spacing.sm) {
                        EmptyStateView(
                            icon: .compass,
                            title: "Nothing here yet",
                            message: "Pull to refresh, or explore the Marketplace while we ask Roblox for today's picks.",
                            actionTitle: "Refresh",
                            action: { Task { await store.refreshHome(force: true) } }
                        )
                        Button {
                            router.present(.search)
                        } label: {
                            Text("Search experiences")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                } else {
                    ForEach(store.homeSections) { section in
                        GameCarousel(section: section) { game in
                            router.push(.game(game))
                        }
                    }
                }

                if !store.favoriteGames.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(
                            title: "Your favorites",
                            subtitle: "Saved on this device",
                            actionTitle: "See all",
                            action: { router.push(.profile(.me)) }
                        )
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: Spacing.sm) {
                                ForEach(store.favoriteGames) { game in
                                    GameTile(game: game, width: 148) {
                                        router.push(.game(game))
                                    }
                                }
                            }
                            .padding(.horizontal, Spacing.md)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: Spacing.sm) {
                    LocalOnlyNotice(
                        text: "Blox is a local roleplay companion. Profiles and avatars come from Roblox's public APIs; appearances and inventories live only on this device."
                    )
                    HStack(spacing: 10) {
                        Button {
                            router.present(.importProfile)
                        } label: {
                            HStack(spacing: 6) {
                                RobloxIcon(icon: .personPlus, size: 14, filled: true, color: .white)
                                Text("Import a profile")
                            }
                        }
                        .buttonStyle(PrimaryPillButtonStyle())

                        Button {
                            router.push(.appearance)
                        } label: {
                            Text("Edit your look")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.xs)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .refreshable {
            await store.refreshHome(force: true)
        }
        .task {
            if store.homeSections.isEmpty {
                await store.refreshHome()
            }
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part: String
        switch hour {
        case 5..<12: part = "Good morning"
        case 12..<18: part = "Good afternoon"
        default: part = "Good evening"
        }
        return "\(part), \(store.me.displayName)"
    }
}
