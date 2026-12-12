//
//  DomainModels.swift
//  MDVinylShared
//
//  Core domain models matching the database schema from architecture.md
//

import Foundation
import SwiftUI

// MARK: - Enums

enum PremiumTier: String, Codable, CaseIterable {
    case free = "free"
    case pro = "pro"
    case premium = "premium"
    case premiumC = "premium_c"

    var displayName: String {
        switch self {
        case .free: return "Free"
        case .pro: return "Pro (Lifetime)"
        case .premium: return "Premium (Monthly)"
        case .premiumC: return "Premium C (Yearly)"
        }
    }

    var price: String {
        switch self {
        case .free: return "Free"
        case .pro: return "$14.99"
        case .premium: return "$5.99/mo"
        case .premiumC: return $9.99/yr"
        }
    }
}

enum StreamingService: String, Codable, CaseIterable {
    case appleMusic = "apple_music"
    case spotify = "spotify"

    var displayName: String {
        switch self {
        case .appleMusic: return "Apple Music"
        case .spotify: return "Spotify"
        }
    }

    var iconName: String {
        switch self {
        case .appleMusic: return "apple.logo"
        case .spotify: return "spotify.logo" // Custom asset needed
        }
    }
}

enum VinylStyleID: String, Codable, CaseIterable {
    case liquid = "liquid"
    case sparkle = "sparkle"
    case glitter = "glitter"
    case holographic = "holographic"
    case pearl = "pearl"

    var displayName: String { rawValue.capitalized }

    var isPremium: Bool {
        switch self {
        case .liquid, .pearl: return false
        case .sparkle, .glitter, .holographic: return true
        }
    }

    var sortOrder: Int {
        switch self {
        case .liquid: return 1
        case .sparkle: return 2
        case .glitter: return 3
        case .holographic: return 4
        case .pearl: return 5
        }
    }

    var shaderParams: [String: Double] {
        switch self {
        case .liquid: return ["iridescence": 0.8, "viscosity": 0.6]
        case .sparkle: return ["particleDensity": 0.7, "sparkleSize": 0.02]
        case .glitter: return ["flakeScale": 1.2, "reflectivity": 0.9]
        case .holographic: return ["prismStrength": 1.0, "angleShift": 0.5]
        case .pearl: return ["luster": 0.7, "baseHue": 0.1]
        }
    }
}

enum WidgetSize: String, Codable, CaseIterable {
    case small = "small"
    case medium = "medium"
    case large = "large"
    case extraLarge = "extra_large"

    var displayName: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        case .extraLarge: return "Extra Large"
        }
    }

    var widgetFamily: String {
        switch self {
        case .small: return "systemSmall"
        case .medium: return "systemMedium"
        case .large: return "systemLarge"
        case .extraLarge: return "systemExtraLarge"
        }
    }
}

enum WidgetStyle: String, Codable, CaseIterable {
    case classic = "classic"
    case minimal = "minimal"
    case art = "art"
}

enum WidgetBackground: String, Codable, CaseIterable {
    case blur = "blur"
    case color = "color"
    case transparent = "transparent"
}

enum PurchaseProduct: String, Codable, CaseIterable {
    case proLifetime = "pro_lifetime"
    case premiumMonthly = "premium_monthly"
    case premiumCYearly = "premium_c_yearly"
}

enum PurchaseStatus: String, Codable {
    case pending = "pending"
    case verified = "verified"
    case failed = "failed"
    case refunded = "refunded"
    case expired = "expired"
}

enum RoonZoneStatus: String, Codable {
    case discovered = "discovered"
    case selected = "selected"
    case playing = "playing"
    case unavailable = "unavailable"
}

enum SyncStatus: String, Codable {
    case idle = "idle"
    case syncing = "syncing"
    case error = "error"
}

// MARK: - Core Models

struct User: Codable, Identifiable {
    let id: UUID
    var appleMusicToken: String?
    var spotifyAccessToken: String?
    var spotifyRefreshToken: String?
    var spotifyTokenExpiresAt: Date?
    var premiumTier: PremiumTier = .free
    var preferredService: StreamingService?
    var vinylStyleID: VinylStyleID = .liquid
    var themeColor: String = "#1a1a2e"
    var labelColor: String = "#ffffff"
    var colorScheme: String = "system" // light, dark, system
    var roonServerID: UUID?
    var roonZoneID: UUID?
    var hasSeenOnboarding: Bool = false
    var demoMode: Bool = false
    let createdAt: Date
    var updatedAt: Date
}

