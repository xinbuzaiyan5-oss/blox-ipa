import SwiftUI
import UIKit

// MARK: - Remote images

struct RemoteImage: View {
    let url: URL?
    var contentMode: ContentMode = .fit
    var placeholderIcon: BuilderIcon = .image
    var showsPlaceholderBackground: Bool = true

    @State private var image: UIImage?
    @State private var failed = false
    @State private var loading = false

    var body: some View {
        ZStack {
            if showsPlaceholderBackground {
                Rectangle().fill(RobloxColor.field)
            }
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity)
            } else if failed {
                ImagePlaceholder(icon: placeholderIcon)
            } else {
                ImagePlaceholder(icon: placeholderIcon)
                    .opacity(loading ? 0.55 : 0.8)
                if loading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(RobloxColor.secondaryText)
                }
            }
        }
        .clipped()
        .task(id: url) {
            await load()
        }
    }

    private func load() async {
        guard let url else {
            image = nil
            failed = false
            loading = false
            return
        }
        if let cached = ImageCache.shared.image(for: url) {
            image = cached
            failed = false
            loading = false
            return
        }
        image = nil
        failed = false
        loading = true
        defer { loading = false }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                failed = true
                return
            }
            guard let decoded = UIImage(data: data) else {
                failed = true
                return
            }
            ImageCache.shared.insert(decoded, for: url)
            image = decoded
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}

private struct ImagePlaceholder: View {
    var icon: BuilderIcon

