import SwiftUI

struct ChatListView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var query = ""
    @State private var showNewChat = false

    private var threads: [ChatThread] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = store.chats.sorted { $0.lastActivity > $1.lastActivity }
        guard !term.isEmpty else { return sorted }
        return sorted.filter {
            $0.title.localizedCaseInsensitiveContains(term)
                || ($0.lastMessage?.text.localizedCaseInsensitiveContains(term) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Chat", subtitle: "Local roleplay conversations") {
                Button {
                    showNewChat = true
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.black)
                        RobloxIcon(icon: .edit, size: 15, filled: true, color: .white)
                    }
                    .frame(width: 38, height: 38)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("New chat")
            }

            SearchTextField(placeholder: "Search conversations", text: $query)
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.sm)

            if store.chats.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: .chat,
                        title: "No conversations yet",
                        message: "Start a local roleplay chat with someone you imported. Messages stay on this device and are never sent to Roblox.",
                        actionTitle: "Start a chat",
                        action: { showNewChat = true }
                    )
                    .padding(.top, Spacing.xl)
                }
            } else if threads.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: .search,
                        title: "No matching chats",
                        message: "Try searching for a different name or message.",
                        actionTitle: "Clear search",
                        action: { query = "" }
                    )
                    .padding(.top, Spacing.xl)
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(threads) { thread in
                            threadRow(thread)
                            if thread.id != threads.last?.id {
                                DividerLine().padding(.leading, 70)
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
        .sheet(isPresented: $showNewChat) {
            NewChatSheet { profile in
                showNewChat = false
                let thread = store.ensureThread(for: profile)
                router.push(.chat(thread.id))
            } onImport: {
                showNewChat = false
                router.sheet = .importProfile
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private func threadRow(_ thread: ChatThread) -> some View {
        Button {
            router.push(.chat(thread.id))
        } label: {
            HStack(spacing: 11) {
                AvatarView(url: thread.avatarURL, size: 48, cornerRadius: 15)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(thread.title)
                            .font(RobloxFont.bold(14.5))
                            .foregroundStyle(RobloxColor.text)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        if let date = thread.lastMessage?.date {
                            Text(Format.relative(date))
                                .font(RobloxFont.regular(9.5))
                                .foregroundStyle(RobloxColor.tertiaryText)
                        }
                    }
                    HStack(spacing: 6) {
                        Text(thread.lastMessage.map { "\($0.isMine ? "You: " : "")\($0.text)" } ?? "Say hello locally")
                            .font(RobloxFont.regular(11.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if thread.unreadCount > 0 {
                            Text("\(thread.unreadCount)")
                                .font(RobloxFont.bold(9))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(RobloxColor.blue)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .contextMenu {
            Button("Mark as read") { store.markThreadRead(thread.id) }
            Button("Delete conversation", role: .destructive) { store.deleteThread(thread.id) }
        }
    }
}

struct NewChatSheet: View {
    @EnvironmentObject private var store: AppStore

    var onSelect: (RobloxProfile) -> Void
    var onImport: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var entries: [FriendEntry] {
        let all = store.friendProfiles
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return all }
        return all.filter {
            $0.profile.username.localizedCaseInsensitiveContains(term)
                || $0.profile.displayName.localizedCaseInsensitiveContains(term)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("New chat")
                        .font(RobloxFont.extraBold(22))
                        .foregroundStyle(RobloxColor.text)
                    Text("Choose a friend to roleplay with")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.field)
                        RobloxIcon(icon: .close, size: 13, color: RobloxColor.text)
                    }
                    .frame(width: 34, height: 34)
                }
                .buttonStyle(PressableButtonStyle())
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.md)

            SearchTextField(placeholder: "Search friends", text: $query)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)

            if entries.isEmpty {
                EmptyStateView(
                    icon: .friends,
                    title: store.friends.isEmpty ? "No friends yet" : "No matches",
                    message: store.friends.isEmpty
                        ? "Import a public profile first, then you can start a local chat."
                        : "Try a different name.",
                    actionTitle: store.friends.isEmpty ? "Import a profile" : nil,
                    action: store.friends.isEmpty ? onImport : nil
                )
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            Button {
                                onSelect(entry.profile)
                                dismiss()
                            } label: {
                                HStack(spacing: 11) {
                                    AvatarView(
                                        url: entry.profile.headshotURL,
                                        configuration: entry.profile.avatar,
                                        size: 44,
                                        cornerRadius: 13
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.profile.displayName)
                                            .font(RobloxFont.bold(14))
                                            .foregroundStyle(RobloxColor.text)
                                        Text("@\(entry.profile.username)")
                                            .font(RobloxFont.regular(11))
                                            .foregroundStyle(RobloxColor.secondaryText)
                                    }
                                    Spacer()
                                    RobloxIcon(icon: .chevronRight, size: 12, color: RobloxColor.tertiaryText)
                                }
                                .padding(.horizontal, Spacing.md)
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableButtonStyle())
                            if entry.profile.id != entries.last?.profile.id {
                                DividerLine().padding(.leading, 66)
                            }
                        }
                    }
                }
            }
        }
        .background(RobloxColor.background.ignoresSafeArea())
    }
}
