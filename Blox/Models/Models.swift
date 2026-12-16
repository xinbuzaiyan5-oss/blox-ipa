import Foundation

// MARK: - App theme

enum ThemeMode: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Match device"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

// MARK: - Avatar

struct AvatarScales: Codable, Hashable {
    var height: Double
    var width: Double
    var head: Double
    var depth: Double
    var proportion: Double
    var bodyType: Double

    static let standard = AvatarScales(
        height: 1,
        width: 1,
        head: 1,
        depth: 1,
        proportion: 0,
        bodyType: 0
    )
}

struct AvatarBodyColors: Codable, Hashable {
    var head: String
    var torso: String
    var rightArm: String
    var leftArm: String
    var rightLeg: String
    var leftLeg: String

    static let standard = AvatarBodyColors(
        head: "F5CD30",
        torso: "0F9BD7",
        rightArm: "F5CD30",
        leftArm: "F5CD30",
        rightLeg: "A3A2A5",
        leftLeg: "A3A2A5"
    )

    static func from(
        headID: Int?,
        torsoID: Int?,
        rightArmID: Int?,
        leftArmID: Int?,
        rightLegID: Int?,
        leftLegID: Int?
    ) -> AvatarBodyColors {
        AvatarBodyColors(
            head: BrickColorPalette.hex(for: headID) ?? standard.head,
            torso: BrickColorPalette.hex(for: torsoID) ?? standard.torso,
            rightArm: BrickColorPalette.hex(for: rightArmID) ?? standard.rightArm,
            leftArm: BrickColorPalette.hex(for: leftArmID) ?? standard.leftArm,
            rightLeg: BrickColorPalette.hex(for: rightLegID) ?? standard.rightLeg,
            leftLeg: BrickColorPalette.hex(for: leftLegID) ?? standard.leftLeg
        )
    }
}

