import SwiftUI

struct FriendsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var query = ""
    @State private var filter: FriendFilter = .all
    @State private var removing: Friend?

    private var entries: [FriendEntry] {
        let all = store.friendProfiles
        let byOnline = all.filter { entry in
            switch filter {
            case .all: return true
            case .online: return isOnline(entry.friend)
            case .offline: return !isOnline(entry.friend)
            case .imported: return store.isImported(entry.profile.id)
            }
        }
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return byOnline }
        return byOnline.filter {
            $0.profile.username.localizedCaseInsensitiveContains(term)
                || $0.profile.displayName.localizedCaseInsensitiveContains(term)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: "Friends",
                subtitle: "\(store.friends.count) saved on this device",
                showBack: true
            ) {
                HStack(spacing: 8) {
                    Button {
                        Task { await store.refreshAllFriends() }
                    } label: {
                        roundIcon(.refresh)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Refresh friends")

                    Button {
                        router.sheet = .importProfile
                    } label: {
                        ZStack {
                            Circle().fill(RobloxColor.black)
                            RobloxIcon(icon: .personPlus, size: 16, filled: true, color: .white)
                        }
                        .frame(width: 38, height: 38)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Add a friend")
                }
            }

            SearchTextField(placeholder: "Search friends", text: $query)
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.sm)

            ChipPicker(items: FriendFilter.allCases, selection: $filter, title: { $0.title })
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.sm)

            if store.friends.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: .friends,
                        title: "No friends on this device",
                        message: "Import a public Roblox profile to keep their avatar, outfits, and profile information available here.",
                        actionTitle: "Import a profile",
                        action: { router.sheet = .importProfile }
                    )
                    .padding(.top, Spacing.xl)
                }
            } else if entries.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: .search,
                        title: "No matching friends",
                        message: query.isEmpty ? "Try a different filter." : "No friend matches “\(query)”.",
                        actionTitle: "Clear",
                        action: {
                            query = ""
                            filter = .all
                        }
                    )
                    .padding(.top, Spacing.xl)
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            friendRow(entry)
                            if entry.profile.id != entries.last?.profile.id {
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
                    .padding(.bottom, Spacing.xxl)
                }
            }
        }
        .screenBackground()
        .confirmationDialog(
            "Remove @\(removingUsername)?",
            isPresented: Binding(
                get: { removing != nil },
                set: { newValue in if !newValue { removing = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Remove from this device", role: .destructive) {
                if let removing {
                    store.removeFriend(profileID: removing.profileID)
                }
                removing = nil
            }
            Button("Cancel", role: .cancel) { removing = nil }
        } message: {
            Text("The imported public profile stays saved. You can add this friend again at any time.")
        }
    }

    private var removingUsername: String {
        guard let removing else { return "friend" }
        return store.friendProfiles
            .first(where: { $0.friend.profileID == removing.profileID })?
            .profile.username ?? "friend"
    }

    private func friendRow(_ entry: FriendEntry) -> some View {
        HStack(spacing: 10) {
            Button {
                router.push(.profile(.roblox(entry.profile.id)))
            } label: {
                HStack(spacing: 11) {
                    ZStack(alignment: .bottomTrailing) {
                        AvatarView(
                            url: entry.profile.headshotURL,
                            configuration: entry.profile.avatar,
                            size: 46,
                            cornerRadius: 14
                        )
                        StatusDot(isOnline: isOnline(entry.friend), size: 11)
                            .offset(x: 2, y: 1)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(entry.profile.displayName)
                                .font(RobloxFont.bold(14.5))
                                .foregroundStyle(RobloxColor.text)
                                .lineLimit(1)
                            if entry.profile.hasVerifiedBadge {
                                VerifiedBadge(size: 13)
                            }
                        }
                        Text("@\(entry.profile.username)")
                            .font(RobloxFont.regular(11.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .lineLimit(1)
                        Text(entry.friend.status)
                            .font(RobloxFont.regular(10.5))
                            .foregroundStyle(isOnline(entry.friend) ? RobloxColor.robux : RobloxColor.tertiaryText)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())

            Button {
                openChat(entry.profile)
            } label: {
                ZStack {
                    Circle().fill(RobloxColor.field)
                    RobloxIcon(icon: .chat, size: 16, color: RobloxColor.text)
                }
                .frame(width: 34, height: 34)
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Message \(entry.profile.displayName)")

            Menu {
                Button("Open profile") {
                    router.push(.profile(.roblox(entry.profile.id)))
                }
                Button("Message") {
                    openChat(entry.profile)
                }
                Button("Save their look") {
                    Task { await store.saveProfileLook(entry.profile) }
                }
                Button("Refresh profile") {
                    Task { await store.refreshFriend(profileID: entry.profile.id) }
                }
                Button("Remove friend", role: .destructive) {
                    removing = entry.friend
                }
            } label: {
                RobloxIcon(icon: .moreVertical, size: 15, color: RobloxColor.tertiaryText)
                    .frame(width: 26, height: 34)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 9)
    }

    private func isOnline(_ friend: Friend) -> Bool {
        if let value = friend.isOnline { return value }
        return friend.status == "Online" || friend.status == "In an experience"
    }

    private func openChat(_ profile: RobloxProfile) {
        let thread = store.ensureThread(for: profile)
        router.push(.chat(thread.id))
    }

    private func roundIcon(_ icon: BuilderIcon) -> some View {
        ZStack {
            Circle().fill(RobloxColor.field)
            RobloxIcon(icon: icon, size: 16, color: RobloxColor.text)
        }
        .frame(width: 38, height: 38)
    }
}

private enum FriendFilter: String, CaseIterable, Hashable {
    case all
    case online
    case offline
    case imported

    var title: String {
        switch self {
        case .all: return "All"
        case .online: return "Online"
        case .offline: return "Offline"
        case .imported: return "Imported"
        }
    }
}
