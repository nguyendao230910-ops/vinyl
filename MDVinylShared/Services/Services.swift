//
//  Services.swift
//  MDVinylShared
//
//  Service protocols and mock implementations for clean-room development.
//  Real implementations swap in via dependency injection.
//

import Foundation
import Combine
import SwiftUI
import MusicKit
import SpotifyiOS // Hypothetical - actual import depends on SDK

// MARK: - Service Protocols

protocol AuthServiceProtocol {
    var currentUser: User? { get }
    var isAuthenticated: Bool { get }
    func signInWithAppleMusic(userToken: String) async throws -> User
    func signInWithSpotify(code: String, codeVerifier: String) async throws -> User
    func signOut() async throws
    func enterDemoMode() -> User
    func refreshTokens() async throws
}

protocol LibraryServiceProtocol {
    func fetchAlbums(service: StreamingService, forceRefresh: Bool) async throws -> [Album]
    func fetchArtists(service: StreamingService, forceRefresh: Bool) async throws -> [Artist]
    func fetchPlaylists(service: StreamingService, forceRefresh: Bool) async throws -> [Playlist]
    func fetchArtistDetail(id: String, service: StreamingService) async throws -> Artist
    func search(query: String, service: StreamingService) async throws -> ([Album], [Artist], [Playlist], [Track])
}

protocol PlaybackServiceProtocol {
    var playbackState: PlaybackState { get }
    var currentTrack: Track? { get }
    var queue: [Track] { get }
    var queueIndex: Int { get }
    var shuffleEnabled: Bool { get set }
    var repeatMode: RepeatMode { get set }
    var volume: Float { get set }
    var position: TimeInterval { get }
    var duration: TimeInterval { get }
    var progress: Double { get }

    var statePublisher: AnyPublisher<PlaybackState, Never> { get }
    var trackPublisher: AnyPublisher<Track?, Never> { get }
    var positionPublisher: AnyPublisher<TimeInterval, Never> { get }

    func play(track: Track, queue: [Track], index: Int) async throws
    func playPause() async throws
    func next() async throws
    func previous() async throws
    func seek(to position: TimeInterval) async throws
    func setVolume(_ volume: Float) async throws
    func toggleShuffle() async throws
    func toggleRepeat() async throws
    func stop()
}

protocol VinylStyleServiceProtocol {
    func fetchAllStyles() async throws -> [VinylStyle]
    func getUserStyles(for userID: UUID) async throws -> [VinylStyleID]
    func unlockStyle(_ styleID: VinylStyleID, for userID: UUID) async throws
}

protocol PurchaseServiceProtocol {
    func fetchProducts() async throws -> [PurchaseProduct: ProductInfo]
    func purchase(_ product: PurchaseProduct) async throws -> Purchase
    func restorePurchases() async throws -> [Purchase]
    func verifyReceipt(transactionID: String, productID: PurchaseProduct) async throws -> Bool
}

struct ProductInfo {
    let id: PurchaseProduct
    let displayName: String
    let description: String
    let price: String
    let isSubscription: Bool
}

protocol WidgetServiceProtocol {
    func generateTimeline(for userID: UUID, size: WidgetSize) async throws -> [WidgetTimelineEntry]
    func updateWidgetConfig(_ config: WidgetConfig) async throws
    func fetchWidgetConfigs(for userID: UUID) async throws -> [WidgetConfig]
}

protocol ShareCardServiceProtocol {
    func generateShareCard(track: Track, templateID: String, style: VinylStyleID) async throws -> ShareCard
    func fetchTemplates() -> [ShareCardTemplate]
}

struct ShareCardTemplate: Identifiable {
    let id: String
    let name: String
    let previewImage: String
    let canvasSize: CGSize
}

protocol SettingsServiceProtocol {
    func updateVinylStyle(_ styleID: VinylStyleID) async throws
    func updateThemeColor(_ color: String) async throws
    func updateLabelColor(_ color: String) async throws
    func updateColorScheme(_ scheme: String) async throws
    func updatePreferredService(_ service: StreamingService?) async throws
    func toggleDemoMode(_ enabled: Bool) async throws
}

