import Combine
import Foundation
import SwiftUI
import UIKit

enum BannerStyle {
    case info
    case success
    case warning
    case error
}

struct Banner: Identifiable, Equatable {
    let id = UUID()
    var message: String
    var style: BannerStyle

    static func == (lhs: Banner, rhs: Banner) -> Bool {
        lhs.id == rhs.id
    }
}

struct AppError: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    var retry: (() -> Void)?
}

enum ImportPhase: Equatable {
    case idle
    case resolving
    case preview(RobloxProfile)
    case importing(String)
    case success(Int)
    case failed(String)
}

@MainActor
final class AppStore: ObservableObject {
    // Persisted data
    @Published var me: LocalUser
    @Published var profiles: [RobloxProfile]
    @Published var importedProfileIDs: Set<Int>
    @Published var friends: [Friend]
    @Published var presets: [OutfitPreset]
    @Published var inventory: [InventoryItem]
    @Published var chats: [ChatThread]
    @Published var notifications: [AppNotification]
    @Published var ledger: [LedgerEntry]
    @Published var trades: [Trade]
    @Published var communities: [Community]
    @Published var favoriteGameIDs: Set<Int>
    @Published var recentGameIDs: [Int]
    @Published var gameCache: [Int: RobloxGame]
    @Published var catalogCache: [Int: CatalogItem]
    @Published var settings: AppSettings
    @Published var searchHistory: [String]

    // UI state
    @Published var banner: Banner?
    @Published var error: AppError?
    @Published var homeSections: [HomeSection] = []
    @Published var homeLoading = false
    @Published var homeError: String?
    @Published var importPhase: ImportPhase = .idle
    @Published var importProgress = ""
    @Published var friendsLoading = false
    @Published var friendsError: String?
    @Published var lastFriendsImportNote: String?
    @Published var marketplaceResults: [CatalogItem] = []
    @Published var marketplaceLoading = false
    @Published var marketplaceError: String?
    @Published var searchResultsUsers: [RobloxUserSummary] = []
    @Published var searchResultsGames: [RobloxGame] = []
    @Published var searchResultsCatalog: [CatalogItem] = []
    @Published var searchLoading = false
    @Published var searchError: String?
    @Published var profileLoadingIDs: Set<Int> = []
    @Published var globalLoading = false
    @Published var globalLoadingText = ""

    private let api = RobloxAPI.shared
    private let persistence = PersistenceStore.shared
    private var bannerTask: Task<Void, Never>?
    private var saveCancellable: AnyCancellable?
    private var didSeed = false

    init() {
        let loaded = PersistenceStore.shared.load()
        let snapshot = loaded.snapshot ?? StoreSnapshot.makeDefault()
        me = snapshot.me
        profiles = snapshot.profiles
        importedProfileIDs = Set(snapshot.importedProfileIDs)
        friends = snapshot.friends
        presets = snapshot.presets
        inventory = snapshot.inventory
        chats = snapshot.chats
        notifications = snapshot.notifications
        ledger = snapshot.ledger
        trades = snapshot.trades
        communities = snapshot.communities
        favoriteGameIDs = Set(snapshot.favoriteGameIDs)
        recentGameIDs = snapshot.recentGameIDs
        gameCache = snapshot.gameCache
        catalogCache = snapshot.catalogCache
        settings = snapshot.settings
        searchHistory = snapshot.searchHistory

        if loaded.snapshot == nil {
            seedWelcomeState()
        }
        if let warning = loaded.warning {
            DispatchQueue.main.async { [weak self] in
                self?.showBanner(warning, style: .warning)
            }
        }

        saveCancellable = objectWillChange
            .debounce(for: .milliseconds(650), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.saveNow()
            }
    }

    // MARK: - Derived data

    var myFriendCount: Int {
        me.useImportedFriendCount ? friends.count : me.customFriendCount
    }

    var friendProfiles: [FriendEntry] {
        friends.compactMap { friend in
            guard let profile = profile(for: friend.profileID) else { return nil }
            return FriendEntry(friend: friend, profile: profile)
        }
    }

    var importedProfiles: [RobloxProfile] {
        profiles
            .filter { importedProfileIDs.contains($0.id) }
            .sorted { ($0.importedAt ?? .distantPast) > ($1.importedAt ?? .distantPast) }
    }

    var favoriteGames: [RobloxGame] {
        favoriteGameIDs.compactMap { gameCache[$0] }
    }

    var recentGames: [RobloxGame] {
        recentGameIDs.compactMap { gameCache[$0] }
    }

    var myProfileGames: [RobloxGame] {
        me.profileGameIDs.compactMap { gameCache[$0] }
    }

    var myAvatarURL: URL? {
        me.avatarImageURL
    }

    var myHeadshotURL: URL? {
        me.headshotURL ?? me.avatarImageURL
    }

    var myDisplayName: String {
        me.displayName.isEmpty ? me.username : me.displayName
    }

    var unreadNotificationCount: Int {
        notifications.filter { !$0.isRead }.count
    }

    var unreadChatCount: Int {
        chats.reduce(0) { $0 + $1.unreadCount }
    }

    func profile(for id: Int) -> RobloxProfile? {
        profiles.first(where: { $0.id == id })
    }

    func friend(for profileID: Int) -> Friend? {
        friends.first(where: { $0.profileID == profileID })
    }

    func isFriend(_ id: Int) -> Bool {
        friends.contains(where: { $0.profileID == id })
    }

