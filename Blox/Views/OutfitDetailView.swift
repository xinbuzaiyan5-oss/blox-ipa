import SwiftUI

struct OutfitDetailView: View {
    let outfit: RobloxOutfit

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var configuration: AvatarConfiguration?
    @State private var loading = false
    @State private var failed = false

    private var avatar: AvatarConfiguration? {
        configuration ?? outfit.avatar
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "Outfit",
                    subtitle: "Public Roblox outfit · local preview",
                    showBack: true
                ) {
                    Menu {
                        Button("Preview locally", systemImage: "person.crop.rectangle") {
                            preview()
                        }
                        Button("Save to local inventory", systemImage: "square.and.arrow.down") {
                            Task { await store.saveOutfitPreset(outfit) }
                        }
                        if let avatar, !avatar.assets.isEmpty {
                            Button("Open avatar editor", systemImage: "paintbrush") {
                                router.push(.appearance)
                            }
                        }
                    } label: {
                        ZStack {
                            Circle().fill(RobloxColor.field)
                            RobloxIcon(icon: .more, size: 16, color: RobloxColor.text)
                        }
                        .frame(width: 38, height: 38)
                    }
                    .accessibilityLabel("Outfit actions")
                }

                hero

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Text(outfit.name)
                            .font(RobloxFont.extraBold(23))
                            .foregroundStyle(RobloxColor.text)
                            .fixedSize(horizontal: false, vertical: true)
                        LocalPill()
                    }
                    Text(summaryLine)
                        .font(RobloxFont.medium(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                .padding(.horizontal, Spacing.md)

                HStack(spacing: 9) {
                    Button {
                        preview()
                    } label: {
                        HStack(spacing: 6) {
                            RobloxIcon(icon: .eye, size: 14, filled: true, color: .white)
                            Text("Preview locally")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryPillButtonStyle())

                    Button {
                        Task { await store.saveOutfitPreset(outfit) }
                    } label: {
                        HStack(spacing: 5) {
                            RobloxIcon(icon: .hanger, size: 14, color: RobloxColor.text)
                            Text("Save")
                        }
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                }
                .padding(.horizontal, Spacing.md)

                if loading {
                    HStack(spacing: 9) {
                        ProgressView().controlSize(.small)
                        Text("Loading this outfit's items…")
                            .font(RobloxFont.regular(12))
                            .foregroundStyle(RobloxColor.secondaryText)
                    }
                    .padding(.horizontal, Spacing.md)
                } else if failed {
                    ErrorStateView(
                        title: "Items unavailable",
                        message: "Roblox didn't return the item list for this outfit. You can still save the outfit thumbnail as a local preset.",
                        retry: { Task { await load() } }
                    )
                } else if let avatar {
                    itemsSection(avatar)
                }

                LocalOnlyNotice(
                    text: "Saving or previewing this outfit creates a visual replica on this device. It does not equip these items on Roblox and does not claim ownership."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .task {
            await load()
        }
    }

    private var summaryLine: String {
        if let avatar {
            return "\(avatar.assets.count) item\(avatar.assets.count == 1 ? "" : "s") · \(avatar.playerAvatarType) rig"
        }
        return "Public outfit preview"
    }

    private var hero: some View {
        ZStack {
            LinearGradient(
                colors: [
                    RobloxColor.forHex(avatar?.bodyColors.torso ?? "3D3D46").opacity(0.65),
                    RobloxColor.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(.white.opacity(0.06))
                .frame(width: 250, height: 250)
                .offset(x: 100, y: -80)

            if let avatar {
                Avatar3DView(
                    configuration: avatar,
                    interaction: .horizontal,
                    autoRotate: true,
                    showsFloor: true
                )
                .padding(.horizontal, 18)
                .padding(.vertical, 4)
                .accessibilityElement()
                .accessibilityLabel("3D outfit preview")
                .accessibilityValue("Drag horizontally to rotate")
            } else {
                RemoteImage(url: outfit.thumbnailURL, contentMode: .fit, placeholderIcon: .outfit)
                    .padding(Spacing.lg)
            }
        }
        .frame(height: 330)
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .overlay(alignment: .topLeading) {
            HStack(spacing: 6) {
                LocalPill(text: "PREVIEW")
                if outfit.isEditable {
                    TagChip(text: "Editable", color: .white, background: .white.opacity(0.16))
                }
            }
            .padding(12)
        }
        .padding(.horizontal, Spacing.md)
    }

    private func itemsSection(_ avatar: AvatarConfiguration) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Items in this outfit",
                subtitle: avatar.assets.isEmpty ? "No public item list returned" : "\(avatar.assets.count) public assets"
            )
            if avatar.assets.isEmpty {
                Text("This outfit preview is based on the thumbnail only.")
                    .font(RobloxFont.regular(12))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .padding(.horizontal, Spacing.md)
            } else {
                VStack(spacing: 0) {
                    ForEach(avatar.assets) { asset in
                        Button {
                            if let cached = store.catalogCache[asset.id] {
                                router.push(.catalog(cached))
                            } else {
                                router.push(.catalogID(asset.id))
                            }
                        } label: {
                            HStack(spacing: 11) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(RobloxColor.field)
                                    if let url = asset.thumbnailURL {
                                        RemoteImage(url: url, contentMode: .fit, placeholderIcon: categoryIcon(asset))
                                    } else {
                                        RobloxIcon(icon: categoryIcon(asset), size: 20, color: RobloxColor.tertiaryText)
                                    }
                                }
                                .frame(width: 44, height: 44)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(asset.name)
                                        .font(RobloxFont.medium(13))
                                        .foregroundStyle(RobloxColor.text)
                                        .lineLimit(1)
                                    Text(asset.assetTypeName)
                                        .font(RobloxFont.regular(10.5))
                                        .foregroundStyle(RobloxColor.secondaryText)
                                }
                                Spacer(minLength: 6)
                                RobloxIcon(icon: .chevronRight, size: 12, color: RobloxColor.tertiaryText)
                            }
                            .padding(.horizontal, Spacing.md)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableButtonStyle())

                        if asset.id != avatar.assets.last?.id {
                            DividerLine().padding(.leading, 71)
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

    private func categoryIcon(_ asset: AvatarAsset) -> BuilderIcon {
        switch asset.category {
        case .clothing: return .tshirt
        case .accessories: return .hat
        case .animations: return .personRunning
        case .backgrounds: return .image
        case .avatars: return .person
        }
    }

    private func preview() {
        Task {
            await store.applyOutfit(outfit)
        }
    }

    private func load() async {
        guard configuration == nil, loading == false else { return }
        if outfit.avatar != nil {
            configuration = outfit.avatar
            return
        }
        loading = true
        failed = false
        do {
            let loaded = try await RobloxAPI.shared.outfitDetails(id: outfit.id)
            configuration = loaded
            if loaded.assets.contains(where: { $0.thumbnailURL == nil }) {
                let ids = loaded.assets.filter { $0.thumbnailURL == nil }.map(\.id)
                if !ids.isEmpty, let urls = try? await RobloxAPI.shared.assetThumbnails(ids: ids) {
                    var updated = loaded
                    for index in updated.assets.indices {
                        if let url = urls[updated.assets[index].id] {
                            updated.assets[index].thumbnailURL = url
                        }
                    }
                    configuration = updated
                }
            }
        } catch {
            failed = true
        }
        loading = false
    }
}