protocol AnalyticsServiceProtocol {
    func trackEvent(_ name: String, properties: [String: String]?)
    func trackScreen(_ name: String)
    func identifyUser(_ userID: UUID)
}

protocol CrashReportingServiceProtocol {
    func recordError(_ error: Error, context: [String: String]?)
    func setUserContext(_ userID: UUID?)
}

// MARK: - Mock Implementations (for development)

final class MockAuthService: AuthServiceProtocol {
    @Published var currentUser: User?
    var isAuthenticated: Bool { currentUser != nil }

    private let demoUser = User(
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

    func signInWithAppleMusic(userToken: String) async throws -> User {
        try await Task.sleep(nanoseconds: 500_000_000) // Simulate network
        var user = demoUser
        user.appleMusicToken = userToken
        user.demoMode = false
        user.hasSeenOnboarding = true
        currentUser = user
        return user
    }

    func signInWithSpotify(code: String, codeVerifier: String) async throws -> User {
        try await Task.sleep(nanoseconds: 500_000_000)
        var user = demoUser
        user.spotifyAccessToken = "mock_access_token"
        user.spotifyRefreshToken = "mock_refresh_token"
        user.spotifyTokenExpiresAt = Date().addingTimeInterval(3600)
        user.demoMode = false
        user.hasSeenOnboarding = true
        currentUser = user
        return user
    }

    func signOut() async throws {
        currentUser = nil
    }

    func enterDemoMode() -> User {
        currentUser = demoUser
        return demoUser
    }

    func refreshTokens() async throws {
        // Mock: no-op
    }
}

final class MockLibraryService: LibraryServiceProtocol {
    private var cachedAlbums: [StreamingService: [Album]] = [:]
    private var cachedArtists: [StreamingService: [Artist]] = [:]
    private var cachedPlaylists: [StreamingService: [Playlist]] = [:]

    func fetchAlbums(service: StreamingService, forceRefresh: Bool) async throws -> [Album] {
        try await Task.sleep(nanoseconds: 300_000_000)
        if cachedAlbums[service] == nil || forceRefresh {
            cachedAlbums[service] = Album.demoAlbums
        }
        return cachedAlbums[service] ?? []
    }

    func fetchArtists(service: StreamingService, forceRefresh: Bool) async throws -> [Artist] {
        try await Task.sleep(nanoseconds: 300_000_000)
        if cachedArtists[service] == nil || forceRefresh {
            cachedArtists[service] = [
                Artist(id: "artist-m83", serviceID: "artist-m83", service: service, name: "M83", bio: "French electronic music project", heroImageURL: nil),
                Artist(id: "artist-daft", serviceID: "artist-daft", service: service, name: "Daft Punk", bio: "French electronic music duo", heroImageURL: nil),
                Artist(id: "artist-tame", serviceID: "artist-tame", service: service, name: "Tame Impala", bio: "Australian psychedelic music project", heroImageURL: nil),
            ]
        }
        return cachedArtists[service] ?? []
    }

    func fetchPlaylists(service: StreamingService, forceRefresh: Bool) async throws -> [Playlist] {
        try await Task.sleep(nanoseconds: 300_000_000)
        if cachedPlaylists[service] == nil || forceRefresh {
            cachedPlaylists[service] = [
                Playlist(id: "pl-1", serviceID: "pl-1", service: service, name: "Chill Vibes", artworkURL: nil, trackIDs: Track.demoTracks.map(\.id), ownerName: "You"),
                Playlist(id: "pl-2", serviceID: "pl-2", service: service, name: "Workout Mix", artworkURL: nil, trackIDs: Track.demoTracks.map(\.id), ownerName: "You"),
            ]
        }
        return cachedPlaylists[service] ?? []
    }

    func fetchArtistDetail(id: String, service: StreamingService) async throws -> Artist {
        try await Task.sleep(nanoseconds: 200_000_000)
        return Artist(id: id, serviceID: id, service: service, name: "M83", bio: "M83 is a French electronic music project formed in 2001.", heroImageURL: nil)
    }