/// A small lookup table for the BrickColor ids Roblox returns in the v1
/// avatar and outfit payloads. The v2 avatar endpoint returns exact hex
/// values, so this table is only used as a fallback.
enum BrickColorPalette {
    private static let table: [Int: String] = [
        1: "F2F3F3", 2: "A1A5A2", 3: "D7C59A", 5: "A4BD47",
        6: "A5A5A5", 9: "E8E8E8", 11: "80BBDB", 12: "CB8442",
        18: "CC8E69", 21: "C4281C", 23: "13AFE5", 24: "F5CD30",
        25: "C7C5C5", 26: "1B2A35", 27: "8F5D2F", 28: "8AAB3E",
        29: "A1A5A2", 36: "D4B889", 37: "2C8C3A", 38: "A05A2C",
        39: "C9CA27", 40: "A4A7A8", 41: "C4281C", 42: "00A2FF",
        43: "3C7A4A", 44: "D8A34A", 45: "B4A7D6", 46: "B9D4E8",
        47: "B0B0B0", 48: "8C8C8C", 49: "E8E8E8", 50: "F5CD30",
        100: "F2F3F3", 101: "00A2FF", 102: "A3A2A5", 103: "F5CD30",
        104: "1B2A35", 105: "F2F3F3", 106: "E5A640", 107: "00A2FF",
        108: "E8E8E8", 109: "A3A2A5", 110: "F5CD30", 111: "1B2A35",
        112: "F2F3F3", 113: "F5CD30", 114: "E5A640", 115: "00A2FF",
        116: "A3A2A5", 117: "F5CD30", 118: "1B2A35", 119: "F2F3F3",
        120: "E5A640", 121: "00A2FF", 122: "A3A2A5", 123: "F5CD30",
        124: "1B2A35", 125: "F2F3F3", 126: "E5A640", 127: "00A2FF",
        128: "A3A2A5", 129: "F5CD30", 130: "1B2A35", 131: "F2F3F3",
        132: "E5A640", 133: "00A2FF", 134: "A3A2A5", 135: "F5CD30",
        136: "1B2A35", 137: "F2F3F3", 138: "E5A640", 139: "00A2FF",
        140: "A3A2A5", 141: "F5CD30", 142: "1B2A35", 143: "F2F3F3",
        144: "E5A640", 145: "00A2FF", 146: "A3A2A5", 147: "F5CD30",
        148: "1B2A35", 149: "F2F3F3", 150: "E5A640", 151: "00A2FF",
        152: "A3A2A5", 153: "F5CD30", 154: "1B2A35", 155: "F2F3F3",
        156: "E5A640", 157: "00A2FF", 158: "A3A2A5", 159: "F5CD30",
        160: "1B2A35", 161: "F2F3F3", 162: "E5A640", 163: "00A2FF",
        164: "A3A2A5", 165: "F5CD30", 166: "1B2A35", 167: "F2F3F3",
        168: "E5A640", 169: "00A2FF", 170: "A3A2A5", 171: "F5CD30",
        172: "1B2A35", 173: "F2F3F3", 174: "E5A640", 175: "00A2FF",
        176: "A3A2A5", 177: "F5CD30", 178: "1B2A35", 179: "F2F3F3",
        180: "E5A640", 181: "00A2FF", 182: "A3A2A5", 183: "F5CD30",
        184: "1B2A35", 185: "F2F3F3", 186: "E5A640", 187: "00A2FF",
        188: "A3A2A5", 189: "F5CD30", 190: "1B2A35", 191: "F2F3F3",
        192: "E5A640", 193: "00A2FF", 194: "F5CD30", 195: "A3A2A5",
        196: "1B2A35", 197: "F2F3F3", 198: "E5A640", 199: "00A2FF",
        200: "A3A2A5", 201: "F5CD30", 202: "1B2A35", 203: "F2F3F3",
        204: "E5A640", 205: "00A2FF", 206: "A3A2A5", 207: "F5CD30",
        208: "1B2A35", 209: "F2F3F3", 210: "E5A640", 211: "00A2FF",
        212: "A3A2A5", 213: "F5CD30", 214: "1B2A35", 215: "F2F3F3",
        216: "E5A640", 217: "00A2FF", 218: "A3A2A5", 219: "F5CD30",
        220: "1B2A35", 221: "F2F3F3", 222: "E5A640", 223: "00A2FF",
        224: "A3A2A5", 225: "F5CD30", 226: "FDEA8D", 1001: "F8F8F8",
        1002: "E6E6E6", 1003: "D9D9D9", 1004: "CCCCCC", 1005: "BFBFBF",
        1006: "B3B3B3", 1007: "A6A6A6", 1008: "999999", 1009: "8C8C8C",
        1010: "7F7F7F", 1011: "737373", 1012: "666666", 1013: "595959",
        1014: "4C4C4C", 1015: "404040", 1016: "333333", 1017: "FFAF00",
        1018: "FF7F00", 1019: "FF4F00", 1020: "FF1F00", 1021: "DF0000",
        1022: "BF0000", 1023: "9F0000", 1024: "7F0000", 1025: "5F0000",
        1026: "F5CD30", 1027: "E5B82A", 1028: "D5A324", 1029: "C58E1E",
        1030: "B57918", 1031: "A56412", 1032: "954F0C", 1033: "853A06",
        1034: "752500"
    ]

    static func hex(for id: Int?) -> String? {
        guard let id else { return nil }
        return table[id]
    }
}

struct AvatarAsset: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var assetTypeID: Int
    var assetTypeName: String
    var currentVersionID: Int?
    var thumbnailURL: URL?

    var category: InventoryCategory {
        switch assetTypeID {
        case 2, 11, 12, 17, 18:
            return .clothing
        case 24, 48, 61, 72:
            return .animations
        case 8, 41, 42, 43, 44, 45, 46, 47, 76, 77:
            return .accessories
        default:
            return .accessories
        }
    }

    var isBodyPart: Bool {
        [17, 18].contains(assetTypeID)
    }
}

struct AvatarConfiguration: Codable, Hashable {
    var playerAvatarType: String
    var scales: AvatarScales
    var bodyColors: AvatarBodyColors
    var assets: [AvatarAsset]
    var emotes: [AvatarAsset]

