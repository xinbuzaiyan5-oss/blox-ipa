import Foundation

// MARK: - Errors

enum RobloxAPIError: LocalizedError, Equatable {
    case invalidUsername
    case userNotFound(String)
    case avatarUnavailable(String)
    case friendsUnavailable
    case rateLimited(Int?)
    case offline
    case timedOut
    case server(Int)
    case http(Int, String?)
    case decoding(String)
    case cancelled
    case empty

    var errorDescription: String? {
        switch self {
        case .invalidUsername:
            return "That doesn't look like a Roblox username. Use 3–20 letters, numbers, or underscores."
        case .userNotFound(let name):
            return "No Roblox user named @\(name) was found."
        case .avatarUnavailable:
            return "Roblox didn't return an avatar for this profile. The profile can still be shown without it."
        case .friendsUnavailable:
            return "Roblox doesn't publish this player's friend list without a signed-in session. Their profile, avatar, and outfits are still available. Add friends by username, or set a proxy in Settings."
        case .rateLimited(let seconds):
            if let seconds {
                return "Roblox is receiving too many requests. Try again in \(max(1, seconds)) seconds."
            }
            return "Roblox is receiving too many requests. Try again in a minute."
        case .offline:
            return "Couldn't reach Roblox. Check your internet connection and try again."
        case .timedOut:
            return "Roblox took too long to answer. Try again in a moment."
        case .server(let code):
            return "Roblox had a problem (error \(code)). Try again in a minute."
        case .http(let code, let message):
            if let message, !message.isEmpty {
                return message
            }
            return "Roblox returned an error (HTTP \(code))."
        case .decoding:
            return "Roblox sent data this app couldn't read. Try again."
        case .cancelled:
            return "The request was cancelled."
        case .empty:
            return "Roblox didn't send anything to show."
        }
    }

    var isConnectivityError: Bool {
        switch self {
        case .offline, .timedOut, .cancelled:
            return true
        default:
            return false
        }
    }
}

// MARK: - Service