struct VinylStyle: Codable, Identifiable {
    let id: VinylStyleID
    let name: String
    let description: String
    let previewAssetURL: String
    let shaderParams: [String: Double]
    let isPremium: Bool
    let sortOrder: Int
    let createdAt: Date
}

struct UserVinylStyle: Codable, Identifiable {
    let id = UUID()
    let userID: UUID
    let styleID: VinylStyleID
    let acquiredAt: Date
    let source: String // free, purchase, promo
}

struct WidgetConfig: Codable, Identifiable {
    let id: UUID
    let userID: UUID
    var size: WidgetSize = .medium
    var style: WidgetStyle = .classic
    var showControls: Bool = true
    var showArtwork: Bool = true
    var backgroundType: WidgetBackground = .blur
    var backgroundColor: String?
    var vinylStyleID: VinylStyleID = .liquid
    var sortOrder: Int = 0
    let createdAt: Date
    var updatedAt: Date
}

struct ShareCard: Codable, Identifiable {
    let id: UUID
    let userID: UUID
    let templateID: String
    let trackServiceID: String
    let trackService: StreamingService
    let backgroundStyle: String
    var exportedImageURL: String?
    var expiresAt: Date?
    let createdAt: Date
}

struct Purchase: Codable, Identifiable {
    let id: UUID
    let userID: UUID
    let productID: PurchaseProduct
    let transactionID: String
    var originalTransactionID: String?
    var status: PurchaseStatus = .pending
    let purchasedAt: Date
    var expiresAt: Date?
    var verifiedAt: Date?
    let environment: String // sandbox, production
    var rawReceipt: Data?
    let createdAt: Date
    var updatedAt: Date
}

struct RoonServer: Codable, Identifiable {
    let id: UUID
    let userID: UUID
    var name: String
    var host: String
    var port: Int = 9100
    var token: String?
    var isActive: Bool = false
    let discoveredAt: Date
    var lastSeenAt: Date?
    let createdAt: Date
    var updatedAt: Date
}

struct RoonZone: Codable, Identifiable {
    let id: UUID
    let serverID: UUID
    var zoneID: String
    var name: String
    var outputID: String?
    var status: RoonZoneStatus = .discovered
    var nowPlayingTrackServiceID: String?
    var nowPlayingService: StreamingService?
    var updatedAt: Date
}

// MARK: - Music Models (from streaming APIs)

struct Track: Codable, Identifiable, Hashable {
    let id: String // Service-specific ID
    let serviceID: String
    let service: StreamingService
    let title: String
    let artist: String
    let artistID: String?
    let albumID: String?
    let albumTitle: String?
    let artworkURL: String?
    let durationMS: Int
    var isPlaying: Bool = false
    var queuePosition: Int?
    var artworkData: Data? // Cached locally