    static let standard = AvatarConfiguration(
        playerAvatarType: "R15",
        scales: .standard,
        bodyColors: .standard,
        assets: [],
        emotes: []
    )

    var accessoryAssets: [AvatarAsset] { assets.filter { $0.category == .accessories } }
    var clothingAssets: [AvatarAsset] { assets.filter { $0.category == .clothing } }
    var animationAssets: [AvatarAsset] { assets.filter { $0.category == .animations } }
}

struct RobloxOutfit: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var avatar: AvatarConfiguration?
    var thumbnailURL: URL?
    var isEditable: Bool
}

// MARK: - Public Roblox data

struct RobloxGroup: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var roleName: String
    var memberCount: Int
    var hasVerifiedBadge: Bool
    var iconURL: URL?
}

struct RobloxGame: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var description: String
    var creatorName: String
    var creatorID: Int?
    var creatorType: String?
    var playerCount: Int
    var totalUpVotes: Int
    var totalDownVotes: Int
    var visits: Int
    var favoriteCount: Int
    var rootPlaceID: Int?
    var genre: String?
    var iconURL: URL?
    var thumbURL: URL?
    var isSponsored: Bool
    var maturity: String?

    var rating: Double {
        let total = totalUpVotes + totalDownVotes
        guard total > 0 else { return 0 }
        return Double(totalUpVotes) / Double(total) * 100
    }

    var ratingText: String {
        guard totalUpVotes + totalDownVotes > 0 else { return "No ratings" }
        return String(format: "%.0f%%", rating)
    }

    var playingText: String {
        Format.compact(playerCount) + " playing"
    }

    var visitText: String {
        Format.compact(visits) + " visits"
    }
}

struct RobloxProfile: Codable, Identifiable, Hashable {
    var id: Int
    var username: String
    var displayName: String
    var description: String
    var created: Date?
    var hasVerifiedBadge: Bool
    var isBanned: Bool
    var friendCount: Int
    var followerCount: Int
    var followingCount: Int
    var avatar: AvatarConfiguration?
    var outfits: [RobloxOutfit]
    var groups: [RobloxGroup]
    var games: [RobloxGame]
    var favoriteGames: [RobloxGame]
    var headshotURL: URL?
    var fullBodyURL: URL?
    var lastUpdated: Date
    var isImported: Bool
    var importedAt: Date?

    var displayUsername: String { "@\(username)" }
    var about: String { description.trimmingCharacters(in: .whitespacesAndNewlines) }
    var hasAbout: Bool { !about.isEmpty }

    var currentAssets: [AvatarAsset] {
        avatar?.assets ?? []
    }

    var currentOutfitName: String {
        "Currently wearing"
    }
}

struct RobloxUserSummary: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var displayName: String
    var hasVerifiedBadge: Bool

    var username: String { name }
}

// MARK: - Local profile

struct LocalBadge: Codable, Identifiable, Hashable {
    var id: UUID
    var title: String
    var icon: String
    var colorHex: String
}

struct LocalUser: Codable {
    var username: String
    var displayName: String
    var description: String
    var robux: Int
    var isVerified: Bool
    var hasPlus: Bool
    var followerCount: Int
    var followingCount: Int
    var useImportedFriendCount: Bool
    var customFriendCount: Int
    var statusLine: String
    var appearance: AvatarConfiguration?
    var lookSourceUserID: Int?
    var lookSourceUsername: String?
    var lookSourceDisplayName: String?
    /// When set, the Me tab mirrors this imported public profile locally.
    var spoofedProfileID: Int?
    var avatarImageURL: URL?
    var headshotURL: URL?
    var customAvatarData: Data?
    var profileGameIDs: [Int]
    var badges: [LocalBadge]
    var createdAt: Date

    static func makeDefault() -> LocalUser {
        LocalUser(
            username: "you",
            displayName: "You",
            description: "Welcome to your local Roblox profile. Everything here is a local preview and is never sent to Roblox.",
            robux: 1_200,
            isVerified: false,
            hasPlus: false,
            followerCount: 0,
            followingCount: 0,
            useImportedFriendCount: true,
            customFriendCount: 0,
            statusLine: "",
            appearance: nil,
            lookSourceUserID: nil,
            lookSourceUsername: nil,
            lookSourceDisplayName: nil,
            spoofedProfileID: nil,
            avatarImageURL: nil,
            headshotURL: nil,
            customAvatarData: nil,
            profileGameIDs: [],
            badges: [],
            createdAt: Date()
        )
    }

