import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var showReset = false
    @State private var showImporter = false
    @State private var backupURL: URL?
    @State private var proxyText = ""

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "Settings",
                    subtitle: "Local preferences and data",
                    showBack: true
                )

                appearanceSection
                behaviorSection
                friendsSection
                dataSection
                aboutSection

                LocalOnlyNotice(
                    text: "Blox stores everything in a single JSON file in this app's Application Support folder. No account is created and no password is ever requested."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .onAppear {
            proxyText = store.settings.friendsProxyURL
        }
        .confirmationDialog(
            "Clear all local data?",
            isPresented: $showReset,
            titleVisibility: .visible
        ) {
            Button("Clear everything", role: .destructive) {
                store.resetAll()
                router.popToRoot()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes imported profiles, friends, saved looks, inventory, trades, chats, and Robux from this device. It cannot be undone unless you exported a backup.")
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    store.importSnapshot(from: url)
                }
            case .failure:
                store.showBanner("Couldn't open that backup file.", style: .error)
            }
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Appearance", subtitle: "Theme applies across the app")
            VStack(alignment: .leading, spacing: 12) {
                Text("Theme")
                    .font(RobloxFont.medium(13.5))
                    .foregroundStyle(RobloxColor.text)
                ChipPicker(
                    items: ThemeMode.allCases,
                    selection: Binding(
                        get: { store.settings.theme },
                        set: { store.settings.theme = $0 }
                    ),
                    title: { $0.title },
                    icon: { mode in
                        switch mode {
                        case .system: return .phone
                        case .light: return .sun
                        case .dark: return .moon
                        }
                    }
                )
                Text("Match device follows the iPhone's light and dark appearance.")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.tertiaryText)
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)
        }
    }

    // MARK: - Behavior

    private var behaviorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Behavior")
            VStack(spacing: 0) {
                toggleRow(
                    icon: .success,
                    title: "Haptics",
                    subtitle: "Tap feedback for local actions",
                    isOn: $store.settings.hapticsEnabled
                )
                DividerLine().padding(.leading, 54)
                toggleRow(
                    icon: .sparkles,
                    title: "Animated loading",
                    subtitle: "Shimmering skeleton placeholders",
                    isOn: $store.settings.animateSkeletons
                )
                DividerLine().padding(.leading, 54)
                toggleRow(
                    icon: .robux,
                    title: "Confirm local purchases",
                    subtitle: "Ask before spending pretend Robux",
                    isOn: $store.settings.confirmLocalPurchases
                )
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

    // MARK: - Friends proxy

    private var friendsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Friend list source",
                subtitle: "Public endpoints are often limited"
            )
            VStack(alignment: .leading, spacing: 10) {
                Text("Friends proxy URL")
                    .font(RobloxFont.medium(13))
                    .foregroundStyle(RobloxColor.text)
                HStack(spacing: 8) {
                    TextField("https://your-proxy.example", text: $proxyText)
                        .font(RobloxFont.regular(13))
                        .foregroundStyle(RobloxColor.text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .onSubmit { saveProxy() }
                    if !proxyText.isEmpty {
                        Button {
                            proxyText = ""
                            saveProxy()
                        } label: {
                            RobloxIcon(icon: .close, size: 11, color: RobloxColor.secondaryText)
                                .padding(5)
                                .background(RobloxColor.fieldStrong)
                                .clipShape(Circle())
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(RobloxColor.field)
                .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))

                HStack(spacing: 8) {
                    Button {
                        saveProxy()
                    } label: {
                        Text("Save proxy")
                    }
                    .buttonStyle(SecondaryPillButtonStyle())

                    if !store.settings.friendsProxyURL.isEmpty {
                        Button {
                            proxyText = ""
                            saveProxy()
                        } label: {
                            Text("Use direct only")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                }

                Text("Roblox commonly blocks anonymous access to another player's friend list. If you run a proxy that adds a signed-in session, paste its base URL here. Blox tries the public endpoint first, then this proxy. A proxy receives only the public user ID request.")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .robloxCard()
            .padding(.horizontal, Spacing.md)

            Link(destination: URL(string: "https://friends.roblox.com/docs")!) {
                HStack(spacing: 7) {
                    RobloxIcon(icon: .globe, size: 14, color: RobloxColor.blue)
                    Text("Public friends API documentation")
                        .font(RobloxFont.medium(12))
                        .foregroundStyle(RobloxColor.blue)
                    Spacer()
                    RobloxIcon(icon: .share, size: 12, color: RobloxColor.blue)
                }
                .padding(.horizontal, Spacing.md)
            }
        }
    }

    // MARK: - Data

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Data", subtitle: "Backup or clear this device")
            VStack(spacing: 0) {
                Button {
                    backupURL = store.exportURL()
                } label: {
                    settingsRow(
                        icon: .download,
                        title: "Prepare a backup",
                        subtitle: "Creates a JSON snapshot in temporary storage",
                        tint: RobloxColor.blue
                    )
                }
                .buttonStyle(PressableButtonStyle())

                if let backupURL {
                    DividerLine().padding(.leading, 54)
                    ShareLink(item: backupURL) {
                        settingsRow(
                            icon: .share,
                            title: "Share backup file",
                            subtitle: "Save to Files or send to another device",
                            tint: RobloxColor.robux
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                DividerLine().padding(.leading, 54)
                Button {
                    showImporter = true
                } label: {
                    settingsRow(
                        icon: .upload,
                        title: "Restore from backup",
                        subtitle: "Replaces local data with a Blox JSON file",
                        tint: RobloxColor.purple
                    )
                }
                .buttonStyle(PressableButtonStyle())

                DividerLine().padding(.leading, 54)
                Button {
                    ImageCache.shared.removeAll()
                    store.showBanner("Image cache cleared.", style: .info)
                } label: {
                    settingsRow(
                        icon: .image,
                        title: "Clear image cache",
                        subtitle: "Avatars and thumbnails reload next time",
                        tint: RobloxColor.orange
                    )
                }
                .buttonStyle(PressableButtonStyle())

                DividerLine().padding(.leading, 54)
                Button {
                    showReset = true
                } label: {
                    settingsRow(
                        icon: .trash,
                        title: "Clear all local data",
                        subtitle: "Deletes imports, looks, chats, and balance",
                        tint: RobloxColor.red
                    )
                }
                .buttonStyle(PressableButtonStyle())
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

    // MARK: - About

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "About")
            VStack(spacing: 0) {
                LinkRow(icon: .info, title: "How Blox works", subtitle: "Public data, local previews") {
                    router.push(.learn)
                }
                DividerLine().padding(.leading, 58)
                Link(destination: URL(string: "https://www.roblox.com/info/terms")!) {
                    HStack(spacing: 12) {
                        IconBadge(icon: .globe, size: 36, background: RobloxColor.field, foreground: RobloxColor.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Roblox Terms of Use")
                                .font(RobloxFont.medium(15))
                                .foregroundStyle(RobloxColor.text)
                            Text("Public data is governed by Roblox")
                                .font(RobloxFont.regular(11.5))
                                .foregroundStyle(RobloxColor.secondaryText)
                        }
                        Spacer()
                        RobloxIcon(icon: .share, size: 12, color: RobloxColor.tertiaryText)
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                }
                DividerLine().padding(.leading, 58)
                HStack(spacing: 12) {
                    IconBadge(icon: .studio, size: 36, background: RobloxColor.field, foreground: RobloxColor.secondaryText)
                    Text("Version")
                        .font(RobloxFont.medium(15))
                        .foregroundStyle(RobloxColor.text)
                    Spacer()
                    Text(appVersion)
                        .font(RobloxFont.medium(12.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, 11)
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

    // MARK: - Helpers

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

    private func settingsRow(
        icon: BuilderIcon,
        title: String,
        subtitle: String,
        tint: Color
    ) -> some View {
        HStack(spacing: 11) {
            IconBadge(icon: icon, size: 36, background: tint.opacity(0.12), foreground: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(RobloxFont.medium(14))
                    .foregroundStyle(RobloxColor.text)
                Text(subtitle)
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private func saveProxy() {
        store.settings.friendsProxyURL = proxyText.trimmingCharacters(in: .whitespacesAndNewlines)
        store.showBanner(
            store.settings.friendsProxyURL.isEmpty ? "Direct friends endpoint only." : "Friends proxy saved.",
            style: .success
        )
    }
}
