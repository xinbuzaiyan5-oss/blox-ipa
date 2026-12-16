import SwiftUI

struct CreateHubView: View {
    var showsBack: Bool = false

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @State private var showSaveAlert = false
    @State private var lookName = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                if showsBack {
                    ScreenHeader(title: "Create", subtitle: "Local tools for your roleplay identity", showBack: true)
                } else {
                    ScreenHeader(title: "Create", subtitle: "Build looks, stories, and local scenes") {
                        Button {
                            router.present(.search)
                        } label: {
                            ZStack {
                                Circle().fill(RobloxColor.field)
                                RobloxIcon(icon: .search, size: 17, color: RobloxColor.text)
                            }
                            .frame(width: 38, height: 38)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }

                hero

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Tools")
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 11), GridItem(.flexible(), spacing: 11)],
                        spacing: 11
                    ) {
                        CreateToolCard(
                            icon: .refresh,
                            title: "Local trades",
                            subtitle: "Plan item swaps with friends",
                            tint: RobloxColor.orange
                        ) {
                            router.push(.trades)
                        }
                        CreateToolCard(
                            icon: .groups,
                            title: "Communities",
                            subtitle: "Browse groups from imported profiles",
                            tint: RobloxColor.blue
                        ) {
                            router.push(.communities)
                        }
                        CreateToolCard(
                            icon: .camera,
                            title: "Moments",
                            subtitle: "Revisit your saved looks",
                            tint: RobloxColor.pink
                        ) {
                            router.push(.moments)
                        }
                        CreateToolCard(
                            icon: .list,
                            title: "Learn",
                            subtitle: "How the local preview works",
                            tint: RobloxColor.purple
                        ) {
                            router.push(.learn)
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }

                if !store.presets.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(
                            title: "Your creations",
                            subtitle: "\(store.presets.count) saved look\(store.presets.count == 1 ? "" : "s")",
                            actionTitle: "See all",
                            action: { router.push(.inventory) }
                        )
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Spacing.sm) {
                                ForEach(store.presets.prefix(10)) { preset in
                                    PresetCard(preset: preset, isApplied: store.isApplied(preset)) {
                                        router.push(.inventory)
                                    }
                                    .frame(width: 148)
                                }
                            }
                            .padding(.horizontal, Spacing.md)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Build on Roblox", subtitle: "Opens the real Creator Hub")
                    VStack(spacing: 0) {
                        Link(destination: URL(string: "https://create.roblox.com/")!) {
                            ExternalLinkRow(
                                icon: .studio,
                                title: "Roblox Studio",
                                subtitle: "Create experiences on Roblox",
                                tint: RobloxColor.blue
                            )
                        }
                        DividerLine().padding(.leading, 58)
                        Link(destination: URL(string: "https://create.roblox.com/docs")!) {
                            ExternalLinkRow(
                                icon: .list,
                                title: "Creator documentation",
                                subtitle: "Guides, references, and tutorials",
                                tint: RobloxColor.purple
                            )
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

                LocalOnlyNotice(
                    text: "Blox can't publish places or items to Roblox. Everything you create here is stored on this device as a local roleplay asset."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .alert("Save this look", isPresented: $showSaveAlert) {
            TextField("Look name", text: $lookName)
            Button("Save") {
                store.saveCurrentLook(name: lookName)
                lookName = ""
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The look is saved under Avatars in your local inventory.")
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("AVATAR EDITOR")
                        .font(RobloxFont.bold(9.5))
                        .tracking(1.1)
                        .foregroundStyle(.white.opacity(0.7))
                    Text("Make your look\nfeel like you.")
                        .font(RobloxFont.extraBold(24))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Body colors, scales, and saved outfits — all local.")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Avatar3DView(
                    configuration: store.me.appearance ?? .standard,
                    interaction: .none,
                    autoRotate: true,
                    showsFloor: true
                )
                .frame(width: 112, height: 144)
                .offset(y: 4)
            }

            HStack(spacing: 9) {
                Button {
                    router.push(.appearance)
                } label: {
                    Text("Open editor")
                }
                .buttonStyle(PrimaryPillButtonStyle(background: .white, foreground: RobloxColor.black))

                Button {
                    showSaveAlert = true
                } label: {
                    Text("Save look")
                }
                .buttonStyle(PrimaryPillButtonStyle(background: .white.opacity(0.16), foreground: .white))
            }
        }
        .padding(Spacing.md)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x1D1D22), Color(hex: 0x3A3A44)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .padding(.horizontal, Spacing.md)
    }
}

private struct CreateToolCard: View {
    let icon: BuilderIcon
    let title: String
    let subtitle: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 9) {
                IconBadge(icon: icon, size: 36, background: tint.opacity(0.12), foreground: tint)
                Text(title)
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.text)
                Text(subtitle)
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .topLeading)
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
}

private struct ExternalLinkRow: View {
    let icon: BuilderIcon
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        HStack(spacing: 11) {
            IconBadge(icon: icon, size: 36, background: tint.opacity(0.12), foreground: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(RobloxFont.medium(14))
                    .foregroundStyle(RobloxColor.text)
                Text(subtitle)
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.secondaryText)
            }
            Spacer()
            RobloxIcon(icon: .share, size: 13, color: RobloxColor.tertiaryText)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
