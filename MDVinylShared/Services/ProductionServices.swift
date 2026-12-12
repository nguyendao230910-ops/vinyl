//
//  ProductionServices.swift
//  MDVinylShared
//
//  Real implementations using MusicKit, Spotify SDK, StoreKit 2, Supabase
//

import Foundation
import Combine
import MusicKit
import StoreKit
import Supabase

// MARK: - Real Auth Service (MusicKit + Spotify)

final class MusicKitAuthService: AuthServiceProtocol {
    @Published var currentUser: User?
    var isAuthenticated: Bool { currentUser != nil }

    private let supabaseClient: SupabaseClient
    private let musicKitAuthorizer: MusicKitAuthorizer
    private let spotifyAuthenticator: SpotifyAuthenticator

    init(supabaseClient: SupabaseClient) {
        self.supabaseClient = supabaseClient
        self.musicKitAuthorizer = MusicKitAuthorizer()
        self.spotifyAuthenticator = SpotifyAuthenticator()

        // Try to restore session on init
        Task {
            await restoreSession()
        }
    }

    func signInWithAppleMusic(userToken: String) async throws -> User {
        // Exchange MusicKit user token for our backend session
        let session = try await supabaseClient.auth.signInWithIdToken(
            credentials: .init(provider: .apple, idToken: userToken)
        )

        let user = try await createOrUpdateUser(
            id: session.user.id,
            appleMusicToken: userToken,
            preferredService: .appleMusic
        )

        currentUser = user
        return user
    }

    func signInWithSpotify(code: String, codeVerifier: String) async throws -> User {
        // Exchange Spotify auth code for tokens
        let tokens = try await spotifyAuthenticator.exchangeCode(code: code, codeVerifier: codeVerifier)

        // Get user profile from Spotify
        let profile = try await spotifyAuthenticator.fetchProfile(accessToken: tokens.accessToken)

        let session = try await supabaseClient.auth.signInWithIdToken(
            credentials: .init(provider: .spotify, idToken: tokens.idToken)
        )

        let user = try await createOrUpdateUser(
            id: session.user.id,
            spotifyAccessToken: tokens.accessToken,
            spotifyRefreshToken: tokens.refreshToken,
            spotifyTokenExpiresAt: Date().addingTimeInterval(TimeInterval(tokens.expiresIn)),
            preferredService: .spotify
        )

        currentUser = user
        return user
    }

    func signOut() async throws {
        try await supabaseClient.auth.signOut()
        currentUser = nil
    }

    func enterDemoMode() -> User {
        let demoUser = User(
            id: UUID(),
            appleMusicToken: nil,
            spotifyAccessToken: nil,
            spotifyRefreshToken: nil,
            spotifyTokenExpiresAt: nil,
            premiumTier: .free,
            preferredService: .appleMusic,
            vinylStyleID: .liquid,
            themeColor: "#1a1a2e",
            labelColor: "#ffffff",
            colorScheme: "dark",
            roonServerID: nil,
            roonZoneID: nil,
            hasSeenOnboarding: false,
            demoMode: true,
            createdAt: Date(),
            updatedAt: Date()
        )
        currentUser = demoUser
        return demoUser
    }

    func refreshTokens() async throws {
        guard let user = currentUser, !user.demoMode else { return }

        if user.preferredService == .spotify,
           let refreshToken = user.spotifyRefreshToken {
            let tokens = try await spotifyAuthenticator.refreshToken(refreshToken: refreshToken)

            // Update user in database
            try await supabaseClient
                .from("users")
                .update([
                    "spotify_access_token": tokens.accessToken,
                    "spotify_refresh_token": tokens.refreshToken,
                    "spotify_token_expires_at": ISO8601DateFormatter().string(from: Date().addingTimeInterval(TimeInterval(tokens.expiresIn)))
                ])
                .eq("id", value: user.id.uuidString)
                .execute()

            // Update local user
            var updatedUser = user
            updatedUser.spotifyAccessToken = tokens.accessToken
            updatedUser.spotifyRefreshToken = tokens.refreshToken
            updatedUser.spotifyTokenExpiresAt = Date().addingTimeInterval(TimeInterval(tokens.expiresIn))
            updatedUser.updatedAt = Date()
            currentUser = updatedUser
        }

        // For Apple Music, MusicKit handles token refresh automatically
    }

