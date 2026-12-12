//
//  SupabaseConfig.swift
//  MDVinylShared
//
//  Supabase client configuration and database schema
//

import Foundation
import Supabase

// MARK: - Supabase Client

final class SupabaseManager {
    static let shared = SupabaseManager()

    let client: SupabaseClient

    private init() {
        // These should be set via environment variables or configuration file
        let url = URL(string: "https://YOUR_PROJECT.supabase.co")!
        let key = "YOUR_ANON_KEY"

        self.client = SupabaseClient(supabaseURL: url, supabaseKey: key)
    }

    // Configure with actual credentials
    static func configure(url: String, key: String) {
        // In production, create a new instance with real credentials
        print("[Supabase] Configured with URL: \(url)")
    }
}

// MARK: - Database Schema (run via Supabase migrations)

/*
-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- Users table
create table users (
    id uuid primary key default gen_random_uuid(),
    apple_music_token text,
    spotify_access_token text,
    spotify_refresh_token text,
    spotify_token_expires_at timestamptz,
    premium_tier text not null default 'free' check (premium_tier in ('free', 'pro', 'premium', 'premium_c')),
    preferred_service text not null default 'appleMusic' check (preferred_service in ('appleMusic', 'spotify')),
    vinyl_style_id text not null default 'liquid' check (vinyl_style_id in ('liquid', 'sparkle', 'glitter', 'holographic', 'pearl')),
    theme_color text not null default '#1a1a2e',
    label_color text not null default '#ffffff',
    color_scheme text not null default 'dark' check (color_scheme in ('light', 'dark', 'system')),
    roon_server_id text,
    roon_zone_id text,
    has_seen_onboarding boolean not null default false,
    demo_mode boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- Index for auth lookups
create index on users (apple_music_token) where apple_music_token is not null;
create index on users (spotify_access_token) where spotify_access_token is not null;

-- Row Level Security
alter table users enable row level security;

create policy "Users can read own data" on users
    for select using (auth.uid() = id);

create policy "Users can update own data" on users
    for update using (auth.uid() = id);

create policy "Users can insert own data" on users
    for insert with check (auth.uid() = id);

-- Vinyl Styles table
create table vinyl_styles (
    id text primary key check (id in ('liquid', 'sparkle', 'glitter', 'holographic', 'pearl')),
    name text not null,
    description text not null,
    is_premium boolean not null default false,
    shader_name text not null,
    preview_image_url text,
    sort_order integer not null default 0,
    created_at timestamptz not null default now()
);

-- Seed vinyl styles
insert into vinyl_styles (id, name, description, is_premium, shader_name, sort_order) values
    ('liquid', 'Liquid', 'Flowing liquid metal effect', false, 'liquid', 0),
    ('pearl', 'Pearl', 'Iridescent pearl finish', false, 'pearl', 1),
    ('sparkle', 'Sparkle', 'Twinkling sparkle particles', true, 'sparkle', 2),
    ('glitter', 'Glitter', 'Shimmering glitter surface', true, 'glitter', 3),
    ('holographic', 'Holographic', 'Shifting rainbow hologram', true, 'holographic', 4);

alter table vinyl_styles enable row level security;

create policy "Anyone can read vinyl styles" on vinyl_styles
    for select using (true);

-- User Vinyl Styles (owned/unlocked)
create table user_vinyl_styles (
    user_id uuid not null references users(id) on delete cascade,
    style_id text not null references vinyl_styles(id) on delete cascade,
    unlocked_at timestamptz not null default now(),
    unlock_method text not null default 'purchase' check (unlock_method in ('purchase', 'subscription', 'promo', 'default')),
    primary key (user_id, style_id)
);

create index on user_vinyl_styles (user_id);

alter table user_vinyl_styles enable row level security;

create policy "Users can read own styles" on user_vinyl_styles
    for select using (auth.uid() = user_id);

create policy "Users can insert own styles" on user_vinyl_styles
    for insert with check (auth.uid() = user_id);

-- Purchases table
create table purchases (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references users(id) on delete cascade,
    product_id text not null check (product_id in ('proLifetime', 'premiumMonthly', 'premiumYearly')),
    transaction_id text not null,
    original_transaction_id text,
    status text not null default 'pending' check (status in ('pending', 'verified', 'failed', 'refunded')),
    purchased_at timestamptz not null,
    expires_at timestamptz,
    verified_at timestamptz,
    environment text not null check (environment in ('sandbox', 'production')),
    raw_receipt jsonb,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index on purchases (user_id, status);
create index on purchases (transaction_id) unique;

alter table purchases enable row level security;

create policy "Users can read own purchases" on purchases
    for select using (auth.uid() = user_id);

create policy "Users can insert own purchases" on purchases
    for insert with check (auth.uid() = user_id);

-- Widget Configurations
create table widget_configs (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references users(id) on delete cascade,
    size text not null check (size in ('small', 'medium', 'large', 'extraLarge')),
    style text not null default 'classic' check (style in ('classic', 'minimal', 'ambient')),
    show_controls boolean not null default true,
    show_artwork boolean not null default true,
    background_type text not null default 'blur' check (background_type in ('blur', 'color', 'transparent')),
    background_color text,
    vinyl_style_id text not null default 'liquid' references vinyl_styles(id),
    sort_order integer not null default 0,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index on widget_configs (user_id);

alter table widget_configs enable row level security;

create policy "Users can read own widget configs" on widget_configs
    for select using (auth.uid() = user_id);

create policy "Users can manage own widget configs" on widget_configs
    for all using (auth.uid() = user_id);

-- Share Cards
create table share_cards (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references users(id) on delete cascade,
    template_id text not null,
    track_service_id text not null,
    track_service text not null check (track_service in ('appleMusic', 'spotify')),
    background_style text not null,
    exported_image_url text not null,
    expires_at timestamptz not null,
    created_at timestamptz not null default now()
);

create index on share_cards (user_id, created_at desc);
create index on share_cards (expires_at);

alter table share_cards enable row level security;

create policy "Users can read own share cards" on share_cards
    for select using (auth.uid() = user_id);

create policy "Users can create share cards" on share_cards
    for insert with check (auth.uid() = user_id);

-- Sync State (for library sync)
create table sync_state (
    user_id uuid primary key references users(id) on delete cascade,
    service text not null check (service in ('appleMusic', 'spotify')),
    last_synced_at timestamptz,
    albums_cursor text,
    artists_cursor text,
    playlists_cursor text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

alter table sync_state enable row level security;

create policy "Users can read own sync state" on sync_state
    for select using (auth.uid() = user_id);

create policy "Users can manage own sync state" on sync_state
    for all using (auth.uid() = user_id);

-- Analytics Events (optional, for product analytics)
create table analytics_events (
    id uuid primary key default gen_random_uuid(),
    user_id uuid references users(id) on delete set null,
    event_name text not null,
    properties jsonb not null default '{}',
    created_at timestamptz not null default now()
);

create index on analytics_events (user_id, created_at desc);
create index on analytics_events (event_name, created_at desc);

alter table analytics_events enable row level security;

create policy "Users can read own events" on analytics_events
    for select using (auth.uid() = user_id);

create policy "Anyone can insert events" on analytics_events
    for insert with check (true);
*/

