import SwiftUI

struct TradesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router

    @State private var filter: TradeFilter = .all
    @State private var showNewTrade = false
    @State private var selectedTrade: Trade?

    private var trades: [Trade] {
        let sorted = store.trades.sorted { $0.createdAt > $1.createdAt }
        switch filter {
        case .all: return sorted
        case .incoming: return sorted.filter { $0.status == .inbound }
        case .outgoing: return sorted.filter { $0.status == .outbound }
        case .completed: return sorted.filter { $0.status == .completed }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: "Trades",
                subtitle: "Local item swap plans",
                showBack: true
            ) {
                Button {
                    showNewTrade = true
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.black)
                        RobloxIcon(icon: .plus, size: 15, filled: true, color: .white)
                    }
                    .frame(width: 38, height: 38)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Plan a trade")
            }

            ChipPicker(items: TradeFilter.allCases, selection: $filter, title: { $0.title })
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.sm)

            if store.trades.isEmpty {
                ScrollView {
                    VStack(spacing: Spacing.md) {
                        EmptyStateView(
                            icon: .refresh,
                            title: "No trades planned",
                            message: "Plan a local item swap with a friend. Trades are roleplay only and never touch Roblox.",
                            actionTitle: "Plan a trade",
                            action: { showNewTrade = true }
                        )
                        Button {
                            router.push(.inventory)
                        } label: {
                            Text("Open inventory")
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                    .padding(.top, Spacing.xl)
                }
            } else if trades.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: .filter,
                        title: "No trades here",
                        message: "There are no trades with this status.",
                        actionTitle: "Show all",
                        action: { filter = .all }
                    )
                    .padding(.top, Spacing.xl)
                }
            } else {
                ScrollView {
                    VStack(spacing: Spacing.sm) {
                        ForEach(trades) { trade in
                            TradeRow(trade: trade) {
                                selectedTrade = trade
                            }
                            .contextMenu {
                                if trade.status != .completed {
                                    Button("Mark completed") {
                                        store.completeTrade(trade)
                                    }
                                }
                                Button("Delete", role: .destructive) {
                                    store.deleteTrade(trade)
                                }
                            }
                        }

                        LocalOnlyNotice(
                            text: "Trades are saved only on this device. No items, Robux, or messages are sent to Roblox or to the other player."
                        )
                        .padding(.horizontal, Spacing.md)
                        .padding(.top, Spacing.sm)
                    }
                    .padding(.top, Spacing.xs)
                    .padding(.bottom, Spacing.xxl)
                }
            }
        }
        .screenBackground()
        .sheet(isPresented: $showNewTrade) {
            NewTradeSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $selectedTrade) { trade in
            TradeDetailSheet(tradeID: trade.id)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

// MARK: - New trade

private struct NewTradeSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var partner = ""
    @State private var note = ""
    @State private var receivingText = ""
    @State private var selectedGiving: Set<UUID> = []

    private var canCreate: Bool {
        !partner.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (!selectedGiving.isEmpty || !receivingNames.isEmpty)
    }

    private var receivingNames: [String] {
        receivingText
            .split(whereSeparator: { $0 == "," || $0 == "\n" || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Plan a trade")
                        .font(RobloxFont.extraBold(22))
                        .foregroundStyle(RobloxColor.text)
                    Text("Local roleplay only")
                        .font(RobloxFont.regular(11.5))
                        .foregroundStyle(RobloxColor.secondaryText)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    ZStack {
                        Circle().fill(RobloxColor.field)
                        RobloxIcon(icon: .close, size: 13, color: RobloxColor.text)
                    }
                    .frame(width: 34, height: 34)
                }
                .buttonStyle(PressableButtonStyle())
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.md)
            .padding(.bottom, Spacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    fieldBlock(title: "Trade with", placeholder: "Roblox username") {
                        TextField("Username", text: $partner)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }

                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text("You give")
                                .font(RobloxFont.bold(13.5))
                                .foregroundStyle(RobloxColor.text)
                            Spacer()
                            Text("\(selectedGiving.count) selected")
                                .font(RobloxFont.regular(10.5))
                                .foregroundStyle(RobloxColor.secondaryText)
                        }

                        if store.inventory.isEmpty {
                            Text("Your local inventory is empty. You can still type what you'd receive and plan the roleplay.")
                                .font(RobloxFont.regular(11.5))
                                .foregroundStyle(RobloxColor.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            LazyVGrid(
                                columns: [
                                    GridItem(.flexible(), spacing: 9),
                                    GridItem(.flexible(), spacing: 9),
                                    GridItem(.flexible(), spacing: 9)
                                ],
                                spacing: 10
                            ) {
                                ForEach(store.inventory) { item in
                                    givingTile(item)
                                }
                            }
                        }
                    }
                    .robloxCard()
                    .padding(.horizontal, Spacing.md)

                    fieldBlock(
                        title: "You receive",
                        placeholder: "Sparkle Time Fedora, 500 Robux"
                    ) {
                        TextField("Items or Robux, separated by commas", text: $receivingText, axis: .vertical)
                            .lineLimit(2...4)
                    }

                    fieldBlock(title: "Note", placeholder: "Add context for the scene") {
                        TextField("Optional note", text: $note, axis: .vertical)
                            .lineLimit(2...4)
                    }

                    LocalOnlyNotice(
                        text: "Nothing is sent to Roblox. This plan exists only on this device and can be deleted at any time."
                    )
                    .padding(.horizontal, Spacing.md)

                    Button {
                        create()
                    } label: {
                        HStack(spacing: 6) {
                            RobloxIcon(icon: .refresh, size: 14, filled: true, color: .white)
                            Text("Create local trade")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryPillButtonStyle())
                    .disabled(!canCreate)
                    .opacity(canCreate ? 1 : 0.45)
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.lg)
                }
                .padding(.top, Spacing.xs)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(RobloxColor.background.ignoresSafeArea())
    }

    private func givingTile(_ item: InventoryItem) -> some View {
        let selected = selectedGiving.contains(item.id)
        return Button {
            if selected {
                selectedGiving.remove(item.id)
            } else {
                selectedGiving.insert(item.id)
            }
            Haptics.tap(enabled: store.settings.hapticsEnabled)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    RemoteImage(url: item.thumbnailURL, contentMode: .fit, placeholderIcon: item.category.icon)
                        .aspectRatio(1, contentMode: .fit)
                        .background(RobloxColor.field)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    if selected {
                        ZStack {
                            Circle().fill(RobloxColor.robux)
                            RobloxIcon(icon: .check, size: 9, filled: true, color: .white)
                        }
                        .frame(width: 20, height: 20)
                        .padding(4)
                    }
                }
                Text(item.name)
                    .font(RobloxFont.medium(10))
                    .foregroundStyle(RobloxColor.text)
                    .lineLimit(2)
                    .frame(minHeight: 24, alignment: .topLeading)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? RobloxColor.robux : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func fieldBlock<Content: View>(
        title: String,
        placeholder: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(RobloxFont.bold(13.5))
                .foregroundStyle(RobloxColor.text)
            content()
                .font(RobloxFont.regular(13.5))
                .foregroundStyle(RobloxColor.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RobloxColor.field)
                .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
            Text(placeholder)
                .font(RobloxFont.regular(9.5))
                .foregroundStyle(RobloxColor.tertiaryText)
        }
        .padding(.horizontal, Spacing.md)
    }

    private func create() {
        let giving = store.inventory
            .filter { selectedGiving.contains($0.id) }
            .map {
                TradeItem(
                    id: UUID(),
                    name: $0.name,
                    thumbnailURL: $0.thumbnailURL,
                    value: $0.paidPrice,
                    kind: "Item"
                )
            }
        let receiving = receivingNames.map {
            TradeItem(id: UUID(), name: $0, thumbnailURL: nil, value: 0, kind: "Item")
        }
        store.createTrade(partner: partner, giving: giving, receiving: receiving, note: note)
        dismiss()
    }
}

