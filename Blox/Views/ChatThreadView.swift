import SwiftUI

struct ChatThreadView: View {
    let threadID: UUID

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var replyAsFriend = false
    @State private var showDelete = false
    @FocusState private var composerFocused: Bool

    private let bottomAnchor = "chat-bottom-anchor"

    private var thread: ChatThread? {
        store.chats.first(where: { $0.id == threadID })
    }

    private var profile: RobloxProfile? {
        guard let profileID = thread?.profileID else { return nil }
        return store.profile(for: profileID)
    }

    private var friendName: String {
        if let displayName = profile?.displayName, !displayName.isEmpty {
            return displayName
        }
        return thread?.title ?? "Friend"
    }

    var body: some View {
        Group {
            if let thread {
                conversation(thread)
            } else {
                VStack(spacing: 0) {
                    ScreenHeader(title: "Chat", showBack: true)
                    EmptyStateView(
                        icon: .chat,
                        title: "Conversation deleted",
                        message: "This local roleplay chat is no longer available."
                    )
                    Spacer()
                }
                .screenBackground()
            }
        }
        .onAppear {
            store.markThreadRead(threadID)
        }
        .confirmationDialog(
            "Delete this conversation?",
            isPresented: $showDelete,
            titleVisibility: .visible
        ) {
            Button("Delete conversation", role: .destructive) {
                store.deleteThread(threadID)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All messages in this local chat will be removed from this device.")
        }
    }

    // MARK: - Conversation

    private func conversation(_ thread: ChatThread) -> some View {
        VStack(spacing: 0) {
            header(thread)
            DividerLine()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if thread.messages.isEmpty {
                            emptyConversation
                        } else {
                            ForEach(thread.messages) { message in
                                bubble(message)
                                    .id(message.id)
                            }
                        }
                        Color.clear
                            .frame(height: 1)
                            .id(bottomAnchor)
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.md)
                }
                .scrollDismissesKeyboard(.interactively)
                .onAppear {
                    scrollToBottom(proxy, animated: false)
                }
                .onChange(of: thread.messages.count) { _, _ in
                    scrollToBottom(proxy, animated: true)
                }
            }