    func isImported(_ id: Int) -> Bool {
        importedProfileIDs.contains(id)
    }

    func isOwned(assetID: Int) -> Bool {
        inventory.contains(where: { $0.assetID == assetID })
    }

    func preset(for profileID: Int) -> OutfitPreset? {
        presets
            .filter { $0.sourceProfileID == profileID }
            .sorted { $0.createdAt > $1.createdAt }
            .first
    }

    func isApplied(_ preset: OutfitPreset) -> Bool {
        guard let avatar = me.appearance else { return false }
        if let sourceID = preset.sourceProfileID,
           me.lookSourceUserID == sourceID {
            return true
        }
        guard let presetAvatar = preset.avatar else {
            return me.lookSourceUserID == preset.sourceProfileID
        }
        return avatar.bodyColors == presetAvatar.bodyColors
            && avatar.assets.map(\.id) == presetAvatar.assets.map(\.id)
    }

    func game(for id: Int) -> RobloxGame? {
        gameCache[id]
    }

    // MARK: - Persistence

    private func seedWelcomeState() {
        guard !didSeed else { return }
        didSeed = true
        me.appearance = .standard
        notifications.insert(
            AppNotification(
                id: UUID(),
                title: "Welcome to your local profile",
                body: "Import a Roblox username to view a public profile, add friends, and save their look as a local visual preset. Nothing here changes Roblox.",
                date: Date(),
                isRead: false,
                kind: "welcome"
            ),
            at: 0
        )
    }

    func makeSnapshot() -> StoreSnapshot {
        StoreSnapshot(
            version: 1,
            me: me,
            profiles: profiles,
            importedProfileIDs: Array(importedProfileIDs),
            friends: friends,
            presets: presets,
            inventory: inventory,
            chats: chats,
            notifications: notifications,
            ledger: ledger,
            trades: trades,
            communities: communities,
            favoriteGameIDs: Array(favoriteGameIDs),
            recentGameIDs: recentGameIDs,
            gameCache: gameCache,
            catalogCache: catalogCache,
            settings: settings,
            searchHistory: searchHistory,
            savedAt: Date()
        )
    }

    func saveNow() {
        let snapshot = makeSnapshot()
        DispatchQueue.global(qos: .utility).async {
            try? PersistenceStore.shared.save(snapshot)
        }
    }

    func flush() {
        let snapshot = makeSnapshot()
        try? persistence.save(snapshot)
    }

    func resetAll() {
        let fresh = StoreSnapshot.makeDefault()
        apply(snapshot: fresh)
        didSeed = false
        seedWelcomeState()
        saveNow()
        showBanner("Local data cleared.", style: .success)
    }

    func apply(snapshot: StoreSnapshot) {
        me = snapshot.me
        profiles = snapshot.profiles
        importedProfileIDs = Set(snapshot.importedProfileIDs)
        friends = snapshot.friends
        presets = snapshot.presets
        inventory = snapshot.inventory
        chats = snapshot.chats
        notifications = snapshot.notifications
        ledger = snapshot.ledger
        trades = snapshot.trades
        communities = snapshot.communities
        favoriteGameIDs = Set(snapshot.favoriteGameIDs)
        recentGameIDs = snapshot.recentGameIDs
        gameCache = snapshot.gameCache
        catalogCache = snapshot.catalogCache
        settings = snapshot.settings
        searchHistory = snapshot.searchHistory
    }

    func exportURL() -> URL? {
        do {
            return try persistence.exportURL(for: makeSnapshot())
        } catch {
            showBanner("Couldn't create the export file.", style: .error)
            return nil
        }
    }