    var durationFormatted: String {
        let minutes = durationMS / 60000
        let seconds = (durationMS % 60000) / 1000
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct Album: Codable, Identifiable, Hashable {
    let id: String
    let serviceID: String
    let service: StreamingService
    let title: String
    let artist: String
    let artistID: String?
    let artworkURL: String?
    let trackCount: Int
    let releaseDate: Date?
    let genre: String?
    var artworkData: Data?
    var tracks: [Track] = []
}

struct Artist: Codable, Identifiable, Hashable {
    let id: String
    let serviceID: String
    let service: StreamingService
    let name: String
    let bio: String?
    let heroImageURL: String?
    var topTrackIDs: [String] = []
    var albumIDs: [String] = []
}

struct Playlist: Codable, Identifiable, Hashable {
    let id: String
    let serviceID: String
    let service: StreamingService
    let name: String
    let artworkURL: String?
    let trackIDs: [String]
    let ownerName: String?
    var artworkData: Data?
}

// MARK: - Sync State (for offline widget data)

struct SyncState: Codable {
    let userID: UUID
    var service: StreamingService
    var albums: [Album] = []
    var artists: [Artist] = []
    var tracks: [Track] = []
    var playlists: [Playlist] = []
    var lastFullSyncAt: Date?
    var lastIncrementalSyncAt: Date?
    var syncStatus: SyncStatus = .idle
    var syncError: String?
    let createdAt: Date
    var updatedAt: Date
}

// MARK: - Playback State

enum PlaybackState {
    case stopped
    case loading
    case playing
    case paused
    case buffering
    case error(String)
}

struct PlaybackContext {
    var currentTrack: Track?
    var queue: [Track] = []
    var queueIndex: Int = 0
    var shuffleEnabled: Bool = false
    var repeatMode: RepeatMode = .off
    var volume: Float = 1.0
    var position: TimeInterval = 0
    var duration: TimeInterval = 0
    var state: PlaybackState = .stopped
}

enum RepeatMode: String, CaseIterable {
    case off = "off"
    case one = "one"
    case all = "all"

    var iconName: String {
        switch self {
        case .off: return "repeat"
        case .one: return "repeat.1"
        case .all: return "repeat"
        }
    }
}

// MARK: - Widget Timeline Entry

struct WidgetTimelineEntry: Codable {
    let date: Date
    let track: Track?
    let isPlaying: Bool
    let progress: Double // 0-1
    let vinylStyleID: VinylStyleID
    let size: WidgetSize
    let style: WidgetStyle
    let backgroundType: WidgetBackground
    let backgroundColor: String?
    let showArtwork: Bool
    let showControls: Bool
    var relevance: TimelineEntryRelevance?

    init(date: Date = Date(), track: Track? = nil, isPlaying: Bool = false, progress: Double = 0,
         vinylStyleID: VinylStyleID = .liquid, size: WidgetSize = .medium,
         style: WidgetStyle = .classic, backgroundType: WidgetBackground = .blur,
         backgroundColor: String? = nil, showArtwork: Bool = true, showControls: Bool = true) {
        self.date = date
        self.track = track
        self.isPlaying = isPlaying
        self.progress = progress
        self.vinylStyleID = vinylStyleID
        self.size = size
        self.style = style
        self.backgroundType = backgroundType
        self.backgroundColor = backgroundColor
        self.showArtwork = showArtwork
        self.showControls = showControls
    }
}

struct TimelineEntryRelevance: Codable {
    let score: Float
    let duration: TimeInterval?
}

// MARK: - Demo Data

extension Track {
    static let demoTrack = Track(
        id: "demo-1",
        serviceID: "demo-1",
        service: .appleMusic,
        title: "Midnight City",
        artist: "M83",
        artistID: "artist-m83",
        albumID: "album-hurry-up",
        albumTitle: "Hurry Up, We're Dreaming",
        artworkURL: "https://example.com/artwork.jpg",
        durationMS: 240000
    )

    static let demoTracks = [
        demoTrack,
        Track(id: "demo-2", serviceID: "demo-2", service: .appleMusic, title: "Wait", artist: "M83", artistID: "artist-m83", albumID: "album-hurry-up", albumTitle: "Hurry Up, We're Dreaming", artworkURL: nil, durationMS: 360000),
        Track(id: "demo-3", serviceID: "demo-3", service: .appleMusic, title: "Steve McQueen", artist: "M83", artistID: "artist-m83", albumID: "album-hurry-up", albumTitle: "Hurry Up, We're Dreaming", artworkURL: nil, durationMS: 270000),
        Track(id: "demo-4", serviceID: "demo-4", service: .appleMusic, title: "Reunion", artist: "M83", artistID: "artist-m83", albumID: "album-hurry-up", albumTitle: "Hurry Up, We're Dreaming", artworkURL: nil, durationMS: 310000),
    ]
}

extension Album {
    static let demoAlbum = Album(
        id: "album-hurry-up",
        serviceID: "album-hurry-up",
        service: .appleMusic,
        title: "Hurry Up, We're Dreaming",
        artist: "M83",
        artistID: "artist-m83",
        artworkURL: "https://example.com/album.jpg",
        trackCount: 22,
        releaseDate: Date(),
        genre: "Electronic"
    )

    static let demoAlbums = [
        demoAlbum,
        Album(id: "album-2", serviceID: "album-2", service: .appleMusic, title: "Random Access Memories", artist: "Daft Punk", artistID: "artist-daft", artworkURL: nil, trackCount: 13, releaseDate: nil, genre: "Electronic"),
        Album(id: "album-3", serviceID: "album-3", service: .appleMusic, title: "Discovery", artist: "Daft Punk", artistID: "artist-daft", artworkURL: nil, trackCount: 14, releaseDate: nil, genre: "Electronic"),
        Album(id: "album-4", serviceID: "album-4", service: .appleMusic, title: "Currents", artist: "Tame Impala", artistID: "artist-tame", artworkURL: nil, trackCount: 13, releaseDate: nil, genre: "Psychedelic Rock"),
    ]
}

extension VinylStyle {
    static let allStyles: [VinylStyle] = VinylStyleID.allCases.map { id in
        VinylStyle(
            id: id,
            name: id.displayName,
            description: "\(id.displayName) vinyl style",
            previewAssetURL: "/assets/vinyl/\(id.rawValue).webp",
            shaderParams: id.shaderParams,
            isPremium: id.isPremium,
            sortOrder: id.sortOrder,
            createdAt: Date()
        )
    }
}