import SwiftUI

struct ImportView: View {
    var showsBack: Bool = false

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    @State private var username = ""
    @State private var includeFriends = true
    @State private var addAsFriend = true
    @State private var useAsLocalIdentity = false
    @State private var showBulk = false
    @State private var bulkText = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                header
                switch store.importPhase {
                case .idle:
                    introAndForm
                case .resolving:
                    progressCard(title: "Finding @\(cleanName)…", message: store.importProgress.isEmpty ? "Asking Roblox for the public profile, avatar, and outfits." : store.importProgress)
                case .preview(let profile):
                    preview(profile)
                case .importing(let message):
                    progressCard(title: "Saving profile", message: message)
                case .success(let id):
                    successView(profileID: id)
                case .failed(let message):
                    failedView(message)
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, Spacing.xxl)
        }
        .screenBackground()
        .onAppear {
            if case .idle = store.importPhase {
                fieldFocused = true
            }
        }
    }

    private var cleanName: String {
        username.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var header: some View {
        ScreenHeader(
            title: "Import profile",
            subtitle: "Public Roblox data · local preview",
            showBack: showsBack
        ) {
            if !showsBack {
                Button {
                    dismiss()
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.field)
                        RobloxIcon(icon: .close, size: 15, color: RobloxColor.text)
                    }
                    .frame(width: 38, height: 38)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Close")
            }
        }
    }

    // MARK: - Intro and form

    private var introAndForm: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    Circle().fill(RobloxColor.blueSoft)
                    RobloxIcon(icon: .personPlus, size: 28, filled: true, color: RobloxColor.blue)
                }
                .frame(width: 64, height: 64)

                Text("Bring a public profile into your world.")
                    .font(RobloxFont.extraBold(23))
                    .foregroundStyle(RobloxColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Enter a Roblox username. Blox loads the public profile, avatar, outfits, groups, and experiences so you can roleplay with an accurate look.")
                    .font(RobloxFont.regular(13))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Spacing.md)

            VStack(alignment: .leading, spacing: 8) {
                Text("Roblox username or profile link")
                    .font(RobloxFont.bold(12))
                    .foregroundStyle(RobloxColor.text)

                HStack(spacing: 8) {
                    Text("@")
                        .font(RobloxFont.bold(16))
                        .foregroundStyle(RobloxColor.tertiaryText)
                    TextField("Username", text: $username)
                        .font(RobloxFont.medium(16))
                        .foregroundStyle(RobloxColor.text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($fieldFocused)
                        .onSubmit { resolve() }
                    if !username.isEmpty {
                        Button {
                            username = ""
                        } label: {
                            RobloxIcon(icon: .close, size: 11, color: RobloxColor.secondaryText)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, 13)
                .frame(height: 50)
                .background(RobloxColor.field)
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                        .strokeBorder(RobloxColor.border, lineWidth: 1)
                )

                Text("You can paste a link like roblox.com/users/12345/profile. Numeric user IDs also work.")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.tertiaryText)
            }
            .padding(.horizontal, Spacing.md)

            VStack(spacing: 0) {
                toggleRow(
                    icon: .friends,
                    title: "Add as a friend",
                    subtitle: "Keep them in your local friends list",
                    isOn: $addAsFriend
                )
                DividerLine().padding(.leading, 54)
                toggleRow(
                    icon: .groups,
                    title: "Try to import their friends",
                    subtitle: "Uses Roblox's public friend endpoint when available",
                    isOn: $includeFriends
                )
                DividerLine().padding(.leading, 54)
                toggleRow(
                    icon: .person,
                    title: "Use as my local profile",
                    subtitle: "Me tab shows their name, avatar, and counts (device only)",
                    isOn: $useAsLocalIdentity
                )
            }
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
            .padding(.horizontal, Spacing.md)

            Button(action: resolve) {
                HStack(spacing: 7) {
                    RobloxIcon(icon: .search, size: 15, filled: true, color: .white)
                    Text("Find profile")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryPillButtonStyle())
            .disabled(cleanName.isEmpty)
            .opacity(cleanName.isEmpty ? 0.45 : 1)
            .padding(.horizontal, Spacing.md)

            LocalOnlyNotice(
                text: "Blox never asks for a Roblox password, never signs in, and never sends anything to your Roblox account. Only public information is loaded."
            )
            .padding(.horizontal, Spacing.md)

            if !store.importedProfiles.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Recently imported", subtitle: "Tap to load again")
                    VStack(spacing: 0) {
                        ForEach(store.importedProfiles.prefix(4)) { profile in
                            UserRow(
                                name: profile.displayName,
                                username: profile.username,
                                avatarURL: profile.headshotURL,
                                configuration: profile.avatar,
                                subtitle: store.friend(for: profile.id) == nil ? "Not in friends" : "Saved as friend",
                                isVerified: profile.hasVerifiedBadge
                            ) {
                                username = profile.username
                                resolve()
                            }
                            if profile.id != store.importedProfiles.prefix(4).last?.id {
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

            if store.importedProfiles.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Importing more than one person?")
                        .font(RobloxFont.bold(12))
                        .foregroundStyle(RobloxColor.text)
                    Text("Add several friends at once without importing their full profile details.")
                        .font(RobloxFont.regular(11))
                        .foregroundStyle(RobloxColor.secondaryText)
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            showBulk.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(showBulk ? "Hide bulk add" : "Add multiple usernames")
                            RobloxIcon(icon: showBulk ? .chevronUp : .chevronDown, size: 11, color: RobloxColor.blue)
                        }
                        .font(RobloxFont.bold(12))
                        .foregroundStyle(RobloxColor.blue)
                    }
                    if showBulk {
                        TextEditor(text: $bulkText)
                            .font(RobloxFont.regular(13))
                            .frame(height: 86)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(RobloxColor.field)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                        Button {
                            Task {
                                let result = await store.importProfilesFromUsernames(bulkText)
                                if result.added > 0 { bulkText = "" }
                            }
                        } label: {
                            Text("Add usernames")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                        .disabled(bulkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    private func toggleRow(
        icon: BuilderIcon,
        title: String,
        subtitle: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 11) {
            IconBadge(icon: icon, size: 36, background: RobloxColor.field, foreground: RobloxColor.text)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(RobloxFont.medium(13.5))
                    .foregroundStyle(RobloxColor.text)
                Text(subtitle)
                    .font(RobloxFont.regular(10))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(RobloxColor.black)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
    }

    // MARK: - Preview

    private func preview(_ profile: RobloxProfile) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(RobloxColor.field)
                    Avatar3DView(
                        configuration: profile.avatar ?? .standard,
                        interaction: .horizontal,
                        autoRotate: false,
                        showsFloor: false
                    )
                    .padding(4)
                }
                .frame(width: 98, height: 122)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Text(profile.displayName)
                            .font(RobloxFont.extraBold(20))
                            .foregroundStyle(RobloxColor.text)
                            .lineLimit(2)
                        if profile.hasVerifiedBadge { VerifiedBadge(size: 14) }
                    }
                    Text("@\(profile.username)")
                        .font(RobloxFont.medium(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                    Text("\(Format.compact(profile.friendCount)) friends · \(Format.compact(profile.followerCount)) followers")
                        .font(RobloxFont.regular(10.5))
                        .foregroundStyle(RobloxColor.tertiaryText)
                    if let created = profile.created {
                        Text("Joined \(Format.monthYear(created))")
                            .font(RobloxFont.regular(10.5))
                            .foregroundStyle(RobloxColor.tertiaryText)
                    }
                    HStack(spacing: 5) {
                        LocalPill()
                        if !profile.outfits.isEmpty {
                            TagChip(text: "\(profile.outfits.count) outfits", color: RobloxColor.secondaryText)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(Spacing.sm)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )

            if !profile.about.isEmpty {
                Text(profile.about)
                    .font(RobloxFont.regular(12.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.xs)
            }

            VStack(spacing: 0) {
                toggleRow(
                    icon: .friends,
                    title: "Add @\(profile.username) as a friend",
                    subtitle: "Shows up in Friends and Chat",
                    isOn: $addAsFriend
                )
                DividerLine().padding(.leading, 54)
                toggleRow(
                    icon: .groups,
                    title: "Import their public friends",
                    subtitle: profile.friendCount > 0 ? "Roblox may require a signed-in session" : "This profile has no visible friends",
                    isOn: $includeFriends
                )
                DividerLine().padding(.leading, 54)
                toggleRow(
                    icon: .person,
                    title: "Use as my local profile",
                    subtitle: "Home and Me show this identity on this device only",
                    isOn: $useAsLocalIdentity
                )
            }
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )

            HStack(spacing: 9) {
                Button {
                    username = ""
                    store.clearImport()
                    fieldFocused = true
                } label: {
                    Text("Back")
                }
                .buttonStyle(SecondaryPillButtonStyle())

                Button {
                    Task {
                        await store.confirmImport(
                            profile: profile,
                            includeFriends: includeFriends,
                            addAsFriend: addAsFriend,
                            useAsLocalIdentity: useAsLocalIdentity
                        )
                    }
                } label: {
                    HStack(spacing: 6) {
                        RobloxIcon(icon: .download, size: 14, filled: true, color: .white)
                        Text("Import profile")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryPillButtonStyle())
            }

            LocalOnlyNotice(
                text: "Saving creates a local copy of public data. Their look is a visual preset; you do not own or equip their items."
            )
        }
        .padding(.horizontal, Spacing.md)
    }

    // MARK: - Success and failure

    private func successView(profileID: Int) -> some View {
        let profile = store.profile(for: profileID)
        return VStack(spacing: Spacing.md) {
            ZStack {
                Circle().fill(RobloxColor.greenSoft)
                RobloxIcon(icon: .check, size: 34, filled: true, color: RobloxColor.robux)
            }
            .frame(width: 82, height: 82)

            Text("Profile imported")
                .font(RobloxFont.extraBold(25))
                .foregroundStyle(RobloxColor.text)
            if let profile {
                Text("@\(profile.username) is saved on this device. Their avatar, outfits, groups, and experiences are available offline.")
                    .font(RobloxFont.regular(13))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.lg)
            }
            if let note = store.lastFriendsImportNote {
                HStack(alignment: .top, spacing: 8) {
                    RobloxIcon(icon: .info, size: 14, filled: true, color: RobloxColor.orange)
                    Text(note)
                        .font(RobloxFont.regular(11))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(11)
                .background(RobloxColor.orangeSoft)
                .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                .padding(.horizontal, Spacing.md)
            }

            HStack(spacing: 9) {
                Button {
                    if let profile {
                        router.push(.profile(.roblox(profile.id)))
                    }
                } label: {
                    Text("View profile")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryPillButtonStyle())

                Button {
                    store.clearImport()
                    username = ""
                    fieldFocused = true
                } label: {
                    Text("Import another")
                }
                .buttonStyle(SecondaryPillButtonStyle())
            }
            .padding(.horizontal, Spacing.md)

            if let profile, !useAsLocalIdentity {
                Button {
                    Task { await store.adoptSpoofedIdentity(from: profile, mirrorFriends: false) }
                } label: {
                    Text("Use @\(profile.username) as my local profile")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryPillButtonStyle())
                .padding(.horizontal, Spacing.md)
            }

            Button {
                dismiss()
            } label: {
                Text("Done")
            }
            .buttonStyle(SecondaryPillButtonStyle())
        }
        .padding(.top, Spacing.sm)
    }

    private func failedView(_ message: String) -> some View {
        VStack(spacing: Spacing.md) {
            ZStack {
                Circle().fill(RobloxColor.redSoft)
                RobloxIcon(icon: .warning, size: 30, filled: true, color: RobloxColor.red)
            }
            .frame(width: 72, height: 72)

            Text("Couldn't import that profile")
                .font(RobloxFont.extraBold(22))
                .foregroundStyle(RobloxColor.text)
                .multilineTextAlignment(.center)

            Text(message)
                .font(RobloxFont.regular(13))
                .foregroundStyle(RobloxColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.lg)

            VStack(spacing: 9) {
                Button {
                    store.clearImport()
                    fieldFocused = true
                } label: {
                    Text("Try another username")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryPillButtonStyle())

                if !cleanName.isEmpty {
                    Button {
                        resolve()
                    } label: {
                        Text("Try @\(cleanName) again")
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                }
            }
            .padding(.horizontal, Spacing.md)
        }
        .padding(.top, Spacing.sm)
    }

    private func progressCard(title: String, message: String) -> some View {
        VStack(spacing: Spacing.md) {
            ProgressView()
                .controlSize(.large)
                .tint(RobloxColor.text)
            Text(title)
                .font(RobloxFont.extraBold(19))
                .foregroundStyle(RobloxColor.text)
                .multilineTextAlignment(.center)
            Text(message)
                .font(RobloxFont.regular(12.5))
                .foregroundStyle(RobloxColor.secondaryText)
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 8) {
                SkeletonBlock(height: 10, width: 280)
                SkeletonBlock(height: 10, width: 220)
                SkeletonBlock(height: 120, radius: 14)
            }
            .padding(.top, Spacing.xs)
        }
        .padding(Spacing.lg)
        .background(RobloxColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(RobloxColor.border, lineWidth: 1)
        )
        .padding(.horizontal, Spacing.md)
    }

    private func resolve() {
        let name = cleanName
        guard !name.isEmpty else { return }
        fieldFocused = false
        Task {
            await store.resolvePreview(username: name)
        }
    }
}
