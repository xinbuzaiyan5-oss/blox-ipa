import SwiftUI

struct TransactionsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var filter: LedgerFilter = .all

    private var entries: [LedgerEntry] {
        switch filter {
        case .all:
            return store.ledger
        case .purchases:
            return store.ledger.filter { $0.amount < 0 }
        case .credits:
            return store.ledger.filter { $0.amount > 0 }
        }
    }

    private var totalAdded: Int {
        store.ledger.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
    }

    private var totalSpent: Int {
        abs(store.ledger.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "Transactions",
                    subtitle: "Local preview ledger",
                    showBack: true
                ) {
                    Button {
                        router.push(.robux)
                    } label: {
                        ZStack {
                            Circle().fill(RobloxColor.black)
                            RobloxIcon(icon: .plus, size: 15, filled: true, color: .white)
                        }
                        .frame(width: 38, height: 38)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Add preview Robux")
                }

                summaryCard
                ChipPicker(items: LedgerFilter.allCases, selection: $filter, title: { $0.title })

                if entries.isEmpty {
                    EmptyStateView(
                        icon: .card,
                        title: filter == .all ? "No transactions yet" : "Nothing here",
                        message: filter == .all
                            ? "Add preview Robux or try an item from the Marketplace to start a local ledger."
                            : "Try a different filter.",
                        actionTitle: filter == .all ? "Add preview Robux" : "Show all",
                        action: {
                            if filter == .all {
                                router.push(.robux)
                            } else {
                                filter = .all
                            }
                        }
                    )
                    .padding(.top, Spacing.md)
                } else {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            LedgerRow(entry: entry)
                            if entry.id != entries.last?.id {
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

                LocalOnlyNotice(
                    text: "This ledger is a record of pretend local actions. No real money moved, and no Roblox transaction exists."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("CURRENT BALANCE")
                        .font(RobloxFont.bold(9))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.65))
                    HStack(spacing: 6) {
                        RobloxIcon(icon: .robux, size: 18, filled: true, color: .white)
                        Text(Format.number(store.me.robux))
                            .font(RobloxFont.extraBold(34))
                            .foregroundStyle(.white)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                    }
                }
                Spacer()
                LocalPill(text: "LOCAL")
            }

            HStack(spacing: 0) {
                summaryStat("Added", value: totalAdded, tint: Color(hex: 0xB9FFDA))
                Rectangle()
                    .fill(.white.opacity(0.15))
                    .frame(width: 1, height: 30)
                summaryStat("Spent", value: totalSpent, tint: Color(hex: 0xFFD9A8))
            }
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

    private func summaryStat(_ label: String, value: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(RobloxFont.regular(10))
                .foregroundStyle(.white.opacity(0.65))
            Text(Format.number(value))
                .font(RobloxFont.bold(16))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum LedgerFilter: String, CaseIterable, Hashable {
    case all
    case purchases
    case credits

    var title: String {
        switch self {
        case .all: return "All"
        case .purchases: return "Spent"
        case .credits: return "Added"
        }
    }
}
