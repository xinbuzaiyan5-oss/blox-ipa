import SwiftUI

struct AccountMenuView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                header
                accountCard
                primaryLinks
                activityLinks
                moreLinks
                LocalOnlyNotice(
                    text: "This account menu belongs to your local Blox identity. Imported Roblox profiles keep their own names and counts."
                )
                .padding(.horizontal, Spacing.md)
                footer
            }
            .padding(.bottom, Spacing.xxl)
        }
        .background(RobloxColor.background.ignoresSafeArea())
    }

    private var header: some View {
        HStack {
            RobloxWordmark(size: 24)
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
            .accessibilityLabel("Close account menu")
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.md)
    }

    private var accountCard: some View {
        VStack(spacing: 0) {
            Button {
                open(.profile(.me))
            } label: {
                HStack(spacing: 13) {
                    AvatarView(
                        url: store.myHeadshotURL,
                        configuration: store.me.appearance,
                        customImageData: store.me.customAvatarData,
                        size: 62,
                        cornerRadius: 19
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(store.myDisplayName)
                                .font(RobloxFont.extraBold(20))
                                .foregroundStyle(RobloxColor.text)
                                .lineLimit(1)
                            if store.me.isVerified { VerifiedBadge(size: 14) }
                            if store.me.hasPlus { PlusBadge(size: 13) }
                        }
                        Text("@\(store.me.username)")
                            .font(RobloxFont.medium(12))
                            .foregroundStyle(RobloxColor.secondaryText)
                    }
                    Spacer(minLength: 4)
                    RobloxIcon(icon: .chevronRight, size: 13, color: RobloxColor.tertiaryText)
                }
                .padding(Spacing.sm)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())

            HStack(spacing: 7) {
                RobuxPill(amount: store.me.robux) {
                    open(.robux)
                }
                LocalPill()
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.bottom, Spacing.sm)
        }
        .background(RobloxColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(RobloxColor.border, lineWidth: 1)
        )
        .padding(.horizontal, Spacing.md)
    }

    private var primaryLinks: some View {
        sectionCard {
            LinkRow(icon: .person, title: "Profile", subtitle: "Local identity and public imports") {
                open(.profile(.me))
            }
            divider
            LinkRow(icon: .friends, title: "Friends", subtitle: "\(store.friends.count) saved on this device") {
                open(.friends)
            }
            divider
            LinkRow(icon: .hanger, title: "Inventory", subtitle: "\(store.presets.count) looks · \(store.inventory.count) items") {
                open(.inventory)
            }
            divider
            LinkRow(icon: .brush, title: "Avatar editor", subtitle: "Build a local look") {
                open(.appearance)
            }
            divider
            LinkRow(icon: .edit, title: "Edit profile", subtitle: "Name, about, badges, and photo") {
                open(.editProfile)
            }
        }
    }

    private var activityLinks: some View {
        sectionCard {
            LinkRow(icon: .card, title: "Transactions", subtitle: "\(store.ledger.count) local ledger entries") {
                open(.transactions)
            }
            divider
            LinkRow(icon: .bell, title: "Notifications", subtitle: store.unreadNotificationCount == 0 ? "All caught up" : "\(store.unreadNotificationCount) unread") {
                open(.notifications)
            }
            divider
            LinkRow(icon: .refresh, title: "Trades", subtitle: "\(store.trades.count) local trade plan\(store.trades.count == 1 ? "" : "s")") {
                open(.trades)
            }
            divider
            LinkRow(icon: .camera, title: "Moments", subtitle: "\(store.presets.count) saved look\(store.presets.count == 1 ? "" : "s")") {
                open(.moments)
            }
        }
    }

    private var moreLinks: some View {
        sectionCard {
            LinkRow(icon: .groups, title: "Communities", subtitle: "\(joinedCommunityCount) local membership\(joinedCommunityCount == 1 ? "" : "s")") {
                open(.communities)
            }
            divider
            LinkRow(icon: .download, title: "Import a profile", subtitle: "Load public Roblox data") {
                open(.importProfile)
            }
            divider
            LinkRow(icon: .list, title: "Learn about Blox", subtitle: "What is and isn't local") {
                open(.learn)
            }
            divider
            LinkRow(icon: .settings, title: "Settings", subtitle: "Theme, data, and friends proxy") {
                open(.settings)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 5) {
            Text("Blox · local roleplay companion")
                .font(RobloxFont.medium(11))
                .foregroundStyle(RobloxColor.secondaryText)
            Text("Not affiliated with Roblox Corporation. Public data belongs to its owners.")
                .font(RobloxFont.regular(9.5))
                .foregroundStyle(RobloxColor.tertiaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.lg)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.sm)
    }

    private var divider: some View {
        DividerLine().padding(.leading, 58)
    }

    private var joinedCommunityCount: Int {
        store.communities.filter(\.joined).count
    }

    private func sectionCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(RobloxColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(RobloxColor.border, lineWidth: 1)
        )
        .padding(.horizontal, Spacing.md)
    }

    private func open(_ route: Route) {
        router.push(route)
    }
}
