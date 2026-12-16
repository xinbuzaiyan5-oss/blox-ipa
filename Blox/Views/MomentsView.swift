import SwiftUI

struct MomentsView: View {
    var showsBack: Bool = true

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var renamingPreset: OutfitPreset?
    @State private var renameText = ""

    private var groups: [(title: String, presets: [OutfitPreset])] {
        var order: [String] = []
        var buckets: [String: [OutfitPreset]] = [:]
        for preset in store.presets.sorted(by: { $0.createdAt > $1.createdAt }) {
            let key = Format.monthYear(preset.createdAt)
            if buckets[key] == nil {
                order.append(key)
            }
            buckets[key, default: []].append(preset)
        }
        return order.map { ($0, buckets[$0] ?? []) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "Moments",
                    subtitle: "\(store.presets.count) saved look\(store.presets.count == 1 ? "" : "s")",
                    showBack: showsBack
                ) {
                    Button {
                        router.push(.appearance)
                    } label: {
                        ZStack {
                            Circle().fill(RobloxColor.black)
                            RobloxIcon(icon: .plus, size: 15, filled: true, color: .white)
                        }
                        .frame(width: 38, height: 38)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Create a new look")
                }

                currentLookCard

                if store.presets.isEmpty {
                    EmptyStateView(
                        icon: .camera,
                        title: "No moments yet",
                        message: "Every look you save appears here, grouped by when you created it. Build one in the avatar editor or save a public look you like.",
                        actionTitle: "Open avatar editor",
                        action: { router.push(.appearance) }
                    )
                    .padding(.top, Spacing.md)
                } else {
                    ForEach(groups.indices, id: \.self) { index in
                        let group = groups[index]
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(
                                title: group.title,
                                subtitle: "\(group.presets.count) look\(group.presets.count == 1 ? "" : "s")"
                            )
                            LazyVGrid(
                                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                                spacing: 12
                            ) {
                                ForEach(group.presets) { preset in
                                    PresetCard(preset: preset, isApplied: store.isApplied(preset)) {
                                        store.applyPreset(preset)
                                    }
                                    .contextMenu {
                                        Button("Wear locally") { store.applyPreset(preset) }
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
                }

                LocalOnlyNotice(
                    text: "Moments are a visual history of your local presets. They do not post to Roblox or share anything with other players."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .alert(
            "Rename look",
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

    private var currentLookCard: some View {
        HStack(spacing: 14) {
            ZStack {
                LinearGradient(
                    colors: [
                        RobloxColor.forHex(store.me.appearance?.bodyColors.torso ?? "3D3D46").opacity(0.7),
                        RobloxColor.black
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Avatar3DView(
                    configuration: store.me.appearance ?? .standard,
                    interaction: .none,
                    autoRotate: false,
                    showsFloor: false
                )
                .padding(4)
            }
            .frame(width: 92, height: 118)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text("Today's look")
                    .font(RobloxFont.extraBold(19))
                    .foregroundStyle(RobloxColor.text)
                Text(store.me.lookSourceUsername.map { "Recreated from @\($0)" } ?? "Your local avatar")
                    .font(RobloxFont.regular(11.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                LocalPill()
                Button {
                    store.saveCurrentLook()
                } label: {
                    HStack(spacing: 5) {
                        RobloxIcon(icon: .camera, size: 11, filled: true, color: RobloxColor.text)
                        Text("Save this look")
                    }
                }
                .buttonStyle(SecondaryPillButtonStyle())
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }
}