actor RobloxAPI {
    static let shared = RobloxAPI()

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private let usersBase = "https://users.roblox.com"
    private let avatarBase = "https://avatar.roblox.com"
    private let thumbnailsBase = "https://thumbnails.roblox.com"
    private let friendsBase = "https://friends.roblox.com"
    private let groupsBase = "https://groups.roblox.com"
    private let gamesBase = "https://games.roblox.com"
    private let catalogBase = "https://catalog.roblox.com"
    private let exploreBase = "https://apis.roblox.com"

    private var usernameCache: [String: RobloxUserSummary] = [:]
    private var userIDCache: [Int: RobloxUserSummary] = [:]
    private var profileCache: [Int: (profile: RobloxProfile, date: Date)] = [:]
    private var avatarCache: [Int: (avatar: AvatarConfiguration, date: Date)] = [:]
    private var exploreCache: (sections: [HomeSection], date: Date)?
    private var csrfTokens: [String: String] = [:]

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 25
        configuration.timeoutIntervalForResource = 50
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.waitsForConnectivity = true
        configuration.httpShouldSetCookies = true
        configuration.httpCookieStorage = .shared
        configuration.httpCookieAcceptPolicy = .always
        configuration.httpAdditionalHeaders = [
            "User-Agent": "RobloxMobile/2.750.2040 (iPhone17,1; iOS 18.0; Scale/3.00)",
            "Accept": "application/json",
            "Accept-Language": "en-US,en;q=0.9",
            "RBX-Client-Version": "2.750.2040"
        ]
        session = URLSession(configuration: configuration)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            guard let date = RobloxDate.parse(string) else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Invalid Roblox date: \(string)"
                )
            }
            return date
        }
        self.decoder = decoder

        let encoder = JSONEncoder()
        self.encoder = encoder
    }

    // MARK: - Connectivity

    /// Confirms Roblox's public APIs are reachable before a multi-step import.
    func verifyReachable() async throws {
        _ = try await request(try makeURL(usersBase, "/v1/users/1")) as UserDetailsDTO
    }

    // MARK: - Username resolution

    func resolveUsername(_ raw: String) async throws -> RobloxUserSummary {
        let cleaned = try Self.sanitizeUsername(raw)
        if let cached = usernameCache[cleaned.lowercased()] {
            return cached
        }
        if let id = Int(cleaned) {
            let summary = try await userSummary(id: id)
            usernameCache[summary.name.lowercased()] = summary
            userIDCache[summary.id] = summary
            return summary
        }

        do {
            let body = try encoder.encode(
                UsernameLookupRequest(usernames: [cleaned], excludeBannedUsers: false)
            )
            let response: UsernameLookupResponse = try await request(
                try makeURL(usersBase, "/v1/usernames/users"),
                method: "POST",
                body: body,
                headers: ["Content-Type": "application/json"]
            )
            if let user = response.data.first(where: {
                $0.name.caseInsensitiveCompare(cleaned) == .orderedSame
            }) ?? response.data.first {
                let summary = RobloxUserSummary(
                    id: user.id,
                    name: user.name,
                    displayName: user.displayName,
                    hasVerifiedBadge: user.hasVerifiedBadge ?? false
                )
                cache(summary)
                return summary
            }
        } catch let error as RobloxAPIError {
            switch error {
            case .offline, .timedOut, .cancelled, .rateLimited, .server:
                throw error
            default:
                break
            }
        } catch {
            throw RobloxAPIError.http(0, error.localizedDescription)
        }

        // The username endpoint occasionally returns an empty list for valid
        // legacy names. Search is a useful, public fallback.
        do {
            let search: UsersSearchResponse = try await request(
                try makeURL(usersBase, "/v1/users/search", query: [
                    URLQueryItem(name: "keyword", value: cleaned),
                    URLQueryItem(name: "limit", value: "20")
                ])
            )
            if let exact = search.data.first(where: {
                $0.name.caseInsensitiveCompare(cleaned) == .orderedSame
            }) {
                let summary = RobloxUserSummary(
                    id: exact.id,
                    name: exact.name,
                    displayName: exact.displayName,
                    hasVerifiedBadge: exact.hasVerifiedBadge ?? false
                )
                cache(summary)
                return summary
            }
        } catch let error as RobloxAPIError {
            if error.isConnectivityError { throw error }
        } catch {
            // Fall through to the not-found error below.
        }

        throw RobloxAPIError.userNotFound(cleaned)
    }

    static func sanitizeUsername(_ raw: String) throws -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw RobloxAPIError.invalidUsername }

        // Accept a pasted profile link.
        if let components = URLComponents(string: text) {
            if let username = components.queryItems?
                .first(where: { $0.name.lowercased() == "username" })?
                .value,
               !username.isEmpty {
                text = username
            } else if components.path.contains("/users/") {
                let pieces = components.path.split(separator: "/")
                if let usersIndex = pieces.firstIndex(of: "users"),
                   usersIndex + 1 < pieces.count {
                    text = String(pieces[usersIndex + 1])
                }
            }
        }

        if text.hasPrefix("@") {
            text.removeFirst()
        }
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: " \t\r\n.,;:'\""))

        // Numeric ids are accepted by the import screen for convenience.
        if text.allSatisfy({ $0.isNumber }) {
            guard let id = Int(text), id > 0 else { throw RobloxAPIError.invalidUsername }
            return String(id)
        }

        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        guard text.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw RobloxAPIError.invalidUsername
        }
        guard (3...20).contains(text.count) else {
            throw RobloxAPIError.invalidUsername
        }
        return text
    }

    private func cache(_ summary: RobloxUserSummary) {
        usernameCache[summary.name.lowercased()] = summary
        userIDCache[summary.id] = summary
    }

    // MARK: - Users

    func userSummary(id: Int) async throws -> RobloxUserSummary {
        if let cached = userIDCache[id] {
            return cached
        }
        let dto = try await userDetails(id: id)
        let summary = RobloxUserSummary(
            id: dto.id,
            name: dto.name,
            displayName: dto.displayName,
            hasVerifiedBadge: dto.hasVerifiedBadge ?? false
        )
        cache(summary)
        return summary
    }

    func userDetails(id: Int) async throws -> UserDetailsDTO {
        try await request(try makeURL(usersBase, "/v1/users/\(id)"))
    }

    func searchUsers(_ query: String) async throws -> [RobloxUserSummary] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return [] }
        let response: UsersSearchResponse = try await request(
            try makeURL(usersBase, "/v1/users/search", query: [
                URLQueryItem(name: "keyword", value: term),
                URLQueryItem(name: "limit", value: "20")
            ])
        )
        let results = response.data.map {
            RobloxUserSummary(
                id: $0.id,
                name: $0.name,
                displayName: $0.displayName,
                hasVerifiedBadge: $0.hasVerifiedBadge ?? false
            )
        }
        for result in results {
            cache(result)
        }
        return results
    }

    // MARK: - Profiles

    func profile(id: Int, forceRefresh: Bool = false) async throws -> RobloxProfile {
        if !forceRefresh,
           let cached = profileCache[id],
           Date().timeIntervalSince(cached.date) < 180 {
            return cached.profile
        }

        async let detailsTask = self.userDetails(id: id)
        async let friendCountTask = self.optionalCount(
            base: friendsBase,
            path: "/v1/users/\(id)/friends/count"
        )
        async let followerCountTask = self.optionalCount(
            base: friendsBase,
            path: "/v1/users/\(id)/followers/count"
        )
        async let followingCountTask = self.optionalCount(
            base: friendsBase,
            path: "/v1/users/\(id)/followings/count"
        )
        async let avatarTask = self.optionalAvatar(for: id)
        async let outfitsTask = self.optionalOutfits(for: id)
        async let groupsTask = self.optionalGroups(for: id)
        async let gamesTask = self.optionalGames(for: id)
        async let favoritesTask = self.optionalFavoriteGames(for: id)
        async let thumbnailsTask = self.optionalThumbnails(for: id)

        let details = try await detailsTask
        let friendCount = await friendCountTask
        let followerCount = await followerCountTask
        let followingCount = await followingCountTask
        let avatar = await avatarTask
        let outfits = await outfitsTask
        let groups = await groupsTask
        let games = await gamesTask
        let favorites = await favoritesTask
        let thumbnails = await thumbnailsTask

        let profile = RobloxProfile(
            id: details.id,
            username: details.name,
            displayName: details.displayName,
            description: details.description ?? "",
            created: details.created,
            hasVerifiedBadge: details.hasVerifiedBadge ?? false,
            isBanned: details.isBanned ?? false,
            friendCount: friendCount,
            followerCount: followerCount,
            followingCount: followingCount,
            avatar: avatar,
            outfits: outfits,
            groups: groups,
            games: games,
            favoriteGames: favorites,
            headshotURL: thumbnails?.headshot,
            fullBodyURL: thumbnails?.fullBody,
            lastUpdated: Date(),
            isImported: false,
            importedAt: nil
        )
        profileCache[id] = (profile, Date())
        cache(RobloxUserSummary(
            id: profile.id,
            name: profile.username,
            displayName: profile.displayName,
            hasVerifiedBadge: profile.hasVerifiedBadge
        ))
        return profile
    }

    private func count(base: String, path: String) async throws -> Int {
        let dto: CountDTO = try await request(try makeURL(base, path))
        return dto.count
    }

    private func optionalCount(base: String, path: String) async -> Int {
        (try? await count(base: base, path: path)) ?? 0
    }

    private func optionalAvatar(for userID: Int) async -> AvatarConfiguration? {
        try? await avatarConfiguration(for: userID)
    }

    private func optionalOutfits(for userID: Int) async -> [RobloxOutfit] {
        (try? await outfits(for: userID)) ?? []
    }

    private func optionalGroups(for userID: Int) async -> [RobloxGroup] {
        (try? await groups(for: userID)) ?? []
    }

    private func optionalGames(for userID: Int) async -> [RobloxGame] {
        (try? await userGames(for: userID)) ?? []
    }

    private func optionalFavoriteGames(for userID: Int) async -> [RobloxGame] {
        (try? await favoriteGames(for: userID)) ?? []
    }

    private func optionalThumbnails(for userID: Int) async -> (headshot: URL?, fullBody: URL?)? {
        try? await userThumbnails(for: userID)
    }

    // MARK: - Avatars

    func avatarConfiguration(for userID: Int, forceRefresh: Bool = false) async throws -> AvatarConfiguration {
        if !forceRefresh,
           let cached = avatarCache[userID],
           Date().timeIntervalSince(cached.date) < 300 {
            return cached.avatar
        }

        if forceRefresh {
            avatarCache.removeValue(forKey: userID)
        }

        var lastError: Error?
        for path in [
            "/v2/avatar/users/\(userID)/avatar",
            "/v1/users/\(userID)/avatar"
        ] {
            do {
                let dto: AvatarDTO = try await request(try makeURL(avatarBase, path))
                var configuration = try Self.avatarConfiguration(from: dto, userID: userID)
                configuration.assets = await attachAssetThumbnails(to: configuration.assets)
                avatarCache[userID] = (configuration, Date())
                return configuration
            } catch {
                lastError = error
            }
        }
        if let error = lastError as? RobloxAPIError {
            throw error
        }
        throw RobloxAPIError.avatarUnavailable("user \(userID)")
    }

    private static func avatarConfiguration(from dto: AvatarDTO, userID: Int) throws -> AvatarConfiguration {
        let colors: AvatarBodyColors
        if let body = dto.bodyColor3s {
            colors = AvatarBodyColors(
                head: body.headColor3 ?? AvatarBodyColors.standard.head,
                torso: body.torsoColor3 ?? AvatarBodyColors.standard.torso,
                rightArm: body.rightArmColor3 ?? AvatarBodyColors.standard.rightArm,
                leftArm: body.leftArmColor3 ?? AvatarBodyColors.standard.leftArm,
                rightLeg: body.rightLegColor3 ?? AvatarBodyColors.standard.rightLeg,
                leftLeg: body.leftLegColor3 ?? AvatarBodyColors.standard.leftLeg
            )
        } else if let ids = dto.bodyColors {
            colors = AvatarBodyColors.from(
                headID: ids.headColorId,
                torsoID: ids.torsoColorId,
                rightArmID: ids.rightArmColorId,
                leftArmID: ids.leftArmColorId,
                rightLegID: ids.rightLegColorId,
                leftLegID: ids.leftLegColorId
            )
        } else {
            colors = .standard
        }

        let assets = (dto.assets ?? []).map(Self.avatarAsset)
        let emotes = (dto.emotes ?? []).map(Self.emoteAsset)
        return AvatarConfiguration(
            playerAvatarType: dto.playerAvatarType ?? "R15",
            scales: dto.scales?.model ?? .standard,
            bodyColors: colors,
            assets: assets,
            emotes: emotes
        )
    }

    private static func emoteAsset(_ dto: AvatarEmoteDTO) -> AvatarAsset {
        AvatarAsset(
            id: dto.id,
            name: dto.name,
            assetTypeID: 61,
            assetTypeName: "Emote",
            currentVersionID: nil,
            thumbnailURL: nil
        )
    }

    private static func avatarAsset(_ dto: AvatarAssetDTO) -> AvatarAsset {
        AvatarAsset(
            id: dto.id,
            name: dto.name,
            assetTypeID: dto.assetType?.id ?? 0,
            assetTypeName: dto.assetType?.name ?? "Item",
            currentVersionID: dto.currentVersionId,
            thumbnailURL: nil
        )
    }

    private func attachAssetThumbnails(to assets: [AvatarAsset]) async -> [AvatarAsset] {
        guard !assets.isEmpty else { return assets }
        guard let thumbnails = try? await assetThumbnails(ids: assets.map(\.id)) else {
            return assets
        }
        return assets.map { asset in
            var copy = asset
            copy.thumbnailURL = thumbnails[asset.id]
            return copy
        }
    }

    func outfits(for userID: Int) async throws -> [RobloxOutfit] {
        let list: OutfitListDTO = try await request(
            try makeURL(avatarBase, "/v1/users/\(userID)/outfits")
        )
        let summaries = Array(list.data.prefix(20))
        guard !summaries.isEmpty else { return [] }
        let thumbnails = try? await outfitThumbnails(ids: summaries.map(\.id))

        var results: [RobloxOutfit] = []
        for (index, summary) in summaries.enumerated() {
            var avatar: AvatarConfiguration?
            if index < 8 {
                avatar = try? await outfitDetails(id: summary.id)
            }
            results.append(
                RobloxOutfit(
                    id: summary.id,
                    name: summary.name,
                    avatar: avatar,
                    thumbnailURL: thumbnails?[summary.id],
                    isEditable: summary.isEditable ?? false
                )
            )
        }
        return results
    }

    func outfitDetails(id: Int) async throws -> AvatarConfiguration {
        let dto: OutfitDetailsDTO = try await request(
            try makeURL(avatarBase, "/v1/outfits/\(id)/details")
        )
        let colors: AvatarBodyColors
        if let ids = dto.bodyColors {
            colors = AvatarBodyColors.from(
                headID: ids.headColorId,
                torsoID: ids.torsoColorId,
                rightArmID: ids.rightArmColorId,
                leftArmID: ids.leftArmColorId,
                rightLegID: ids.rightLegColorId,
                leftLegID: ids.leftLegColorId
            )
        } else {
            colors = .standard
        }
        let assets = (dto.assets ?? []).map(Self.avatarAsset)
        return AvatarConfiguration(
            playerAvatarType: dto.playerAvatarType ?? "R15",
            scales: dto.scale?.model ?? .standard,
            bodyColors: colors,
            assets: assets,
            emotes: []
        )
    }

    // MARK: - Thumbnails

    func userThumbnails(for userID: Int) async throws -> (headshot: URL?, fullBody: URL?) {
        let fullBody = try await pollUserThumbnail(
            path: "/v1/users/avatar",
            userID: userID,
            size: "720x720"
        )
        let headshot = try await pollUserThumbnail(
            path: "/v1/users/avatar-headshot",
            userID: userID,
            size: "420x420"
        )
        return (headshot: headshot, fullBody: fullBody)
    }

    private func pollUserThumbnail(path: String, userID: Int, size: String) async throws -> URL? {
        for attempt in 0..<4 {
            let response: ThumbnailDTO = try await request(
                try makeURL(thumbnailsBase, path, query: [
                    URLQueryItem(name: "userIds", value: String(userID)),
                    URLQueryItem(name: "size", value: size),
                    URLQueryItem(name: "format", value: "Png"),
                    URLQueryItem(name: "isCircular", value: "false")
                ])
            )
            if let url = Self.imageURL(from: response.data.first) {
                return url
            }
            let state = response.data.first?.state.lowercased() ?? ""
            guard state == "pending" || state == "inprogress", attempt < 3 else { break }
            try await Task.sleep(nanoseconds: UInt64(400 + attempt * 350) * 1_000_000)
        }
        return nil
    }

    func avatarThumbnails(ids: [Int], size: String = "420x420") async throws -> [Int: URL] {
        guard !ids.isEmpty else { return [:] }
        let response: ThumbnailDTO = try await request(
            try makeURL(thumbnailsBase, "/v1/users/avatar", query: [
                URLQueryItem(name: "userIds", value: ids.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "size", value: size),
                URLQueryItem(name: "format", value: "Png"),
                URLQueryItem(name: "isCircular", value: "false")
            ])
        )
        return Self.imageMap(response)
    }

    func headshotThumbnails(ids: [Int]) async throws -> [Int: URL] {
        guard !ids.isEmpty else { return [:] }
        let response: ThumbnailDTO = try await request(
            try makeURL(thumbnailsBase, "/v1/users/avatar-headshot", query: [
                URLQueryItem(name: "userIds", value: ids.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "size", value: "420x420"),
                URLQueryItem(name: "format", value: "Png"),
                URLQueryItem(name: "isCircular", value: "false")
            ])
        )
        return Self.imageMap(response)
    }

    func assetThumbnails(ids: [Int]) async throws -> [Int: URL] {
        guard !ids.isEmpty else { return [:] }
        let response: ThumbnailDTO = try await request(
            try makeURL(thumbnailsBase, "/v1/assets", query: [
                URLQueryItem(name: "assetIds", value: ids.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "size", value: "420x420"),
                URLQueryItem(name: "format", value: "Png")
            ])
        )
        return Self.imageMap(response)
    }

    func outfitThumbnails(ids: [Int]) async throws -> [Int: URL] {
        guard !ids.isEmpty else { return [:] }
        let response: OutfitThumbnailDTO = try await request(
            try makeURL(thumbnailsBase, "/v1/users/outfits", query: [
                URLQueryItem(name: "userOutfitIds", value: ids.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "size", value: "420x420"),
                URLQueryItem(name: "format", value: "Png")
            ])
        )
        var result: [Int: URL] = [:]
        for item in response.data {
            if item.state == "Completed",
               let value = item.imageUrl,
               let url = URL(string: value) {
                result[item.targetId] = url
            }
        }
        return result
    }

    private static func imageURL(from item: ThumbnailDTO.Item?) -> URL? {
        guard let item else { return nil }
        guard item.state == "Completed", let value = item.imageUrl else { return nil }
        return URL(string: value)
    }

    private static func imageMap(_ response: ThumbnailDTO) -> [Int: URL] {
        var result: [Int: URL] = [:]
        for item in response.data {
            if item.state == "Completed",
               let value = item.imageUrl,
               let url = URL(string: value) {
                result[item.targetId] = url
            }
        }
        return result
    }

    func groupIcons(ids: [Int]) async throws -> [Int: URL] {
        guard !ids.isEmpty else { return [:] }
        let response: ThumbnailDTO = try await request(
            try makeURL(thumbnailsBase, "/v1/groups/icons", query: [
                URLQueryItem(name: "groupIds", value: ids.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "size", value: "150x150"),
                URLQueryItem(name: "format", value: "Png")
            ])
        )
        return Self.imageMap(response)
    }

    // MARK: - Groups

    func groups(for userID: Int) async throws -> [RobloxGroup] {
        let response: UserGroupsDTO = try await request(
            try makeURL(groupsBase, "/v2/users/\(userID)/groups/roles")
        )
        let ids = response.data.map { $0.group.id }
        let icons = (try? await groupIcons(ids: ids)) ?? [:]
        return response.data.map { item in
            RobloxGroup(
                id: item.group.id,
                name: item.group.name,
                roleName: item.role.name,
                memberCount: item.group.memberCount ?? 0,
                hasVerifiedBadge: item.group.hasVerifiedBadge ?? false,
                iconURL: icons[item.group.id]
            )
        }
    }

    // MARK: - Games

    func userGames(for userID: Int) async throws -> [RobloxGame] {
        let response: GamesResponseDTO = try await request(
            try makeURL(gamesBase, "/v2/users/\(userID)/games", query: [
                URLQueryItem(name: "limit", value: "10")
            ])
        )
        var games = response.data.map(Self.game)
        games = await attachGameImages(to: games)
        return games
    }

    func favoriteGames(for userID: Int) async throws -> [RobloxGame] {
        let response: FavoriteGamesResponseDTO = try await request(
            try makeURL(gamesBase, "/v2/users/\(userID)/favorite/games", query: [
                URLQueryItem(name: "limit", value: "10")
            ])
        )
        var games = response.data.map { dto in
            RobloxGame(
                id: dto.id,
                name: dto.name,
                description: dto.description ?? "",
                creatorName: dto.creator?.name ?? "",
                creatorID: dto.creator?.id,
                creatorType: dto.creator?.type,
                playerCount: 0,
                totalUpVotes: 0,
                totalDownVotes: 0,
                visits: dto.placeVisits ?? 0,
                favoriteCount: 0,
                rootPlaceID: dto.rootPlace?.id,
                genre: nil,
                iconURL: nil,
                thumbURL: nil,
                isSponsored: false,
                maturity: nil
            )
        }
        games = await attachGameImages(to: games)
        return games
    }

    private static func game(_ dto: GameDTO) -> RobloxGame {
        RobloxGame(
            id: dto.id,
            name: dto.name,
            description: dto.description ?? "",
            creatorName: dto.creator?.name ?? "",
            creatorID: dto.creator?.id,
            creatorType: dto.creator?.type,
            playerCount: dto.playing ?? 0,
            totalUpVotes: 0,
            totalDownVotes: 0,
            visits: dto.placeVisits ?? 0,
            favoriteCount: dto.favoritedCount ?? 0,
            rootPlaceID: dto.rootPlaceId,
            genre: dto.genre,
            iconURL: nil,
            thumbURL: nil,
            isSponsored: false,
            maturity: nil
        )
    }

    private func attachGameImages(to games: [RobloxGame]) async -> [RobloxGame] {
        guard !games.isEmpty else { return games }
        let ids = games.map(\.id)
        let icons = (try? await gameIcons(ids: ids)) ?? [:]
        let thumbs = (try? await gameThumbnails(ids: ids)) ?? [:]
        return games.map { game in
            var copy = game
            copy.iconURL = icons[game.id]
            copy.thumbURL = thumbs[game.id]
            return copy
        }
    }

    func gameIcons(ids: [Int]) async throws -> [Int: URL] {
        guard !ids.isEmpty else { return [:] }
        let response: ThumbnailDTO = try await request(
            try makeURL(thumbnailsBase, "/v1/games/icons", query: [
                URLQueryItem(name: "universeIds", value: ids.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "size", value: "512x512"),
                URLQueryItem(name: "format", value: "Png")
            ])
        )
        return Self.imageMap(response)
    }

    func gameThumbnails(ids: [Int]) async throws -> [Int: URL] {
        guard !ids.isEmpty else { return [:] }
        let response: GameThumbnailsDTO = try await request(
            try makeURL(thumbnailsBase, "/v1/games/multiget/thumbnails", query: [
                URLQueryItem(name: "universeIds", value: ids.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "size", value: "768x432"),
                URLQueryItem(name: "format", value: "Png"),
                URLQueryItem(name: "countPerUniverse", value: "1")
            ])
        )
        var result: [Int: URL] = [:]
        for item in response.data {
            if let thumb = item.thumbnails?.first,
               let value = thumb.imageUrl,
               let url = URL(string: value) {
                result[item.universeId] = url
            }
        }
        return result
    }

    func gameDetails(universeID: Int) async throws -> RobloxGame {
        let response: GamesResponseDTO = try await request(
            try makeURL(gamesBase, "/v1/games", query: [
                URLQueryItem(name: "universeIds", value: String(universeID))
            ])
        )
        guard let dto = response.data.first else {
            throw RobloxAPIError.http(404, "That experience could not be loaded.")
        }
        var game = Self.game(dto)
        let icons = try? await gameIcons(ids: [universeID])
        let thumbs = try? await gameThumbnails(ids: [universeID])
        game.iconURL = icons?[universeID]
        game.thumbURL = thumbs?[universeID]
        return game
    }

    // MARK: - Explore / home

    func homeSections(forceRefresh: Bool = false) async throws -> [HomeSection] {
        if !forceRefresh,
           let cached = exploreCache,
           Date().timeIntervalSince(cached.date) < 300 {
            return cached.sections
        }
        let response: ExploreResponseDTO = try await request(
            try makeURL(exploreBase, "/explore-api/v1/get-sorts", query: [
                URLQueryItem(name: "sessionId", value: UUID().uuidString),
                URLQueryItem(name: "device", value: "phone"),
                URLQueryItem(name: "country", value: "US")
            ])
        )

        var sections: [HomeSection] = []
        var allGames: [RobloxGame] = []
        for sort in response.sorts {
            guard let games = sort.games, !games.isEmpty else { continue }
            let mapped = games.map(Self.exploreGame)
            allGames.append(contentsOf: mapped)
            sections.append(
                HomeSection(
                    id: sort.sortId ?? UUID().uuidString,
                    title: sort.sortDisplayName ?? "For you",
                    subtitle: sort.topicLayoutData?.infoText ?? sort.subtitle,
                    games: mapped
                )
            )
        }
        guard !sections.isEmpty else { throw RobloxAPIError.empty }

        let ids = Array(Set(allGames.map(\.id)))
        let icons = (try? await gameIcons(ids: ids)) ?? [:]
        let thumbs = (try? await gameThumbnails(ids: ids)) ?? [:]
        sections = sections.map { section in
            var copy = section
            copy.games = section.games.map { game in
                var item = game
                item.iconURL = icons[game.id]
                item.thumbURL = thumbs[game.id]
                return item
            }
            return copy
        }
        exploreCache = (sections, Date())
        return sections
    }

    private static func exploreGame(_ dto: ExploreGameDTO) -> RobloxGame {
        RobloxGame(
            id: dto.universeId,
            name: dto.name,
            description: "",
            creatorName: "",
            creatorID: nil,
            creatorType: nil,
            playerCount: dto.playerCount ?? 0,
            totalUpVotes: dto.totalUpVotes ?? 0,
            totalDownVotes: dto.totalDownVotes ?? 0,
            visits: 0,
            favoriteCount: 0,
            rootPlaceID: dto.rootPlaceId,
            genre: dto.genreL1,
            iconURL: nil,
            thumbURL: nil,
            isSponsored: dto.isSponsored ?? false,
            maturity: dto.ageRecommendationDisplayName ?? dto.contentMaturity
        )
    }

    func searchGames(_ query: String) async throws -> [RobloxGame] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return [] }
        let response: OmniSearchDTO = try await request(
            try makeURL(exploreBase, "/search-api/omni-search", query: [
                URLQueryItem(name: "searchQuery", value: term),
                URLQueryItem(name: "pageToken", value: ""),
                URLQueryItem(name: "sessionId", value: UUID().uuidString)
            ])
        )
        let contents = response.searchResults
            .filter { $0.contentGroupType == "Game" }
            .flatMap { $0.contents ?? [] }
        var games = contents.compactMap { item -> RobloxGame? in
            guard let id = item.universeId, let name = item.name else { return nil }
            return RobloxGame(
                id: id,
                name: name,
                description: item.description ?? "",
                creatorName: item.creatorName ?? "",
                creatorID: item.creatorId,
                creatorType: nil,
                playerCount: item.playerCount ?? 0,
                totalUpVotes: item.totalUpVotes ?? 0,
                totalDownVotes: item.totalDownVotes ?? 0,
                visits: 0,
                favoriteCount: 0,
                rootPlaceID: item.rootPlaceId,
                genre: nil,
                iconURL: nil,
                thumbURL: nil,
                isSponsored: false,
                maturity: item.ageRecommendationDisplayName ?? item.contentMaturity
            )
        }
        games = await attachGameImages(to: games)
        return games
    }

    // MARK: - Friends

    struct FriendResult {
        let summary: RobloxUserSummary
        let isOnline: Bool?
        let status: String
    }

    func friends(userID: Int, proxyURL: String) async throws -> [FriendResult] {
        do {
            return try await directFriends(userID: userID, base: friendsBase)
        } catch let error as RobloxAPIError {
            switch error {
            case .offline, .timedOut, .rateLimited:
                throw error
            default:
                break
            }
        }

        do {
            let found = try await findFriends(userID: userID, base: friendsBase)
            if !found.isEmpty {
                return found
            }
        } catch let error as RobloxAPIError {
            if error.isConnectivityError { throw error }
        } catch {
            // Try the proxy below.
        }

        let trimmed = proxyURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            // Preferred proxy contract: GET {proxy}?userId=<id>, returning
            // { "data": [...] }, an array of friend objects, or an array of IDs.
            if let result = try? await proxyFriends(userID: userID, proxy: trimmed),
               !result.isEmpty {
                return result
            }
            // Also support a proxy that mirrors the public endpoint path.
            if let base = URL(string: trimmed)?.absoluteString,
               let result = try? await directFriends(userID: userID, base: base),
               !result.isEmpty {
                return result
            }
        }

        throw RobloxAPIError.friendsUnavailable
    }

    private struct ProxyFriendsDTO: Decodable {
        let users: [FriendUserDTO]
        let ids: [Int]

        private struct IDListDTO: Decodable {
            let data: [Int]
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let users = try? container.decode([FriendUserDTO].self) {
                self.users = users
                self.ids = []
            } else if let ids = try? container.decode([Int].self) {
                self.users = []
                self.ids = ids
            } else if let wrapped = try? container.decode(FriendsResponseDTO.self) {
                self.users = wrapped.data
                self.ids = []
            } else {
                let wrapped = try container.decode(IDListDTO.self)
                self.users = []
                self.ids = wrapped.data
            }
        }
    }

    private func proxyFriends(userID: Int, proxy: String) async throws -> [FriendResult] {
        guard var components = URLComponents(string: proxy) else {
            throw RobloxAPIError.friendsUnavailable
        }
        var query = components.queryItems ?? []
        if !query.contains(where: { $0.name.lowercased() == "userid" }) {
            query.append(URLQueryItem(name: "userId", value: String(userID)))
        }
        components.queryItems = query
        guard let url = components.url else {
            throw RobloxAPIError.friendsUnavailable
        }
        let dto: ProxyFriendsDTO = try await request(url)
        if !dto.users.isEmpty {
            return dto.users.map { user in
                FriendResult(
                    summary: RobloxUserSummary(
                        id: user.id,
                        name: user.name,
                        displayName: user.displayName,
                        hasVerifiedBadge: user.hasVerifiedBadge ?? false
                    ),
                    isOnline: user.isOnline,
                    status: Self.friendStatus(isOnline: user.isOnline, presenceType: user.presenceType)
                )
            }
        }
        return await resolveFriendIDs(dto.ids)
    }

    private func resolveFriendIDs(_ ids: [Int]) async -> [FriendResult] {
        var results: [FriendResult] = []
        for id in ids {
            if let summary = try? await userSummary(id: id) {
                results.append(
                    FriendResult(summary: summary, isOnline: nil, status: "Friend")
                )
            }
        }
        return results
    }

    private func directFriends(userID: Int, base: String) async throws -> [FriendResult] {
        let root = base.hasSuffix("/") ? String(base.dropLast()) : base
        let response: FriendsResponseDTO = try await request(
            try makeURL(root, "/v1/users/\(userID)/friends", query: [
                URLQueryItem(name: "userSort", value: "0")
            ])
        )
        return response.data.map { user in
            FriendResult(
                summary: RobloxUserSummary(
                    id: user.id,
                    name: user.name,
                    displayName: user.displayName,
                    hasVerifiedBadge: user.hasVerifiedBadge ?? false
                ),
                isOnline: user.isOnline,
                status: Self.friendStatus(isOnline: user.isOnline, presenceType: user.presenceType)
            )
        }
    }

    private func findFriends(userID: Int, base: String) async throws -> [FriendResult] {
        let response: FriendsFindDTO = try await request(
            try makeURL(base, "/v1/users/\(userID)/friends/find", query: [
                URLQueryItem(name: "limit", value: "100"),
                URLQueryItem(name: "findFriendsType", value: "0")
            ])
        )
        let ids = (response.PageItems ?? []).map(\.id)
        guard !ids.isEmpty else { return [] }
        return await resolveFriendIDs(ids)
    }

    private static func friendStatus(isOnline: Bool?, presenceType: Int?) -> String {
        if isOnline == true { return "Online" }
        switch presenceType {
        case 1: return "Online"
        case 2: return "In an experience"
        case 3: return "In Studio"
        default: return "Offline"
        }
    }

    // MARK: - Search / catalog

    func searchCatalog(
        query: String,
        category: InventoryCategory?,
        sort: CatalogSort
    ) async throws -> [CatalogItem] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var items: [URLQueryItem] = [
            URLQueryItem(name: "Limit", value: "30"),
            URLQueryItem(name: "SortType", value: String(sort.rawValue))
        ]
        if !keyword.isEmpty {
            items.append(URLQueryItem(name: "Keyword", value: keyword))
        }
        if let category {
            switch category {
            case .clothing:
                items.append(URLQueryItem(name: "Category", value: "3"))
            case .accessories:
                items.append(URLQueryItem(name: "Category", value: "11"))
            case .avatars:
                items.append(URLQueryItem(name: "Category", value: "4"))
            case .animations:
                items.append(URLQueryItem(name: "Category", value: "12"))
            case .backgrounds:
                break
            }
        }
        // v2 requires a keyword. The v1 browse endpoint still supports
        // category-only requests and is what the Marketplace landing page uses.
        let path = keyword.isEmpty ? "/v1/search/items/details" : "/v2/search/items/details"
        let response: CatalogSearchDTO = try await request(
            try makeURL(catalogBase, path, query: items)
        )
        var result = response.data.map(Self.catalogItem)
        let thumbs = (try? await assetThumbnails(ids: result.map(\.id))) ?? [:]
        result = result.map { item in
            var copy = item
            copy.thumbnailURL = thumbs[item.id]
            return copy
        }
        return result
    }

    func catalogDetails(id: Int) async throws -> CatalogItem {
        if let item = try? await catalogDetails(id: id, itemType: "Asset") {
            return item
        }
        return try await catalogDetails(id: id, itemType: "Bundle")
    }

    private func catalogDetails(id: Int, itemType: String) async throws -> CatalogItem {
        struct Body: Encodable {
            struct Item: Encodable {
                let itemType: String
                let id: Int
            }
            let items: [Item]
        }
        let body = try encoder.encode(Body(items: [Body.Item(itemType: itemType, id: id)]))
        let response: CatalogDetailsResponseDTO = try await request(
            try makeURL(catalogBase, "/v1/catalog/items/details"),
            method: "POST",
            body: body,
            headers: ["Content-Type": "application/json"],
            allowCSRFRetry: true
        )
        guard let dto = response.data.first else {
            throw RobloxAPIError.http(404, "That item could not be loaded.")
        }
        var item = Self.catalogItem(dto)
        if let thumbs = try? await assetThumbnails(ids: [item.id]) {
            item.thumbnailURL = thumbs[item.id]
        }
        return item
    }

    private static func catalogItem(_ dto: CatalogItemDTO) -> CatalogItem {
        let assetTypeName = Self.assetTypeName(dto.assetType)
        let creatorName = dto.creatorName ?? dto.creator?.name ?? ""
        let creatorType = dto.creatorType ?? dto.creator?.type
        let restrictions = dto.itemRestrictions ?? []
        return CatalogItem(
            id: dto.id,
            name: dto.name,
            description: dto.description ?? "",
            assetTypeID: dto.assetType ?? 0,
            assetTypeName: assetTypeName,
            creatorName: creatorName,
            creatorID: dto.creatorTargetId ?? dto.creator?.id,
            creatorType: creatorType,
            price: dto.price,
            lowestPrice: dto.lowestPrice,
            priceStatus: dto.priceStatus,
            isOffSale: (dto.isOffSale ?? false) || (dto.priceStatus ?? "").lowercased().contains("off sale"),
            isLimited: dto.isLimited ?? restrictions.contains("Limited"),
            isLimitedUnique: dto.isLimitedUnique ?? restrictions.contains("LimitedUnique"),
            favoriteCount: dto.favoriteCount ?? 0,
            thumbnailURL: nil,
            itemType: dto.itemType ?? "Asset",
            bundleItems: (dto.bundledItems ?? []).compactMap(\.id),
            taxonomy: dto.taxonomy?.first?.taxonomyName,
            unitsAvailable: dto.unitsAvailableForConsumption
        )
    }

    static func assetTypeName(_ id: Int?) -> String {
        guard let id else { return "Item" }
        switch id {
        case 2: return "T-Shirt"
        case 8: return "Hat"
        case 11: return "Shirt"
        case 12: return "Pants"
        case 17: return "Head"
        case 18: return "Face"
        case 19: return "Gear"
        case 24: return "Animation"
        case 41: return "Hair"
        case 42: return "Face Accessory"
        case 43: return "Neck Accessory"
        case 44: return "Shoulder Accessory"
        case 45: return "Front Accessory"
        case 46: return "Back Accessory"
        case 47: return "Waist Accessory"
        case 61: return "Emote"
        case 72: return "Animation"
        default: return "Item"
        }
    }

    // MARK: - Networking

    private func makeURL(
        _ base: String,
        _ path: String,
        query: [URLQueryItem] = []
    ) throws -> URL {
        guard var components = URLComponents(string: base + path) else {
            throw RobloxAPIError.http(0, "The request address was invalid.")
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else {
            throw RobloxAPIError.http(0, "The request address was invalid.")
        }
        return url
    }

    private func request<T: Decodable>(
        _ url: URL,
        method: String = "GET",
        body: Data? = nil,
        headers: [String: String] = [:],
        allowCSRFRetry: Bool = false,
        attempt: Int = 0,
        csrfRetried: Bool = false
    ) async throws -> T {
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = method
        urlRequest.httpBody = body
        urlRequest.timeoutInterval = 25
        for (key, value) in headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }
        if allowCSRFRetry, let token = csrfToken(for: url.host) {
            urlRequest.setValue(token, forHTTPHeaderField: "X-CSRF-TOKEN")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost,
                 .cannotFindHost, .dnsLookupFailed:
                throw RobloxAPIError.offline
            case .timedOut:
                throw RobloxAPIError.timedOut
            case .cancelled:
                throw RobloxAPIError.cancelled
            default:
                throw RobloxAPIError.http(0, error.localizedDescription)
            }
        } catch {
            throw RobloxAPIError.http(0, error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw RobloxAPIError.http(0, "Roblox sent an unexpected response.")
        }

        if (200...299).contains(http.statusCode) {
            do {
                return try decoder.decode(T.self, from: data)
            } catch {
                let preview = String(data: data.prefix(240), encoding: .utf8) ?? ""
                throw RobloxAPIError.decoding("\(error.localizedDescription) \(preview)")
            }
        }

        if http.statusCode == 403,
           allowCSRFRetry,
           !csrfRetried,
           let token = http.value(forHTTPHeaderField: "x-csrf-token") {
            saveCSRFToken(token, for: url.host)
            return try await request(
                url,
                method: method,
                body: body,
                headers: headers,
                allowCSRFRetry: allowCSRFRetry,
                attempt: attempt,
                csrfRetried: true
            )
        }

        if http.statusCode == 429, attempt < 2 {
            let seconds = Int(http.value(forHTTPHeaderField: "Retry-After") ?? "") ?? (attempt == 0 ? 2 : 4)
            let capped = min(max(seconds, 1), 8)
            try await Task.sleep(nanoseconds: UInt64(capped) * 1_000_000_000)
            return try await request(
                url,
                method: method,
                body: body,
                headers: headers,
                allowCSRFRetry: allowCSRFRetry,
                attempt: attempt + 1,
                csrfRetried: csrfRetried
            )
        }

        if (500...599).contains(http.statusCode), attempt < 1 {
            try await Task.sleep(nanoseconds: 1_500_000_000)
            return try await request(
                url,
                method: method,
                body: body,
                headers: headers,
                allowCSRFRetry: allowCSRFRetry,
                attempt: attempt + 1,
                csrfRetried: csrfRetried
            )
        }

        switch http.statusCode {
        case 429:
            let seconds = Int(http.value(forHTTPHeaderField: "Retry-After") ?? "")
            throw RobloxAPIError.rateLimited(seconds)
        case 500...599:
            throw RobloxAPIError.server(http.statusCode)
        default:
            throw RobloxAPIError.http(http.statusCode, serverMessage(from: data))
        }
    }

    private func serverMessage(from data: Data) -> String? {
        if let envelope = try? decoder.decode(RobloxErrorEnvelope.self, from: data),
           let message = envelope.errors?.compactMap(\.message).first,
           !message.isEmpty {
            return message
        }
        return String(data: data.prefix(180), encoding: .utf8)
    }

    private func csrfToken(for host: String?) -> String? {
        guard let host else { return nil }
        if let token = csrfTokens[host] { return token }
        // Roblox commonly uses the same token across its API hosts.
        return csrfTokens.values.first
    }

    private func saveCSRFToken(_ token: String, for host: String?) {
        csrfTokens[host ?? "catalog.roblox.com"] = token
    }
}

enum CatalogSort: Int, CaseIterable, Identifiable {
    case relevance = 0
    case favorites = 1
    case recentlyUpdated = 3
    case priceLow = 4
    case priceHigh = 5

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .relevance: return "Relevance"
        case .favorites: return "Most favorited"
        case .recentlyUpdated: return "Recently updated"
        case .priceLow: return "Price: low to high"
        case .priceHigh: return "Price: high to low"
        }
    }
}