            composer
        }
        .screenBackground()
    }

    private func header(_ thread: ChatThread) -> some View {
        ScreenHeader(
            title: friendName,
            subtitle: replyAsFriend ? "Replying as \(friendName)" : "Local roleplay conversation",
            showBack: true
        ) {
            HStack(spacing: 8) {
                if let profile {
                    Button {
                        router.push(.profile(.roblox(profile.id)))
                    } label: {
                        AvatarView(
                            url: profile.headshotURL,
                            configuration: profile.avatar,
                            size: 38,
                            cornerRadius: 12
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Open \(friendName)'s profile")
                }
                Menu {
                    if let profile {
                        Button("View profile", systemImage: "person.crop.circle") {
                            router.push(.profile(.roblox(profile.id)))
                        }
                        Button("Save their look", systemImage: "tshirt") {
                            Task { await store.saveProfileLook(profile) }
                        }
                    }
                    Button(replyAsFriend ? "Reply as yourself" : "Reply as \(friendName)", systemImage: "person.wave.2") {
                        replyAsFriend.toggle()
                    }
                    Button("Mark as read", systemImage: "checkmark.circle") {
                        store.markThreadRead(thread.id)
                    }
                    Divider()
                    Button("Delete conversation", systemImage: "trash", role: .destructive) {
                        showDelete = true
                    }
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.field)
                        RobloxIcon(icon: .more, size: 16, color: RobloxColor.text)
                    }
                    .frame(width: 38, height: 38)
                }
                .accessibilityLabel("Conversation actions")
            }
        }
    }

    private var emptyConversation: some View {
        VStack(spacing: Spacing.sm) {
            ZStack {
                Circle().fill(RobloxColor.field)
                RobloxIcon(icon: .chat, size: 26, color: RobloxColor.secondaryText)
            }
            .frame(width: 66, height: 66)
            Text("Say hello to \(friendName)")
                .font(RobloxFont.extraBold(17))
                .foregroundStyle(RobloxColor.text)
                .multilineTextAlignment(.center)
            Text("Messages are stored only on this device. Use the reply switch below to write as your friend and act out a scene.")
                .font(RobloxFont.regular(12.5))
                .foregroundStyle(RobloxColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.lg)
            LocalOnlyNotice(text: "This chat is a local roleplay. Nothing is sent to Roblox or to the real account.")
                .padding(.top, Spacing.xs)
        }
        .padding(.top, Spacing.xxl)
        .padding(.bottom, Spacing.lg)
    }

    private func bubble(_ message: ChatMessage) -> some View {
        HStack(alignment: .bottom, spacing: 7) {
            if message.isMine {
                Spacer(minLength: 46)
            } else if let profile {
                AvatarView(
                    url: profile.headshotURL,
                    configuration: profile.avatar,
                    size: 28,
                    cornerRadius: 9
                )
            } else {
                ZStack {
                    Circle().fill(RobloxColor.field)
                    RobloxIcon(icon: .person, size: 13, color: RobloxColor.secondaryText)
                }
                .frame(width: 28, height: 28)
            }

            VStack(alignment: message.isMine ? .trailing : .leading, spacing: 3) {
                if !message.isMine {
                    HStack(spacing: 4) {
                        Text(message.senderName)
                            .font(RobloxFont.bold(10.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .lineLimit(1)
                        if message.isRoleplay {
                            TagChip(text: "ROLEPLAY", color: RobloxColor.purple, background: RobloxColor.purple.opacity(0.12))
                        }
                    }
                }

                Text(message.text)
                    .font(RobloxFont.regular(14))
                    .foregroundStyle(message.isMine ? Color.white : RobloxColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(message.isMine ? RobloxColor.black : RobloxColor.surface)
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 16,
                            bottomLeadingRadius: message.isMine ? 16 : 5,
                            bottomTrailingRadius: message.isMine ? 5 : 16,
                            topTrailingRadius: 16,
                            style: .continuous
                        )
                    )
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 16,
                            bottomLeadingRadius: message.isMine ? 16 : 5,
                            bottomTrailingRadius: message.isMine ? 5 : 16,
                            topTrailingRadius: 16,
                            style: .continuous
                        )
                        .strokeBorder(message.isMine ? Color.clear : RobloxColor.border, lineWidth: 1)
                    )

                Text(Format.time(message.date))
                    .font(RobloxFont.regular(9))
                    .foregroundStyle(RobloxColor.tertiaryText)
            }

            if !message.isMine {
                Spacer(minLength: 46)
            }
        }
    }

    // MARK: - Composer

    private var composer: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        replyAsFriend.toggle()
                    }
                    Haptics.tap(enabled: store.settings.hapticsEnabled)
                } label: {
                    HStack(spacing: 6) {
                        RobloxIcon(
                            icon: replyAsFriend ? .personCheck : .person,
                            size: 12,
                            filled: replyAsFriend,
                            color: replyAsFriend ? .white : RobloxColor.secondaryText
                        )
                        Text(replyAsFriend ? "Writing as \(friendName)" : "Writing as you")
                            .font(RobloxFont.bold(10.5))
                            .lineLimit(1)
                    }
                    .foregroundStyle(replyAsFriend ? Color.white : RobloxColor.secondaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(replyAsFriend ? RobloxColor.purple : RobloxColor.field)
                    .clipShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())

                Spacer(minLength: 4)

                Text("LOCAL ONLY")
                    .font(RobloxFont.bold(8))
                    .tracking(0.7)
                    .foregroundStyle(RobloxColor.tertiaryText)
            }
            .padding(.horizontal, Spacing.md)

            HStack(alignment: .bottom, spacing: 8) {
                TextField(replyAsFriend ? "Write as \(friendName)…" : "Message…", text: $text, axis: .vertical)
                    .font(RobloxFont.regular(14.5))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(1...4)
                    .focused($composerFocused)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(RobloxColor.field)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                Button {
                    send()
                } label: {
                    ZStack {
                        Circle().fill(canSend ? RobloxColor.black : RobloxColor.fieldStrong)
                        RobloxIcon(
                            icon: .send,
                            size: 16,
                            filled: true,
                            color: canSend ? .white : RobloxColor.tertiaryText
                        )
                    }
                    .frame(width: 42, height: 42)
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(!canSend)
                .accessibilityLabel("Send message")
            }
            .padding(.horizontal, Spacing.md)
        }
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(
            Rectangle()
                .fill(RobloxColor.background)
                .overlay(alignment: .top) { DividerLine() }
        )
    }

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        guard canSend else { return }
        store.sendMessage(
            threadID: threadID,
            text: text,
            asFriend: replyAsFriend,
            senderName: friendName
        )
        text = ""
        Haptics.tap(enabled: store.settings.hapticsEnabled)
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(bottomAnchor, anchor: .bottom)
                }
            } else {
                proxy.scrollTo(bottomAnchor, anchor: .bottom)
            }
        }
    }
}