// MARK: - Trade detail

private struct TradeDetailSheet: View {
    let tradeID: UUID

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var showDelete = false

    private var trade: Trade? {
        store.trades.first(where: { $0.id == tradeID })
    }

    var body: some View {
        ScrollView {
            if let trade {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Trade with @\(trade.partnerName)")
                                .font(RobloxFont.extraBold(21))
                                .foregroundStyle(RobloxColor.text)
                            Text("Created \(Format.relative(trade.createdAt))")
                                .font(RobloxFont.regular(11))
                                .foregroundStyle(RobloxColor.secondaryText)
                        }
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            ZStack {
                                Circle().fill(RobloxColor.field)
                                RobloxIcon(icon: .close, size: 13, color: RobloxColor.text)
                            }
                            .frame(width: 34, height: 34)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                    .padding(.horizontal, Spacing.md)
                    .padding(.top, Spacing.md)

                    HStack(spacing: 8) {
                        TagChip(
                            text: trade.status.title,
                            color: trade.status == .completed ? RobloxColor.robux : RobloxColor.orange,
                            background: trade.status == .completed ? RobloxColor.robuxSoft : RobloxColor.orangeSoft
                        )
                        LocalPill()
                        Spacer()
                    }
                    .padding(.horizontal, Spacing.md)

                    tradeSection("You give", items: trade.giving, icon: .upload)
                    tradeSection("You receive", items: trade.receiving, icon: .download)

                    if !trade.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Note")
                                .font(RobloxFont.bold(13.5))
                                .foregroundStyle(RobloxColor.text)
                            Text(trade.note)
                                .font(RobloxFont.regular(12.5))
                                .foregroundStyle(RobloxColor.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .robloxCard()
                        .padding(.horizontal, Spacing.md)
                    }

                    VStack(spacing: 9) {
                        if trade.status != .completed {
                            Button {
                                store.completeTrade(trade)
                            } label: {
                                HStack(spacing: 6) {
                                    RobloxIcon(icon: .check, size: 14, filled: true, color: .white)
                                    Text("Mark completed")
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryPillButtonStyle())
                        }
                        Button(role: .destructive) {
                            showDelete = true
                        } label: {
                            Text("Delete trade")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SecondaryPillButtonStyle())
                    }
                    .padding(.horizontal, Spacing.md)

                    LocalOnlyNotice()
                        .padding(.horizontal, Spacing.md)
                        .padding(.bottom, Spacing.lg)
                }
            } else {
                EmptyStateView(
                    icon: .refresh,
                    title: "Trade removed",
                    message: "This local trade is no longer available."
                )
                .padding(.top, Spacing.xxl)
            }
        }
        .background(RobloxColor.background.ignoresSafeArea())
        .confirmationDialog(
            "Delete this trade?",
            isPresented: $showDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let trade {
                    store.deleteTrade(trade)
                }
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func tradeSection(_ title: String, items: [TradeItem], icon: BuilderIcon) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                RobloxIcon(icon: icon, size: 13, filled: true, color: RobloxColor.secondaryText)
                Text(title)
                    .font(RobloxFont.bold(13.5))
                    .foregroundStyle(RobloxColor.text)
                Spacer()
                Text("\(items.count)")
                    .font(RobloxFont.medium(11))
                    .foregroundStyle(RobloxColor.secondaryText)
            }

