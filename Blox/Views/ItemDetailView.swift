import SwiftUI

struct ItemDetailView: View {
    let item: CatalogItem

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var router: Router
    @State private var detail: CatalogItem?
    @State private var showBuyConfirm = false

    private var current: CatalogItem { detail ?? item }

    private var owned: Bool {
        store.isOwned(assetID: current.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ScreenHeader(
                    title: "Item",
                    subtitle: current.assetTypeName,
                    showBack: true
                ) {
                    HStack(spacing: 8) {
                        if let url = publicURL {
                            ShareLink(item: url) {
                                ZStack {
                                    Circle().fill(RobloxColor.field)
                                    RobloxIcon(icon: .share, size: 15, color: RobloxColor.text)
                                }
                                .frame(width: 38, height: 38)
                            }
                        }
                        Menu {
                            if owned {
                                Button("Wear locally", systemImage: "person") {
                                    store.wear(catalogItem: current)
                                }
                            } else {
                                Button("Try on locally", systemImage: "sparkles") {
                                    store.wear(catalogItem: current)
                                }
                                Button("Add to local inventory", systemImage: "plus") {
                                    attemptBuy()
                                }
                            }
                            if let url = publicURL {
                                ShareLink(item: url) {
                                    Label("Share public listing", systemImage: "square.and.arrow.up")
                                }
                            }
                        } label: {
                            ZStack {
                                Circle().fill(RobloxColor.field)
                                RobloxIcon(icon: .more, size: 16, color: RobloxColor.text)
                            }
                            .frame(width: 38, height: 38)
                        }
                    }
                }

                ZStack {
                    RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                        .fill(RobloxColor.field)
                    RemoteImage(url: current.thumbnailURL, contentMode: .fit, placeholderIcon: .tshirt)
                        .padding(12)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 430)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                .padding(.horizontal, Spacing.md)

                VStack(alignment: .leading, spacing: 7) {
                    Text(current.name)
                        .font(RobloxFont.extraBold(24))
                        .foregroundStyle(RobloxColor.text)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text(current.creatorLine)
                            .font(RobloxFont.medium(12.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                        if current.itemType == "Bundle" {
                            TagChip(text: "Bundle", color: RobloxColor.purple, background: RobloxColor.purple.opacity(0.1))
                        }
                        if current.isLimited {
                            TagChip(text: "Limited", color: RobloxColor.orange, background: RobloxColor.orangeSoft)
                        }
                        if current.isLimitedUnique {
                            TagChip(text: "Limited U", color: RobloxColor.pink, background: RobloxColor.pink.opacity(0.12))
                        }
                    }
                    HStack(spacing: 10) {
                        Text(current.priceText)
                            .font(RobloxFont.extraBold(19))
                            .foregroundStyle(current.isOffSale ? RobloxColor.secondaryText : RobloxColor.text)
                        if current.favoriteCount > 0 {
                            HStack(spacing: 4) {
                                RobloxIcon(icon: .heart, size: 11, color: RobloxColor.tertiaryText)
                                Text(Format.compact(current.favoriteCount))
                                    .font(RobloxFont.regular(11))
                                    .foregroundStyle(RobloxColor.tertiaryText)
                            }
                        }
                        Spacer()
                        if owned {
                            TagChip(text: "In inventory", color: RobloxColor.robux, background: RobloxColor.robuxSoft)
                        }
                    }
                }
                .padding(.horizontal, Spacing.md)

                HStack(spacing: 9) {
                    if owned {
                        Button {
                            store.wear(catalogItem: current)
                        } label: {
                            HStack(spacing: 6) {
                                RobloxIcon(icon: .check, size: 14, filled: true, color: .white)
                                Text("Wear locally")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryPillButtonStyle())
                    } else {
                        Button {
                            attemptBuy()
                        } label: {
                            HStack(spacing: 6) {
                                RobloxIcon(icon: .plus, size: 14, filled: true, color: .white)
                                Text(current.isFree ? "Add to inventory" : "Add for \(current.priceText)")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryPillButtonStyle())
                    }

                    Button {
                        store.wear(catalogItem: current)
                    } label: {
                        Text("Try on")
                    }
                    .buttonStyle(SecondaryPillButtonStyle())
                }
                .padding(.horizontal, Spacing.md)

                if !current.description.isEmpty {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("About this item")
                            .font(RobloxFont.bold(14))
                            .foregroundStyle(RobloxColor.text)
                        Text(current.description)
                            .font(RobloxFont.regular(12.5))
                            .foregroundStyle(RobloxColor.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .robloxCard()
                    .padding(.horizontal, Spacing.md)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Details")
                        .font(RobloxFont.bold(14))
                        .foregroundStyle(RobloxColor.text)
                    InfoRow(label: "Type", value: current.assetTypeName)
                    InfoRow(label: "Creator", value: current.creatorName.isEmpty ? "Roblox" : current.creatorName)
                    InfoRow(label: "Item ID", value: "\(current.id)")
                    InfoRow(label: "Marketplace", value: current.itemType)
                    if let taxonomy = current.taxonomy {
                        InfoRow(label: "Category", value: taxonomy)
                    }
                    if let units = current.unitsAvailable, current.isLimited {
                        InfoRow(label: "Units available", value: Format.number(units))
                    }
                    if !current.bundleItems.isEmpty {
                        InfoRow(label: "Bundle contents", value: "\(current.bundleItems.count) items")
                    }
                }
                .robloxCard()
                .padding(.horizontal, Spacing.md)

                if let url = publicURL {
                    Link(destination: url) {
                        HStack(spacing: 7) {
                            RobloxIcon(icon: .globe, size: 15, color: RobloxColor.blue)
                            Text("Open the public listing on Roblox")
                                .font(RobloxFont.medium(12.5))
                                .foregroundStyle(RobloxColor.blue)
                            Spacer()
                            RobloxIcon(icon: .share, size: 12, color: RobloxColor.blue)
                        }
                        .padding(Spacing.sm)
                        .background(RobloxColor.blueSoft)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                    }
                    .padding(.horizontal, Spacing.md)
                }

                LocalOnlyNotice(
                    text: "Adding or trying on an item creates a local preview. It is not purchased, owned, or equipped on Roblox, and no real currency is charged."
                )
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .padding(.top, 2)
        }
        .screenBackground()
        .task {
            if detail == nil, let loaded = await store.loadCatalogItem(id: item.id) {
                detail = loaded
            }
        }
        .confirmationDialog(
            current.isFree ? "Add to your local inventory?" : "Add for \(current.priceText)?",
            isPresented: $showBuyConfirm,
            titleVisibility: .visible
        ) {
            Button(current.isFree ? "Add locally" : "Spend \(current.priceText) locally") {
                store.buy(item: current)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This uses your pretend local balance. No real payment is made and nothing changes on Roblox.")
        }
    }

    private var publicURL: URL? {
        let path = current.itemType == "Bundle" ? "bundles" : "catalog"
        return URL(string: "https://www.roblox.com/\(path)/\(current.id)/")
    }

    private func attemptBuy() {
        if store.settings.confirmLocalPurchases {
            showBuyConfirm = true
        } else {
            store.buy(item: current)
        }
    }
}