    func importSnapshot(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let snapshot = try persistence.decodeSnapshot(from: url)
            apply(snapshot: snapshot)
            saveNow()
            showBanner("Local data imported.", style: .success)
        } catch {
            showBanner("That file isn't a valid Blox backup.", style: .error)
        }
    }

    // MARK: - Banners and errors

    func showBanner(_ message: String, style: BannerStyle = .info) {
        bannerTask?.cancel()
        let next = Banner(message: message, style: style)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
            banner = next
        }
        bannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.2)) {
                    if self?.banner?.id == next.id {
                        self?.banner = nil
                    }
                }
            }
        }
    }

    func showError(_ title: String, _ message: String, retry: (() -> Void)? = nil) {
        error = AppError(title: title, message: message, retry: retry)
    }

    func show(error: Error, title: String = "Something went wrong", retry: (() -> Void)? = nil) {
        let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        showError(title, message, retry: retry)
    }

    // MARK: - Profiles

    func upsertProfile(_ incoming: RobloxProfile, imported: Bool = false) {
        var profile = incoming
        let existing = profiles.first(where: { $0.id == profile.id })
        if imported {
            importedProfileIDs.insert(profile.id)
            profile.isImported = true
            if profile.importedAt == nil {
                profile.importedAt = existing?.importedAt ?? Date()
            }
        } else if existing?.isImported == true {
            profile.isImported = true
            profile.importedAt = existing?.importedAt
        }

        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }

        for game in profile.games + profile.favoriteGames {
            gameCache[game.id] = game
        }
    }

    func loadProfile(id: Int, forceRefresh: Bool = false) async {
        if !forceRefresh,
           let cached = profile(for: id),
           cached.avatar != nil,
           !cached.username.isEmpty {
            return
        }
        profileLoadingIDs.insert(id)
        defer { profileLoadingIDs.remove(id) }
        do {
            let profile = try await api.profile(id: id, forceRefresh: forceRefresh)
            upsertProfile(profile, imported: importedProfileIDs.contains(profile.id))
        } catch {
            show(error: error, title: "Couldn't load profile", retry: { [weak self] in
                Task { await self?.loadProfile(id: id, forceRefresh: true) }
            })
        }
    }

    func refreshProfile(id: Int) async {
        await loadProfile(id: id, forceRefresh: true)
    }

    // MARK: - Import

    func resolvePreview(username: String) async {
        importPhase = .resolving
        lastFriendsImportNote = nil
        do {
            importProgress = "Checking connection…"
            try await api.verifyReachable()
            let summary = try await api.resolveUsername(username)
            importProgress = "Loading profile…"
            let profile = try await api.profile(id: summary.id, forceRefresh: false)
            importProgress = ""
            importPhase = .preview(profile)
        } catch {
            importProgress = ""
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            importPhase = .failed(message)
        }
    }

    func clearImport() {
        importPhase = .idle
        importProgress = ""
        lastFriendsImportNote = nil
    }

    @discardableResult
    func confirmImport(
        profile preview: RobloxProfile,
        includeFriends: Bool,
        addAsFriend: Bool,
        useAsLocalIdentity: Bool = false
    ) async -> Bool {
        importPhase = .importing("Saving profile…")
        var profile = preview
        if profile.avatar == nil {
            profile.avatar = try? await api.avatarConfiguration(for: profile.id)
        }
        if profile.fullBodyURL == nil || profile.headshotURL == nil {
            if let thumbs = try? await api.userThumbnails(for: profile.id) {
                profile.headshotURL = profile.headshotURL ?? thumbs.headshot
                profile.fullBodyURL = profile.fullBodyURL ?? thumbs.fullBody
            }
        }
        profile.isImported = true
        profile.importedAt = profile.importedAt ?? Date()
        upsertProfile(profile, imported: true)

        if addAsFriend {
            addFriend(profile: profile, source: "Imported profile")
        }

        if profile.avatar != nil, preset(for: profile.id) == nil {
            saveImportedLook(profile)
        }

        if includeFriends, profile.friendCount > 0 {
            importPhase = .importing("Loading friends…")
            do {
                let count = try await importFriends(for: profile, addToFriends: true)
                if count == 0 {
                    lastFriendsImportNote = "Roblox didn't return a public friend list for this player."
                }
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                lastFriendsImportNote = message
            }
        }

        addNotification(
            title: "Imported @\(profile.username)",
            body: "Profile, avatar, and outfits are available offline. Their look can be saved as a local preset.",
            kind: "import"
        )
        if useAsLocalIdentity {
            await adoptSpoofedIdentity(from: profile, mirrorFriends: includeFriends)
        }

        importProgress = ""
        importPhase = .success(profile.id)
        showBanner("@\(profile.username) imported.", style: .success)
        Haptics.success(enabled: settings.hapticsEnabled)
        return true
    }

    /// Mirrors a public profile as your local Me-tab identity (name, counts, avatar).
    /// Nothing is sent to Roblox.
    func adoptSpoofedIdentity(from profile: RobloxProfile, mirrorFriends: Bool = false) async {
        var source = profile
        if source.avatar == nil {
            source.avatar = try? await api.avatarConfiguration(for: profile.id, forceRefresh: true)
        }
        if source.fullBodyURL == nil || source.headshotURL == nil,
           let thumbs = try? await api.userThumbnails(for: profile.id) {
            source.headshotURL = source.headshotURL ?? thumbs.headshot
            source.fullBodyURL = source.fullBodyURL ?? thumbs.fullBody
        }
        upsertProfile(source, imported: true)

        me.username = source.username
        me.displayName = source.displayName
        me.description = source.about.isEmpty ? me.description : source.about
        me.isVerified = source.hasVerifiedBadge
        me.followerCount = source.followerCount
        me.followingCount = source.followingCount
        me.useImportedFriendCount = true
        me.spoofedProfileID = source.id
        me.customAvatarData = nil

        if let avatar = source.avatar {
            me.appearance = avatar
            me.avatarImageURL = source.fullBodyURL
            me.headshotURL = source.headshotURL
            me.lookSourceUserID = source.id
            me.lookSourceUsername = source.username
            me.lookSourceDisplayName = source.displayName
            saveImportedLook(source)
        }

        if mirrorFriends, source.friendCount > 0 {
            do {
                _ = try await importFriends(for: source, addToFriends: true)
            } catch {
                lastFriendsImportNote = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }

        addNotification(
            title: "Local profile updated",
            body: "Your Me tab now mirrors @\(source.username). This is stored only on this device.",
            kind: "spoof"
        )
        showBanner("Now previewing as @\(source.username) locally.", style: .success)
        Haptics.success(enabled: settings.hapticsEnabled)
    }

    func clearSpoofedIdentity() {
        guard me.spoofedProfileID != nil else { return }
        me.spoofedProfileID = nil
        me.lookSourceUserID = nil
        me.lookSourceUsername = nil
        me.lookSourceDisplayName = nil
        showBanner("Switched back to your custom local identity.", style: .info)
    }

    @discardableResult
    func importFriends(for target: RobloxProfile, addToFriends: Bool) async throws -> Int {
        friendsLoading = true
        friendsError = nil
        defer { friendsLoading = false }

        let results = try await api.friends(
            userID: target.id,
            proxyURL: settings.friendsProxyURL
        )
        guard !results.isEmpty else { return 0 }

        let ids = results.map(\.summary.id)
        var fullBodies: [Int: URL] = [:]
        var headshots: [Int: URL] = [:]
        for chunk in ids.chunked(into: 50) {
            if let values = try? await api.avatarThumbnails(ids: chunk, size: "420x420") {
                fullBodies.merge(values) { _, new in new }
            }
            if let values = try? await api.headshotThumbnails(ids: chunk) {
                headshots.merge(values) { _, new in new }
            }
        }

        let detailedLimit = min(results.count, 40)
        for (index, result) in results.enumerated() {
            importProgress = "Loading friend \(index + 1) of \(results.count)…"
            let existing = profile(for: result.summary.id)
            let detailed = index < detailedLimit
                ? try? await api.profile(id: result.summary.id)
                : nil
            let stub: RobloxProfile
            if var loaded = detailed {
                loaded.isImported = existing?.isImported ?? loaded.isImported
                loaded.importedAt = existing?.importedAt ?? loaded.importedAt
                loaded.headshotURL = loaded.headshotURL ?? headshots[result.summary.id] ?? existing?.headshotURL
                loaded.fullBodyURL = loaded.fullBodyURL ?? fullBodies[result.summary.id] ?? existing?.fullBodyURL
                stub = loaded
            } else {
                stub = RobloxProfile(
                id: result.summary.id,
                username: result.summary.name,
                displayName: result.summary.displayName,
                description: "",
                created: nil,
                hasVerifiedBadge: result.summary.hasVerifiedBadge,
                isBanned: false,
                friendCount: 0,
                followerCount: 0,
                followingCount: 0,
                avatar: existing?.avatar,
                outfits: existing?.outfits ?? [],
                groups: existing?.groups ?? [],
                games: existing?.games ?? [],
                favoriteGames: existing?.favoriteGames ?? [],
                headshotURL: headshots[result.summary.id] ?? existing?.headshotURL,
                fullBodyURL: fullBodies[result.summary.id] ?? existing?.fullBodyURL,
                lastUpdated: existing?.lastUpdated ?? Date(),
                isImported: existing?.isImported ?? false,
                importedAt: existing?.importedAt
            )
            }
            upsertProfile(stub)
            if addToFriends {
                addFriend(
                    profile: stub,
                    status: result.status,
                    isOnline: result.isOnline,
                    source: "Imported from @\(target.username)"
                )
            }
        }
        importProgress = ""
        return results.count
    }

    func fetchFriendsOfProfile(_ profile: RobloxProfile) async -> [RobloxAPI.FriendResult] {
        do {
            let results = try await api.friends(
                userID: profile.id,
                proxyURL: settings.friendsProxyURL
            )
            friendsError = nil
            return results
        } catch {
            friendsError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            return []
        }
    }

    func importProfilesFromUsernames(_ text: String) async -> (added: Int, failed: [String]) {
        let names = text
            .split(whereSeparator: { $0 == "," || $0 == "\n" || $0 == " " || $0 == ";" })
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return (0, []) }

        globalLoading = true
        globalLoadingText = "Adding profiles…"
        defer {
            globalLoading = false
            globalLoadingText = ""
        }

        var added = 0
        var failed: [String] = []
        for name in names {
            do {
                let summary = try await api.resolveUsername(name)
                let profile = try await api.profile(id: summary.id)
                upsertProfile(profile)
                addFriend(profile: profile, source: "Added by username")
                added += 1
            } catch {
                failed.append(name)
            }
        }
        if added > 0 {
            showBanner("Added \(added) friend\(added == 1 ? "" : "s").", style: .success)
        }
        if !failed.isEmpty {
            showBanner("Couldn't add: \(failed.prefix(3).joined(separator: ", "))", style: .warning)
        }
        return (added, failed)
    }

    // MARK: - Friends

    func addFriend(
        profile: RobloxProfile,
        status: String = "Offline",
        isOnline: Bool? = nil,
        source: String = "Added by username"
    ) {
        upsertProfile(profile)
        guard !isFriend(profile.id) else { return }
        friends.append(
            Friend(
                profileID: profile.id,
                addedAt: Date(),
                isOnline: isOnline,
                status: status,
                note: "",
                source: source
            )
        )
        addNotification(
            title: "Added @\(profile.username)",
            body: "Their current avatar and saved outfits are now available in Friends.",
            kind: "friend"
        )
    }

    func removeFriend(profileID: Int) {
        friends.removeAll(where: { $0.profileID == profileID })
        showBanner("Friend removed from this device.", style: .info)
    }

    func refreshFriend(profileID: Int) async {
        await refreshProfile(id: profileID)
    }

    func refreshAllFriends() async {
        guard !friends.isEmpty else { return }
        globalLoading = true
        defer { globalLoading = false }
        for (index, friend) in friends.enumerated() {
            globalLoadingText = "Refreshing friends \(index + 1)/\(friends.count)…"
            if let profile = try? await api.profile(id: friend.profileID, forceRefresh: true) {
                upsertProfile(profile)
            }
        }
        globalLoadingText = ""
        showBanner("Friends refreshed.", style: .success)
    }

    func bootstrap() async {
        if homeSections.isEmpty, !homeLoading {
            await refreshHome()
        }
        await refreshImportedProfilesIfNeeded()
        await refreshSpoofedIdentityIfNeeded()
    }

    private func refreshImportedProfilesIfNeeded() async {
        let stale = profiles.filter { profile in
            importedProfileIDs.contains(profile.id)
                && (profile.avatar == nil || profile.outfits.isEmpty || profile.headshotURL == nil)
        }
        guard !stale.isEmpty else { return }
        for profile in stale.prefix(12) {
            guard let updated = try? await api.profile(id: profile.id, forceRefresh: true) else { continue }
            upsertProfile(updated, imported: true)
        }
    }

    private func refreshSpoofedIdentityIfNeeded() async {
        guard let id = me.spoofedProfileID else { return }
        guard let profile = try? await api.profile(id: id, forceRefresh: true) else { return }
        upsertProfile(profile, imported: true)
        me.username = profile.username
        me.displayName = profile.displayName
        me.followerCount = profile.followerCount
        me.followingCount = profile.followingCount
        me.isVerified = profile.hasVerifiedBadge
        if let avatar = profile.avatar {
            me.appearance = avatar
            me.avatarImageURL = profile.fullBodyURL ?? me.avatarImageURL
            me.headshotURL = profile.headshotURL ?? me.headshotURL
        }
    }

    func importProfile(_ profile: RobloxProfile) {
        var copy = profile
        copy.isImported = true
        copy.importedAt = copy.importedAt ?? Date()
        upsertProfile(copy, imported: true)
        addNotification(
            title: "Imported @\(copy.username)",
            body: "Their public profile, avatar, outfits, and groups are saved on this device.",
            kind: "import"
        )
        showBanner("@\(copy.username) imported.", style: .success)
        Haptics.success(enabled: settings.hapticsEnabled)
    }

    // MARK: - Appearance

    func applyLook(from profile: RobloxProfile) async {
        var source = profile
        if source.avatar == nil {
            source.avatar = try? await api.avatarConfiguration(for: profile.id)
            upsertProfile(source)
        }
        guard let avatar = source.avatar else {
            showError(
                "Couldn't preview this look",
                "Roblox didn't return this profile's avatar configuration. Try refreshing the profile."
            )
            return
        }

        me.appearance = avatar
        me.avatarImageURL = source.fullBodyURL
        me.headshotURL = source.headshotURL
        me.lookSourceUserID = source.id
        me.lookSourceUsername = source.username
        me.lookSourceDisplayName = source.displayName
        me.customAvatarData = nil
        saveImportedLook(source)

        addNotification(
            title: "Look applied",
            body: "Your profile now previews @\(source.username)'s look locally. Your name, Robux, counts, and badges were not changed.",
            kind: "look"
        )
        showBanner("Look recreated locally. Nothing was changed on Roblox.", style: .success)
        Haptics.success(enabled: settings.hapticsEnabled)
    }

    /// Stores a visual copy of a public look. It does not equip items or write to Roblox.
    private func saveImportedLook(_ source: RobloxProfile) {
        guard let avatar = source.avatar else { return }
        if let existing = preset(for: source.id) {
            if let index = presets.firstIndex(where: { $0.id == existing.id }) {
                presets[index].avatar = avatar
                presets[index].thumbnailURL = source.fullBodyURL ?? presets[index].thumbnailURL
                presets[index].name = "\(source.displayName)'s look"
            }
            return
        }
        presets.insert(
            OutfitPreset(
                id: UUID(),
                name: "\(source.displayName)'s look",
                sourceProfileID: source.id,
                sourceUsername: source.username,
                sourceDisplayName: source.displayName,
                avatar: avatar,
                thumbnailURL: source.fullBodyURL,
                createdAt: Date(),
                note: "Local visual recreation. Items are not owned or equipped on Roblox."
            ),
            at: 0
        )
    }

    func saveCurrentLook(name: String? = nil) {
        let avatar = me.appearance ?? .standard
        let provided = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let preset = OutfitPreset(
            id: UUID(),
            name: provided.nilIfEmpty ?? "My look",
            sourceProfileID: me.lookSourceUserID,
            sourceUsername: me.lookSourceUsername,
            sourceDisplayName: me.lookSourceDisplayName,
            avatar: avatar,
            thumbnailURL: me.avatarImageURL,
            createdAt: Date(),
            note: "Saved locally from your current preview."
        )
        presets.insert(preset, at: 0)
        showBanner("Saved under Avatars in your inventory.", style: .success)
    }

    func savePreset(
        avatar: AvatarConfiguration,
        name: String,
        sourceProfile: RobloxProfile? = nil,
        thumbnailURL: URL? = nil
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let preset = OutfitPreset(
            id: UUID(),
            name: trimmed.isEmpty ? "My look" : trimmed,
            sourceProfileID: sourceProfile?.id ?? me.lookSourceUserID,
            sourceUsername: sourceProfile?.username ?? me.lookSourceUsername,
            sourceDisplayName: sourceProfile?.displayName ?? me.lookSourceDisplayName,
            avatar: avatar,
            thumbnailURL: thumbnailURL ?? me.avatarImageURL,
            createdAt: Date(),
            note: "Saved locally as a visual preset. No Roblox items were changed."
        )
        presets.insert(preset, at: 0)
        showBanner("Look saved to your local inventory.", style: .success)
        Haptics.success(enabled: settings.hapticsEnabled)
    }

    func commitAppearance(_ avatar: AvatarConfiguration) {
        me.appearance = avatar
        // The edited local model no longer matches the old public thumbnail.
        me.avatarImageURL = nil
        showBanner("Appearance updated locally.", style: .success)
    }

    func wear(_ asset: AvatarAsset) {
        var avatar = me.appearance ?? .standard
        guard !avatar.assets.contains(where: { $0.id == asset.id }) else { return }
        avatar.assets.append(asset)
        me.appearance = avatar
        me.avatarImageURL = nil
        showBanner("Added to your local look.", style: .success)
    }

    func wear(inventoryItem: InventoryItem) {
        guard let assetID = inventoryItem.assetID else { return }
        let asset = AvatarAsset(
            id: assetID,
            name: inventoryItem.name,
            assetTypeID: inferredAssetType(named: inventoryItem.assetTypeName),
            assetTypeName: inventoryItem.assetTypeName,
            currentVersionID: nil,
            thumbnailURL: inventoryItem.thumbnailURL
        )
        wear(asset)
    }

    func wear(catalogItem: CatalogItem) {
        let asset = AvatarAsset(
            id: catalogItem.id,
            name: catalogItem.name,
            assetTypeID: catalogItem.assetTypeID,
            assetTypeName: catalogItem.assetTypeName,
            currentVersionID: nil,
            thumbnailURL: catalogItem.thumbnailURL
        )
        wear(asset)
    }

    func removeWornAsset(_ asset: AvatarAsset) {
        var avatar = me.appearance ?? .standard
        avatar.assets.removeAll(where: { $0.id == asset.id })
        me.appearance = avatar
        me.avatarImageURL = nil
        showBanner("Removed from your local look.", style: .info)
    }

    private func inferredAssetType(named name: String) -> Int {
        switch name {
        case "Hat": return 8
        case "Hair": return 41
        case "Shirt": return 11
        case "Pants": return 12
        case "T-Shirt": return 2
        case "Face": return 18
        case "Head": return 17
        case "Animation", "Emote": return 24
        default: return 0
        }
    }

    func saveOutfitPreset(_ outfit: RobloxOutfit, owner: RobloxProfile? = nil) async {
        var source = outfit
        if source.avatar == nil {
            source.avatar = try? await api.outfitDetails(id: outfit.id)
        }
        guard let avatar = source.avatar else {
            showError("Couldn't save this outfit", "Roblox didn't return this outfit's item list.")
            return
        }
        savePreset(
            avatar: avatar,
            name: source.name,
            sourceProfile: owner,
            thumbnailURL: source.thumbnailURL
        )
    }

    func saveProfileLook(_ profile: RobloxProfile) async {
        var source = profile
        if source.avatar == nil {
            source.avatar = try? await api.avatarConfiguration(for: profile.id)
        }
        guard let avatar = source.avatar else {
            showError("Couldn't save this look", "Roblox didn't return this profile's avatar configuration.")
            return
        }
        savePreset(
            avatar: avatar,
            name: "\(source.displayName)'s look",
            sourceProfile: source,
            thumbnailURL: source.fullBodyURL
        )
    }

    func applyOutfit(_ outfit: RobloxOutfit, owner: RobloxProfile? = nil) async {
        var source = outfit
        if source.avatar == nil {
            source.avatar = try? await api.outfitDetails(id: outfit.id)
        }
        guard let avatar = source.avatar else {
            showError("Couldn't preview this outfit", "Roblox didn't return this outfit's item list.")
            return
        }
        me.appearance = avatar
        me.avatarImageURL = source.thumbnailURL ?? owner?.fullBodyURL
        me.headshotURL = owner?.headshotURL
        me.lookSourceUserID = owner?.id
        me.lookSourceUsername = owner?.username
        me.lookSourceDisplayName = owner?.displayName
        me.customAvatarData = nil
        showBanner("Outfit previewed locally.", style: .success)
        Haptics.success(enabled: settings.hapticsEnabled)
    }

    func setCustomAvatarImage(_ data: Data?) {
        guard let data else {
            me.customAvatarData = nil
            return
        }
        guard let image = UIImage(data: data) else { return }
        let maxSide: CGFloat = 1_024
        let ratio = min(maxSide / max(image.size.width, 1), maxSide / max(image.size.height, 1), 1)
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let renderer = UIGraphicsImageRenderer(size: size)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        me.customAvatarData = resized.jpegData(compressionQuality: 0.82)
        me.lookSourceUserID = nil
        me.lookSourceUsername = nil
        me.lookSourceDisplayName = nil
    }

    func applyPreset(_ preset: OutfitPreset) {
        if let avatar = preset.avatar {
            me.appearance = avatar
        }
        me.avatarImageURL = preset.thumbnailURL ?? me.avatarImageURL
        me.lookSourceUserID = preset.sourceProfileID
        me.lookSourceUsername = preset.sourceUsername
        me.lookSourceDisplayName = preset.sourceDisplayName
        if let sourceID = preset.sourceProfileID, let source = profile(for: sourceID) {
            me.headshotURL = source.headshotURL
        }
        me.customAvatarData = nil
        showBanner("Preset applied locally.", style: .success)
    }

    func resetLook() {
        me.appearance = .standard
        me.avatarImageURL = nil
        me.headshotURL = nil
        me.lookSourceUserID = nil
        me.lookSourceUsername = nil
        me.lookSourceDisplayName = nil
        me.customAvatarData = nil
        showBanner("Reset to the local default look.", style: .info)
    }

    func renamePreset(_ preset: OutfitPreset, to name: String) {
        guard let index = presets.firstIndex(where: { $0.id == preset.id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        presets[index].name = trimmed
    }

    func deletePreset(_ preset: OutfitPreset) {
        presets.removeAll(where: { $0.id == preset.id })
        showBanner("Preset deleted.", style: .info)
    }

    // MARK: - Inventory and Robux

    func addLocalItem(from item: CatalogItem, paid: Int) {
        guard !isOwned(assetID: item.id) else {
            showBanner("That item is already in your local inventory.", style: .info)
            return
        }
        let inventoryItem = InventoryItem(
            id: UUID(),
            assetID: item.id,
            name: item.name,
            assetTypeName: item.assetTypeName,
            category: item.category,
            thumbnailURL: item.thumbnailURL,
            acquiredAt: Date(),
            paidPrice: paid,
            isLocalPreview: true,
            source: "Marketplace preview"
        )
        inventory.insert(inventoryItem, at: 0)
        if paid > 0 {
            ledger.insert(
                LedgerEntry(
                    id: UUID(),
                    title: item.name,
                    subtitle: "Marketplace preview",
                    amount: -paid,
                    date: Date(),
                    kind: "purchase"
                ),
                at: 0
            )
        }
        addNotification(
            title: "Added to local inventory",
            body: "\(item.name) is a local preview and is not owned on Roblox.",
            kind: "inventory"
        )
    }

    func buy(item: CatalogItem) {
        let price = item.price ?? item.lowestPrice ?? 0
        if item.isOffSale {
            showError("Not for sale", "This item is currently off sale.")
            return
        }
        if isOwned(assetID: item.id) {
            showBanner("This item is already in your local inventory.", style: .info)
            return
        }
        if price > me.robux {
            showError(
                "Not enough Robux",
                "Your local preview balance is \(Format.price(me.robux)). Robux here are pretend and are never charged."
            )
            return
        }
        me.robux -= price
        addLocalItem(from: item, paid: price)
        showBanner("Added locally for \(Format.price(price)). No real purchase was made.", style: .success)
        Haptics.success(enabled: settings.hapticsEnabled)
    }

    func addRobux(_ amount: Int, title: String) {
        guard amount > 0 else { return }
        me.robux += amount
        ledger.insert(
            LedgerEntry(
                id: UUID(),
                title: title,
                subtitle: "Local preview credit",
                amount: amount,
                date: Date(),
                kind: "credit"
            ),
            at: 0
        )
        addNotification(
            title: "Robux added",
            body: "\(Format.price(amount)) was added to your local preview balance. Nothing was charged.",
            kind: "robux"
        )
    }

    func removeInventoryItem(_ item: InventoryItem) {
        inventory.removeAll(where: { $0.id == item.id })
        showBanner("Removed from local inventory.", style: .info)
    }

    // MARK: - Games

    func toggleFavorite(_ game: RobloxGame) {
        gameCache[game.id] = game
        if favoriteGameIDs.contains(game.id) {
            favoriteGameIDs.remove(game.id)
            showBanner("Removed from favorites.", style: .info)
        } else {
            favoriteGameIDs.insert(game.id)
            showBanner("Added to favorites.", style: .success)
        }
    }

    func isFavorite(_ id: Int) -> Bool {
        favoriteGameIDs.contains(id)
    }

    func markPlayed(_ game: RobloxGame) {
        gameCache[game.id] = game
        recentGameIDs.removeAll(where: { $0 == game.id })
        recentGameIDs.insert(game.id, at: 0)
        if recentGameIDs.count > 12 {
            recentGameIDs = Array(recentGameIDs.prefix(12))
        }
    }

    func addGameToMyProfile(_ game: RobloxGame) {
        gameCache[game.id] = game
        guard !me.profileGameIDs.contains(game.id) else { return }
        me.profileGameIDs.append(game.id)
        showBanner("Added to your profile games.", style: .success)
    }

    func removeGameFromMyProfile(_ id: Int) {
        me.profileGameIDs.removeAll(where: { $0 == id })
    }

    // MARK: - Home

    func refreshHome(force: Bool = false) async {
        guard !homeLoading else { return }
        homeLoading = true
        homeError = nil
        defer { homeLoading = false }
        do {
            let sections = try await api.homeSections(forceRefresh: force)
            homeSections = sections
            for section in sections {
                for game in section.games {
                    gameCache[game.id] = game
                }
            }
        } catch {
            homeError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func loadGameDetails(_ game: RobloxGame) async -> RobloxGame? {
        do {
            let detailed = try await api.gameDetails(universeID: game.id)
            gameCache[detailed.id] = detailed
            return detailed
        } catch {
            show(error: error, title: "Couldn't load experience")
            return nil
        }
    }

    // MARK: - Marketplace

    func refreshMarketplace(query: String, category: InventoryCategory?, sort: CatalogSort) async {
        marketplaceLoading = true
        marketplaceError = nil
        defer { marketplaceLoading = false }
        do {
            let items = try await api.searchCatalog(query: query, category: category, sort: sort)
            marketplaceResults = items
            for item in items {
                catalogCache[item.id] = item
            }
        } catch {
            marketplaceError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func loadCatalogItem(id: Int, force: Bool = false) async -> CatalogItem? {
        if !force, let cached = catalogCache[id] {
            return cached
        }
        do {
            let item = try await api.catalogDetails(id: id)
            catalogCache[id] = item
            return item
        } catch {
            show(error: error, title: "Couldn't load item")
            return nil
        }
    }

    // MARK: - Search

    func search(_ query: String) async {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term.count >= 2 else {
            searchResultsUsers = []
            searchResultsGames = []
            searchResultsCatalog = []
            return
        }
        searchLoading = true
        searchError = nil
        defer { searchLoading = false }

        let api = self.api
        let userTask = Task { (try? await api.searchUsers(term)) ?? [] }
        let gameTask = Task { (try? await api.searchGames(term)) ?? [] }
        let catalogTask = Task {
            (try? await api.searchCatalog(query: term, category: nil, sort: .relevance)) ?? []
        }

        let users = await userTask.value
        let games = await gameTask.value
        let items = await catalogTask.value

        searchResultsUsers = users
        searchResultsGames = games
        searchResultsCatalog = items
        for game in games {
            gameCache[game.id] = game
        }
        for item in items {
            catalogCache[item.id] = item
        }
        if users.isEmpty && games.isEmpty && items.isEmpty {
            searchError = "No results for “\(term)”."
        }
        rememberSearch(term)
    }

    func rememberSearch(_ term: String) {
        guard !term.isEmpty else { return }
        searchHistory.removeAll(where: { $0.caseInsensitiveCompare(term) == .orderedSame })
        searchHistory.insert(term, at: 0)
        if searchHistory.count > 12 {
            searchHistory = Array(searchHistory.prefix(12))
        }
    }

    // MARK: - Chat

    func thread(with profileID: Int) -> ChatThread? {
        chats.first(where: { $0.profileID == profileID })
    }

    @discardableResult
    func ensureThread(for profile: RobloxProfile) -> ChatThread {
        if let existing = thread(with: profile.id) {
            return existing
        }
        let thread = ChatThread(
            id: UUID(),
            profileID: profile.id,
            title: profile.displayName,
            avatarURL: profile.headshotURL ?? profile.fullBodyURL,
            messages: [],
            lastActivity: Date(),
            unreadCount: 0
        )
        chats.insert(thread, at: 0)
        return thread
    }

    func sendMessage(
        threadID: UUID,
        text: String,
        asFriend: Bool,
        senderName: String
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let index = chats.firstIndex(where: { $0.id == threadID }) else { return }
        let message = ChatMessage(
            id: UUID(),
            text: trimmed,
            isMine: !asFriend,
            senderName: asFriend ? senderName : me.displayName,
            date: Date(),
            isRoleplay: asFriend
        )
        chats[index].messages.append(message)
        chats[index].lastActivity = Date()
        chats[index].unreadCount = 0
        let updated = chats[index]
        chats.remove(at: index)
        chats.insert(updated, at: 0)
    }

    func markThreadRead(_ id: UUID) {
        guard let index = chats.firstIndex(where: { $0.id == id }) else { return }
        chats[index].unreadCount = 0
    }

    func deleteThread(_ id: UUID) {
        chats.removeAll(where: { $0.id == id })
    }

    // MARK: - Notifications, ledger, trades

    func addNotification(title: String, body: String, kind: String) {
        notifications.insert(
            AppNotification(
                id: UUID(),
                title: title,
                body: body,
                date: Date(),
                isRead: false,
                kind: kind
            ),
            at: 0
        )
        if notifications.count > 80 {
            notifications = Array(notifications.prefix(80))
        }
    }

    func markAllNotificationsRead() {
        for index in notifications.indices {
            notifications[index].isRead = true
        }
    }

    func clearNotifications() {
        notifications.removeAll()
    }

    func removeNotification(_ notification: AppNotification) {
        notifications.removeAll(where: { $0.id == notification.id })
    }

    func createTrade(partner: String, giving: [TradeItem], receiving: [TradeItem], note: String) {
        let cleanName = partner.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            showError("Add a partner", "Enter the Roblox username you're roleplaying the trade with.")
            return
        }
        let trade = Trade(
            id: UUID(),
            partnerName: cleanName,
            giving: giving,
            receiving: receiving,
            status: .outbound,
            createdAt: Date(),
            note: note
        )
        trades.insert(trade, at: 0)
        addNotification(
            title: "Local trade created",
            body: "This trade exists only on this device. No items or Robux were sent to Roblox.",
            kind: "trade"
        )
        showBanner("Local trade created.", style: .success)
    }

    func completeTrade(_ trade: Trade) {
        guard let index = trades.firstIndex(where: { $0.id == trade.id }) else { return }
        trades[index].status = .completed
        showBanner("Trade marked completed locally.", style: .success)
    }

    func deleteTrade(_ trade: Trade) {
        trades.removeAll(where: { $0.id == trade.id })
    }

    // MARK: - Communities

    func toggleCommunity(_ community: Community) {
        if let index = communities.firstIndex(where: { $0.id == community.id }) {
            communities[index].joined.toggle()
        } else {
            var copy = community
            copy.joined = true
            communities.append(copy)
        }
    }

    // MARK: - Editing

    func updateMe(_ draft: LocalUser) {
        me = draft
        showBanner("Profile updated locally.", style: .success)
    }

    func addBadge(title: String, icon: String, colorHex: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        me.badges.append(
            LocalBadge(id: UUID(), title: trimmed, icon: icon, colorHex: colorHex)
        )
    }

    func removeBadge(_ badge: LocalBadge) {
        me.badges.removeAll(where: { $0.id == badge.id })
    }
}

// MARK: - Helpers

enum Haptics {
    static func tap(enabled: Bool) {
        guard enabled else { return }
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    static func success(enabled: Bool) {
        guard enabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }

    static func warning(enabled: Bool) {
        guard enabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}

extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