    func search(query: String, service: StreamingService) async throws -> ([Album], [Artist], [Playlist], [Track]) {
        try await Task.sleep(nanoseconds: 400_000_000)
        let albums = try await fetchAlbums(service: service, forceRefresh: false)
        let artists = try await fetchArtists(service: service, forceRefresh: false)
        let playlists = try await fetchPlaylists(service: service, forceRefresh: false)
        let tracks = Track.demoTracks
        return (albums, artists, playlists, tracks)
    }
}

final class MockPlaybackService: PlaybackServiceProtocol {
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

    private var positionTimer: Timer?

    func play(track: Track, queue: [Track], index: Int) async throws {
        self.queue = queue
        self.queueIndex = index
        self.currentTrack = track
        self.duration = TimeInterval(track.durationMS) / 1000
        self.position = 0
        self.playbackState = .playing
        startPositionTimer()
    }

    func playPause() async throws {
        switch playbackState {
        case .playing:
            playbackState = .paused
            stopPositionTimer()
        case .paused:
            playbackState = .playing
            startPositionTimer()
        default:
            if let track = currentTrack {
                try await play(track: track, queue: queue, index: queueIndex)
            }
        }
    }

    func next() async throws {
        guard !queue.isEmpty else { return }
        var nextIndex = queueIndex + 1
        if nextIndex >= queue.count {
            nextIndex = repeatMode == .all ? 0 : queue.count - 1
        }
        if nextIndex < queue.count {
            try await play(track: queue[nextIndex], queue: queue, index: nextIndex)
        }
    }

    func previous() async throws {
        guard !queue.isEmpty else { return }
        var prevIndex = queueIndex - 1
        if prevIndex < 0 {
            prevIndex = repeatMode == .all ? queue.count - 1 : 0
        }
        if prevIndex >= 0 {
            try await play(track: queue[prevIndex], queue: queue, index: prevIndex)
        }
    }

    func seek(to position: TimeInterval) async throws {
        self.position = min(max(position, 0), duration)
    }

    func setVolume(_ volume: Float) async throws {
        self.volume = min(max(volume, 0), 1)
    }

    func toggleShuffle() async throws {
        shuffleEnabled.toggle()
        if shuffleEnabled {
            queue.shuffle()
            if let current = currentTrack, let newIndex = queue.firstIndex(where: { $0.id == current.id }) {
                queueIndex = newIndex
            }
        }
    }

    func toggleRepeat() async throws {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func stop() {
        playbackState = .stopped
        currentTrack = nil
        queue = []
        queueIndex = 0
        position = 0
        duration = 0
        stopPositionTimer()
    }

    private func startPositionTimer() {
        stopPositionTimer()
        positionTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, self.playbackState == .playing else { return }
            self.position = min(self.position + 0.1, self.duration)
            if self.position >= self.duration {
                Task { try? await self.next() }
            }
        }
    }

    private func stopPositionTimer() {
        positionTimer?.invalidate()
        positionTimer = nil
    }
}

final class MockVinylStyleService: VinylStyleServiceProtocol {
    func fetchAllStyles() async throws -> [VinylStyle] {
        try await Task.sleep(nanoseconds: 100_000_000)
        return VinylStyle.allStyles
    }

    func getUserStyles(for userID: UUID) async throws -> [VinylStyleID] {
        try await Task.sleep(nanoseconds: 50_000_000)
        // Free user gets liquid and pearl
        return [.liquid, .pearl]
    }

    func unlockStyle(_ styleID: VinylStyleID, for userID: UUID) async throws {
        try await Task.sleep(nanoseconds: 200_000_000)
        // Mock: just succeed
    }
}

final class MockPurchaseService: PurchaseServiceProtocol {
    func fetchProducts() async throws -> [PurchaseProduct: ProductInfo] {
        try await Task.sleep(nanoseconds: 200_000_000)
        return [
            .proLifetime: ProductInfo(id: .proLifetime, displayName: "Pro Lifetime", description: "All vinyl styles, no ads, forever", price: "$14.99", isSubscription: false),
            .premiumMonthly: ProductInfo(id: .premiumMonthly, displayName: "Premium Monthly", description: "Premium styles + features monthly", price: "$5.99/mo", isSubscription: true),
            .premiumCYearly: ProductInfo(id: .premiumCYearly, displayName: "Premium C Yearly", description: "Premium C features yearly", price: "$9.99/yr", isSubscription: true),
        ]
    }