    private func restoreSession() async {
        do {
            let session = try await supabaseClient.auth.session
            let user = try await fetchUserFromDatabase(id: session.user.id)
            currentUser = user
        } catch {
            // No session, user needs to sign in
            print("[Auth] No existing session: \(error)")
        }
    }

    private func createOrUpdateUser(
        id: UUID,
        appleMusicToken: String? = nil,
        spotifyAccessToken: String? = nil,
        spotifyRefreshToken: String? = nil,
        spotifyTokenExpiresAt: Date? = nil,
        preferredService: StreamingService
    ) async throws -> User {
        let user = User(
            id: id,
            appleMusicToken: appleMusicToken,
            spotifyAccessToken: spotifyAccessToken,
            spotifyRefreshToken: spotifyRefreshToken,
            spotifyTokenExpiresAt: spotifyTokenExpiresAt,
            premiumTier: .free,
            preferredService: preferredService,
            vinylStyleID: .liquid,
            themeColor: "#1a1a2e",
            labelColor: "#ffffff",
            colorScheme: "dark",
            roonServerID: nil,
            roonZoneID: nil,
            hasSeenOnboarding: false,
            demoMode: false,
            createdAt: Date(),
            updatedAt: Date()
        )

        try await supabaseClient
            .from("users")
            .upsert(user)
            .execute()

        return user
    }

    private func fetchUserFromDatabase(id: UUID) async throws -> User {
        let response: [User] = try await supabaseClient
            .from("users")
            .select()
            .eq("id", value: id.uuidString)
            .limit(1)
            .execute()
            .value

        guard let user = response.first else {
            throw AuthError.userNotFound
        }
        return user
    }
}

enum AuthError: Error {
    case userNotFound
    case tokenExpired
    case invalidCredentials
}

// MARK: - Spotify Authenticator

struct SpotifyTokens {
    let accessToken: String
    let refreshToken: String
    let idToken: String
    let expiresIn: Int
}

final class SpotifyAuthenticator {
    private let clientID = "YOUR_SPOTIFY_CLIENT_ID"
    private let clientSecret = "YOUR_SPOTIFY_CLIENT_SECRET"
    private let redirectURI = "vinyl://spotify-callback"

    func exchangeCode(code: String, codeVerifier: String) async throws -> SpotifyTokens {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let body = [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURI,
            "client_id": clientID,
            "client_secret": clientSecret,
            "code_verifier": codeVerifier
        ].map { "\($0.key)=\($0.value)" }.joined(separator: "&")

        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        guard let accessToken = json?["access_token"] as? String,
              let refreshToken = json?["refresh_token"] as? String,
              let expiresIn = json?["expires_in"] as? Int,
              let idToken = json?["id_token"] as? String else {
            throw AuthError.invalidCredentials
        }

        return SpotifyTokens(accessToken: accessToken, refreshToken: refreshToken, idToken: idToken, expiresIn: expiresIn)
    }

    func refreshToken(refreshToken: String) async throws -> SpotifyTokens {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let body = [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": clientID,
            "client_secret": clientSecret
        ].map { "\($0.key)=\($0.value)" }.joined(separator: "&")

        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        guard let accessToken = json?["access_token"] as? String,
              let newRefreshToken = json?["refresh_token"] as? String ?? refreshToken,
              let expiresIn = json?["expires_in"] as? Int,
              let idToken = json?["id_token"] as? String else {
            throw AuthError.tokenExpired
        }

        return SpotifyTokens(accessToken: accessToken, refreshToken: newRefreshToken, idToken: idToken, expiresIn: expiresIn)
    }

    func fetchProfile(accessToken: String) async throws -> SpotifyProfile {
        var request = URLRequest(url: URL(string: "https://api.spotify.com/v1/me")!)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(SpotifyProfile.self, from: data)
    }
}

struct SpotifyProfile: Codable {
    let id: String
    let displayName: String?
    let email: String?
    let images: [SpotifyImage]?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case email
        case images
    }
}

struct SpotifyImage: Codable {
    let url: String
    let height: Int?
    let width: Int?
}

// MARK: - Real Playback Service (MusicKit)

