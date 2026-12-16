import SwiftUI

/// Explains the split between public Roblox data and the local roleplay layer.
struct LearnView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "How Blox works",
                    subtitle: "Public data in, local previews out",
                    showBack: true
                )

                heroCard

                section(
                    title: "Loaded from Roblox",
                    subtitle: "Public endpoints, no sign-in"
                ) {
                    fact(
                        icon: .person,
                        tint: RobloxColor.blue,
                        title: "Profiles",
                        detail: "Usernames, display names, descriptions, join dates, badges, and follower counts come from the public users API."
                    )
                    divider
                    fact(
                        icon: .outfit,
                        tint: RobloxColor.purple,
                        title: "Avatars and outfits",
                        detail: "Usernames, display names, equipped items, and outfits come from the public avatar API. The Me tab shows Roblox's own full-body render. Saving a look stores a local visual preset and does not change Roblox."
                    )
                    divider
                    fact(
                        icon: .games,
                        tint: RobloxColor.orange,
                        title: "Experiences and catalog",
                        detail: "Public experience details, catalog items, and search results are fetched live each time you open them."
                    )
                    divider
                    fact(
                        icon: .groups,
                        tint: RobloxColor.green,
                        title: "Communities",
                        detail: "Public groups listed on an imported profile appear as discoverable communities."
                    )
                }

                section(
                    title: "Stays on this device",
                    subtitle: "Your roleplay layer"
                ) {
                    fact(
                        icon: .brush,
                        tint: RobloxColor.pink,
                        title: "Your identity",
                        detail: "Your local name, about text, badges, counts, and custom photo live only in this app."
                    )
                    divider
                    fact(
                        icon: .hanger,
                        tint: RobloxColor.blue,
                        title: "Looks and inventory",
                        detail: "Saved appearance presets and collected items are local records. Wearing them changes your preview, never your real avatar."
                    )
                    divider
                    fact(
                        icon: .robux,
                        tint: RobloxColor.robux,
                        title: "Balance and ledger",
                        detail: "Robux shown here is pretend. Purchases, trades, and transactions are recorded in a local ledger only."
                    )
                    divider
                    fact(
                        icon: .chat,
                        tint: RobloxColor.purple,
                        title: "Chats and communities",
                        detail: "Messages and community memberships are local previews. Nothing is sent to Roblox and no real group is joined."
                    )
                }

                section(
                    title: "Friends and privacy",
                    subtitle: "What Roblox allows"
                ) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Friend lists are private by default")
                            .font(RobloxFont.bold(13.5))
                            .foregroundStyle(RobloxColor.text)
                        Text("Roblox does not return another user's friend list to signed-out requests. Blox tries the public friends endpoint, then an optional proxy you configure in Settings. If both are unavailable, friends simply stay empty — no error, no fake data.")
                            .font(RobloxFont.regular(12))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.bottom, 2)

                    Button {
                        router.push(.settings)
                    } label: {
                        HStack(spacing: 8) {
                            RobloxIcon(icon: .settings, size: 13, color: RobloxColor.blue)
                            Text("Open friends proxy settings")
                                .font(RobloxFont.bold(12.5))
                                .foregroundStyle(RobloxColor.blue)
                            Spacer()
                            RobloxIcon(icon: .chevronRight, size: 11, color: RobloxColor.blue)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                section(
                    title: "Good to know",
                    subtitle: "Limits of a companion app"
                ) {
                    fact(
                        icon: .shield,
                        tint: RobloxColor.robux,
                        title: "No account access",
                        detail: "Blox never asks for a Roblox password or cookie. There is no sign-in and no way to act as you on Roblox."
                    )
                    divider
                    fact(
                        icon: .lock,
                        tint: RobloxColor.secondaryText,
                        title: "No server writes",
                        detail: "Imported profiles are read-only copies. Applying a look or joining a community changes local state, not Roblox."
                    )
                    divider
                    fact(
                        icon: .refresh,
                        tint: RobloxColor.orange,
                        title: "Data can change",
                        detail: "Public profiles update on Roblox's side. Pull to refresh or reopen a profile to see the latest public data."
                    )
                }

                importCallout

                LocalOnlyNotice(
                    text: "Blox is an unofficial roleplay companion. Roblox and its content belong to Roblox Corporation and their respective owners."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
    }

    // MARK: - Pieces

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(.white.opacity(0.16))
                    RobloxWordmark(size: 20, color: .white)
                }
                .frame(width: 82, height: 44)

                Spacer()

                HStack(spacing: 5) {
                    Circle()
                        .fill(Color(hex: 0xB9FFDA))
                        .frame(width: 7, height: 7)
                    Text("PUBLIC DATA")
                        .font(RobloxFont.bold(9))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.85))
                }
            }

            Text("A local playground built on public Roblox data.")
                .font(RobloxFont.extraBold(22))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text("Import any public profile, explore its avatar and outfits, then build your own roleplay identity — all without touching a real account.")
                .font(RobloxFont.regular(12.5))
                .foregroundStyle(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x1B1B20), Color(hex: 0x3A2E63)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .padding(.horizontal, Spacing.md)
    }

    private var importCallout: some View {
        Button {
            router.push(.importProfile)
        } label: {
            HStack(spacing: 12) {
                IconBadge(
                    icon: .download,
                    size: 40,
                    background: RobloxColor.blue.opacity(0.12),
                    foreground: RobloxColor.blue
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.importedProfiles.isEmpty ? "Import your first profile" : "Import another profile")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    Text("Enter a public Roblox username to get started")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                RobloxIcon(icon: .chevronRight, size: 12, color: RobloxColor.tertiaryText)
            }
            .padding(Spacing.sm)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, Spacing.md)
    }

    private func section<Content: View>(
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, subtitle: subtitle)
            VStack(spacing: 0) {
                content()
            }
            .padding(Spacing.sm)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
            .padding(.horizontal, Spacing.md)
        }
    }

    private func fact(
        icon: BuilderIcon,
        tint: Color,
        title: String,
        detail: String
    ) -> some View {
        HStack(alignment: .top, spacing: 11) {
            IconBadge(
                icon: icon,
                size: 34,
                background: tint.opacity(0.12),
                foreground: tint
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(RobloxFont.bold(13.5))
                    .foregroundStyle(RobloxColor.text)
                Text(detail)
                    .font(RobloxFont.regular(11.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
    }

    private var divider: some View {
        DividerLine().padding(.leading, 45)
    }
}
