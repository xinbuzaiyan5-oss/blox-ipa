import SwiftUI
import UIKit

enum ProfileTab: String, CaseIterable, Hashable {
    case about
    case outfits
    case friends
    case groups
    case games

    var title: String {
        switch self {
        case .about: return "About"
        case .outfits: return "Outfits"
        case .friends: return "Friends"
        case .groups: return "Groups"
        case .games: return "Experiences"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .about: return .info
        case .outfits: return .hanger
        case .friends: return .friends
        case .groups: return .groups
        case .games: return .games
        }
    }
}

struct ProfileView: View {
    let subject: ProfileSubject

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var selectedTab: ProfileTab = .about
    @State private var showSaveLookAlert = false
    @State private var lookName = ""
    @State private var renamingPreset: OutfitPreset?
    @State private var renameText = ""
    @State private var showRemoveFriend = false
    @State private var fetchedFriends: [RobloxAPI.FriendResult] = []
    @State private var publicFriendHeadshots: [Int: URL] = [:]
    @State private var loadingPublicFriends = false
    @State private var publicFriendsError: String?

    private var profileID: Int? {
        if case .roblox(let id) = subject { return id }
        return nil
    }

    private var profile: RobloxProfile? {
        guard let profileID else { return nil }
        return store.profile(for: profileID)
    }