    var body: some View {
        ZStack {
            RobloxIcon(icon: icon, size: 20, color: RobloxColor.tertiaryText.opacity(0.75))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Avatars and badges

struct AvatarView: View {
    var url: URL?
    var configuration: AvatarConfiguration?
    var customImageData: Data?
    var size: CGFloat = 44
    var cornerRadius: CGFloat? = nil

    private var radius: CGFloat { cornerRadius ?? size / 2 }

    var body: some View {
        Group {
            if let customImageData, let image = UIImage(data: customImageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let url {
                RemoteImage(url: url, contentMode: .fill, placeholderIcon: .person)
            } else {
                BlockyHead(configuration: configuration ?? .standard, size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(RobloxColor.border, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

struct VerifiedBadge: View {
    var size: CGFloat = 16

    var body: some View {
        ZStack {
            Circle().fill(RobloxColor.verified)
            RobloxIcon(icon: .check, size: size * 0.56, filled: true, color: .white)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Verified")
    }
}

struct PlusBadge: View {
    var size: CGFloat = 16

    var body: some View {
        ZStack {
            Circle().fill(RobloxColor.plus)
            RobloxIcon(icon: .premium, size: size * 0.52, filled: true, color: .white)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Plus")
    }
}

struct StatusDot: View {
    var isOnline: Bool
    var size: CGFloat = 10

    var body: some View {
        Circle()
            .fill(isOnline ? RobloxColor.green : RobloxColor.tertiaryText.opacity(0.55))
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(RobloxColor.surface, lineWidth: 2))
            .accessibilityLabel(isOnline ? "Online" : "Offline")
    }
}

struct LocalPill: View {
    var text: String = "LOCAL"

    var body: some View {
        Text(text)
            .font(RobloxFont.bold(9))
            .tracking(0.8)
            .foregroundStyle(RobloxColor.secondaryText)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(RobloxColor.field)
            .clipShape(Capsule())
    }
}

// MARK: - Chips and tags

struct ChipButton: View {
    let title: String
    var icon: BuilderIcon? = nil
    var isSelected: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    RobloxIcon(icon: icon, size: 13, filled: isSelected, color: isSelected ? .white : RobloxColor.text)
                }
                Text(title)
                    .font(RobloxFont.bold(13))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Color.white : RobloxColor.text)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(isSelected ? RobloxColor.black : RobloxColor.surface)
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(isSelected ? Color.clear : RobloxColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct TagChip: View {
    let text: String
    var color: Color = RobloxColor.secondaryText
    var background: Color = RobloxColor.field

    var body: some View {
        Text(text)
            .font(RobloxFont.bold(10))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(background)
            .clipShape(Capsule())
    }
}

/// Text tabs with an underline, matching the Roblox home ("For you" / "Charts").
/// Changing the selection does not animate the page underneath.
struct UnderlineTabs<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    var title: (Item) -> String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.self) { item in
                Button {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        selection = item
                    }
                } label: {
                    VStack(spacing: 10) {
                        Text(title(item))
                            .font(RobloxFont.medium(16))
                            .foregroundStyle(selection == item ? RobloxColor.text : RobloxColor.secondaryText)
                        Rectangle()
                            .fill(selection == item ? RobloxColor.text : Color.clear)
                            .frame(height: 2)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == item ? .isSelected : [])
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(RobloxColor.border)
                .frame(height: 1)
        }
    }
}

struct ChipPicker<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    var title: (Item) -> String
    var icon: ((Item) -> BuilderIcon)? = nil

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { item in
                    ChipButton(
                        title: title(item),
                        icon: icon?(item),
                        isSelected: selection == item
                    ) {
                        withAnimation(.easeOut(duration: 0.16)) {
                            selection = item
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 2)
        }
    }
}

// MARK: - Headers

struct ScreenHeader<Trailing: View>: View {
    var title: String
    var subtitle: String?
    var showBack: Bool
    var trailing: Trailing

    @Environment(\.dismiss) private var dismiss

    init(
        title: String,
        subtitle: String? = nil,
        showBack: Bool = false,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showBack = showBack
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: Spacing.sm) {
            if showBack {
                Button {
                    dismiss()
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.field)
                        RobloxIcon(icon: .chevronLeft, size: 17, color: RobloxColor.text)
                    }
                    .frame(width: 38, height: 38)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Back")
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(RobloxFont.extraBold(24))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: Spacing.sm)
            trailing
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.sm)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, showBack: Bool = false) {
        self.init(title: title, subtitle: subtitle, showBack: showBack) { EmptyView() }
    }
}

struct AppHeader: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Button {
                router.sheet = .account
            } label: {
                AvatarView(
                    url: store.myHeadshotURL,
                    configuration: store.me.appearance,
                    customImageData: store.me.customAvatarData,
                    size: 36
                )
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Account menu")

            Spacer(minLength: 4)

            Button {
                router.sheet = .search
            } label: {
                HStack(spacing: 8) {
                    RobloxIcon(icon: .search, size: 15, color: RobloxColor.secondaryText)
                    Text("Search")
                        .font(RobloxFont.regular(14))
                        .foregroundStyle(RobloxColor.secondaryText)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(RobloxColor.field)
                .clipShape(Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Search")

            RobuxPill(amount: store.me.robux) {
                router.push(.robux)
            }

            Button {
                router.push(.notifications)
            } label: {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(RobloxColor.field)
                        .frame(width: 38, height: 38)
                    RobloxIcon(icon: .bell, size: 18, color: RobloxColor.text)
                    if store.unreadNotificationCount > 0 {
                        Circle()
                            .fill(RobloxColor.red)
                            .frame(width: 8, height: 8)
                            .offset(x: 1, y: -1)
                    }
                }
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Notifications")
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.sm)
        .padding(.bottom, Spacing.xs)
    }
}

struct RobuxPill: View {
    var amount: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                RobloxIcon(icon: .robux, size: 14, filled: true, color: RobloxColor.robux)
                Text(Format.number(amount))
                    .font(RobloxFont.bold(13))
                    .foregroundStyle(RobloxColor.text)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(RobloxColor.field)
            .clipShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel("\(amount) Robux, local preview balance")
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(RobloxFont.extraBold(20))
                    .foregroundStyle(RobloxColor.text)
                if let subtitle {
                    Text(subtitle)
                        .font(RobloxFont.regular(12))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
            }
            Spacer(minLength: Spacing.sm)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(RobloxFont.bold(13))
                    .foregroundStyle(RobloxColor.blue)
            }
        }
        .padding(.horizontal, Spacing.md)
    }
}

// MARK: - Empty and error states

struct EmptyStateView: View {
    var icon: BuilderIcon
    var title: String
    var message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: Spacing.sm) {
            ZStack {
                Circle().fill(RobloxColor.field)
                RobloxIcon(icon: icon, size: 30, color: RobloxColor.secondaryText)
            }
            .frame(width: 74, height: 74)
            Text(title)
                .font(RobloxFont.extraBold(19))
                .foregroundStyle(RobloxColor.text)
                .multilineTextAlignment(.center)
            Text(message)
                .font(RobloxFont.regular(14))
                .foregroundStyle(RobloxColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryPillButtonStyle())
                    .padding(.top, 4)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

struct ErrorStateView: View {
    var title: String = "Couldn't load this"
    var message: String
    var retryTitle: String = "Try again"
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: Spacing.sm) {
            ZStack {
                Circle().fill(RobloxColor.redSoft)
                RobloxIcon(icon: .warning, size: 26, color: RobloxColor.red)
            }
            .frame(width: 62, height: 62)
            Text(title)
                .font(RobloxFont.extraBold(18))
                .foregroundStyle(RobloxColor.text)
                .multilineTextAlignment(.center)
            Text(message)
                .font(RobloxFont.regular(13))
                .foregroundStyle(RobloxColor.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let retry {
                Button(retryTitle, action: retry)
                    .buttonStyle(SecondaryPillButtonStyle())
                    .padding(.top, 2)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Loading

struct SkeletonBlock: View {
    var height: CGFloat = 16
    var width: CGFloat? = nil
    var radius: CGFloat = 8

    @State private var dim = false

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(RobloxColor.field)
            .frame(width: width, height: height)
            .opacity(dim ? 0.55 : 1)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: dim)
            .onAppear { dim = true }
    }
}

struct HomeSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            HStack(spacing: Spacing.sm) {
                SkeletonBlock(height: 112, width: 112, radius: 16)
                VStack(alignment: .leading, spacing: 8) {
                    SkeletonBlock(height: 14, width: 120)
                    SkeletonBlock(height: 10, width: 80)
                    SkeletonBlock(height: 28, width: 96, radius: 14)
                }
                Spacer()
            }
            .padding(.horizontal, Spacing.md)
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    SkeletonBlock(height: 18, width: 150)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.sm) {
                            ForEach(0..<3, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 7) {
                                    SkeletonBlock(height: 92, width: 164, radius: 12)
                                    SkeletonBlock(height: 11, width: 120)
                                    SkeletonBlock(height: 9, width: 70)
                                }
                            }
                        }
                        .padding(.horizontal, Spacing.md)
                    }
                    .scrollDisabled(true)
                }
            }
        }
    }
}