    func purchase(_ product: PurchaseProduct) async throws -> Purchase {
        try await Task.sleep(nanoseconds: 1_000_000_000)
        return Purchase(
            id: UUID(),
            userID: UUID(),
            productID: product,
            transactionID: "mock_txn_\(UUID().uuidString.prefix(8))",
            originalTransactionID: nil,
            status: .verified,
            purchasedAt: Date(),
            expiresAt: product.isSubscription ? Date().addingTimeInterval(3600 * 24 * 30) : nil,
            verifiedAt: Date(),
            environment: "sandbox",
            rawReceipt: nil,
            createdAt: Date(),
            updatedAt: Date()
        )
    }

    func restorePurchases() async throws -> [Purchase] {
        try await Task.sleep(nanoseconds: 500_000_000)
        return []
    }

    func verifyReceipt(transactionID: String, productID: PurchaseProduct) async throws -> Bool {
        try await Task.sleep(nanoseconds: 300_000_000)
        return true
    }
}

final class MockWidgetService: WidgetServiceProtocol {
    func generateTimeline(for userID: UUID, size: WidgetSize) async throws -> [WidgetTimelineEntry] {
        try await Task.sleep(nanoseconds: 100_000_000)
        var entries: [WidgetTimelineEntry] = []
        let now = Date()
        let track = Track.demoTrack

        // Generate entries for next 8 hours (WidgetKit budget)
        for hour in 0..<8 {
            let date = now.addingTimeInterval(TimeInterval(hour * 3600))
            entries.append(WidgetTimelineEntry(
                date: date,
                track: track,
                isPlaying: hour % 2 == 0,
                progress: Double(hour % 4) * 0.25,
                vinylStyleID: .liquid,
                size: size,
                style: .classic,
                backgroundType: .blur,
                showArtwork: true,
                showControls: true
            ))
        }
        return entries
    }

    func updateWidgetConfig(_ config: WidgetConfig) async throws {
        try await Task.sleep(nanoseconds: 100_000_000)
    }

    func fetchWidgetConfigs(for userID: UUID) async throws -> [WidgetConfig] {
        try await Task.sleep(nanoseconds: 100_000_000)
        return [
            WidgetConfig(id: UUID(), userID: userID, size: .medium, style: .classic, showControls: true, showArtwork: true, backgroundType: .blur, vinylStyleID: .liquid, sortOrder: 0, createdAt: Date(), updatedAt: Date())
        ]
    }
}

final class MockShareCardService: ShareCardServiceProtocol {
    func generateShareCard(track: Track, templateID: String, style: VinylStyleID) async throws -> ShareCard {
        try await Task.sleep(nanoseconds: 500_000_000)
        return ShareCard(
            id: UUID(),
            userID: UUID(),
            templateID: templateID,
            trackServiceID: track.id,
            trackService: track.service,
            backgroundStyle: style.rawValue,
            exportedImageURL: "https://example.com/share/\(UUID().uuidString).png",
            expiresAt: Date().addingTimeInterval(3600 * 24 * 30),
            createdAt: Date()
        )
    }

    func fetchTemplates() -> [ShareCardTemplate] {
        return [
            ShareCardTemplate(id: "vinyl_classic", name: "Vinyl Classic", previewImage: "share_vinyl", canvasSize: CGSize(width: 1080, height: 1080)),
            ShareCardTemplate(id: "minimal", name: "Minimal", previewImage: "share_minimal", canvasSize: CGSize(width: 1080, height: 1080)),
            ShareCardTemplate(id: "stories", name: "Stories", previewImage: "share_stories", canvasSize: CGSize(width: 1080, height: 1920)),
        ]
    }
}

final class MockSettingsService: SettingsServiceProtocol {
    @Published var user: User?

