import SwiftUI

// MARK: - Experiences

struct GameTile: View {
    let game: RobloxGame
    var width: CGFloat = 164
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topLeading) {
                    RemoteImage(
                        url: game.thumbURL ?? game.iconURL,
                        contentMode: .fill,
                        placeholderIcon: .games
                    )
                    .frame(width: width, height: width * 0.5625)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if game.isSponsored {
                        TagChip(text: "Sponsored", color: .white, background: .black.opacity(0.55))
                            .padding(7)
                    } else if let maturity = game.maturity, !maturity.isEmpty {
                        TagChip(text: maturity, color: .white, background: .black.opacity(0.45))
                            .padding(7)
                    }
                }
                Text(game.name)
                    .font(RobloxFont.bold(13))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(2)
                    .frame(height: 34, alignment: .topLeading)
                HStack(spacing: 4) {
                    if game.playerCount > 0 {
                        Circle().fill(RobloxColor.green).frame(width: 5, height: 5)
                    }
                    Text(game.playerCount > 0 ? game.playingText : game.visitText)
                        .font(RobloxFont.regular(11))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .lineLimit(1)
                }
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel("\(game.name), \(game.playingText)")
    }
}

struct GameCarousel: View {
    let section: HomeSection
    var onSelect: (RobloxGame) -> Void
    var onSeeAll: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: section.title,
                subtitle: section.subtitle,
                actionTitle: onSeeAll == nil ? nil : "See all",
                action: onSeeAll
            )
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Spacing.sm) {
                    ForEach(section.games) { game in
                        GameTile(game: game, action: { onSelect(game) })
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, 2)
            }
        }
    }
}

struct GameGridCard: View {
    let game: RobloxGame
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                RemoteImage(
                    url: game.thumbURL ?? game.iconURL,
                    contentMode: .fill,
                    placeholderIcon: .games
                )
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                Text(game.name)
                    .font(RobloxFont.bold(13))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(2)
                    .frame(minHeight: 32, alignment: .topLeading)
                Text(game.playingText)
                    .font(RobloxFont.regular(11))
                    .foregroundStyle(RobloxColor.secondaryText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct ContinuePlayingCard: View {
    let game: RobloxGame
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                RemoteImage(
                    url: game.iconURL ?? game.thumbURL,
                    contentMode: .fill,
                    placeholderIcon: .games
                )
                .frame(width: 86, height: 86)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text("JUMP BACK IN")
                            .font(RobloxFont.bold(9))
                            .tracking(0.8)
                            .foregroundStyle(RobloxColor.tertiaryText)
                    }
                    Text(game.name)
                        .font(RobloxFont.extraBold(17))
                        .foregroundStyle(RobloxColor.text)
                        .lineLimit(2)
                    Text(game.playingText)
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                Spacer(minLength: 4)
                ZStack {
                    Circle().fill(RobloxColor.black)
                    RobloxIcon(icon: .play, size: 16, filled: true, color: .white)
                }
                .frame(width: 40, height: 40)
            }
            .padding(Spacing.sm)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, Spacing.md)
    }
}

// MARK: - Marketplace

struct CatalogTile: View {
    let item: CatalogItem
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    RemoteImage(
                        url: item.thumbnailURL,
                        contentMode: .fit,
                        placeholderIcon: .tshirt
                    )
                    .aspectRatio(1, contentMode: .fit)
                    .background(RobloxColor.field)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Text(item.priceText)
                        .font(RobloxFont.bold(11))
                        .foregroundStyle(item.isOffSale ? RobloxColor.secondaryText : RobloxColor.text)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.regularMaterial)
                        .clipShape(Capsule())
                        .padding(7)
                }
                Text(item.name)
                    .font(RobloxFont.medium(12.5))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(2)
                    .frame(minHeight: 30, alignment: .topLeading)
                Text(item.creatorLine)
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

// MARK: - People