// MARK: - Database Types (matching schema)

struct DBUser: Codable {
    let id: UUID
    let appleMusicToken: String?
    let spotifyAccessToken: String?
    let spotifyRefreshToken: String?
    let spotifyTokenExpiresAt: Date?
    let premiumTier: String
    let preferredService: String
    let vinylStyleID: String
    let themeColor: String
    let labelColor: String
    let colorScheme: String
    let roonServerID: String?
    let roonZoneID: String?
    let hasSeenOnboarding: Bool
    let demoMode: Bool
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case appleMusicToken = "apple_music_token"
        case spotifyAccessToken = "spotify_access_token"
        case spotifyRefreshToken = "spotify_refresh_token"
        case spotifyTokenExpiresAt = "spotify_token_expires_at"
        case premiumTier = "premium_tier"
        case preferredService = "preferred_service"
        case vinylStyleID = "vinyl_style_id"
        case themeColor = "theme_color"
        case labelColor = "label_color"
        case colorScheme = "color_scheme"
        case roonServerID = "roon_server_id"
        case roonZoneID = "roon_zone_id"
        case hasSeenOnboarding = "has_seen_onboarding"
        case demoMode = "demo_mode"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct DBVinylStyle: Codable {
    let id: String
    let name: String
    let description: String
    let isPremium: Bool
    let shaderName: String
    let previewImageURL: String?
    let sortOrder: Int
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case isPremium = "is_premium"
        case shaderName = "shader_name"
        case previewImageURL = "preview_image_url"
        case sortOrder = "sort_order"
        case createdAt = "created_at"
    }
}