final class MusicKitPlaybackService: PlaybackServiceProtocol {
    @Published var playbackState: PlaybackState = .stopped
    @Published var currentTrack: Track?
    @Published var queue: [Track] = []
    @Published var queueIndex: Int = 0
    @Published var shuffleEnabled: Bool = false
    @Published var repeatMode: RepeatMode = .off
    @Published var volume: Float = 0.8
    @Published var position: TimeInterval = 0
    @Published var duration: TimeInterval = 0

    var statePublisher: AnyPublisher<PlaybackState, Never> { $playbackState.eraseToAnyPublisher() }
    var trackPublisher: AnyPublisher<Track?, Never> { $currentTrack.eraseToAnyPublisher() }
    var positionPublisher: AnyPublisher<TimeInterval, Never> { $position.eraseToAnyPublisher() }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return position / duration
    }

    private let player = ApplicationMusicPlayer.shared
    private var positionObserver: Task<Void, Never>?
    private var stateObserver: Task<Void, Never>?
    private var currentTrackID: MusicItemID?

    init() {
        setupObservers()
    }

    private func setupObservers() {
        // Observe player state
        stateObserver = Task {
            for await state in player.state.objectWillChangeSequence() {
                await MainActor.run {
                    self.playbackState = mapPlaybackState(state.playbackStatus)
                }
            }
        }

        // Observe current entry
        stateObserver = Task {
            for await entry in player.queue.currentEntry.objectWillChangeSequence() {
                await MainActor.run {
                    if let entry = entry {
                        self.handleCurrentEntryChange(entry)
                    }
                }
            }
        }
    }

    private func mapPlaybackStatus(_ status: MusicKit.PlaybackStatus) -> PlaybackState {
        switch status {
        case .playing: return .playing
        case .paused: return .paused
        case .stopped: return .stopped
        case .interrupted: return .paused
        case .seekingForward, .seekingBackward: return .playing
        @unknown default: return .stopped
        }
    }

    private func handleCurrentEntryChange(_ entry: MusicPlayer.Queue.Entry) {
        guard let item = entry.item as? MusicKit.Track else { return }

        let track = Track(
            id: item.id.rawValue,
            serviceID: item.id.rawValue,
            service: .appleMusic,
            title: item.title,
            artist: item.artistName,
            albumTitle: item.albumTitle,
            artworkURL: item.artwork?.url(width: 300, height: 300)?.absoluteString,
            durationMS: Int(item.duration?.converted(to: .seconds).value ?? 0) * 1000,
            trackNumber: item.trackNumber,
            discNumber: item.discNumber,
            isExplicit: item.contentRating == .explicit,
            previewURL: item.previewAssets?.first?.url?.absoluteString,
            serviceURL: "https://music.apple.com/track/\(item.id.rawValue)",
            createdAt: Date()
        )

        currentTrack = track
        duration = item.duration?.converted(to: .seconds).value ?? 0

        // Start position tracking
        startPositionTracking()
    }

    private func startPositionTracking() {
        positionObserver?.cancel()
        positionObserver = Task {
            while !Task.isCancelled {
                do {
                    let time = try await player.playbackTime
                    await MainActor.run {
                        self.position = time.converted(to: .seconds).value
                    }
                } catch {
                    break
                }
                try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
            }
        }
    }

    func play(track: Track, queue: [Track], index: Int) async throws {
        self.queue = queue
        self.queueIndex = index
        self.currentTrack = track

        let musicTracks = queue.compactMap { track -> MusicKit.Track? in
            // In production, fetch actual MusicKit tracks
            return nil
        }

        // For now, use the track ID directly
        let musicItemID = MusicItemID(rawValue: track.serviceID)
        let request = MusicCatalogResourceRequest<MusicKit.Track>(matching: \.id, equalTo: musicItemID)
        let response = try await request.response()

        if let musicTrack = response.items.first {
            player.queue = ApplicationMusicPlayer.Queue(for: [musicTrack], startingAt: musicTrack)
            try await player.play()
        }
    }

    func playPause() async throws {
        switch playbackState {
        case .playing:
            player.pause()
        case .paused, .stopped:
            try await player.play()
        }
    }

    func next() async throws {
        player.skipToNextEntry()
    }

    func previous() async throws {
        player.skipToPreviousEntry()
    }

    func seek(to position: TimeInterval) async throws {
        let time = TimeInterval(position)
        try await player.seek(to: time)
    }

    func setVolume(_ volume: Float) async throws {
        self.volume = volume
        // MusicKit uses system volume
    }

    func toggleShuffle() async throws {
        shuffleEnabled.toggle()
        player.shuffleMode = shuffleEnabled ? .songs : .off
    }

    func toggleRepeat() async throws {
        switch repeatMode {
        case .off: repeatMode = .all; player.repeatMode = .all
        case .all: repeatMode = .one; player.repeatMode = .one
        case .one: repeatMode = .off; player.repeatMode = .off
        }
    }

    func stop() {
        player.stop()
        playbackState = .stopped
        currentTrack = nil
        queue = []
        queueIndex = 0
        position = 0
        duration = 0
        positionObserver?.cancel()
    }
}

