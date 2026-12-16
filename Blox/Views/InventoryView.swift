import SwiftUI

struct InventoryView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var tab: InventoryTab = .looks
    @State private var selectedItem: InventoryItem?
    @State private var renamingPreset: OutfitPreset?
    @State private var renameText = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "Inventory",
                    subtitle: "\(store.inventory.count) item\(store.inventory.count == 1 ? "" : "s") · \(store.presets.count) saved look\(store.presets.count == 1 ? "" : "s")",
                    showBack: true
                ) {
                    HStack(spacing: 8) {
                        Button {
                            router.push(.appearance)
                        } label: {
                            ZStack {
                                Circle().fill(RobloxColor.field)
                                RobloxIcon(icon: .brush, size: 16, color: RobloxColor.text)
                            }
                            .frame(width: 38, height: 38)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("Avatar editor")

                        Button {
                            router.sheet = .search
                        } label: {
                            ZStack {
                                Circle().fill(RobloxColor.black)
                                RobloxIcon(icon: .search, size: 15, filled: true, color: .white)
                            }
                            .frame(width: 38, height: 38)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("Find items")
                    }
                }

                ChipPicker(items: InventoryTab.allCases, selection: $tab, title: { $0.title }, icon: { $0.icon })

                switch tab {
                case .looks:
                    looksContent
                default:
                    itemsContent
                }

                LocalOnlyNotice(
                    text: "Everything in this inventory is a local preview. Items are not owned on Roblox and cannot be traded or sold."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .sheet(item: $selectedItem) { item in
            InventoryItemSheet(item: item)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert(
            "Rename saved look",
            isPresented: Binding(
                get: { renamingPreset != nil },
                set: { newValue in if !newValue { renamingPreset = nil } }
            )
        ) {
            TextField("Look name", text: $renameText)
            Button("Save") {
                if let preset = renamingPreset {
                    store.renamePreset(preset, to: renameText)
                }
                renamingPreset = nil
            }
            Button("Cancel", role: .cancel) { renamingPreset = nil }
        }
    }

    private var looksContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            if store.presets.isEmpty {
                EmptyStateView(
                    icon: .hanger,
                    title: "No saved looks",
                    message: "Build an avatar locally, then save it as a preset. You can also save a public look you like without owning its items.",
                    actionTitle: "Open avatar editor",
                    action: { router.push(.appearance) }
                )
                .padding(.top, Spacing.md)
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
                            Button("Wear locally") { store.applyPreset(preset) }
                            Button("Rename") {
                                renameText = preset.name
                                renamingPreset = preset
                            }
                            Button("Delete", role: .destructive) { store.deletePreset(preset) }
                        }
                    }
                }
                .padding(.horizontal, Spacing.md)

                Button {
                    router.push(.appearance)
                } label: {
                    Text("Create another look")
                }
                .buttonStyle(SecondaryPillButtonStyle())
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    private var itemsContent: some View {
        Group {
            let items = store.inventory.filter { item in
                guard let category = tab.category else { return true }
                return item.category == category
            }
            if items.isEmpty {
                EmptyStateView(
                    icon: tab.icon,
                    title: "No \(tab.title.lowercased()) yet",
                    message: "Find something in the Marketplace and add it as a local preview. It will appear here.",
                    actionTitle: "Browse the Marketplace",
                    action: { router.sheet = .search }
                )
                .padding(.top, Spacing.md)
            } else {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 14
                ) {
                    ForEach(items) { item in
                        InventoryTile(item: item) {
                            selectedItem = item
                        }
                        .contextMenu {
                            if item.assetID != nil {
                                Button("Wear locally") { store.wear(inventoryItem: item) }
                            }
                            if let assetID = item.assetID, store.catalogCache[assetID] != nil {
                                Button("Marketplace details") {
                                    router.push(.catalogID(assetID))
                                }
                            }
                            Button("Remove", role: .destructive) { store.removeInventoryItem(item) }
                        }
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }
}

struct InventoryItemSheet: View {
    let item: InventoryItem

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        ZStack {
                            Circle().fill(RobloxColor.field)
                            RobloxIcon(icon: .close, size: 14, color: RobloxColor.text)
                        }
                        .frame(width: 34, height: 34)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                .padding(.horizontal, Spacing.md)

                RemoteImage(url: item.thumbnailURL, contentMode: .fit, placeholderIcon: item.category.icon)
                    .frame(maxWidth: .infinity)
                    .frame(height: 210)
                    .background(RobloxColor.field)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                    .padding(.horizontal, Spacing.md)

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Text(item.name)
                            .font(RobloxFont.extraBold(20))
                            .foregroundStyle(RobloxColor.text)
                        LocalPill()
                    }
                    Text(item.assetTypeName)
                        .font(RobloxFont.medium(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                    Text("Added \(Format.shortDate(item.acquiredAt)) · \(item.source)")
                        .font(RobloxFont.regular(10.5))
                        .foregroundStyle(RobloxColor.tertiaryText)
                }
                .padding(.horizontal, Spacing.md)

                VStack(spacing: 0) {
                    if item.paidPrice > 0 {
                        InfoRow(label: "Preview price paid", value: Format.price(item.paidPrice))
                            .padding(.horizontal, Spacing.md)
                            .padding(.vertical, 10)
                        DividerLine()
                    }
                    InfoRow(label: "Ownership", value: "Local preview only")
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, 10)
                }
                .background(RobloxColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                .padding(.horizontal, Spacing.md)

                HStack(spacing: 9) {
                    if item.assetID != nil {
                        Button {
                            store.wear(inventoryItem: item)
                            dismiss()
                        } label: {
                            Text("Wear locally")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryPillButtonStyle())
                    }
                    Button(role: .destructive) {
                        store.removeInventoryItem(item)
                        dismiss()
                    } label: {
                        Text("Remove")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                }
                .padding(.horizontal, Spacing.md)

                if let assetID = item.assetID, store.catalogCache[assetID] != nil {
                    Button {
                        dismiss()
                        router.push(.catalogID(assetID))
                    } label: {
                        Text("Open public Marketplace listing")
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                    .padding(.horizontal, Spacing.md)
                }

                LocalOnlyNotice()
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.lg)
            }
            .padding(.top, Spacing.sm)
        }
        .background(RobloxColor.background.ignoresSafeArea())
    }
}

enum InventoryTab: String, CaseIterable, Hashable {
    case looks
    case clothing
    case accessories
    case body
    case animations
    case backgrounds

    var title: String {
        switch self {
        case .looks: return "Looks"
        case .clothing: return "Clothing"
        case .accessories: return "Accessories"
        case .body: return "Body"
        case .animations: return "Animations"
        case .backgrounds: return "Backgrounds"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .looks: return .hanger
        case .clothing: return .tshirt
        case .accessories: return .hat
        case .body: return .person
        case .animations: return .personRunning
        case .backgrounds: return .image
        }
    }

    var category: InventoryCategory? {
        switch self {
        case .looks: return nil
        case .clothing: return .clothing
        case .accessories: return .accessories
        case .body: return .avatars
        case .animations: return .animations
        case .backgrounds: return .backgrounds
        }
    }
}
