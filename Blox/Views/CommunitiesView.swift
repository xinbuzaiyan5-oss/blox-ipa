import SwiftUI

struct CommunitiesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var tab: CommunityTab = .discover
    @State private var query = ""

    private var discovered: [RobloxGroup] {
        var seen = Set<Int>()
        var groups: [RobloxGroup] = []
        for profile in store.importedProfiles {
            for group in profile.groups where seen.insert(group.id).inserted {
                groups.append(group)
            }
        }
        return groups.sorted { $0.memberCount > $1.memberCount }
    }

    private var joined: [Community] {
        store.communities
            .filter(\.joined)
            .sorted { $0.memberCount > $1.memberCount }
    }

    private var filteredGroups: [RobloxGroup] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return discovered }
        return discovered.filter {
            $0.name.localizedCaseInsensitiveContains(term)
                || $0.roleName.localizedCaseInsensitiveContains(term)
        }
    }

    private var filteredJoined: [Community] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return joined }
        return joined.filter {
            $0.name.localizedCaseInsensitiveContains(term)
                || $0.roleName.localizedCaseInsensitiveContains(term)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: "Communities",
                subtitle: "Local group memberships",
                showBack: true
            ) {
                Button {
                    router.push(.importProfile)
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.field)
                        RobloxIcon(icon: .personPlus, size: 16, color: RobloxColor.text)
                    }
                    .frame(width: 38, height: 38)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Import a profile")
            }

            SearchTextField(placeholder: "Search communities", text: $query)
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.sm)

            ChipPicker(items: CommunityTab.allCases, selection: $tab, title: { $0.title }, icon: { $0.icon })
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    switch tab {
                    case .discover:
                        discoverContent
                    case .joined:
                        joinedContent
                    }

                    LocalOnlyNotice(
                        text: "Communities come from the public groups on profiles you imported. Joining here is a local roleplay membership and does not join the real group."
                    )
                    .padding(.horizontal, Spacing.md)
                }
                .padding(.top, Spacing.xs)
                .padding(.bottom, Spacing.xxl)
            }
        }
        .screenBackground()
    }

    @ViewBuilder
    private var discoverContent: some View {
        if store.importedProfiles.isEmpty {
            EmptyStateView(
                icon: .groups,
                title: "No communities to discover",
                message: "Import a public Roblox profile. The groups shown on that profile will appear here as discoverable communities.",
                actionTitle: "Import a profile",
                action: { router.push(.importProfile) }
            )
            .padding(.top, Spacing.xl)
        } else if filteredGroups.isEmpty {
            EmptyStateView(
                icon: .search,
                title: query.isEmpty ? "No public groups found" : "No matching communities",
                message: query.isEmpty
                    ? "The profiles you imported didn't include any public groups."
                    : "Try a different community name.",
                actionTitle: query.isEmpty ? nil : "Clear search",
                action: { query = "" }
            )
            .padding(.top, Spacing.xl)
        } else {
            VStack(spacing: 0) {
                ForEach(filteredGroups) { group in
                    GroupRow(group: group, joined: isJoined(group.id)) {
                        toggle(group)
                    }
                    if group.id != filteredGroups.last?.id {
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

    @ViewBuilder
    private var joinedContent: some View {
        if store.communities.isEmpty {
            EmptyStateView(
                icon: .groups,
                title: "No local memberships",
                message: "Tap a community on the Discover tab to join it locally for your roleplay.",
                actionTitle: "Discover communities",
                action: { tab = .discover }
            )
            .padding(.top, Spacing.xl)
        } else if filteredJoined.isEmpty {
            EmptyStateView(
                icon: .search,
                title: "No matching memberships",
                message: "Try a different community name.",
                actionTitle: "Clear search",
                action: { query = "" }
            )
            .padding(.top, Spacing.xl)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(filteredJoined) { community in
                    HStack(spacing: 0) {
                        GroupRow(group: group(from: community), joined: true) {
                            store.toggleCommunity(community)
                        }
                        Button {
                            store.toggleCommunity(community)
                        } label: {
                            Text("Leave")
                                .font(RobloxFont.bold(11))
                                .foregroundStyle(RobloxColor.red)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(RobloxColor.redSoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PressableButtonStyle())
                        .padding(.trailing, Spacing.md)
                    }
                }
            }
        }
    }

    private func isJoined(_ id: Int) -> Bool {
        store.communities.first(where: { $0.id == id })?.joined ?? false
    }

    private func toggle(_ group: RobloxGroup) {
        let community = Community(
            id: group.id,
            name: group.name,
            roleName: group.roleName,
            memberCount: group.memberCount,
            iconURL: group.iconURL,
            hasVerifiedBadge: group.hasVerifiedBadge,
            joined: false
        )
        store.toggleCommunity(community)
        store.showBanner(
            isJoined(group.id) ? "Joined \(group.name) locally." : "Left the local membership.",
            style: .info
        )
        Haptics.tap(enabled: store.settings.hapticsEnabled)
    }

    private func group(from community: Community) -> RobloxGroup {
        RobloxGroup(
            id: community.id,
            name: community.name,
            roleName: community.roleName,
            memberCount: community.memberCount,
            hasVerifiedBadge: community.hasVerifiedBadge,
            iconURL: community.iconURL
        )
    }
}

private enum CommunityTab: String, CaseIterable, Hashable {
    case discover
    case joined

    var title: String {
        switch self {
        case .discover: return "Discover"
        case .joined: return "Joined"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .discover: return .compass
        case .joined: return .check
        }
    }
}