// MARK: - Real Library Service (MusicKit + Spotify)

final class MusicKitLibraryService: LibraryServiceProtocol {
    private let supabaseClient: SupabaseClient

    init(supabaseClient: SupabaseClient) {
        self.supabaseClient = supabaseClient
    }

    func fetchAlbums(service: StreamingService, forceRefresh: Bool) async throws -> [Album] {
        if service == .appleMusic {
            return try await fetchAppleMusicAlbums()
        } else {
            return try await fetchSpotifyAlbums()
        }
    }

    func fetchArtists(service: StreamingService, forceRefresh: Bool) async throws -> [Artist] {
        if service == .appleMusic {
            return try await fetchAppleMusicArtists()
        } else {
            return try await fetchSpotifyArtists()
        }
    }

    func fetchPlaylists(service: StreamingService, forceRefresh: Bool) async throws -> [Playlist] {
        if service == .appleMusic {
            return try await fetchAppleMusicPlaylists()
        } else {
            return try await fetchSpotifyPlaylists()
        }
    }

    func fetchArtistDetail(id: String, service: StreamingService) async throws -> Artist {
        if service == .appleMusic {
            let request = MusicCatalogResourceRequest<MusicKit.Artist>(matching: \.id, equalTo: MusicItemID(rawValue: id))
            let response = try await request.response()
            guard let artist = response.items.first else { throw LibraryError.notFound }
            return mapAppleMusicArtist(artist)
        } else {
            return try await fetchSpotifyArtistDetail(id: id)
        }
    }

    func search(query: String, service: StreamingService) async throws -> ([Album], [Artist], [Playlist], [Track]) {
        if service == .appleMusic {
            return try await searchAppleMusic(query: query)
        } else {
            return try await searchSpotify(query: query)
        }
    }

    // MARK: - Apple Music Implementation

    private func fetchAppleMusicAlbums() async throws -> [Album] {
        let request = MusicLibraryRequest<MusicKit.Album>()
        let response = try await request.response()
        return response.items.map(mapAppleMusicAlbum)
    }

    private func fetchAppleMusicArtists() async throws -> [Artist] {
        let request = MusicLibraryRequest<MusicKit.Artist>()
        let response = try await request.response()
        return response.items.map(mapAppleMusicArtist)
    }

    private func fetchAppleMusicPlaylists() async throws -> [Playlist] {
        let request = MusicLibraryRequest<MusicKit.Playlist>()
        let response = try await request.response()
        return response.items.map(mapAppleMusicPlaylist)
    }

    private func searchAppleMusic(query: String) async throws -> ([Album], [Artist], [Playlist], [Track]) {
        var request = MusicCatalogSearchRequest(term: query, types: [MusicKit.Album.self, MusicKit.Artist.self, MusicKit.Playlist.self, MusicKit.Track.self])
        request.limit = 20
        let response = try await request.response()

        let albums = response.albums.map(mapAppleMusicAlbum)
        let artists = response.artists.map(mapAppleMusicArtist)
        let playlists = response.playlists.map(mapAppleMusicPlaylist)
        let tracks = response.tracks.map(mapAppleMusicTrack)

        return (albums, artists, playlists, tracks)
    }

    // MARK: - Spotify Implementation (using user's access token)

    private func fetchSpotifyAlbums() async throws -> [Album] {
        // Implementation would use Spotify API with user's token
        return []
    }

    private func fetchSpotifyArtists() async throws -> [Artist] {
        return []
    }

    private func fetchSpotifyPlaylists() async throws -> [Playlist] {
        return []
    }

