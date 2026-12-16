import SwiftUI
import CoreImage.CIFilterBuiltins

private enum HomeFeed: String, CaseIterable, Hashable {
    case forYou
    case charts

    var title: String {
        switch self {
        case .forYou: return "For you"
        case .charts: return "Charts"
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var feed: HomeFeed = .forYou
    @State private var showQR = false

    private let chartSortIDs: Set<String> = [
        "top-trending", "up-and-coming", "top-playing-now", "top-revisited"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                homeHeader
                UnderlineTabs(
                    items: HomeFeed.allCases,
                    selection: $feed,
                    title: { $0.title }
                )
                playerRow
                actionRow

                if store.homeSections.isEmpty, store.homeLoading {
                    HomeSkeleton()
                } else if store.homeSections.isEmpty, let error = store.homeError {
                    ErrorStateView(
                        title: "Experiences couldn't load",
                        message: error,
                        retry: { Task { await store.refreshHome(force: true) } }
                    )
                    .padding(.horizontal, Spacing.md)
                } else if visibleSections.isEmpty {
                    EmptyStateView(
                        icon: .games,
                        title: feed == .charts ? "No charts yet" : "Nothing here yet",
                        message: "Pull to refresh.",
                        actionTitle: "Refresh",
                        action: { Task { await store.refreshHome(force: true) } }
                    )
                } else {
                    if feed == .forYou, let featured = featuredGame {
                        featuredCard(featured)
                    }
                    ForEach(carouselSections) { section in
                        GameCarousel(section: section) { game in
                            router.push(.game(game))
                        }
                    }
                }
            }
            .padding(.top, 6)
            .padding(.bottom, Spacing.xxl)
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
        .sheet(isPresented: $showQR) {
            ProfileQRSheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private var forYouSections: [HomeSection] {
        store.homeSections.filter { !chartSortIDs.contains($0.id) }
    }

    private var chartSections: [HomeSection] {
        store.homeSections.filter { chartSortIDs.contains($0.id) }
    }

    private var visibleSections: [HomeSection] {
        feed == .charts ? chartSections : forYouSections
    }

    private var featuredGame: RobloxGame? {
        forYouSections.first?.games.first
    }

    private var carouselSections: [HomeSection] {
        guard feed == .forYou, featuredGame != nil, var first = forYouSections.first else {
            return visibleSections
        }
        var rest = Array(forYouSections.dropFirst())
        if first.games.count > 1 {
            first.games.removeFirst()
            first.title = "Recommended For You"
            rest.insert(first, at: 0)
        }
        return rest
    }

    private var homeHeader: some View {
        HStack(spacing: 14) {
            Button {
                router.present(.account)
            } label: {
                ZStack(alignment: .topTrailing) {
                    RobloxIcon(icon: .list, size: 22, color: RobloxColor.text)
                    if store.unreadNotificationCount > 0 {
                        Circle()
                            .fill(Color(hex: 0x2F6BFF))
                            .frame(width: 8, height: 8)
                            .offset(x: 2, y: -2)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Menu")

            Text("ROBLOX")
                .font(RobloxFont.extraBold(26))
                .tracking(-0.6)
                .foregroundStyle(RobloxColor.text)

            Spacer(minLength: 0)

            headerIcon(.search, "Search") { router.present(.search) }
            headerIcon(.hexagon, "Robux") { router.push(.robux) }
            headerIcon(.bell, "Notifications") { router.push(.notifications) }
        }
        .padding(.horizontal, Spacing.md)
    }

    private func headerIcon(_ icon: BuilderIcon, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            RobloxIcon(icon: icon, size: 22, color: RobloxColor.text)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var playerRow: some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                AvatarView(
                    url: store.myHeadshotURL,
                    configuration: store.me.appearance,
                    customImageData: store.me.customAvatarData,
                    size: 36,
                    cornerRadius: 18
                )
                Circle()
                    .fill(Color(hex: 0x2F6BFF))
                    .frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(RobloxColor.background, lineWidth: 2))
            }
            Text(store.me.displayName)
                .font(RobloxFont.extraBold(22))
                .foregroundStyle(RobloxColor.text)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.md)
    }

    private var actionRow: some View {
        HStack(alignment: .center, spacing: 16) {
            circleAction(.personPlus, "Add Friends") {
                router.present(.importProfile)
            }
            circleAction(.grid, "Share QR") {
                showQR = true
            }
            if store.friendProfiles.isEmpty {
                Text("Let's play! Start by adding a friend.")
                    .font(RobloxFont.regular(15))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.friendProfiles.prefix(8)) { entry in
                            Button {
                                router.push(.profile(.roblox(entry.profile.id)))
                            } label: {
                                AvatarView(
                                    url: entry.profile.headshotURL,
                                    configuration: entry.profile.avatar,
                                    size: 44
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(entry.profile.displayName)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.md)
    }

    private func circleAction(_ icon: BuilderIcon, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(Color(hex: 0xEEEEF2))
                    RobloxIcon(icon: icon, size: 26, color: RobloxColor.text)
                }
                .frame(width: 84, height: 84)
                Text(title)
                    .font(RobloxFont.medium(13))
                    .foregroundStyle(RobloxColor.text)
            }
        }
        .buttonStyle(.plain)
    }

    private func featuredCard(_ game: RobloxGame) -> some View {
        Button {
            router.push(.game(game))
        } label: {
            ZStack(alignment: .bottomLeading) {
                RemoteImage(
                    url: game.thumbURL ?? game.iconURL,
                    contentMode: .fill,
                    placeholderIcon: .games
                )
                .frame(height: 196)
                .frame(maxWidth: .infinity)
                .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.72)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 8) {
                    if game.isSponsored {
                        Text("Event")
                            .font(RobloxFont.bold(12))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(.white))
                    }
                    Text(game.name)
                        .font(RobloxFont.extraBold(22))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(game.playerCount > 0 ? game.playingText : game.visitText)
                        .font(RobloxFont.medium(14))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("Join")
                        .font(RobloxFont.bold(15))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(hex: 0x3B6CFF)))
                }
                .padding(14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.md)
        .accessibilityLabel("\(game.name), Join")
    }
}

private struct ProfileQRSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Share QR")
                    .font(RobloxFont.extraBold(20))
                Spacer()
                Button("Done") { dismiss() }
                    .font(RobloxFont.bold(15))
            }
            if let image = qrImage {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 220, height: 220)
            }
            Text(linkText)
                .font(RobloxFont.regular(13))
                .foregroundStyle(RobloxColor.secondaryText)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(RobloxColor.surface.ignoresSafeArea())
    }

    private var profileURL: URL? {
        if let id = store.me.lookSourceUserID {
            return URL(string: "https://www.roblox.com/users/\(id)/profile")
        }
        let name = store.me.username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != "you" else { return nil }
        return URL(string: "https://www.roblox.com/users/profile?username=\(name)")
    }

    private var linkText: String {
        profileURL?.absoluteString ?? "Import a Roblox profile to share its page."
    }

    private var qrImage: UIImage? {
        let payload = profileURL?.absoluteString ?? store.me.displayName
        guard let data = payload.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