// MARK: - Search field

struct SearchTextField: View {
    var placeholder: String = "Search"
    @Binding var text: String
    var autoFocus: Bool = false
    var onSubmit: (() -> Void)? = nil

    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            RobloxIcon(icon: .search, size: 15, color: RobloxColor.secondaryText)
            TextField(placeholder, text: $text)
                .font(RobloxFont.regular(14))
                .foregroundStyle(RobloxColor.text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .onSubmit { onSubmit?() }
            if !text.isEmpty {
                Button {
                    text = ""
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
        .frame(height: 42)
        .background(RobloxColor.field)
        .clipShape(Capsule())
        .onAppear {
            guard autoFocus else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                focused = true
            }
        }
    }
}

// MARK: - Notices and overlays

struct LocalOnlyNotice: View {
    var text: String = "Local preview only. Nothing here changes your Roblox account."

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            RobloxIcon(icon: .shield, size: 15, filled: true, color: RobloxColor.robux)
            Text(text)
                .font(RobloxFont.regular(11.5))
                .foregroundStyle(RobloxColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RobloxColor.robuxSoft.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
    }
}

struct BannerView: View {
    let banner: Banner
    var onClose: () -> Void

    private var icon: BuilderIcon {
        switch banner.style {
        case .info: return .info
        case .success: return .success
        case .warning: return .warning
        case .error: return .error
        }
    }

    private var tint: Color {
        switch banner.style {
        case .info: return RobloxColor.blue
        case .success: return RobloxColor.robux
        case .warning: return RobloxColor.orange
        case .error: return RobloxColor.red
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            RobloxIcon(icon: icon, size: 17, filled: true, color: tint)
            Text(banner.message)
                .font(RobloxFont.medium(13))
                .foregroundStyle(RobloxColor.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button(action: onClose) {
                RobloxIcon(icon: .close, size: 13, color: RobloxColor.tertiaryText)
            }
            .buttonStyle(PressableButtonStyle())
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .strokeBorder(RobloxColor.border, lineWidth: 1)
        )
        .robloxShadow()
        .padding(.horizontal, Spacing.md)
    }
}

struct GlobalLoadingView: View {
    let text: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.18).ignoresSafeArea()
            HStack(spacing: 11) {
                ProgressView().tint(RobloxColor.text)
                Text(text.isEmpty ? "Loading…" : text)
                    .font(RobloxFont.medium(13))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(2)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .robloxShadow()
        }
        .transition(.opacity)
    }
}

// MARK: - Rows and stats

struct LinkRow: View {
    let icon: BuilderIcon
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var tint: Color = RobloxColor.text
    var showsChevron: Bool = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                IconBadge(icon: icon, size: 36, background: RobloxColor.field, foreground: tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(RobloxFont.medium(15))
                        .foregroundStyle(RobloxColor.text)
                    if let subtitle {
                        Text(subtitle)
                            .font(RobloxFont.regular(11.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                if let value {
                    Text(value)
                        .font(RobloxFont.medium(13))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                if showsChevron {
                    RobloxIcon(icon: .chevronRight, size: 13, color: RobloxColor.tertiaryText)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct StatCell: View {
    let value: String
    let label: String
    var action: (() -> Void)? = nil

    var body: some View {
        Group {
            if let action {
                Button(action: action) { content }
                    .buttonStyle(PressableButtonStyle())
            } else {
                content
            }
        }
    }

    private var content: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(RobloxFont.extraBold(17))
                .foregroundStyle(RobloxColor.text)
            Text(label)
                .font(RobloxFont.regular(11))
                .foregroundStyle(RobloxColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }
}

struct DividerLine: View {
    var body: some View {
        Rectangle()
            .fill(RobloxColor.border)
            .frame(height: 1)
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(RobloxFont.regular(13))
                .foregroundStyle(RobloxColor.secondaryText)
            Spacer(minLength: Spacing.md)
            Text(value)
                .font(RobloxFont.medium(13))
                .foregroundStyle(RobloxColor.text)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - View helpers

extension View {
    func screenBackground() -> some View {
        self
            .background(RobloxColor.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
    }

    func sectionPadding() -> some View {
        padding(.horizontal, Spacing.md)
    }
}