struct UserRow: View {
    let name: String
    let username: String
    var avatarURL: URL?
    var configuration: AvatarConfiguration?
    var customImageData: Data?
    var subtitle: String?
    var isVerified: Bool = false
    var isOnline: Bool? = nil
    var trailing: String? = nil
    var showsChevron: Bool = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(
                        url: avatarURL,
                        configuration: configuration,
                        customImageData: customImageData,
                        size: 46,
                        cornerRadius: 14
                    )
                    if let isOnline {
                        StatusDot(isOnline: isOnline, size: 11)
                            .offset(x: 2, y: 1)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(name)
                            .font(RobloxFont.bold(14.5))
                            .foregroundStyle(RobloxColor.text)
                            .lineLimit(1)
                        if isVerified {
                            VerifiedBadge(size: 13)
                        }
                    }
                    Text("@\(username)")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .lineLimit(1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(RobloxFont.regular(10.5))
                            .foregroundStyle(RobloxColor.tertiaryText)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                if let trailing {
                    Text(trailing)
                        .font(RobloxFont.medium(11))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                if showsChevron {
                    RobloxIcon(icon: .chevronRight, size: 12, color: RobloxColor.tertiaryText)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct FriendsStrip: View {
    let entries: [FriendEntry]
    var onSelect: (RobloxProfile) -> Void
    var onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Friends", actionTitle: "See all", action: onSeeAll)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Spacing.md) {
                    ForEach(entries) { entry in
                        Button {
                            onSelect(entry.profile)
                        } label: {
                            VStack(spacing: 6) {
                                ZStack(alignment: .bottomTrailing) {
                                    AvatarView(
                                        url: entry.profile.headshotURL,
                                        configuration: entry.profile.avatar,
                                        size: 62,
                                        cornerRadius: 20
                                    )
                                    StatusDot(
                                        isOnline: entry.friend.isOnline ?? (entry.friend.status == "Online"),
                                        size: 12
                                    )
                                    .offset(x: 2, y: 1)
                                }
                                Text(entry.profile.displayName)
                                    .font(RobloxFont.medium(11))
                                    .foregroundStyle(RobloxColor.text)
                                    .lineLimit(1)
                                    .frame(width: 68)
                            }
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }
}

struct GroupRow: View {
    let group: RobloxGroup
    var joined: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                RemoteImage(url: group.iconURL, contentMode: .fill, placeholderIcon: .groups)
                    .frame(width: 46, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(group.name)
                            .font(RobloxFont.bold(14))
                            .foregroundStyle(RobloxColor.text)
                            .lineLimit(1)
                        if group.hasVerifiedBadge { VerifiedBadge(size: 12) }
                    }
                    Text(group.roleName)
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                    Text("\(Format.compact(group.memberCount)) members")
                        .font(RobloxFont.regular(10.5))
                        .foregroundStyle(RobloxColor.tertiaryText)
                }
                Spacer(minLength: 6)
                if joined {
                    TagChip(text: "Joined", color: RobloxColor.robux, background: RobloxColor.robuxSoft)
                }
                RobloxIcon(icon: .chevronRight, size: 12, color: RobloxColor.tertiaryText)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

// MARK: - Looks

struct OutfitCard: View {
    let outfit: RobloxOutfit
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(RobloxColor.field)
                    if outfit.thumbnailURL != nil {
                        RemoteImage(url: outfit.thumbnailURL, contentMode: .fit, placeholderIcon: .outfit)
                            .padding(4)
                    } else if let avatar = outfit.avatar {
                        Avatar3DView(
                            configuration: avatar,
                            interaction: .none,
                            autoRotate: false,
                            showsFloor: false
                        )
                        .padding(4)
                    }
                }
                .frame(height: 130)
                Text(outfit.name)
                    .font(RobloxFont.medium(12))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(1)
            }
            .frame(width: 108)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct PresetCard: View {
    let preset: OutfitPreset
    var isApplied: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topLeading) {
                    LinearGradient(
                        colors: [RobloxColor.field, RobloxColor.fieldStrong],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    if let url = preset.thumbnailURL {
                        RemoteImage(url: url, contentMode: .fit, placeholderIcon: .person, showsPlaceholderBackground: false)
                            .padding(6)
                    } else {
                        Avatar3DView(
                            configuration: preset.avatar ?? .standard,
                            interaction: .none,
                            autoRotate: false,
                            showsFloor: false
                        )
                        .padding(6)
                    }
                }
                .frame(height: 158)
                .overlay(alignment: .topTrailing) {
                    if isApplied {
                        TagChip(text: "Wearing", color: .white, background: RobloxColor.robux)
                            .padding(8)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(preset.name)
                        .font(RobloxFont.bold(13))
                        .foregroundStyle(RobloxColor.text)
                        .lineLimit(1)
                    if let attribution = preset.attribution {
                        Text(attribution)
                            .font(RobloxFont.regular(9.5))
                            .foregroundStyle(RobloxColor.tertiaryText)
                            .lineLimit(1)
                    } else {
                        Text(Format.shortDate(preset.createdAt))
                            .font(RobloxFont.regular(9.5))
                            .foregroundStyle(RobloxColor.tertiaryText)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RobloxColor.surface)
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(isApplied ? RobloxColor.robux : RobloxColor.border, lineWidth: isApplied ? 1.5 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct InventoryTile: View {
    let item: InventoryItem
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                ZStack(alignment: .topTrailing) {
                    RemoteImage(url: item.thumbnailURL, contentMode: .fit, placeholderIcon: item.category.icon)
                        .aspectRatio(1, contentMode: .fit)
                        .background(RobloxColor.field)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    if item.isLocalPreview {
                        Text("LOCAL")
                            .font(RobloxFont.bold(8))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2.5)
                            .background(.black.opacity(0.45))
                            .clipShape(Capsule())
                            .padding(5)
                    }
                }
                Text(item.name)
                    .font(RobloxFont.medium(11.5))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(2)
                    .frame(minHeight: 27, alignment: .topLeading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

// MARK: - Activity

struct NotificationRow: View {
    let notification: AppNotification
    var action: () -> Void

    private var icon: BuilderIcon {
        switch notification.kind {
        case "import": return .download
        case "friend": return .friends
        case "look": return .hanger
        case "inventory": return .marketplace
        case "robux": return .robux
        case "trade": return .refresh
        default: return .bell
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 11) {
                IconBadge(
                    icon: icon,
                    size: 38,
                    background: notification.isRead ? RobloxColor.field : RobloxColor.blueSoft,
                    foreground: notification.isRead ? RobloxColor.secondaryText : RobloxColor.blue
                )
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(notification.title)
                            .font(RobloxFont.bold(14))
                            .foregroundStyle(RobloxColor.text)
                            .lineLimit(1)
                        if !notification.isRead {
                            Circle().fill(RobloxColor.blue).frame(width: 6, height: 6)
                        }
                    }
                    Text(notification.body)
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .lineLimit(2)
                    Text(Format.relative(notification.date))
                        .font(RobloxFont.regular(10))
                        .foregroundStyle(RobloxColor.tertiaryText)
                }
                Spacer(minLength: 4)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct LedgerRow: View {
    let entry: LedgerEntry

    var body: some View {
        HStack(spacing: 11) {
            IconBadge(
                icon: entry.amount >= 0 ? .plus : .minus,
                size: 36,
                background: entry.amount >= 0 ? RobloxColor.greenSoft : RobloxColor.field,
                foreground: entry.amount >= 0 ? RobloxColor.robux : RobloxColor.secondaryText
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(RobloxFont.medium(14))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(1)
                Text("\(entry.subtitle) · \(Format.shortDate(entry.date))")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text("\(entry.amount >= 0 ? "+" : "−")\(Format.number(abs(entry.amount)))")
                .font(RobloxFont.bold(13))
                .foregroundStyle(entry.amount >= 0 ? RobloxColor.robux : RobloxColor.text)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 9)
    }
}

struct TradeRow: View {
    let trade: Trade
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("Trade with @\(trade.partnerName)")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    Spacer()
                    TagChip(
                        text: trade.status.title,
                        color: trade.status == .completed ? RobloxColor.robux : RobloxColor.orange,
                        background: trade.status == .completed ? RobloxColor.robuxSoft : RobloxColor.orangeSoft
                    )
                }
                HStack(spacing: Spacing.sm) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("You give")
                            .font(RobloxFont.bold(9))
                            .foregroundStyle(RobloxColor.tertiaryText)
                        Text(trade.giving.isEmpty ? "Nothing" : trade.giving.map(\.name).joined(separator: ", "))
                            .font(RobloxFont.regular(11))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .lineLimit(1)
                    }
                    RobloxIcon(icon: .refresh, size: 13, color: RobloxColor.tertiaryText)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("You receive")
                            .font(RobloxFont.bold(9))
                            .foregroundStyle(RobloxColor.tertiaryText)
                        Text(trade.receiving.isEmpty ? "Nothing" : trade.receiving.map(\.name).joined(separator: ", "))
                            .font(RobloxFont.regular(11))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .lineLimit(1)
                    }
                }
                Text(Format.relative(trade.createdAt))
                    .font(RobloxFont.regular(9.5))
                    .foregroundStyle(RobloxColor.tertiaryText)
            }
            .padding(Spacing.sm)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
            .padding(.horizontal, Spacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}