    private func fetchSpotifyArtistDetail(id: String) async throws -> Artist {
        // Implementation would use Spotify API
        throw LibraryError.notImplemented
    }

    private func searchSpotify(query: String) async throws -> ([Album], [Artist], [Playlist], [Track]) {
        // Implementation would use Spotify API
        return ([], [], [], [])
    }

    // MARK: - Mapping Functions

    private func mapAppleMusicAlbum(_ album: MusicKit.Album) -> Album {
        Album(
            id: album.id.rawValue,
            serviceID: album.id.rawValue,
            service: .appleMusic,
            title: album.title,
            artist: album.artistName,
            artworkURL: album.artwork?.url(width: 300, height: 300)?.absoluteString,
            releaseDate: album.releaseDate,
            trackCount: album.trackCount,
            genre: album.genres.first,
            isCompilation: album.isCompilation,
            createdAt: Date()
        )
    }

    private func mapAppleMusicArtist(_ artist: MusicKit.Artist) -> Artist {
        Artist(
            id: artist.id.rawValue,
            serviceID: artist.id.rawValue,
            service: .appleMusic,
            name: artist.name,
            bio: artist.genreNames.joined(separator: ", "),
            heroImageURL: artist.artwork?.url(width: 600, height: 600)?.absoluteString,
            createdAt: Date()
        )
    }

    private func mapAppleMusicPlaylist(_ playlist: MusicKit.Playlist) -> Playlist {
        Playlist(
            id: playlist.id.rawValue,
            serviceID: playlist.id.rawValue,
            service: .appleMusic,
            name: playlist.name,
            artworkURL: playlist.artwork?.url(width: 300, height: 300)?.absoluteString,
            trackIDs: [], // Would need to fetch tracks separately
            ownerName: playlist.curatorName,
            description: playlist.description?.standard,
            createdAt: Date()
        )
    }

    private func mapAppleMusicTrack(_ track: MusicKit.Track) -> Track {
        Track(
            id: track.id.rawValue,
            serviceID: track.id.rawValue,
            service: .appleMusic,
            title: track.title,
            artist: track.artistName,
            albumTitle: track.albumTitle,
            artworkURL: track.artwork?.url(width: 300, height: 300)?.absoluteString,
            durationMS: Int(track.duration?.converted(to: .seconds).value ?? 0) * 1000,
            trackNumber: track.trackNumber,
            discNumber: track.discNumber,
            isExplicit: track.contentRating == .explicit,
            previewURL: track.previewAssets?.first?.url?.absoluteString,
            serviceURL: "https://music.apple.com/track/\(track.id.rawValue)",
            createdAt: Date()
        )
    }
}

enum LibraryError: Error {
    case notFound
    case notImplemented
    case unauthorized
}

// MARK: - Real Purchase Service (StoreKit 2)

final class StoreKitPurchaseService: PurchaseServiceProtocol {
    private var products: [PurchaseProduct: ProductInfo] = [:]
    private var transactionListener: Task<Void, Never>?

    init() {
        startTransactionListener()
    }

    deinit {
        transactionListener?.cancel()
    }

    private func startTransactionListener() {
        transactionListener = Task.detached { [weak self] in
            for await result in Transaction.updates {
                if let transaction = try? await self?.verifyTransaction(result) {
                    await self?.handleVerifiedTransaction(transaction)
                    await transaction.finish()
                }
            }
        }
    }

    func fetchProducts() async throws -> [PurchaseProduct: ProductInfo] {
        let productIDs = PurchaseProduct.allCases.map { $0.storeKitProductID }
        let storeProducts = try await Product.products(for: productIDs)

        var result: [PurchaseProduct: ProductInfo] = [:]
        for storeProduct in storeProducts {
            if let product = PurchaseProduct.fromStoreKitProductID(storeProduct.id) {
                let info = ProductInfo(
                    id: product,
                    displayName: storeProduct.displayName,
                    description: storeProduct.description,
                    price: storeProduct.displayPrice,
                    isSubscription: storeProduct.type == .autoRenewable
                )
                result[product] = info
            }
        }

        self.products = result
        return result
    }

