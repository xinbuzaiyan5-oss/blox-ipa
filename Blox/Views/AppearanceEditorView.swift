import SwiftUI

struct AppearanceEditorView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    @State private var draft: AvatarConfiguration = .standard
    @State private var category: EditorCategory = .body
    @State private var part: BodyPart = .torso
    @State private var loaded = false
    @State private var showNameAlert = false
    @State private var presetName = ""

    private let palette: [(name: String, hex: String)] = [
        ("Bright yellow", "F5CD30"), ("Bright blue", "0F9BD7"), ("Bright red", "C4281C"),
        ("Bright green", "4B974B"), ("Bright violet", "6B327C"), ("Bright orange", "D96B15"),
        ("Cool gray", "A3A2A5"), ("Dark stone", "635F62"), ("White", "F2F3F3"),
        ("Black", "1B2A35"), ("Sand", "D7C59A"), ("Brown", "8F5D2F"),
        ("Pink", "E8A3B7"), ("Teal", "008F95"), ("Lime", "A4BD47"), ("Navy", "2A3B57"),
        ("Peach", "E8B894"), ("Lavender", "B4A7D6")
    ]

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Avatar editor",
                    subtitle: "Local appearance · not equipped on Roblox",
                    showBack: true
                ) {
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            draft = .standard
                        }
                    } label: {
                        ZStack {
                            Circle().fill(RobloxColor.field)
                            RobloxIcon(icon: .reset, size: 16, color: RobloxColor.text)
                        }
                        .frame(width: 38, height: 38)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Reset avatar")
                }

                previewCard(height: min(max(proxy.size.height * 0.42, 236), 348))
                    .padding(.top, Spacing.sm)

                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        saveBar

                        ChipPicker(
                            items: EditorCategory.allCases,
                            selection: $category,
                            title: { $0.title },
                            icon: { $0.icon }
                        )

                        switch category {
                        case .body:
                            bodySection
                        case .colors:
                            colorSection
                        case .items:
                            itemsSection
                        case .scaling:
                            scalingSection
                        }

                        LocalOnlyNotice(
                            text: "This editor changes the visual preview stored on this device. It does not send an avatar update to Roblox."
                        )
                        .padding(.horizontal, Spacing.md)
                        .padding(.bottom, Spacing.xxl)
                    }
                    .padding(.top, Spacing.sm)
                }
            }
        }
        .screenBackground()
        .onAppear {
            guard !loaded else { return }
            loaded = true
            draft = store.me.appearance ?? .standard
            presetName = store.me.lookSourceDisplayName.map { "\($0)'s look" } ?? "My look"
        }
        .alert("Save this look", isPresented: $showNameAlert) {
            TextField("Look name", text: $presetName)
            Button("Save") {
                store.commitAppearance(draft)
                store.savePreset(avatar: draft, name: presetName)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The pose and item list are saved locally under Avatars in your inventory.")
        }
    }

    private func previewCard(height: CGFloat) -> some View {
        let showingOfficial = loaded && draft == store.me.appearance && store.me.avatarImageURL != nil
        return ZStack {
            LinearGradient(
                colors: showingOfficial
                    ? [Color(hex: 0xF5F7FA), Color(hex: 0xE6EAF0)]
                    : [
                        RobloxColor.forHex(draft.bodyColors.torso).opacity(0.55),
                        RobloxColor.black
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(.white.opacity(0.06))
                .frame(width: 240, height: 240)
                .offset(x: 90, y: -70)

            if loaded, draft == store.me.appearance, let url = store.me.avatarImageURL {
                RemoteImage(
                    url: url,
                    contentMode: .fit,
                    placeholderIcon: .person,
                    showsPlaceholderBackground: false
                )
                .padding(.horizontal, 28)
                .padding(.vertical, 8)
                .accessibilityLabel("Current Roblox avatar")
            } else {
                Avatar3DView(
                    configuration: draft,
                    interaction: .full,
                    autoRotate: false,
                    showsFloor: true
                )
                .padding(.horizontal, 6)
                .accessibilityElement()
                .accessibilityLabel("3D avatar preview")
                .accessibilityValue("Drag to rotate the model, pinch to zoom")
            }

            if !showingOfficial {
                VStack {
                    Spacer()
                    Text("Drag to rotate · Pinch to zoom")
                        .font(RobloxFont.medium(9.5))
                        .foregroundStyle(.white.opacity(0.5))
                        .padding(.bottom, 11)
                }
                .allowsHitTesting(false)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .overlay(alignment: .topLeading) {
            HStack(spacing: 6) {
                LocalPill(text: "PREVIEW")
                if let username = store.me.lookSourceUsername {
                    Text("@\(username)")
                        .font(RobloxFont.bold(10))
                        .foregroundStyle(showingOfficial ? RobloxColor.text.opacity(0.7) : .white.opacity(0.75))
                }
            }
            .padding(12)
        }
        .overlay(alignment: .topTrailing) {
            Text(draft.playerAvatarType)
                .font(RobloxFont.bold(9))
                .foregroundStyle(showingOfficial ? RobloxColor.secondaryText : .white.opacity(0.6))
                .padding(12)
        }
        .padding(.horizontal, Spacing.md)
    }

    private var saveBar: some View {
        HStack(spacing: 9) {
            Button {
                store.commitAppearance(draft)
                dismiss()
            } label: {
                Text("Save changes")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryPillButtonStyle())

            Button {
                showNameAlert = true
            } label: {
                Text("Save preset")
            }
            .buttonStyle(SecondaryPillButtonStyle())
        }
        .padding(.horizontal, Spacing.md)
    }

    private var bodySection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: 9) {
                Text("Rig type")
                    .font(RobloxFont.bold(13))
                    .foregroundStyle(RobloxColor.text)
                HStack(spacing: 8) {
                    ForEach(["R15", "R6"], id: \.self) { type in
                        ChipButton(
                            title: type,
                            icon: .body,
                            isSelected: draft.playerAvatarType == type
                        ) {
                            draft.playerAvatarType = type
                        }
                    }
                }
                Text("The preview is a real-time 3D model built from this rig's public body colors, scaling, and equipped items.")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.tertiaryText)
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)

            VStack(alignment: .leading, spacing: 14) {
                Text("Body proportions")
                    .font(RobloxFont.bold(13))
                    .foregroundStyle(RobloxColor.text)
                sliderRow(
                    title: "Body type",
                    value: Binding(
                        get: { draft.scales.bodyType },
                        set: { draft.scales.bodyType = $0 }
                    ),
                    range: 0...1
                )
                sliderRow(
                    title: "Proportion",
                    value: Binding(
                        get: { draft.scales.proportion },
                        set: { draft.scales.proportion = $0 }
                    ),
                    range: 0...1
                )
                Text("These values stay in your local preset; Roblox's official avatar rules still own the real account.")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.tertiaryText)
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)
        }
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            ChipPicker(
                items: BodyPart.allCases,
                selection: $part,
                title: { $0.title }
            )

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(part.title) color")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    Spacer()
                    Circle()
                        .fill(RobloxColor.forHex(currentColor))
                        .frame(width: 22, height: 22)
                        .overlay(Circle().strokeBorder(RobloxColor.border, lineWidth: 1))
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 12) {
                    ForEach(palette.indices, id: \.self) { index in
                        let color = palette[index]
                        Button {
                            applyColor(color.hex)
                            Haptics.tap(enabled: store.settings.hapticsEnabled)
                        } label: {
                            Circle()
                                .fill(RobloxColor.forHex(color.hex))
                                .frame(width: 38, height: 38)
                                .overlay(
                                    Circle().strokeBorder(
                                        currentColor == color.hex ? RobloxColor.text : Color.white.opacity(0.25),
                                        lineWidth: currentColor == color.hex ? 3 : 1
                                    )
                                )
                                .shadow(color: Color.black.opacity(0.08), radius: 2, y: 1)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel(color.name)
                    }
                }
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)
        }
    }

    private var itemsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Wearing")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    Spacer()
                    Text("\(draft.assets.count)")
                        .font(RobloxFont.bold(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                if draft.assets.isEmpty {
                    Text("No items in this local look. Add something from your inventory below.")
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                } else {
                    VStack(spacing: 0) {
                        ForEach(draft.assets) { asset in
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(RobloxColor.field)
                                    if let url = asset.thumbnailURL {
                                        RemoteImage(url: url, contentMode: .fit, placeholderIcon: .tshirt)
                                    } else {
                                        RobloxIcon(icon: .tshirt, size: 20, color: RobloxColor.tertiaryText)
                                    }
                                }
                                .frame(width: 40, height: 40)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(asset.name)
                                        .font(RobloxFont.medium(12.5))
                                        .foregroundStyle(RobloxColor.text)
                                        .lineLimit(1)
                                    Text(asset.assetTypeName)
                                        .font(RobloxFont.regular(10))
                                        .foregroundStyle(RobloxColor.secondaryText)
                                }
                                Spacer(minLength: 6)
                                Button {
                                    draft.assets.removeAll(where: { $0.id == asset.id })
                                } label: {
                                    RobloxIcon(icon: .close, size: 12, color: RobloxColor.tertiaryText)
                                        .padding(7)
                                        .background(RobloxColor.field)
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PressableButtonStyle())
                            }
                            .padding(.vertical, 7)
                            if asset.id != draft.assets.last?.id {
                                DividerLine().padding(.leading, 50)
                            }
                        }
                    }
                }
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)

            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(
                    title: "From your inventory",
                    subtitle: "Add a local preview item",
                    actionTitle: "Inventory",
                    action: { router.push(.inventory) }
                )
                if store.inventory.isEmpty {
                    EmptyStateView(
                        icon: .marketplace,
                        title: "Your inventory is empty",
                        message: "Browse the Marketplace and add an item as a local preview to wear it here.",
                        actionTitle: "Open Marketplace",
                        action: { router.present(.search) }
                    )
                } else {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 12
                    ) {
                        ForEach(store.inventory) { item in
                            Button {
                                add(item)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    RemoteImage(url: item.thumbnailURL, contentMode: .fit, placeholderIcon: item.category.icon)
                                        .aspectRatio(1, contentMode: .fit)
                                        .background(RobloxColor.field)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    Text(item.name)
                                        .font(RobloxFont.medium(10))
                                        .foregroundStyle(RobloxColor.text)
                                        .lineLimit(2)
                                }
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
            }
        }
    }

    private var scalingSection: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Body scaling")
                .font(RobloxFont.extraBold(17))
                .foregroundStyle(RobloxColor.text)
            sliderRow(title: "Height", value: $draft.scales.height, range: 0.7...1.3)
            sliderRow(title: "Width", value: $draft.scales.width, range: 0.7...1.3)
            sliderRow(title: "Head", value: $draft.scales.head, range: 0.7...1.3)
            sliderRow(title: "Depth", value: $draft.scales.depth, range: 0.7...1.3)
            Text("Extreme scaling can look unusual in the 3D preview. Values mirror Roblox's public avatar scale ranges.")
                .font(RobloxFont.regular(10.5))
                .foregroundStyle(RobloxColor.tertiaryText)
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(RobloxFont.medium(12.5))
                    .foregroundStyle(RobloxColor.text)
                Spacer()
                Text(String(format: "%.2f×", value.wrappedValue))
                    .font(RobloxFont.medium(11))
                    .foregroundStyle(RobloxColor.secondaryText)
            }
            Slider(value: value, in: range)
                .tint(RobloxColor.black)
        }
    }

    private var currentColor: String {
        switch part {
        case .head: return draft.bodyColors.head
        case .torso: return draft.bodyColors.torso
        case .arms: return draft.bodyColors.leftArm
        case .legs: return draft.bodyColors.leftLeg
        }
    }

    private func applyColor(_ hex: String) {
        switch part {
        case .head:
            draft.bodyColors.head = hex
        case .torso:
            draft.bodyColors.torso = hex
        case .arms:
            draft.bodyColors.leftArm = hex
            draft.bodyColors.rightArm = hex
        case .legs:
            draft.bodyColors.leftLeg = hex
            draft.bodyColors.rightLeg = hex
        }
    }

    private func add(_ item: InventoryItem) {
        guard let id = item.assetID, !draft.assets.contains(where: { $0.id == id }) else { return }
        draft.assets.append(
            AvatarAsset(
                id: id,
                name: item.name,
                assetTypeID: assetTypeID(for: item.assetTypeName),
                assetTypeName: item.assetTypeName,
                currentVersionID: nil,
                thumbnailURL: item.thumbnailURL
            )
        )
        Haptics.tap(enabled: store.settings.hapticsEnabled)
    }

    private func assetTypeID(for name: String) -> Int {
        switch name {
        case "Hat": return 8
        case "Hair": return 41
        case "Shirt": return 11
        case "Pants": return 12
        case "T-Shirt": return 2
        case "Face": return 18
        case "Head": return 17
        case "Animation", "Emote": return 24
        default: return 0
        }
    }
}

private enum EditorCategory: String, CaseIterable, Hashable {
    case body
    case colors
    case items
    case scaling

    var title: String {
        switch self {
        case .body: return "Body"
        case .colors: return "Colors"
        case .items: return "Items"
        case .scaling: return "Scaling"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .body: return .body
        case .colors: return .paintBucket
        case .items: return .hanger
        case .scaling: return .ruler
        }
    }
}

private enum BodyPart: String, CaseIterable, Hashable {
    case head
    case torso
    case arms
    case legs

    var title: String {
        switch self {
        case .head: return "Head"
        case .torso: return "Torso"
        case .arms: return "Arms"
        case .legs: return "Legs"
        }
    }
}
