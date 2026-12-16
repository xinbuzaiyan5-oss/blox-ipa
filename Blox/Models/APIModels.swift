import Foundation

// MARK: - Errors

struct RobloxErrorEnvelope: Decodable {
    struct Item: Decodable {
        let code: Int?
        let message: String?
    }
    let errors: [Item]?
}

// MARK: - Users

struct UsernameLookupRequest: Encodable {
    let usernames: [String]
    let excludeBannedUsers: Bool
}

struct UsernameLookupResponse: Decodable {
    struct User: Decodable {
        let requestedUsername: String?
        let hasVerifiedBadge: Bool?
        let id: Int
        let name: String
        let displayName: String
    }
    let data: [User]
}

struct UserDetailsDTO: Decodable {
    let created: Date?
    let isBanned: Bool?
    let hasVerifiedBadge: Bool?
    let id: Int
    let name: String
    let displayName: String
    let description: String?
}

struct UsersSearchResponse: Decodable {
    struct User: Decodable {
        let hasVerifiedBadge: Bool?
        let id: Int
        let name: String
        let displayName: String
    }
    let data: [User]
}

struct CountDTO: Decodable {
    let count: Int
}

// MARK: - Avatar

struct AvatarAssetTypeDTO: Decodable {
    let id: Int
    let name: String
}

struct AvatarAssetDTO: Decodable {
    let id: Int
    let name: String
    let assetType: AvatarAssetTypeDTO?
    let currentVersionId: Int?

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case assetType
        case currentVersionId
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Item"
        assetType = try container.decodeIfPresent(AvatarAssetTypeDTO.self, forKey: .assetType)
        currentVersionId = try container.decodeIfPresent(Int.self, forKey: .currentVersionId)
    }
}

struct BodyColor3DTO: Decodable {
    let headColor3: String?
    let torsoColor3: String?
    let rightArmColor3: String?
    let leftArmColor3: String?
    let rightLegColor3: String?
    let leftLegColor3: String?
}

struct BodyColorIDsDTO: Decodable {
    let headColorId: Int?
    let torsoColorId: Int?
    let rightArmColorId: Int?
    let leftArmColorId: Int?
    let rightLegColorId: Int?
    let leftLegColorId: Int?
}

struct AvatarScalesDTO: Decodable {
    let height: Double?
    let width: Double?
    let head: Double?
    let depth: Double?
    let proportion: Double?
    let bodyType: Double?

    var model: AvatarScales {
        AvatarScales(
            height: height ?? 1,
            width: width ?? 1,
            head: head ?? 1,
            depth: depth ?? 1,
            proportion: proportion ?? 0,
            bodyType: bodyType ?? 0
        )
    }
}

struct AvatarDTO: Decodable {
    let scales: AvatarScalesDTO?
    let playerAvatarType: String?
    let bodyColor3s: BodyColor3DTO?
    let bodyColors: BodyColorIDsDTO?
    let assets: [AvatarAssetDTO]?
    let emotes: [AvatarEmoteDTO]?
}

/// Equipped emotes are not shaped like worn assets. Roblox sends
/// `{ assetId, assetName, position }`, and an older payload used `{ id, name }`.
struct AvatarEmoteDTO: Decodable {
    let id: Int
    let name: String

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case assetId
        case assetName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let assetID = try container.decodeIfPresent(Int.self, forKey: .assetId) {
            id = assetID
            name = try container.decodeIfPresent(String.self, forKey: .assetName) ?? "Emote"
        } else {
            id = try container.decode(Int.self, forKey: .id)
            name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Emote"
        }
    }
}

struct OutfitListDTO: Decodable {
    struct Outfit: Decodable {
        let id: Int
        let name: String
        let isEditable: Bool?
    }
    let data: [Outfit]
}

struct OutfitDetailsDTO: Decodable {
    let id: Int
    let name: String
    let assets: [AvatarAssetDTO]?
    let bodyColors: BodyColorIDsDTO?
    let scale: AvatarScalesDTO?
    let playerAvatarType: String?
    let isEditable: Bool?
}

// MARK: - Thumbnails

struct ThumbnailDTO: Decodable {
    struct Item: Decodable {
        let targetId: Int
        let state: String
        let imageUrl: String?
        let version: String?
    }
    let data: [Item]
}

struct OutfitThumbnailDTO: Decodable {
    struct Item: Decodable {
        let targetId: Int
        let state: String
        let imageUrl: String?
    }
    let data: [Item]
}

struct GameThumbnailsDTO: Decodable {
    struct Item: Decodable {
        struct Thumbnail: Decodable {
            let targetId: Int?
            let state: String?
            let imageUrl: String?
        }
        let universeId: Int
        let error: String?
        let thumbnails: [Thumbnail]?
    }
    let data: [Item]
}

// MARK: - Friends

struct FriendUserDTO: Decodable {
    let id: Int
    let name: String
    let displayName: String
    let hasVerifiedBadge: Bool?
    let isOnline: Bool?
    let presenceType: Int?
    let isDeleted: Bool?
    let description: String?
}

struct FriendsResponseDTO: Decodable {
    let data: [FriendUserDTO]
}

struct FriendsFindDTO: Decodable {
    struct Item: Decodable {
        let id: Int
        let hasVerifiedBadge: Bool?
    }
    let PageItems: [Item]?
    let NextCursor: String?
    let HasMore: Bool?
}

// MARK: - Groups

struct UserGroupsDTO: Decodable {
    struct Group: Decodable {
        let id: Int
        let name: String
        let memberCount: Int?
        let hasVerifiedBadge: Bool?
    }
    struct Role: Decodable {
        let name: String
        let rank: Int?
    }
    struct Item: Decodable {
        let group: Group
        let role: Role
    }
    let data: [Item]
}

// MARK: - Games