struct DBPurchase: Codable {
    let id: UUID
    let userID: UUID
    let productID: String
    let transactionID: String
    let originalTransactionID: String?
    let status: String
    let purchasedAt: Date
    let expiresAt: Date?
    let verifiedAt: Date
    let environment: String
    let rawReceipt: Data?
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case productID = "product_id"
        case transactionID = "transaction_id"
        case originalTransactionID = "original_transaction_id"
        case status
        case purchasedAt = "purchased_at"
        case expiresAt = "expires_at"
        case verifiedAt = "verified_at"
        case environment
        case rawReceipt = "raw_receipt"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

struct DBWidgetConfig: Codable {
    let id: UUID
    let userID: UUID
    let size: String
    let style: String
    let showControls: Bool
    let showArtwork: Bool
    let backgroundType: String
    let backgroundColor: String?
    let vinylStyleID: String
    let sortOrder: Int
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case size
        case style
        case showControls = "show_controls"
        case showArtwork = "show_artwork"
        case backgroundType = "background_type"
        case backgroundColor = "background_color"
        case vinylStyleID = "vinyl_style_id"
        case sortOrder = "sort_order"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

// MARK: - Supabase Service Implementations

final class SupabaseAuthService: AuthServiceProtocol {
    private let client: SupabaseClient
    @Published var currentUser: User?

    var isAuthenticated: Bool { currentUser != nil }

    init(client: SupabaseClient) {
        self.client = client
    }

    func signInWithAppleMusic(userToken: String) async throws -> User {
        let session = try await client.auth.signInWithIdToken(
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
        // Exchange code for tokens via Spotify API, then sign in
        throw AuthError.notImplemented
    }

    func signOut() async throws {
        try await client.auth.signOut()
        currentUser = nil
    }

    func enterDemoMode() -> User {
        let demoUser = User.demoUser
        currentUser = demoUser
        return demoUser
    }

    func refreshTokens() async throws {
        // Implemented in MusicKitAuthService
    }

    private func createOrUpdateUser(
        id: UUID,
        appleMusicToken: String? = nil,
        spotifyAccessToken: String? = nil,
        spotifyRefreshToken: String? = nil,
        spotifyTokenExpiresAt: Date? = nil,
        preferredService: StreamingService
    ) async throws -> User {
        let user = DBUser(
            id: id,
            appleMusicToken: appleMusicToken,
            spotifyAccessToken: spotifyAccessToken,
            spotifyRefreshToken: spotifyRefreshToken,
            spotifyTokenExpiresAt: spotifyTokenExpiresAt,
            premiumTier: "free",
            preferredService: preferredService.rawValue,
            vinylStyleID: "liquid",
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

        try await client
            .from("users")
            .upsert(user)
            .execute()

        return user.toDomain()
    }
}

extension DBUser {
    func toDomain() -> User {
        User(
            id: id,
            appleMusicToken: appleMusicToken,
            spotifyAccessToken: spotifyAccessToken,
            spotifyRefreshToken: spotifyRefreshToken,
            spotifyTokenExpiresAt: spotifyTokenExpiresAt,
            premiumTier: PremiumTier(rawValue: premiumTier) ?? .free,
            preferredService: StreamingService(rawValue: preferredService) ?? .appleMusic,
            vinylStyleID: VinylStyleID(rawValue: vinylStyleID) ?? .liquid,
            themeColor: themeColor,
            labelColor: labelColor,
            colorScheme: colorScheme,
            roonServerID: roonServerID,
            roonZoneID: roonZoneID,
            hasSeenOnboarding: hasSeenOnboarding,
            demoMode: demoMode,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

enum AuthError: Error {
    case notImplemented
    case userNotFound
}