import SwiftUI

struct GameDetailView: View {
    let game: RobloxGame

    @EnvironmentObject private var store: AppStore
    @Environment(\.openURL) private var openURL
    @State private var detail: RobloxGame?

    private var current: RobloxGame { detail ?? game }

    private var favorite: Bool { store.isFavorite(current.id) }

    private var publicURL: URL? {
        guard let placeID = current.rootPlaceID else { return nil }
        return URL(string: "https://www.roblox.com/games/\(placeID)/")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(title: "Experience", subtitle: current.genre ?? "Public Roblox experience", showBack: true) {
                    HStack(spacing: 8) {
                        if let publicURL {
                            ShareLink(item: publicURL) {
                                ZStack {
                                    Circle().fill(RobloxColor.field)
                                    RobloxIcon(icon: .share, size: 15, color: RobloxColor.text)
                                }
                                .frame(width: 38, height: 38)
                            }
                        }
                        Menu {
                            Button(favorite ? "Remove from favorites" : "Add to favorites", systemImage: favorite ? "heart.slash" : "heart") {
                                store.toggleFavorite(current)
                            }
                            Button("Add to your profile", systemImage: "person.crop.circle.badge.plus") {
                                store.addGameToMyProfile(current)
                            }
                            if let publicURL {
                                ShareLink(item: publicURL) {
                                    Label("Share public link", systemImage: "square.and.arrow.up")
                                }
                            }
                        } label: {
                            ZStack {
                                Circle().fill(RobloxColor.field)
                                RobloxIcon(icon: .more, size: 16, color: RobloxColor.text)
                            }
                            .frame(width: 38, height: 38)
                        }
                    }
                }

                ZStack(alignment: .bottomLeading) {
                    RemoteImage(
                        url: current.thumbURL ?? current.iconURL,
                        contentMode: .fill,
                        placeholderIcon: .games
                    )
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.55)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                    VStack(alignment: .leading, spacing: 5) {
                        Text(current.name)
                            .font(RobloxFont.extraBold(23))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            Text("By \(current.creatorName.isEmpty ? "Roblox" : current.creatorName)")
                                .font(RobloxFont.medium(11.5))
                                .foregroundStyle(.white.opacity(0.8))
                            if let maturity = current.maturity, !maturity.isEmpty {
                                TagChip(text: maturity, color: .white, background: .white.opacity(0.18))
                            }
                        }
                    }
                    .padding(Spacing.md)
                }
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                .padding(.horizontal, Spacing.md)

                HStack(spacing: 0) {
                    stat(value: Format.compact(current.playerCount), label: "Playing")
                    stat(value: Format.compact(current.visits), label: "Visits")
                    stat(value: Format.compact(current.favoriteCount), label: "Favorites")
                }
                .padding(.vertical, 12)
                .background(RobloxColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                        .strokeBorder(RobloxColor.border, lineWidth: 1)
                )
                .padding(.horizontal, Spacing.md)

                HStack(spacing: 9) {
                    Button {
                        play()
                    } label: {
                        HStack(spacing: 6) {
                            RobloxIcon(icon: .play, size: 14, filled: true, color: .white)
                            Text("Play on Roblox")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryPillButtonStyle())

                    Button {
                        store.toggleFavorite(current)
                    } label: {
                        HStack(spacing: 5) {
                            RobloxIcon(icon: .heart, size: 14, filled: favorite, color: favorite ? RobloxColor.red : RobloxColor.text)
                            Text(favorite ? "Favorited" : "Favorite")
                        }
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                }
                .padding(.horizontal, Spacing.md)

                if !current.description.isEmpty {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("About")
                            .font(RobloxFont.bold(15))
                            .foregroundStyle(RobloxColor.text)
                        Text(current.description)
                            .font(RobloxFont.regular(12.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .robloxCard()
                    .padding(.horizontal, Spacing.md)
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Details")
                            .font(RobloxFont.bold(15))
                            .foregroundStyle(RobloxColor.text)
                        Spacer()
                        if current.rating > 0 {
                            HStack(spacing: 4) {
                                RobloxIcon(icon: .star, size: 11, filled: true, color: RobloxColor.orange)
                                Text(current.ratingText)
                                    .font(RobloxFont.bold(11))
                                    .foregroundStyle(RobloxColor.secondaryText)
                            }
                        }
                    }
                    InfoRow(label: "Creator", value: current.creatorName.isEmpty ? "Roblox" : current.creatorName)
                    if let genre = current.genre, !genre.isEmpty {
                        InfoRow(label: "Genre", value: genre)
                    }
                    InfoRow(label: "Universe ID", value: "\(current.id)")
                    if let placeID = current.rootPlaceID {
                        InfoRow(label: "Place ID", value: "\(placeID)")
                    }
                    if current.playerCount > 0 {
                        InfoRow(label: "Players now", value: Format.number(current.playerCount))
                    }
                    if current.totalUpVotes + current.totalDownVotes > 0 {
                        InfoRow(
                            label: "Rating",
                            value: "\(Format.number(current.totalUpVotes)) up · \(Format.number(current.totalDownVotes)) down"
                        )
                    }
                }
                .robloxCard()
                .padding(.horizontal, Spacing.md)

                VStack(alignment: .leading, spacing: 9) {
                    Text("Add to your profile")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    Text("Show this experience on your local profile so friends can see what you're into.")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                    Button {
                        store.addGameToMyProfile(current)
                    } label: {
                        HStack(spacing: 6) {
                            RobloxIcon(icon: .personCheck, size: 13, filled: true, color: RobloxColor.text)
                            Text("Add to profile")
                        }
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                }
                .robloxCard()
                .padding(.horizontal, Spacing.md)

                LocalOnlyNotice(
                    text: "Playing opens the public Roblox experience page in your browser. Blox can't launch or join Roblox games, and favoriting here only changes your local list."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .task {
            if detail == nil, let loaded = await store.loadGameDetails(game) {
                detail = loaded
            }
        }
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(RobloxFont.extraBold(18))
                .foregroundStyle(RobloxColor.text)
            Text(label)
                .font(RobloxFont.regular(10.5))
                .foregroundStyle(RobloxColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private func play() {
        store.markPlayed(current)
        guard let publicURL else {
            store.showBanner("This experience doesn't have a public place link.", style: .warning)
            return
        }
        openURL(publicURL)
    }
}