struct GameCreatorDTO: Decodable {
    let id: Int?
    let type: String?
    let name: String?
}

struct GameRootPlaceDTO: Decodable {
    let id: Int?
    let type: String?
}

struct GameDTO: Decodable {
    let id: Int
    let rootPlaceId: Int?
    let name: String
    let description: String?
    let creator: GameCreatorDTO?
    let created: Date?
    let updated: Date?
    let placeVisits: Int?
    let playing: Int?
    let favoritedCount: Int?
    let genre: String?
}

struct GamesResponseDTO: Decodable {
    let data: [GameDTO]
}

struct FavoriteGameDTO: Decodable {
    let id: Int
    let name: String
    let description: String?
    let creator: GameCreatorDTO?
    let rootPlace: GameRootPlaceDTO?
    let created: Date?
    let updated: Date?
    let placeVisits: Int?
    let price: Int?
}

struct FavoriteGamesResponseDTO: Decodable {
    let data: [FavoriteGameDTO]
}

// MARK: - Explore

struct ExploreResponseDTO: Decodable {
    struct Sort: Decodable {
        let sortId: String?
        let sortDisplayName: String?
        let contentType: String?
        let treatmentType: String?
        let subtitle: String?
        let topicLayoutData: TopicLayoutDTO?
        let games: [ExploreGameDTO]?
    }
    struct TopicLayoutDTO: Decodable {
        let infoText: String?
    }
    let sorts: [Sort]
}

struct ExploreGameDTO: Decodable {
    let universeId: Int
    let rootPlaceId: Int?
    let name: String
    let playerCount: Int?
    let totalUpVotes: Int?
    let totalDownVotes: Int?
    let isSponsored: Bool?
    let minimumAge: Int?
    let ageRecommendationDisplayName: String?
    let contentMaturity: String?
    let genreL1: String?
}

// MARK: - Search

struct OmniSearchDTO: Decodable {
    struct Group: Decodable {
        let contentGroupType: String?
        let contents: [OmniContentDTO]?
    }
    let searchResults: [Group]
}

struct OmniContentDTO: Decodable {
    let universeId: Int?
    let rootPlaceId: Int?
    let name: String?
    let description: String?
    let playerCount: Int?
    let totalUpVotes: Int?
    let totalDownVotes: Int?
    let creatorName: String?
    let creatorHasVerifiedBadge: Bool?
    let creatorId: Int?
    let minimumAge: Int?
    let ageRecommendationDisplayName: String?
    let contentMaturity: String?
    let canonicalUrlPath: String?
}

// MARK: - Catalog

struct CatalogSearchDTO: Decodable {
    let keyword: String?
    let previousPageCursor: String?
    let nextPageCursor: String?
    let data: [CatalogItemDTO]
}

struct CatalogItemDTO: Decodable {
    struct Creator: Decodable {
        let id: Int?
        let name: String?
        let type: String?
        let hasVerifiedBadge: Bool?
    }
    struct Taxonomy: Decodable {
        let taxonomyId: String?
        let taxonomyName: String?
    }
    struct BundleItem: Decodable {
        let id: Int?
        let name: String?
        let type: String?
    }
    let id: Int
    let itemType: String?
    let assetType: Int?
    let name: String
    let description: String?
    let productId: Int?
    let price: Int?
    let lowestPrice: Int?
    let priceStatus: String?
    let isOffSale: Bool?
    let itemStatus: [String]?
    let itemRestrictions: [String]?
    let creatorHasVerifiedBadge: Bool?
    let creatorType: String?
    let creatorTargetId: Int?
    let creatorName: String?
    let creator: Creator?
    let favoriteCount: Int?
    let taxonomy: [Taxonomy]?
    let bundledItems: [BundleItem]?
    let unitsAvailableForConsumption: Int?
    let isLimited: Bool?
    let isLimitedUnique: Bool?
}

struct CatalogDetailsResponseDTO: Decodable {
    let data: [CatalogItemDTO]
}

// MARK: - Presence

struct PresenceResponseDTO: Decodable {
    struct Item: Decodable {
        let userId: Int
        let userPresenceType: Int?
        let lastOnline: Date?
        let placeId: Int?
        let gameId: Int?
        let lastLocation: String?
    }
    let userPresences: [Item]
}

// MARK: - Dates

enum RobloxDate {
    static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let basic: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func parse(_ string: String) -> Date? {
        if let date = fractional.date(from: string) ?? basic.date(from: string) {
            return date
        }
        // Roblox sends a variable number of fractional digits, including a
        // single digit such as ".9Z", which the stock ISO parser rejects.
        if let normalized = millisecondString(from: string),
           let date = fractional.date(from: normalized) ?? basic.date(from: normalized) {
            return date
        }
        if let stripped = stringWithoutFraction(string),
           let date = basic.date(from: stripped) {
            return date
        }
        return nil
    }

    private static func timezoneIndex(in string: String, after start: String.Index) -> String.Index? {
        string[start...].firstIndex(where: { $0 == "Z" || $0 == "+" || $0 == "-" })
    }

    private static func millisecondString(from string: String) -> String? {
        guard let dot = string.firstIndex(of: ".") else { return nil }
        let digitsStart = string.index(after: dot)
        guard let timezone = timezoneIndex(in: string, after: digitsStart) else { return nil }
        let digits = string[digitsStart..<timezone].filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        let millis = String(digits.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0)
        return String(string[..<dot]) + "." + millis + String(string[timezone...])
    }

    private static func stringWithoutFraction(_ string: String) -> String? {
        guard let dot = string.firstIndex(of: ".") else { return nil }
        guard let timezone = timezoneIndex(in: string, after: string.index(after: dot)) else { return nil }
        return String(string[..<dot]) + String(string[timezone...])
    }
}