    var detect: String {
        statusLine.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var hasCustomPhoto: Bool {
        customAvatarData != nil
    }
}

struct Friend: Codable, Identifiable, Hashable {
    var profileID: Int
    var addedAt: Date
    var isOnline: Bool?
    var status: String
    var note: String
    var source: String

    var id: Int { profileID }
}

/// A friend paired with their cached public profile. `ForEach` needs a real
/// `Identifiable` value rather than a tuple key path.
struct FriendEntry: Identifiable, Hashable {
    var friend: Friend
    var profile: RobloxProfile

    var id: Int { profile.id }
}

// MARK: - Local inventory and presets

enum InventoryCategory: String, Codable, CaseIterable, Identifiable {
    case avatars
    case clothing
    case accessories
    case backgrounds
    case animations

    var id: String { rawValue }

    var title: String {
        switch self {
        case .avatars: return "Avatars"
        case .clothing: return "Clothing"
        case .accessories: return "Accessories"
        case .backgrounds: return "Backgrounds"
        case .animations: return "Animations"
        }
    }

    var icon: BuilderIcon {
        switch self {
        case .avatars: return .person
        case .clothing: return .tshirt
        case .accessories: return .hat
        case .backgrounds: return .image
        case .animations: return .personRunning
        }
    }
}

struct OutfitPreset: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var sourceProfileID: Int?
    var sourceUsername: String?
    var sourceDisplayName: String?
    var avatar: AvatarConfiguration?
    var thumbnailURL: URL?
    var createdAt: Date
    var note: String

    var attribution: String? {
        guard let sourceUsername, !sourceUsername.isEmpty else { return nil }
        return "Look recreated from @\(sourceUsername)"
    }
}

struct InventoryItem: Codable, Identifiable, Hashable {
    var id: UUID
    var assetID: Int?
    var name: String
    var assetTypeName: String
    var category: InventoryCategory
    var thumbnailURL: URL?
    var acquiredAt: Date
    var paidPrice: Int
    var isLocalPreview: Bool
    var source: String
}

struct CatalogItem: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var description: String
    var assetTypeID: Int
    var assetTypeName: String
    var creatorName: String
    var creatorID: Int?
    var creatorType: String?
    var price: Int?
    var lowestPrice: Int?
    var priceStatus: String?
    var isOffSale: Bool
    var isLimited: Bool
    var isLimitedUnique: Bool
    var favoriteCount: Int
    var thumbnailURL: URL?
    var itemType: String
    var bundleItems: [Int]
    var taxonomy: String?
    var unitsAvailable: Int?

    var category: InventoryCategory {
        switch assetTypeID {
        case 2, 11, 12, 17, 18:
            return .clothing
        case 24, 48, 61, 72:
            return .animations
        default:
            return .accessories
        }
    }

    var isFree: Bool { (price ?? lowestPrice ?? -1) == 0 }

    var priceText: String {
        if isOffSale { return "Off Sale" }
        if let price, price > 0 { return "R$ " + Format.number(price) }
        if let lowest = lowestPrice, lowest > 0 { return "R$ " + Format.number(lowest) }
        if isFree { return "Free" }
        return "Not for sale"
    }

    var creatorLine: String {
        "By \(creatorName)"
    }
}

// MARK: - Social

struct ChatMessage: Codable, Identifiable, Hashable {
    var id: UUID
    var text: String
    var isMine: Bool
    var senderName: String
    var date: Date
    var isRoleplay: Bool
}

struct ChatThread: Codable, Identifiable, Hashable {
    var id: UUID
    var profileID: Int?
    var title: String
    var avatarURL: URL?
    var messages: [ChatMessage]
    var lastActivity: Date
    var unreadCount: Int

    var lastMessage: ChatMessage? { messages.last }
}

