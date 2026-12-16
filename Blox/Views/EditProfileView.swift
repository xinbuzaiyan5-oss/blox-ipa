import PhotosUI
import SwiftUI
import UIKit

struct EditProfileView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft = LocalUser.makeDefault()
    @State private var loaded = false
    @State private var photoItem: PhotosPickerItem?
    @State private var photoLoading = false
    @State private var badgeTitle = ""
    @State private var badgeIcon: BuilderIcon = .star
    @State private var badgeColor = "FF9F0A"

    private let badgeIcons: [BuilderIcon] = [
        .star, .crown, .heart, .shield, .flame, .trophy, .sparkles, .verified
    ]

    private let badgeColors = [
        "FF9F0A", "00A2FF", "2ECC71", "FF4B4B",
        "8B5CF6", "FF5A8A", "F5B400", "00A86B"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "Edit profile",
                    subtitle: "Local identity · never sent to Roblox",
                    showBack: true
                ) {
                    Button {
                        save()
                    } label: {
                        Text("Save")
                            .font(RobloxFont.bold(13))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .background(RobloxColor.black)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                previewCard
                identitySection
                aboutSection
                countsSection
                badgesSection
                appearanceSection
                if draft.spoofedProfileID != nil {
                    spoofSection
                }
                saveBar

                LocalOnlyNotice(
                    text: "Changing your name, badges, or counts only affects this device. Your real Roblox account is untouched."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .onAppear {
            guard !loaded else { return }
            loaded = true
            draft = store.me
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
    }

    // MARK: - Preview

    private var previewCard: some View {
        HStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(RobloxColor.field)
                    if let data = draft.customAvatarData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Avatar3DView(
                            configuration: draft.appearance ?? .standard,
                            interaction: .none,
                            autoRotate: false,
                            showsFloor: false
                        )
                        .padding(4)
                    }
                }
                .frame(width: 96, height: 118)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                PhotosPicker(selection: $photoItem, matching: .images) {
                    ZStack {
                        Circle().fill(RobloxColor.black)
                        RobloxIcon(icon: .camera, size: 13, filled: true, color: .white)
                    }
                    .frame(width: 30, height: 30)
                    .overlay(Circle().strokeBorder(RobloxColor.surface, lineWidth: 2))
                }
                .offset(x: 4, y: 4)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(draft.displayName.isEmpty ? "Your name" : draft.displayName)
                    .font(RobloxFont.extraBold(20))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(1)
                Text("@\(draft.username.isEmpty ? "you" : draft.username)")
                    .font(RobloxFont.medium(12))
                    .foregroundStyle(RobloxColor.secondaryText)
                HStack(spacing: 6) {
                    LocalPill()
                    if draft.hasCustomPhoto {
                        TagChip(text: "Photo", color: RobloxColor.secondaryText)
                    }
                }
                HStack(spacing: 7) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Text(photoLoading ? "Loading…" : "Change photo")
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                    .disabled(photoLoading)

                    if draft.hasCustomPhoto {
                        Button(role: .destructive) {
                            store.setCustomAvatarImage(nil)
                            draft.customAvatarData = nil
                        } label: {
                            Text("Remove")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var identitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Identity")
                .font(RobloxFont.bold(14))
                .foregroundStyle(RobloxColor.text)

            fieldLabel("Display name")
            TextField("Display name", text: $draft.displayName)
                .textInputAutocapitalization(.words)
                .formField()

            fieldLabel("Username")
            HStack(spacing: 4) {
                Text("@")
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.tertiaryText)
                TextField("username", text: $draft.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .formField()

            fieldLabel("Status")
            TextField("What are you up to?", text: $draft.statusLine)
                .formField()

            DividerLine()

            Toggle(isOn: $draft.isVerified) {
                HStack(spacing: 8) {
                    RobloxIcon(icon: .verified, size: 14, filled: true, color: RobloxColor.blue)
                    Text("Show verified badge")
                        .font(RobloxFont.medium(13))
                        .foregroundStyle(RobloxColor.text)
                }
            }
            .tint(RobloxColor.blue)

            Toggle(isOn: $draft.hasPlus) {
                HStack(spacing: 8) {
                    RobloxIcon(icon: .premium, size: 14, filled: true, color: RobloxColor.plus)
                    Text("Show Plus badge")
                        .font(RobloxFont.medium(13))
                        .foregroundStyle(RobloxColor.text)
                }
            }
            .tint(RobloxColor.plus)
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("About")
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.text)
                Spacer()
                Text("\(draft.description.count)/1,000")
                    .font(RobloxFont.regular(10))
                    .foregroundStyle(RobloxColor.tertiaryText)
            }
            TextEditor(text: $draft.description)
                .font(RobloxFont.regular(13))
                .foregroundStyle(RobloxColor.text)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 96)
                .padding(8)
                .background(RobloxColor.field)
                .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                .onChange(of: draft.description) { _, value in
                    if value.count > 1_000 {
                        draft.description = String(value.prefix(1_000))
                    }
                }
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var countsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Profile counts")
                .font(RobloxFont.bold(14))
                .foregroundStyle(RobloxColor.text)

            counterRow(title: "Followers", value: $draft.followerCount)
            DividerLine()
            counterRow(title: "Following", value: $draft.followingCount)
            DividerLine()

            Toggle(isOn: $draft.useImportedFriendCount) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Use local friends count")
                        .font(RobloxFont.medium(13))
                        .foregroundStyle(RobloxColor.text)
                    Text("Shows \(store.friends.count) friend\(store.friends.count == 1 ? "" : "s") from this device")
                        .font(RobloxFont.regular(10))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
            }
            .tint(RobloxColor.black)

            if !draft.useImportedFriendCount {
                counterRow(title: "Custom friend count", value: $draft.customFriendCount)
            }
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Badges")
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.text)
                Spacer()
                Text("\(draft.badges.count)")
                    .font(RobloxFont.medium(11))
                    .foregroundStyle(RobloxColor.secondaryText)
            }

            if draft.badges.isEmpty {
                Text("Add cosmetic labels that appear on your local profile.")
                    .font(RobloxFont.regular(11.5))
                    .foregroundStyle(RobloxColor.secondaryText)
            } else {
                ForEach(draft.badges) { badge in
                    HStack(spacing: 9) {
                        ZStack {
                            Circle()
                                .fill(RobloxColor.forHex(badge.colorHex, fallback: RobloxColor.orange).opacity(0.14))
                            RobloxIcon(
                                icon: builderIcon(named: badge.icon),
                                size: 13,
                                filled: true,
                                color: RobloxColor.forHex(badge.colorHex, fallback: RobloxColor.orange)
                            )
                        }
                        .frame(width: 30, height: 30)
                        Text(badge.title)
                            .font(RobloxFont.medium(12.5))
                            .foregroundStyle(RobloxColor.text)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Button {
                            draft.badges.removeAll(where: { $0.id == badge.id })
                        } label: {
                            RobloxIcon(icon: .close, size: 11, color: RobloxColor.tertiaryText)
                                .padding(6)
                                .background(RobloxColor.field)
                                .clipShape(Circle())
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
            }

            DividerLine()

            fieldLabel("New badge")
            TextField("Badge name", text: $badgeTitle)
                .formField()

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(badgeIcons, id: \.self) { icon in
                        Button {
                            badgeIcon = icon
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(badgeIcon == icon ? RobloxColor.black : RobloxColor.field)
                                RobloxIcon(
                                    icon: icon,
                                    size: 14,
                                    filled: true,
                                    color: badgeIcon == icon ? .white : RobloxColor.secondaryText
                                )
                            }
                            .frame(width: 34, height: 34)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.vertical, 1)
            }

            HStack(spacing: 9) {
                ForEach(badgeColors, id: \.self) { hex in
                    Button {
                        badgeColor = hex
                    } label: {
                        Circle()
                            .fill(RobloxColor.forHex(hex))
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle().strokeBorder(
                                    badgeColor == hex ? RobloxColor.text : Color.clear,
                                    lineWidth: 2
                                )
                            )
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                Spacer(minLength: 0)
            }

            Button {
                addBadge()
            } label: {
                HStack(spacing: 5) {
                    RobloxIcon(icon: .plus, size: 11, filled: true, color: RobloxColor.text)
                    Text("Add badge")
                }
            }
            .buttonStyle(SecondaryPillButtonStyle())
            .disabled(badgeTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(badgeTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Appearance")
                .font(RobloxFont.bold(14))
                .foregroundStyle(RobloxColor.text)
            Text("Your avatar is edited in the avatar editor. The custom photo above replaces the avatar image on your local profile only.")
                .font(RobloxFont.regular(11.5))
                .foregroundStyle(RobloxColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                NavigationLink(value: Route.appearance) {
                    Text("Avatar editor")
                }
                .buttonStyle(SecondaryPillButtonStyle())

                NavigationLink(value: Route.inventory) {
                    Text("Inventory")
                }
                .buttonStyle(SecondaryPillButtonStyle())
            }
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var spoofSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Imported identity")
                .font(RobloxFont.bold(14))
                .foregroundStyle(RobloxColor.text)
            Text("Your Me tab is mirroring a saved public profile. Editing name or counts here overrides that preview locally.")
                .font(RobloxFont.regular(11.5))
                .foregroundStyle(RobloxColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                store.clearSpoofedIdentity()
                draft.spoofedProfileID = nil
            } label: {
                Text("Stop mirroring imported profile")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondaryPillButtonStyle())
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private var saveBar: some View {
        HStack(spacing: 9) {
            Button {
                save()
            } label: {
                Text("Save changes")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryPillButtonStyle())

            Button {
                draft = store.me
            } label: {
                Text("Undo")
            }
            .buttonStyle(SecondaryPillButtonStyle())
        }
        .padding(.horizontal, Spacing.md)
    }

    // MARK: - Helpers

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(RobloxFont.bold(12))
            .foregroundStyle(RobloxColor.secondaryText)
    }

    private func counterRow(title: String, value: Binding<Int>) -> some View {
        HStack {
            Text(title)
                .font(RobloxFont.medium(13))
                .foregroundStyle(RobloxColor.text)
            Spacer()
            HStack(spacing: 10) {
                Button {
                    value.wrappedValue = max(0, value.wrappedValue - 1)
                } label: {
                    RobloxIcon(icon: .minus, size: 11, color: RobloxColor.text)
                        .frame(width: 28, height: 28)
                        .background(RobloxColor.field)
                        .clipShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())

                Text(Format.number(value.wrappedValue))
                    .font(RobloxFont.bold(14))
                    .foregroundStyle(RobloxColor.text)
                    .frame(minWidth: 44)

                Button {
                    value.wrappedValue += 1
                } label: {
                    RobloxIcon(icon: .plus, size: 11, color: RobloxColor.text)
                        .frame(width: 28, height: 28)
                        .background(RobloxColor.field)
                        .clipShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
    }

    private func addBadge() {
        let title = badgeTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, draft.badges.count < 8 else { return }
        draft.badges.append(
            LocalBadge(
                id: UUID(),
                title: title,
                icon: badgeIcon.rawValue,
                colorHex: badgeColor
            )
        )
        badgeTitle = ""
        Haptics.tap(enabled: store.settings.hapticsEnabled)
    }

    private func builderIcon(named icon: String) -> BuilderIcon {
        BuilderIcon(rawValue: icon) ?? .star
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        photoLoading = true
        defer { photoLoading = false }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            store.showBanner("That photo couldn't be loaded.", style: .warning)
            return
        }
        store.setCustomAvatarImage(data)
        draft.customAvatarData = store.me.customAvatarData
        draft.avatarImageURL = nil
        draft.headshotURL = nil
        Haptics.success(enabled: store.settings.hapticsEnabled)
    }

    private func save() {
        var clean = draft
        var username = clean.username.trimmingCharacters(in: .whitespacesAndNewlines)
        while username.hasPrefix("@") {
            username.removeFirst()
        }
        username = username.replacingOccurrences(of: " ", with: "")
        clean.username = username.isEmpty ? "you" : username
        let display = clean.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        clean.displayName = display.isEmpty ? clean.username : display
        clean.description = String(clean.description.prefix(1_000))
        clean.statusLine = clean.statusLine.trimmingCharacters(in: .whitespacesAndNewlines)
        clean.followerCount = max(0, clean.followerCount)
        clean.followingCount = max(0, clean.followingCount)
        clean.customFriendCount = max(0, clean.customFriendCount)
        draft = clean
        store.updateMe(clean)
        dismiss()
    }
}

private extension View {
    func formField() -> some View {
        self
            .font(RobloxFont.medium(14))
            .foregroundStyle(RobloxColor.text)
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(RobloxColor.field)
            .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
    }
}