            if items.isEmpty {
                Text("Nothing")
                    .font(RobloxFont.regular(12))
                    .foregroundStyle(RobloxColor.tertiaryText)
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(RobloxColor.field)
                                if let url = item.thumbnailURL {
                                    RemoteImage(url: url, contentMode: .fit, placeholderIcon: .marketplace)
                                } else {
                                    RobloxIcon(icon: .marketplace, size: 18, color: RobloxColor.tertiaryText)
                                }
                            }
                            .frame(width: 38, height: 38)

                            Text(item.name)
                                .font(RobloxFont.medium(12.5))
                                .foregroundStyle(RobloxColor.text)
                                .lineLimit(1)
                            Spacer()
                            if item.value > 0 {
                                Text(Format.price(item.value))
                                    .font(RobloxFont.medium(11))
                                    .foregroundStyle(RobloxColor.secondaryText)
                            }
                        }
                        .padding(.vertical, 6)
                        if item.id != items.last?.id {
                            DividerLine().padding(.leading, 48)
                        }
                    }
                }
            }
        }
        .robloxCard()
        .padding(.horizontal, Spacing.md)
    }
}

// MARK: - Filter

private enum TradeFilter: String, CaseIterable, Hashable {
    case all
    case incoming
    case outgoing
    case completed

    var title: String {
        switch self {
        case .all: return "All"
        case .incoming: return "Incoming"
        case .outgoing: return "Outgoing"
        case .completed: return "Completed"
        }
    }
}