struct AppNotification: Codable, Identifiable, Hashable {
    var id: UUID
    var title: String
    var body: String
    var date: Date
    var isRead: Bool
    var kind: String
}

struct LedgerEntry: Codable, Identifiable, Hashable {
    var id: UUID
    var title: String
    var subtitle: String
    var amount: Int
    var date: Date
    var kind: String
}

enum TradeStatus: String, Codable, CaseIterable, Identifiable {
    case inbound
    case outbound
    case completed
    case inactive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inbound: return "Incoming"
        case .outbound: return "Outgoing"
        case .completed: return "Completed"
        case .inactive: return "Inactive"
        }
    }
}

struct TradeItem: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var thumbnailURL: URL?
    var value: Int
    var kind: String
}

struct Trade: Codable, Identifiable, Hashable {
    var id: UUID
    var partnerName: String
    var giving: [TradeItem]
    var receiving: [TradeItem]
    var status: TradeStatus
    var createdAt: Date
    var note: String
}

struct Community: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var roleName: String
    var memberCount: Int
    var iconURL: URL?
    var hasVerifiedBadge: Bool
    var joined: Bool
}

// MARK: - Settings and persistence

struct AppSettings: Codable {
    var theme: ThemeMode
    var friendsProxyURL: String
    var hapticsEnabled: Bool
    var animateSkeletons: Bool
    var confirmLocalPurchases: Bool

    static let makeDefault = AppSettings(
        theme: .system,
        friendsProxyURL: "",
        hapticsEnabled: true,
        animateSkeletons: true,
        confirmLocalPurchases: true
    )
}

struct StoreSnapshot: Codable {
    var version: Int
    var me: LocalUser
    var profiles: [RobloxProfile]
    var importedProfileIDs: [Int]
    var friends: [Friend]
    var presets: [OutfitPreset]
    var inventory: [InventoryItem]
    var chats: [ChatThread]
    var notifications: [AppNotification]
    var ledger: [LedgerEntry]
    var trades: [Trade]
    var communities: [Community]
    var favoriteGameIDs: [Int]
    var recentGameIDs: [Int]
    var gameCache: [Int: RobloxGame]
    var catalogCache: [Int: CatalogItem]
    var settings: AppSettings
    var searchHistory: [String]
    var savedAt: Date

    static func makeDefault() -> StoreSnapshot {
        StoreSnapshot(
            version: 1,
            me: .makeDefault(),
            profiles: [],
            importedProfileIDs: [],
            friends: [],
            presets: [],
            inventory: [],
            chats: [],
            notifications: [],
            ledger: [],
            trades: [],
            communities: [],
            favoriteGameIDs: [],
            recentGameIDs: [],
            gameCache: [:],
            catalogCache: [:],
            settings: .makeDefault,
            searchHistory: [],
            savedAt: Date()
        )
    }
}

// MARK: - Navigation

enum ProfileSubject: Hashable {
    case me
    case roblox(Int)
}

enum Route: Hashable {
    case profile(ProfileSubject)
    case friends
    case inventory
    case appearance
    case editProfile
    case robux
    case transactions
    case notifications
    case trades
    case communities
    case moments
    case learn
    case create
    case settings
    case game(RobloxGame)
    case catalog(CatalogItem)
    case catalogID(Int)
    case outfit(RobloxOutfit)
    case chat(UUID)
    case importProfile
    case marketplace
}

struct HomeSection: Identifiable, Hashable {
    var id: String
    var title: String
    var subtitle: String?
    var games: [RobloxGame]
}

// MARK: - Formatting

enum Format {
    static func compact(_ value: Int) -> String {
        switch value {
        case 1_000_000_000...:
            return String(format: "%.1fB", Double(value) / 1_000_000_000)
        case 1_000_000...:
            return String(format: "%.1fM", Double(value) / 1_000_000)
        case 1_000...:
            return String(format: "%.1fK", Double(value) / 1_000)
        default:
            return "\(value)"
        }
    }

    static func number(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func price(_ value: Int) -> String {
        "R$ " + number(value)
    }

    static func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    static func monthYear(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }

    static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