    func purchase(_ product: PurchaseProduct) async throws -> Purchase {
        guard let productInfo = products[product] else {
            throw PurchaseError.productNotFound
        }

        let storeProduct = try await Product.products(for: [product.storeKitProductID]).first
        guard let storeProduct = storeProduct else {
            throw PurchaseError.productNotFound
        }

        let result = try await storeProduct.purchase()

        switch result {
        case .success(let verification):
            let transaction = try await verifyTransaction(verification)
            await transaction.finish()

            return Purchase(
                id: UUID(),
                userID: UUID(), // Would be current user
                productID: product,
                transactionID: transaction.id,
                originalTransactionID: transaction.originalID,
                status: .verified,
                purchasedAt: transaction.purchaseDate,
                expiresAt: transaction.expirationDate,
                verifiedAt: Date(),
                environment: transaction.environment.rawValue,
                rawReceipt: nil,
                createdAt: Date(),
                updatedAt: Date()
            )

        case .userCancelled:
            throw PurchaseError.userCancelled

        case .pending:
            throw PurchaseError.pending

        @unknown default:
            throw PurchaseError.unknown
        }
    }

    func restorePurchases() async throws -> [Purchase] {
        try await AppStore.sync()

        var purchases: [Purchase] = []
        for await result in Transaction.currentEntitlements {
            if let transaction = try? await verifyTransaction(result) {
                if let product = PurchaseProduct.fromStoreKitProductID(transaction.productID) {
                    purchases.append(Purchase(
                        id: UUID(),
                        userID: UUID(),
                        productID: product,
                        transactionID: transaction.id,
                        originalTransactionID: transaction.originalID,
                        status: .verified,
                        purchasedAt: transaction.purchaseDate,
                        expiresAt: transaction.expirationDate,
                        verifiedAt: Date(),
                        environment: transaction.environment.rawValue,
                        rawReceipt: nil,
                        createdAt: Date(),
                        updatedAt: Date()
                    ))
                }
            }
        }
        return purchases
    }

    func verifyReceipt(transactionID: String, productID: PurchaseProduct) async throws -> Bool {
        // Server-side verification would happen here
        // For now, verify locally
        for await result in Transaction.currentEntitlements {
            if let transaction = try? await verifyTransaction(result),
               transaction.id == UInt64(transactionID) ?? 0 {
                return true
            }
        }
        return false
    }

    private func verifyTransaction(_ verification: VerificationResult<Transaction>) async throws -> Transaction {
        switch verification {
        case .verified(let transaction):
            return transaction
        case .unverified(_, let error):
            throw PurchaseError.verificationFailed(error)
        }
    }

    private func handleVerifiedTransaction(_ transaction: Transaction) async {
        // Send to backend for server-side validation
        print("[Purchase] Verified transaction: \(transaction.id) for \(transaction.productID)")
    }
}

enum PurchaseError: Error {
    case productNotFound
    case userCancelled
    case pending
    case verificationFailed(Error)
    case unknown
}

extension PurchaseProduct {
    var storeKitProductID: String {
        switch self {
        case .proLifetime: return "com.vinyl.pro.lifetime"
        case .premiumMonthly: return "com.vinyl.premium.monthly"
        case .premiumCYearly: return "com.vinyl.premium.yearly"
        }
    }

    static func fromStoreKitProductID(_ id: String) -> PurchaseProduct? {
        switch id {
        case "com.vinyl.pro.lifetime": return .proLifetime
        case "com.vinyl.premium.monthly": return .premiumMonthly
        case "com.vinyl.premium.yearly": return .premiumCYearly
        default: return nil
        }
    }
}

// MARK: - Production Service Container

extension ServiceContainer {
    static func production(supabaseURL: String, supabaseKey: String) -> ServiceContainer {
        let client = SupabaseClient(supabaseURL: URL(string: supabaseURL)!, supabaseKey: supabaseKey)

        return ServiceContainer(
            auth: MusicKitAuthService(supabaseClient: client),
            library: MusicKitLibraryService(supabaseClient: client),
            playback: MusicKitPlaybackService(),
            vinylStyle: MockVinylStyleService(), // Still mock for now
            purchase: StoreKitPurchaseService(),
            widget: MockWidgetService(),
            shareCard: MockShareCardService(),
            settings: MockSettingsService(),
            analytics: MockAnalyticsService(),
            crashReporting: MockCrashReportingService()
        )
    }
}