    private var isMe: Bool {
        if case .me = subject { return true }
        return false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                topBar
                if isMe {
                    myProfile
                } else {
                    otherProfile
                }
            }
            .padding(.bottom, Spacing.xxl)
        }
        .screenBackground()
        .task(id: subject) {
            if let profileID, store.profile(for: profileID) == nil {
                await store.loadProfile(id: profileID)
            }
        }
        .refreshable {
            if let profileID {
                await store.refreshProfile(id: profileID)
            }
        }
        .alert("Name this look", isPresented: $showSaveLookAlert) {
            TextField("Look name", text: $lookName)
            Button("Save") {
                store.saveCurrentLook(name: lookName)
                lookName = ""
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This saves a local visual preset under Avatars in your inventory.")
        }
        .alert(
            "Rename preset",
            isPresented: Binding(
                get: { renamingPreset != nil },
                set: { newValue in
                    if !newValue { renamingPreset = nil }
                }
            )
        ) {
            TextField("Preset name", text: $renameText)
            Button("Save") {
                if let preset = renamingPreset {
                    store.renamePreset(preset, to: renameText)
                }
                renamingPreset = nil
            }
            Button("Cancel", role: .cancel) {
                renamingPreset = nil
            }
        }
        .confirmationDialog(
            "Remove this friend?",
            isPresented: $showRemoveFriend,
            titleVisibility: .visible
        ) {
            if let profileID {
                Button("Remove from this device", role: .destructive) {
                    store.removeFriend(profileID: profileID)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The imported public profile stays in your saved profiles unless you clear local data.")
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        ScreenHeader(
            title: "Profile",
            subtitle: isMe ? "Your local roleplay identity" : "Public Roblox profile",
            showBack: true
        ) {
            HStack(spacing: 8) {
                if isMe {
                    Button {
                        router.push(.settings)
                    } label: {
                        roundHeaderIcon(.settings)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Settings")
                }
                Menu {
                    if isMe {
                        Button("Edit profile", systemImage: "pencil") { router.push(.editProfile) }
                        Button("Appearance", systemImage: "person.crop.rectangle") { router.push(.appearance) }
                        Button("Inventory", systemImage: "shippingbox") { router.push(.inventory) }
                        Button("Save current look", systemImage: "square.and.arrow.down") {
                            lookName = ""
                            showSaveLookAlert = true
                        }
                        Button("Settings", systemImage: "gearshape") { router.push(.settings) }
                    } else if let profile {
                        Button("Refresh profile", systemImage: "arrow.clockwise") {
                            Task { await store.refreshProfile(id: profile.id) }
                        }
                        if !store.isImported(profile.id) {
                            Button("Import profile", systemImage: "square.and.arrow.down") {
                                store.importProfile(profile)
                            }
                        }
                        Button("Save their look", systemImage: "tshirt") {
                            Task { await store.saveProfileLook(profile) }
                        }
                        if let url = URL(string: "https://www.roblox.com/users/\(profile.id)/profile") {
                            ShareLink(item: url) {
                                Label("Share on Roblox", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                } label: {
                    roundHeaderIcon(.more)
                }
                .accessibilityLabel("More actions")
            }
        }
    }

    private func roundHeaderIcon(_ icon: BuilderIcon) -> some View {
        ZStack {
            Circle().fill(RobloxColor.field)
            RobloxIcon(icon: icon, size: 17, color: RobloxColor.text)
        }
        .frame(width: 38, height: 38)
    }

    // MARK: - My profile

    private var myProfile: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            profileHero(
                avatarURL: store.me.avatarImageURL,
                customImageData: store.me.customAvatarData,
                configuration: store.me.appearance,
                displayName: store.me.displayName,
                username: store.me.username,
                isVerified: store.me.isVerified,
                hasPlus: store.me.hasPlus,
                note: myLookNote,
                friendCount: store.myFriendCount,
                followerCount: store.me.followerCount,
                followingCount: store.me.followingCount
            ) {
                Button {
                    router.push(.editProfile)
                } label: {
                    Text("Edit profile")
                }
                .buttonStyle(PrimaryPillButtonStyle(background: .white, foreground: .black))

                Button {
                    router.push(.appearance)
                } label: {
                    Text("Appearance")
                }
                .buttonStyle(PrimaryPillButtonStyle(background: .white.opacity(0.16), foreground: .white))

                Button {
                    router.push(.inventory)
                } label: {
                    Text("Inventory")
                }
                .buttonStyle(PrimaryPillButtonStyle(background: .white.opacity(0.16), foreground: .white))
            }

            ChipPicker(
                items: ProfileTab.allCases,
                selection: $selectedTab,
                title: { $0.title },
                icon: { $0.icon }
            )

            switch selectedTab {
            case .about:
                myAbout
            case .outfits:
                myOutfits
            case .friends:
                myFriends
            case .groups:
                myCommunities
            case .games:
                myGames
            }
        }
        .padding(.top, Spacing.md)
    }

    private var myLookNote: String {
        if store.me.hasCustomPhoto { return "Custom photo · local only" }
        if let username = store.me.lookSourceUsername {
            return "Previewing @\(username)'s look locally"
        }
        return "Member since \(Format.monthYear(store.me.createdAt))"
    }

    private var myAbout: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            if store.me.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                VStack(alignment: .leading, spacing: 7) {
                    Text("About")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    Text(store.me.description)
                        .font(RobloxFont.regular(13))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .robloxCard()
                .padding(.horizontal, Spacing.md)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Details")
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.text)
                InfoRow(label: "Username", value: "@\(store.me.username)")
                InfoRow(label: "Display name", value: store.me.displayName)
                InfoRow(label: "Member since", value: Format.monthYear(store.me.createdAt))
                InfoRow(label: "Friends", value: store.me.useImportedFriendCount ? "\(store.myFriendCount) imported" : "\(store.myFriendCount) custom")
                if !store.me.statusLine.isEmpty {
                    InfoRow(label: "Status", value: store.me.statusLine)
                }
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)

            badgesSection
            savedLooksSection
            favoriteGamesSection
        }
    }

    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Badges",
                subtitle: "Cosmetic labels for your local profile",
                actionTitle: "Edit",
                action: { router.push(.editProfile) }
            )
            if store.me.badges.isEmpty {
                Text("No local badges yet. Add one from Edit profile.")
                    .font(RobloxFont.regular(12))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .padding(.horizontal, Spacing.md)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.me.badges) { badge in
                            HStack(spacing: 6) {
                                RobloxIcon(
                                    icon: .star,
                                    size: 12,
                                    filled: true,
                                    color: RobloxColor.forHex(badge.colorHex, fallback: RobloxColor.orange)
                                )
                                Text(badge.title)
                                    .font(RobloxFont.bold(11))
                                    .foregroundStyle(RobloxColor.text)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(RobloxColor.forHex(badge.colorHex, fallback: RobloxColor.orange).opacity(0.12))
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }
        }
    }

    private var savedLooksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Saved looks",
                subtitle: "\(store.presets.count) local preset\(store.presets.count == 1 ? "" : "s")",
                actionTitle: "Inventory",
                action: { router.push(.inventory) }
            )
            if store.presets.isEmpty {
                Text("Save a look to keep it here and in your inventory.")
                    .font(RobloxFont.regular(12))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .padding(.horizontal, Spacing.md)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.sm) {
                        ForEach(store.presets.prefix(8)) { preset in
                            PresetCard(preset: preset, isApplied: store.isApplied(preset)) {
                                store.applyPreset(preset)
                            }
                            .frame(width: 150)
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }
        }
    }

    private var favoriteGamesSection: some View {
        Group {
            if !store.favoriteGames.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Favorite experiences")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.sm) {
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
        }
    }

    private var myOutfits: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            currentLookCard
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(
                    title: "Your presets",
                    subtitle: "Tap a look to wear it locally",
                    actionTitle: "New",
                    action: { router.push(.appearance) }
                )
                if store.presets.isEmpty {
                    EmptyStateView(
                        icon: .hanger,
                        title: "No saved looks",
                        message: "Build a look in the avatar editor, or save someone's public look as a visual preset.",
                        actionTitle: "Open avatar editor",
                        action: { router.push(.appearance) }
                    )
                } else {
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(store.presets) { preset in
                            PresetCard(preset: preset, isApplied: store.isApplied(preset)) {
                                store.applyPreset(preset)
                            }
                            .contextMenu {
                                Button("Rename") {
                                    renameText = preset.name
                                    renamingPreset = preset
                                }
                                Button("Delete", role: .destructive) {
                                    store.deletePreset(preset)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }
            importedOutfitsSection
        }
    }

    private var currentLookCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(RobloxColor.field)
                    if let data = store.me.customAvatarData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else if let url = store.me.avatarImageURL {
                        RemoteImage(url: url, contentMode: .fit, placeholderIcon: .person)
                    } else if let avatar = store.me.appearance {
                        Avatar3DView(
                            configuration: avatar,
                            interaction: .none,
                            autoRotate: false,
                            showsFloor: true
                        )
                        .padding(2)
                    } else {
                        BlockyAvatar(configuration: .standard, showsPlatform: false)
                            .padding(6)
                    }
                }
                .frame(width: 112, height: 136)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Currently wearing")
                        .font(RobloxFont.extraBold(18))
                        .foregroundStyle(RobloxColor.text)
                    Text(store.me.lookSourceUsername.map { "Recreated from @\($0)" } ?? "Your local look")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                    LocalPill()
                    if let avatar = store.me.appearance {
                        Text("\(avatar.assets.count) item\(avatar.assets.count == 1 ? "" : "s") · \(avatar.playerAvatarType)")
                            .font(RobloxFont.regular(10.5))
                            .foregroundStyle(RobloxColor.tertiaryText)
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                Button {
                    router.push(.appearance)
                } label: {
                    Text("Edit look")
                }
                .buttonStyle(SecondaryPillButtonStyle())
                Button {
                    lookName = ""
                    showSaveLookAlert = true
                } label: {
                    Text("Save preset")
                }
                .buttonStyle(SecondaryPillButtonStyle())
            }
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var importedOutfitsSection: some View {
        let outfits = store.importedProfiles.flatMap { profile in
            profile.outfits.map { (profile, $0) }
        }
        return Group {
            if !outfits.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Outfits from imported profiles", subtitle: "Public outfits, previewed locally")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.sm) {
                            ForEach(outfits.indices, id: \.self) { index in
                                let entry = outfits[index]
                                OutfitCard(outfit: entry.1) {
                                    router.push(.outfit(entry.1))
                                }
                            }
                        }
                        .padding(.horizontal, Spacing.md)
                    }
                }
            }
        }
    }

    private var myFriends: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Friends",
                subtitle: "\(store.friends.count) saved on this device",
                actionTitle: "Add",
                action: { router.present(.importProfile) }
            )
            if store.friendProfiles.isEmpty {
                EmptyStateView(
                    icon: .friends,
                    title: "No friends yet",
                    message: "Import a public Roblox profile to see their avatar and outfits here.",
                    actionTitle: "Import a profile",
                    action: { router.present(.importProfile) }
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(store.friendProfiles) { entry in
                        UserRow(
                            name: entry.profile.displayName,
                            username: entry.profile.username,
                            avatarURL: entry.profile.headshotURL,
                            configuration: entry.profile.avatar,
                            subtitle: entry.friend.status,
                            isVerified: entry.profile.hasVerifiedBadge,
                            isOnline: entry.friend.isOnline ?? (entry.friend.status == "Online")
                        ) {
                            router.push(.profile(.roblox(entry.profile.id)))
                        }
                        if entry.profile.id != store.friendProfiles.last?.profile.id {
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

                Button {
                    router.push(.friends)
                } label: {
                    Text("Manage friends")
                }
                .buttonStyle(SecondaryPillButtonStyle())
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    private var myCommunities: some View {
        let joined = store.communities.filter(\.joined)
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Communities",
                subtitle: "Local memberships",
                actionTitle: "Browse",
                action: { router.push(.communities) }
            )
            if joined.isEmpty {
                EmptyStateView(
                    icon: .groups,
                    title: "No local communities",
                    message: "Browse groups discovered from your imported profiles, or import someone in a group you like.",
                    actionTitle: "Browse communities",
                    action: { router.push(.communities) }
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(joined) { community in
                        GroupRow(
                            group: RobloxGroup(
                                id: community.id,
                                name: community.name,
                                roleName: community.roleName,
                                memberCount: community.memberCount,
                                hasVerifiedBadge: community.hasVerifiedBadge,
                                iconURL: community.iconURL
                            ),
                            joined: true
                        ) {
                            store.toggleCommunity(community)
                        }
                        if community.id != joined.last?.id {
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
    }

    private var myGames: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(
                    title: "Experiences on your profile",
                    subtitle: "Added locally",
                    actionTitle: "Find one",
                    action: { router.present(.search) }
                )
                if store.myProfileGames.isEmpty {
                    Text("Add an experience from its detail page to show it here.")
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .padding(.horizontal, Spacing.md)
                } else {
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                        spacing: 14
                    ) {
                        ForEach(store.myProfileGames) { game in
                            GameGridCard(game: game) { router.push(.game(game)) }
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }
            favoriteGamesSection
        }
    }

    // MARK: - Someone else's profile

    @ViewBuilder
    private var otherProfile: some View {
        if let profile {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                profileHero(
                    avatarURL: profile.fullBodyURL,
                    customImageData: nil,
                    configuration: profile.avatar,
                    displayName: profile.displayName,
                    username: profile.username,
                    isVerified: profile.hasVerifiedBadge,
                    hasPlus: false,
                    note: profileNote(profile),
                    friendCount: profile.friendCount,
                    followerCount: profile.followerCount,
                    followingCount: profile.followingCount
                ) {
                    if store.isFriend(profile.id) {
                        Button {
                            openChat(profile)
                        } label: {
                            Text("Message")
                        }
                        .buttonStyle(PrimaryPillButtonStyle(background: .white, foreground: .black))

                        Button {
                            showRemoveFriend = true
                        } label: {
                            Text("Friends")
                        }
                        .buttonStyle(PrimaryPillButtonStyle(background: .white.opacity(0.16), foreground: .white))
                    } else {
                        Button {
                            store.addFriend(profile: profile)
                        } label: {
                            Text("Add friend")
                        }
                        .buttonStyle(PrimaryPillButtonStyle(background: .white, foreground: .black))

                        Button {
                            openChat(profile)
                        } label: {
                            Text("Message")
                        }
                        .buttonStyle(PrimaryPillButtonStyle(background: .white.opacity(0.16), foreground: .white))
                    }

                    Button {
                        Task { await store.applyLook(from: profile) }
                    } label: {
                        Text("Preview look")
                    }
                    .buttonStyle(PrimaryPillButtonStyle(background: .white.opacity(0.16), foreground: .white))
                }

                ChipPicker(
                    items: ProfileTab.allCases,
                    selection: $selectedTab,
                    title: { $0.title },
                    icon: { $0.icon }
                )

                switch selectedTab {
                case .about:
                    otherAbout(profile)
                case .outfits:
                    otherOutfits(profile)
                case .friends:
                    otherFriends(profile)
                case .groups:
                    otherGroups(profile)
                case .games:
                    otherGames(profile)
                }
            }
            .padding(.top, Spacing.md)
        } else if let profileID, store.profileLoadingIDs.contains(profileID) {
            ProfileSkeleton()
                .padding(.top, Spacing.lg)
        } else {
            VStack(spacing: Spacing.md) {
                ErrorStateView(
                    title: "Profile unavailable",
                    message: "This public profile couldn't be loaded. Roblox may be rate-limiting requests, or the profile may be private.",
                    retry: {
                        if let profileID {
                            Task { await store.loadProfile(id: profileID, forceRefresh: true) }
                        }
                    }
                )
                Button {
                    router.present(.importProfile)
                } label: {
                    Text("Import by username instead")
                }
                .buttonStyle(SecondaryPillButtonStyle())
            }
            .padding(.top, Spacing.xl)
        }
    }

    private func profileNote(_ profile: RobloxProfile) -> String {
        if store.isImported(profile.id) {
            return profile.isBanned ? "Imported profile · currently banned on Roblox" : "Imported · saved on this device"
        }
        return "Public Roblox profile · not saved yet"
    }

    private func otherAbout(_ profile: RobloxProfile) -> some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            if !profile.about.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    Text("About")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    Text(profile.about)
                        .font(RobloxFont.regular(13))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .robloxCard()
                .padding(.horizontal, Spacing.md)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Details")
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.text)
                InfoRow(label: "Username", value: "@\(profile.username)")
                InfoRow(label: "Display name", value: profile.displayName)
                if let created = profile.created {
                    InfoRow(label: "Joined Roblox", value: Format.monthYear(created))
                }
                InfoRow(label: "User ID", value: "\(profile.id)")
                InfoRow(label: "Friends", value: Format.number(profile.friendCount))
                InfoRow(label: "Followers", value: Format.number(profile.followerCount))
                if profile.isBanned {
                    InfoRow(label: "Status", value: "Banned on Roblox")
                }
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)

            if store.isImported(profile.id) {
                HStack(alignment: .top, spacing: 9) {
                    RobloxIcon(icon: .check, size: 15, filled: true, color: RobloxColor.robux)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Saved on this device")
                            .font(RobloxFont.bold(12))
                            .foregroundStyle(RobloxColor.text)
                        Text("Public profile, avatar, outfits, and groups are available offline. Imported \(Format.relative(profile.importedAt ?? profile.lastUpdated)).")
                            .font(RobloxFont.regular(10.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Spacing.sm)
                .background(RobloxColor.robuxSoft.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                .padding(.horizontal, Spacing.md)
            }

            if !profile.groups.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(
                        title: "Groups",
                        actionTitle: "See all",
                        action: { selectedTab = .groups }
                    )
                    VStack(spacing: 0) {
                        ForEach(profile.groups.prefix(3)) { group in
                            GroupRow(
                                group: group,
                                joined: store.communities.first(where: { $0.id == group.id })?.joined ?? false
                            ) {
                                toggleGroup(group)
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

            currentLookForProfile(profile)
        }
    }

    private func otherOutfits(_ profile: RobloxProfile) -> some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            currentLookForProfile(profile)

            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(
                    title: "Public outfits",
                    subtitle: profile.outfits.isEmpty ? "No public outfits returned" : "\(profile.outfits.count) available"
                )
                if profile.outfits.isEmpty {
                    Text("Roblox didn't return any public outfits for this profile.")
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .padding(.horizontal, Spacing.md)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.sm) {
                            ForEach(profile.outfits) { outfit in
                                OutfitCard(outfit: outfit) {
                                    router.push(.outfit(outfit))
                                }
                            }
                        }
                        .padding(.horizontal, Spacing.md)
                    }
                }
            }

            LocalOnlyNotice(text: "Previewing or saving this look does not equip anything on Roblox and does not claim ownership of these items.")
                .padding(.horizontal, Spacing.md)
        }
    }

    private func currentLookForProfile(_ profile: RobloxProfile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(RobloxColor.field)
                    if let url = profile.fullBodyURL {
                        RemoteImage(url: url, contentMode: .fit, placeholderIcon: .person)
                    } else if let avatar = profile.avatar {
                        Avatar3DView(
                            configuration: avatar,
                            interaction: .none,
                            autoRotate: false,
                            showsFloor: true
                        )
                        .padding(2)
                    } else {
                        RobloxIcon(icon: .person, size: 30, color: RobloxColor.tertiaryText)
                    }
                }
                .frame(width: 112, height: 136)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Current avatar")
                        .font(RobloxFont.extraBold(18))
                        .foregroundStyle(RobloxColor.text)
                    Text("\(profile.currentAssets.count) public item\(profile.currentAssets.count == 1 ? "" : "s")")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                    Text(profile.avatar?.playerAvatarType ?? "Avatar unavailable")
                        .font(RobloxFont.regular(10.5))
                        .foregroundStyle(RobloxColor.tertiaryText)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                Button {
                    Task { await store.applyLook(from: profile) }
                } label: {
                    Text("Preview look")
                }
                .buttonStyle(SecondaryPillButtonStyle())
                Button {
                    Task { await store.saveProfileLook(profile) }
                } label: {
                    Text("Save preset")
                }
                .buttonStyle(SecondaryPillButtonStyle())
            }
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private func otherFriends(_ profile: RobloxProfile) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Friends",
                subtitle: "\(Format.number(profile.friendCount)) on Roblox",
                actionTitle: "Refresh",
                action: { Task { await loadPublicFriends(profile) } }
            )

            LocalOnlyNotice(
                text: "Roblox often requires a signed-in session to return another player's friend list. If the public endpoint is closed, add friends by username instead."
            )
            .padding(.horizontal, Spacing.md)

            if loadingPublicFriends {
                HStack(spacing: 9) {
                    ProgressView().controlSize(.small)
                    Text("Loading public friends…")
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
            } else if let publicFriendsError {
                VStack(alignment: .leading, spacing: 9) {
                    Text(publicFriendsError)
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button {
                            Task { await loadPublicFriends(profile) }
                        } label: {
                            Text("Try again")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                        Button {
                            Task { await importAllFriends(profile) }
                        } label: {
                            Text("Import by username")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                }
                .padding(.horizontal, Spacing.md)
            } else if fetchedFriends.isEmpty {
                VStack(spacing: 8) {
                    Text("Their public friend list hasn't been loaded.")
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                    HStack(spacing: 8) {
                        Button {
                            Task { await loadPublicFriends(profile) }
                        } label: {
                            Text("Load friends")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                        Button {
                            Task { await importAllFriends(profile) }
                        } label: {
                            Text("Import all")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.lg)
            } else {
                VStack(spacing: 0) {
                    ForEach(fetchedFriends, id: \.summary.id) { result in
                        UserRow(
                            name: result.summary.displayName,
                            username: result.summary.name,
                            avatarURL: publicFriendHeadshots[result.summary.id],
                            subtitle: result.status,
                            isVerified: result.summary.hasVerifiedBadge,
                            isOnline: result.isOnline
                        ) {
                            router.push(.profile(.roblox(result.summary.id)))
                        }
                        if result.summary.id != fetchedFriends.last?.summary.id {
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

                Button {
                    Task { await importAllFriends(profile) }
                } label: {
                    Text("Import all friends")
                }
                .buttonStyle(SecondaryPillButtonStyle())
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    private func otherGroups(_ profile: RobloxProfile) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Groups",
                subtitle: profile.groups.isEmpty ? "No public groups" : "\(profile.groups.count) groups on Roblox"
            )
            if profile.groups.isEmpty {
                EmptyStateView(
                    icon: .groups,
                    title: "No groups returned",
                    message: "This profile may hide its groups, or Roblox didn't return them."
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(profile.groups) { group in
                        GroupRow(
                            group: group,
                            joined: store.communities.first(where: { $0.id == group.id })?.joined ?? false
                        ) {
                            toggleGroup(group)
                        }
                        if group.id != profile.groups.last?.id {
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
                Text("Joining a group here is a local roleplay membership only.")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.tertiaryText)
                    .padding(.horizontal, Spacing.md)
            }
        }
    }

    private func otherGames(_ profile: RobloxProfile) -> some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            if !profile.games.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Created experiences", subtitle: "\(profile.games.count) public")
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                        spacing: 14
                    ) {
                        ForEach(profile.games) { game in
                            GameGridCard(game: game) { router.push(.game(game)) }
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }

            if !profile.favoriteGames.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Favorites", subtitle: "Public favorite experiences")
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                        spacing: 14
                    ) {
                        ForEach(profile.favoriteGames) { game in
                            GameGridCard(game: game) { router.push(.game(game)) }
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }

            if profile.games.isEmpty && profile.favoriteGames.isEmpty {
                EmptyStateView(
                    icon: .games,
                    title: "No experiences returned",
                    message: "Roblox didn't return created or favorite experiences for this profile."
                )
            }
        }
    }

    // MARK: - Shared actions

    private func profileHero<Actions: View>(
        avatarURL: URL?,
        customImageData: Data?,
        configuration: AvatarConfiguration?,
        displayName: String,
        username: String,
        isVerified: Bool,
        hasPlus: Bool,
        note: String,
        friendCount: Int,
        followerCount: Int,
        followingCount: Int,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                    if let customImageData, let image = UIImage(data: customImageData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else if let avatarURL {
                        RemoteImage(url: avatarURL, contentMode: .fit, placeholderIcon: .person)
                    } else if let configuration {
                        Avatar3DView(
                            configuration: configuration,
                            interaction: .none,
                            autoRotate: false,
                            showsFloor: true
                        )
                        .padding(2)
                    } else {
                        RobloxIcon(icon: .person, size: 34, color: .white.opacity(0.6))
                    }
                }
                .frame(width: 106, height: 126)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        Text(displayName)
                            .font(RobloxFont.extraBold(24))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                        if isVerified { VerifiedBadge(size: 16) }
                        if hasPlus { PlusBadge(size: 15) }
                    }
                    Text("@\(username)")
                        .font(RobloxFont.medium(12.5))
                        .foregroundStyle(.white.opacity(0.65))
                    Text(note)
                        .font(RobloxFont.regular(10.5))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 4) {
                        RobloxIcon(icon: .shield, size: 10, filled: true, color: .white.opacity(0.55))
                        Text("PUBLIC DATA · LOCAL PREVIEW")
                            .font(RobloxFont.bold(8))
                            .tracking(0.7)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 0) {
                heroStat(Format.compact(friendCount), "Friends")
                heroStat(Format.compact(followerCount), "Followers")
                heroStat(Format.compact(followingCount), "Following")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    actions()
                }
            }
            .scrollClipDisabled()
        }
        .padding(Spacing.md)
        .background(
            LinearGradient(
                colors: [
                    RobloxColor.forHex(configuration?.bodyColors.torso ?? "3D3D46", fallback: Color(hex: 0x3D3D46)),
                    Color(hex: 0x121216)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.xl, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .padding(.horizontal, Spacing.md)
    }

    private func heroStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(RobloxFont.extraBold(16))
                .foregroundStyle(.white)
            Text(label)
                .font(RobloxFont.regular(10))
                .foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity)
    }

    private func openChat(_ profile: RobloxProfile) {
        let thread = store.ensureThread(for: profile)
        router.push(.chat(thread.id))
    }

    private func toggleGroup(_ group: RobloxGroup) {
        let existing = store.communities.first(where: { $0.id == group.id })
        let joined = existing?.joined ?? false
        let community = Community(
            id: group.id,
            name: group.name,
            roleName: group.roleName,
            memberCount: group.memberCount,
            iconURL: group.iconURL,
            hasVerifiedBadge: group.hasVerifiedBadge,
            joined: !joined
        )
        store.toggleCommunity(community)
        store.showBanner(
            joined ? "Removed local membership." : "Joined locally. No Roblox membership was changed.",
            style: .info
        )
    }

    private func loadPublicFriends(_ profile: RobloxProfile) async {
        loadingPublicFriends = true
        publicFriendsError = nil
        let results = await store.fetchFriendsOfProfile(profile)
        fetchedFriends = results
        if results.isEmpty {
            publicFriendsError = store.friendsError ?? "Roblox didn't return a public friend list for this profile."
        } else {
            let ids = results.map(\.summary.id)
            for chunk in ids.chunked(into: 50) {
                if let urls = try? await RobloxAPI.shared.headshotThumbnails(ids: chunk) {
                    publicFriendHeadshots.merge(urls) { _, new in new }
                }
            }
        }
        loadingPublicFriends = false
    }

    private func importAllFriends(_ profile: RobloxProfile) async {
        do {
            let count = try await store.importFriends(for: profile, addToFriends: true)
            store.showBanner(
                count == 0 ? "No public friends were available to import." : "Imported \(count) friends.",
                style: count == 0 ? .warning : .success
            )
        } catch {
            store.show(error: error, title: "Friends couldn't be imported") {
                Task { await importAllFriends(profile) }
            }
        }
    }
}

// MARK: - Skeleton

struct ProfileSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            HStack(spacing: 14) {
                SkeletonBlock(height: 122, width: 108, radius: 20)
                VStack(alignment: .leading, spacing: 8) {
                    SkeletonBlock(height: 20, width: 150)
                    SkeletonBlock(height: 11, width: 90)
                    SkeletonBlock(height: 10, width: 120)
                }
            }
            .padding(Spacing.md)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
            .padding(.horizontal, Spacing.md)

            HStack(spacing: 8) {
                SkeletonBlock(height: 32, width: 70, radius: 16)
                SkeletonBlock(height: 32, width: 78, radius: 16)
                SkeletonBlock(height: 32, width: 68, radius: 16)
            }
            .padding(.horizontal, Spacing.md)

            VStack(alignment: .leading, spacing: 10) {
                SkeletonBlock(height: 14, width: 100)
                SkeletonBlock(height: 11, width: 300)
                SkeletonBlock(height: 11, width: 260)
                SkeletonBlock(height: 11, width: 280)
            }
            .padding(Spacing.md)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .padding(.horizontal, Spacing.md)
        }
    }
}