    func updateVinylStyle(_ styleID: VinylStyleID) async throws {
        user?.vinylStyleID = styleID
        user?.updatedAt = Date()
    }

    func updateThemeColor(_ color: String) async throws {
        user?.themeColor = color
        user?.updatedAt = Date()
    }

    func updateLabelColor(_ color: String) async throws {
        user?.labelColor = color
        user?.updatedAt = Date()
    }

    func updateColorScheme(_ scheme: String) async throws {
        user?.colorScheme = scheme
        user?.updatedAt = Date()
    }

    func updatePreferredService(_ service: StreamingService?) async throws {
        user?.preferredService = service
        user?.updatedAt = Date()
    }

    func toggleDemoMode(_ enabled: Bool) async throws {
        user?.demoMode = enabled
        user?.updatedAt = Date()
    }
}

final class MockAnalyticsService: AnalyticsServiceProtocol {
    func trackEvent(_ name: String, properties: [String: String]?) {
        print("[Analytics] \(name): \(properties ?? [:])")
    }

    func trackScreen(_ name: String) {
        print("[Analytics] Screen: \(name)")
    }

    func identifyUser(_ userID: UUID) {
        print("[Analytics] Identify: \(userID)")
    }
}

final class MockCrashReportingService: CrashReportingServiceProtocol {
    func recordError(_ error: Error, context: [String: String]?) {
        print("[CrashReporting] \(error): \(context ?? [:])")
    }

    func setUserContext(_ userID: UUID?) {
        print("[CrashReporting] User: \(userID?.uuidString ?? "anonymous")")
    }
}

// MARK: - Service Container (Dependency Injection)

final class ServiceContainer: ObservableObject {
    let auth: AuthServiceProtocol
    let library: LibraryServiceProtocol
    let playback: PlaybackServiceProtocol
    let vinylStyle: VinylStyleServiceProtocol
    let purchase: PurchaseServiceProtocol
    let widget: WidgetServiceProtocol
    let shareCard: ShareCardServiceProtocol
    let settings: SettingsServiceProtocol
    let analytics: AnalyticsServiceProtocol
    let crashReporting: CrashReportingServiceProtocol

    init(
        auth: AuthServiceProtocol = MockAuthService(),
        library: LibraryServiceProtocol = MockLibraryService(),
        playback: PlaybackServiceProtocol = MockPlaybackService(),
        vinylStyle: VinylStyleServiceProtocol = MockVinylStyleService(),
        purchase: PurchaseServiceProtocol = MockPurchaseService(),
        widget: WidgetServiceProtocol = MockWidgetService(),
        shareCard: ShareCardServiceProtocol = MockShareCardService(),
        settings: SettingsServiceProtocol = MockSettingsService(),
        analytics: AnalyticsServiceProtocol = MockAnalyticsService(),
        crashReporting: CrashReportingServiceProtocol = MockCrashReportingService()
    ) {
        self.auth = auth
        self.library = library
        self.playback = playback
        self.vinylStyle = vinylStyle
        self.purchase = purchase
        self.widget = widget
        self.shareCard = shareCard
        self.settings = settings
        self.analytics = analytics
        self.crashReporting = crashReporting

        // Link settings service to auth user
        if let mockSettings = settings as? MockSettingsService,
           let mockAuth = auth as? MockAuthService {
            mockSettings.user = mockAuth.currentUser
            mockAuth.$currentUser.assign(to: &mockSettings.$user)
        }
    }

    // Factory for creating real services (to be implemented)
    static func production() -> ServiceContainer {
        // TODO: Replace with real implementations
        return ServiceContainer()
    }
}

// MARK: - Environment Key

struct ServicesKey: EnvironmentKey {
    static let defaultValue: ServiceContainer = ServiceContainer()
}

extension EnvironmentValues {
    var services: ServiceContainer {
        get { self[ServicesKey.self] }
        set { self[ServicesKey.self] = newValue }
    }
}