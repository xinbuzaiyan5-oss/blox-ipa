import SwiftUI

struct RobuxView: View {
    var showsBack: Bool = false

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @State private var pendingAmount: Int?
    @State private var showPurchaseDialog = false

    private let packages: [(amount: Int, title: String, note: String)] = [
        (400, "Sprout", "A small top-up"),
        (800, "Boost", "Most popular locally"),
        (1_700, "Bundle", "A bigger preview"),
        (4_500, "Vault", "For the big idea"),
        (10_000, "Studio", "Maximum local balance")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                if showsBack {
                    ScreenHeader(title: "Robux", subtitle: "Local preview balance", showBack: true)
                } else {
                    ScreenHeader(title: "Robux", subtitle: "Pretend currency for local previews") {
                        Button {
                            router.push(.transactions)
                        } label: {
                            ZStack {
                                Circle().fill(RobloxColor.field)
                                RobloxIcon(icon: .card, size: 17, color: RobloxColor.text)
                            }
                            .frame(width: 38, height: 38)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityLabel("Transactions")
                    }
                }

                balanceCard
                quickActions
                packagesSection
                ledgerSection
                premiumCard
                LocalOnlyNotice(
                    text: "Robux in Blox are a local preview currency. They can't be bought with real money, transferred, cashed out, or used on Roblox."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .confirmationDialog(
            pendingAmount.map { "Add \(Format.number($0)) preview Robux?" } ?? "Add preview Robux?",
            isPresented: $showPurchaseDialog,
            titleVisibility: .visible
        ) {
            if let amount = pendingAmount {
                Button("Add \(Format.number(amount)) Robux") {
                    store.addRobux(amount, title: "Preview top-up")
                    pendingAmount = nil
                }
            }
            Button("Cancel", role: .cancel) {
                pendingAmount = nil
            }
        } message: {
            Text("This only changes the balance stored on this device. No payment is made.")
        }
    }

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    RobloxIcon(icon: .robux, size: 16, filled: true, color: .white)
                    Text("BALANCE")
                        .font(RobloxFont.bold(9.5))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                LocalPill(text: "LOCAL")
            }
            Text(Format.number(store.me.robux))
                .font(RobloxFont.extraBold(42))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text("Preview Robux available on this device")
                .font(RobloxFont.regular(11.5))
                .foregroundStyle(.white.opacity(0.72))
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x00875A), Color(hex: 0x00B978)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .padding(.horizontal, Spacing.md)
    }

    private var quickActions: some View {
        HStack(spacing: 10) {
            QuickAction(icon: .marketplace, title: "Inventory", tint: RobloxColor.blue) {
                router.push(.inventory)
            }
            QuickAction(icon: .card, title: "History", tint: RobloxColor.purple) {
                router.push(.transactions)
            }
            QuickAction(icon: .premium, title: "Plus", tint: RobloxColor.plus) {
                store.me.hasPlus.toggle()
                store.showBanner(
                    store.me.hasPlus ? "Plus preview enabled locally." : "Plus preview disabled.",
                    style: .info
                )
            }
        }
        .padding(.horizontal, Spacing.md)
    }

    private var packagesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Add preview Robux", subtitle: "Choose any amount to keep roleplaying")
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 11), GridItem(.flexible(), spacing: 11)],
                spacing: 11
            ) {
                ForEach(packages.indices, id: \.self) { index in
                    let pack = packages[index]
                    Button {
                        pendingAmount = pack.amount
                        showPurchaseDialog = true
                    } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                RobloxIcon(icon: .robux, size: 16, filled: true, color: RobloxColor.robux)
                                Spacer()
                                RobloxIcon(icon: .plus, size: 11, color: RobloxColor.tertiaryText)
                            }
                            Text(Format.number(pack.amount))
                                .font(RobloxFont.extraBold(23))
                                .foregroundStyle(RobloxColor.text)
                            Text(pack.title)
                                .font(RobloxFont.medium(11.5))
                                .foregroundStyle(RobloxColor.text)
                            Text(pack.note)
                                .font(RobloxFont.regular(9.5))
                                .foregroundStyle(RobloxColor.tertiaryText)
                                .lineLimit(1)
                        }
                        .padding(Spacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RobloxColor.surface)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                                .strokeBorder(RobloxColor.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .padding(.horizontal, Spacing.md)
        }
    }

    private var ledgerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Recent activity",
                actionTitle: "See all",
                action: { router.push(.transactions) }
            )
            if store.ledger.isEmpty {
                Text("No local transactions yet. Add Robux or preview a Marketplace item to get started.")
                    .font(RobloxFont.regular(12))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.sm)
            } else {
                VStack(spacing: 0) {
                    ForEach(store.ledger.prefix(5)) { entry in
                        LedgerRow(entry: entry)
                        if entry.id != store.ledger.prefix(5).last?.id {
                            DividerLine().padding(.leading, 58)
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

    private var premiumCard: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(RobloxColor.plus.opacity(0.14))
                RobloxIcon(icon: .premium, size: 24, filled: true, color: RobloxColor.plus)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text("Roblox Plus preview")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    PlusBadge(size: 13)
                }
                Text("Show a Plus badge on your local profile. Purely cosmetic.")
                    .font(RobloxFont.regular(10.5))
                    .foregroundStyle(RobloxColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)

            Toggle("", isOn: $store.me.hasPlus)
                .labelsHidden()
                .tint(RobloxColor.plus)
        }
        .padding(Spacing.sm)
        .background(RobloxColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(RobloxColor.border, lineWidth: 1)
        )
        .padding(.horizontal, Spacing.md)
    }
}

private struct QuickAction: View {
    let icon: BuilderIcon
    let title: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                IconBadge(icon: icon, size: 38, background: tint.opacity(0.12), foreground: tint)
                Text(title)
                    .font(RobloxFont.medium(10.5))
                    .foregroundStyle(RobloxColor.text)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(RobloxColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(RobloxColor.border, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}
