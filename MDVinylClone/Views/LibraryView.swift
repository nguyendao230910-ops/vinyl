//
//  LibraryView.swift
//  MDVinylClone
//
//  S04: Album Browse / Stack View
//  Browse saved albums/playlists from connected service with search, filter, pull-to-refresh
//

import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var services: ServiceContainer
    @EnvironmentObject var appState: AppState

    @StateObject private var viewModel = LibraryViewModel()
    @State private var searchText = ""
    @State private var selectedFilter: LibraryFilter = .albums
    @State private var showAlbumDetail: Album? = nil
    @State private var isRefreshing = false
    @State private var toasts: [ToastItem] = []

    enum LibraryFilter: String, CaseIterable {
        case albums = "Albums"
        case playlists = "Playlists"
        case artists = "Artists"

        var icon: String {
            switch self {
            case .albums: return "square.stack"
            case .playlists: return "music.note.list"
            case .artists: return "person.2"
            }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.bg.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Search bar
                    SearchBar(text: $searchText, placeholder: "Search your library")
                        .padding(.horizontal, Spacing.screenPadding)
                        .padding(.vertical, Spacing.md)

                    // Filter chips
                    FilterChips(selectedFilter: $selectedFilter)
                        .padding(.horizontal, Spacing.screenPadding)
                        .padding(.bottom, Spacing.md)

                    // Content
                    if viewModel.isLoading && viewModel.currentItems.isEmpty {
                        LoadingState()
                    } else if let error = viewModel.error {
                        ErrorState(message: error, onRetry: { Task { await viewModel.loadData() } })
                    } else if viewModel.currentItems.isEmpty {
                        EmptyLibraryState(filter: selectedFilter, onConnect: {})
                    } else {
                        LibraryList(
                            items: viewModel.currentItems,
                            filter: selectedFilter,
                            onItemTap: { album in showAlbumDetail = album },
                            onRefresh: { await viewModel.loadData(forceRefresh: true) }
                        )
                    }
                }
            }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Refresh", systemImage: "arrow.clockwise") {
                            Task { await viewModel.loadData(forceRefresh: true) }
                        }
                        Button("Sort by Title", systemImage: "textformat.abc") {
                            viewModel.sortBy = .title
                        }
                        Button("Sort by Artist", systemImage: "person") {
                            viewModel.sortBy = .artist
                        }
                        Button("Sort by Recently Added", systemImage: "clock") {
                            viewModel.sortBy = .recentlyAdded
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 22))
                            .foregroundColor(.accent)
                    }
                }
            }
            .sheet(item: $showAlbumDetail) { album in
                AlbumDetailView(album: album)
            }
            .overlay(alignment: .top) {
                ToastHost(toasts: $toasts)
                    .padding(.top, Spacing.xl)
            }
            .onAppear {
                viewModel.setup(services: services)
            }
            .onChange(of: selectedFilter) { _, _ in
                viewModel.setFilter(selectedFilter)
            }
            .onChange(of: searchText) { _, newValue in
                viewModel.search(query: newValue)
            }
        }
    }
}

// MARK: - View Model

@MainActor
final class LibraryViewModel: ObservableObject {
    @Published var albums: [Album] = []
    @Published var playlists: [Playlist] = []
    @Published var artists: [Artist] = []
    @Published var isLoading = false
    @Published var error: String?
    @Published var sortBy: SortOption = .title

    var currentItems: [AnyHashable] {
        switch currentFilter {
        case .albums: return albums.map { $0 as AnyHashable }
        case .playlists: return playlists.map { $0 as AnyHashable }
        case .artists: return artists.map { $0 as AnyHashable }
        }
    }

    private var currentFilter: LibraryView.LibraryFilter = .albums
    private var searchQuery = ""
    private weak var services: ServiceContainer?

    enum SortOption {
        case title, artist, recentlyAdded
    }

    func setup(services: ServiceContainer) {
        self.services = services
        Task { await loadData() }
    }

    func setFilter(_ filter: LibraryView.LibraryFilter) {
        currentFilter = filter
        // Data already loaded, just switch view
    }

    func search(query: String) {
        searchQuery = query
        // Debounced search would go here
    }

    func loadData(forceRefresh: Bool = false) async {
        guard let services = services else { return }
        guard !isLoading else { return }

        isLoading = true
        error = nil

        do {
            let service = services.auth.currentUser?.preferredService ?? .appleMusic

            async let albumsResult = services.library.fetchAlbums(service: service, forceRefresh: forceRefresh)
            async let playlistsResult = services.library.fetchPlaylists(service: service, forceRefresh: forceRefresh)
            async let artistsResult = services.library.fetchArtists(service: service, forceRefresh: forceRefresh)

            let (fetchedAlbums, fetchedPlaylists, fetchedArtists) = try await (albumsResult, playlistsResult, artistsResult)

            albums = fetchedAlbums
            playlists = fetchedPlaylists
            artists = fetchedArtists

            applySort()
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    private func applySort() {
        switch sortBy {
        case .title:
            albums.sort { $0.title.localizedCompare($1.title) == .orderedAscending }
            playlists.sort { $0.name.localizedCompare($1.name) == .orderedAscending }
            artists.sort { $0.name.localizedCompare($1.name) == .orderedAscending }
        case .artist:
            albums.sort { $0.artist.localizedCompare($1.artist) == .orderedAscending }
        case .recentlyAdded:
            // Would need date added from API
            break
        }
    }
}

// MARK: - Search Bar

struct SearchBar: View {
    @Binding var text: String
    let placeholder: String

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(isFocused ? .accent : .textMuted)
                .font(.system(size: 18))

            TextField(placeholder, text: $text)
                .textStyle(Typography.base)
                .foregroundColor(.text)
                .focused($isFocused)
                .submitLabel(.search)

            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.textMuted)
                }
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(Color.surface)
        .cornerRadius(Radius.input)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.input)
                .stroke(isFocused ? Color.accent : Color.borderInput, lineWidth: isFocused ? BorderWidth.focus : BorderWidth.thin)
        )
        .animation(Motion.focus, value: isFocused)
    }
}

// MARK: - Filter Chips

struct FilterChips: View {
    @Binding var selectedFilter: LibraryView.LibraryFilter

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ForEach(LibraryView.LibraryFilter.allCases, id: \.self) { filter in
                    FilterChip(
                        title: filter.rawValue,
                        icon: filter.icon,
                        isSelected: selectedFilter == filter,
                        action: { selectedFilter = filter }
                    )
                }
            }
            .padding(.horizontal, Spacing.xs)
        }
    }
}

struct FilterChip: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                Text(title)
                    .textStyle(Typography.sm)
                    .fontWeight(.medium)
            }
            .foregroundColor(isSelected ? .onAccent : .text)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(isSelected ? Color.accent : Color.surface)
            .cornerRadius(Radius.chip)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.chip)
                    .stroke(isSelected ? Color.clear : Color.border, lineWidth: BorderWidth.thin)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.98))
    }
}

// MARK: - Library List

struct LibraryList: View {
    let items: [AnyHashable]
    let filter: LibraryView.LibraryFilter
    let onItemTap: (Album) -> Void
    let onRefresh: () async -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Spacing.componentGap) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    if let album = item.base as? Album {
                        AlbumStackCard(album: album, onTap: { onItemTap(album) })
                    } else if let playlist = item.base as? Playlist {
                        PlaylistStackCard(playlist: playlist, onTap: { /* TODO */ })
                    } else if let artist = item.base as? Artist {
                        ArtistStackCard(artist: artist, onTap: { /* TODO */ })
                    }
                }
            }
            .padding(.horizontal, Spacing.screenPadding)
            .padding(.vertical, Spacing.md)
        }
        .refreshable {
            await onRefresh()
        }
    }
}

// MARK: - Stack Cards

struct AlbumStackCard: View {
    let album: Album
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                // Artwork
                ArtworkView(artworkData: album.artworkData, size: 80, cornerRadius: Radius.sm)

                // Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(album.title)
                        .textStyle(Typography.base)
                        .foregroundColor(.text)
                        .lineLimit(2)
                        .multilineAlignment(.leading)

                    Text(album.artist)
                        .textStyle(Typography.sm)
                        .foregroundColor(.textMuted)
                        .lineLimit(1)

                    HStack(spacing: Spacing.xs) {
                        Text("\(album.trackCount) tracks")
                            .textStyle(Typography.xs)
                            .foregroundColor(.textSubtle)

                        if let genre = album.genre {
                            Text("·")
                                .foregroundColor(.textSubtle)
                            Text(genre)
                                .textStyle(Typography.xs)
                                .foregroundColor(.textSubtle)
                        }
                    }
                }

                Spacer()

                // Play button
                IconButton(
                    systemName: "play.circle.fill",
                    action: onTap,
                    size: 32,
                    color: .accent,
                    accessibilityLabel: "Play \(album.title)"
                )
            }
            .padding(Spacing.md)
            .background(Color.surface)
            .cornerRadius(Radius.card)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card)
                    .stroke(Color.border, lineWidth: BorderWidth.thin)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99))
    }
}

struct PlaylistStackCard: View {
    let playlist: Playlist
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                // Composite artwork or placeholder
                ZStack {
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(
                            LinearGradient(
                                colors: [Color.accent.opacity(0.3), Color.purple.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 80, height: 80)

                    Image(systemName: "music.note.list")
                        .font(.system(size: 28, weight: .light))
                        .foregroundColor(.accent)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(playlist.name)
                        .textStyle(Typography.base)
                        .foregroundColor(.text)
                        .lineLimit(2)

                    if let owner = playlist.ownerName {
                        Text("by \(owner)")
                            .textStyle(Typography.sm)
                            .foregroundColor(.textMuted)
                            .lineLimit(1)
                    }

                    Text("\(playlist.trackIDs.count) tracks")
                        .textStyle(Typography.xs)
                        .foregroundColor(.textSubtle)
                }

                Spacer()

                IconButton(
                    systemName: "play.circle.fill",
                    action: onTap,
                    size: 32,
                    color: .accent,
                    accessibilityLabel: "Play \(playlist.name)"
                )
            }
            .padding(Spacing.md)
            .background(Color.surface)
            .cornerRadius(Radius.card)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card)
                    .stroke(Color.border, lineWidth: BorderWidth.thin)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99))
    }
}

struct ArtistStackCard: View {
    let artist: Artist
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                // Artist image or placeholder
                ZStack {
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.3), Color.purple.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 80, height: 80)

                    Image(systemName: "person.2.fill")
                        .font(.system(size: 28, weight: .light))
                        .foregroundColor(.blue)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(artist.name)
                        .textStyle(Typography.base)
                        .foregroundColor(.text)
                        .lineLimit(2)

                    Text("Artist")
                        .textStyle(Typography.sm)
                        .foregroundColor(.textMuted)

                    Text("\(artist.topTrackIDs.count) top tracks · \(artist.albumIDs.count) albums")
                        .textStyle(Typography.xs)
                        .foregroundColor(.textSubtle)
                }

                Spacer()

                IconButton(
                    systemName: "play.circle.fill",
                    action: onTap,
                    size: 32,
                    color: .accent,
                    accessibilityLabel: "Play \(artist.name)"
                )
            }
            .padding(Spacing.md)
            .background(Color.surface)
            .cornerRadius(Radius.card)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card)
                    .stroke(Color.border, lineWidth: BorderWidth.thin)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99))
    }
}

// MARK: - Artwork View

struct ArtworkView: View {
    let artworkData: Data?
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let data = artworkData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.surface)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: size * 0.3, weight: .light))
                            .foregroundColor(.textMuted)
                    )
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}

// MARK: - States

struct LoadingState: View {
    var body: some View {
        VStack(spacing: Spacing.sectionGap) {
            ForEach(0..<3) { _ in
                SkeletonCard()
            }
        }
        .padding(.horizontal, Spacing.screenPadding)
    }
}

struct ErrorState: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        EmptyState(
            title: "Couldn't Load Library",
            message: message,
            systemImage: "exclamationmark.triangle",
            actionTitle: "Try Again",
            action: onRetry
        )
    }
}

struct EmptyLibraryState: View {
    let filter: LibraryView.LibraryFilter
    let onConnect: () -> Void

    var body: some View {
        EmptyState(
            title: emptyTitle,
            message: emptyMessage,
            systemImage: filter.icon,
            actionTitle: "Connect Service",
            action: onConnect
        )
    }

    private var emptyTitle: String {
        switch filter {
        case .albums: return "No Albums"
        case .playlists: return "No Playlists"
        case .artists: return "No Artists"
        }
    }

    private var emptyMessage: String {
        switch filter {
        case .albums: return "Your album library is empty. Connect Apple Music or Spotify to sync your music."
        case .playlists: return "No playlists found. Create playlists in your music app to see them here."
        case .artists: return "No artists in your library. Start listening to music to populate this view."
        }
    }
}

// MARK: - Album Detail View (S05 - Sleeve View)

struct AlbumDetailView: View {
    let album: Album
    @Environment(\.dismiss) private var dismiss
    @State private var isSleeveOpen = false
    @State private var selectedTrack: Track?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.bg.ignoresSafeArea()

                // Background
                BackgroundVinylAnimation()
                    .opacity(0.1)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Button(action: { dismiss() }) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundColor(.text)
                                .frame(width: 44, height: 44)
                        }

                        Spacer()

                        Text(album.title)
                            .textStyle(Typography.base)
                            .foregroundColor(.text)
                            .lineLimit(1)

                        Spacer()

                        // Actions
                        HStack(spacing: Spacing.sm) {
                            IconButton(systemName: "square.and.arrow.up", action: {}, size: 20, accessibilityLabel: "Share")
                            IconButton(systemName: "ellipsis", action: {}, size: 20, accessibilityLabel: "More")
                        }
                    }
                    .padding(.horizontal, Spacing.screenPadding)
                    .padding(.top, Spacing.md)

                    // Album header
                    AlbumHeaderView(album: album, isSleeveOpen: $isSleeveOpen)

                    // Sleeve / Tracklist
                    if isSleeveOpen {
                        TracklistView(tracks: album.tracks, onPlayTrack: { track in
                            selectedTrack = track
                            // TODO: Play track
                        })
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .move(edge: .bottom).combined(with: .opacity)
                        ))
                    }

                    Spacer()
                }
            }
            .navigationBarHidden(true)
        }
    }
}

struct AlbumHeaderView: View {
    let album: Album
    @Binding var isSleeveOpen: Bool

    var body: some View {
        VStack(spacing: Spacing.lg) {
            // Artwork with sleeve animation
            ZStack {
                // Sleeve background
                RoundedRectangle(cornerRadius: Radius.lg)
                    .fill(Color.vinylLabel)
                    .frame(width: 280, height: 280)
                    .shadow(Shadow.vinyl)
                    .rotation3DEffect(
                        .degrees(isSleeveOpen ? -15 : 0),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.5
                    )

                // Artwork
                ArtworkView(artworkData: album.artworkData, size: 260, cornerRadius: Radius.lg)
                    .shadow(Shadow.card)
                    .rotation3DEffect(
                        .degrees(isSleeveOpen ? 15 : 0),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.5
                    )
                    .offset(x: isSleeveOpen ? -20 : 0)
            }
            .onTapGesture {
                withAnimation(Motion.sleeveOpenAnim) {
                    isSleeveOpen.toggle()
                }
                let impact = UIImpactFeedbackGenerator(style: .light)
                impact.impactOccurred()
            }

            // Album info
            VStack(spacing: Spacing.xs) {
                Text(album.title)
                    .textStyle(Typography.xxl)
                    .foregroundColor(.text)
                    .multilineTextAlignment(.center)

                Text(album.artist)
                    .textStyle(Typography.lg)
                    .foregroundColor(.textMuted)

                if let genre = album.genre, let releaseDate = album.releaseDate {
                    Text("\(genre) · \(releaseDate.formatted(.dateTime.year()))")
                        .textStyle(Typography.sm)
                        .foregroundColor(.textSubtle)
                }
            }
            .padding(.horizontal, Spacing.xl)

            // Play all button
            PrimaryButton(title: "Play All", action: {}, fullWidth: false)
                .padding(.horizontal, Spacing.xl)

            // Sleeve handle indicator
            if !isSleeveOpen {
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.textSubtle)
                        .frame(width: 40, height: 4)

                    Text("Tap to open sleeve")
                        .textStyle(Typography.xs)
                        .foregroundColor(.textSubtle)
                }
                .padding(.top, Spacing.md)
            }
        }
        .padding(.vertical, Spacing.lg)
    }
}

struct TracklistView: View {
    let tracks: [Track]
    let onPlayTrack: (Track) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Divider()
                .background(Color.border)
                .padding(.horizontal, Spacing.screenPadding)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                        TrackRow(
                            track: track,
                            trackNumber: index + 1,
                            isPlaying: false, // TODO: bind to playback
                            onTap: { onPlayTrack(track) }
                        )

                        if index < tracks.count - 1 {
                            Divider()
                                .background(Color.border.opacity(0.5))
                                .padding(.leading, 72)
                        }
                    }
                }
                .padding(.vertical, Spacing.md)
            }
            .frame(maxHeight: 300)
        }
        .background(Color.surface)
        .cornerRadius(Radius.lg, corners: [.bottomLeft, .bottomRight])
        .shadow(Shadow.card)
    }
}

struct TrackRow: View {
    let track: Track
    let trackNumber: Int
    let isPlaying: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                // Track number / play indicator
                ZStack {
                    if isPlaying {
                        Image(systemName: "waveform")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.accent)
                            .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing)
                    } else {
                        Text("\(trackNumber)")
                            .textStyle(Typography.sm)
                            .foregroundColor(.textMuted)
                            .monospacedDigit()
                    }
                }
                .frame(width: 24)

                // Info
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .textStyle(Typography.base)
                        .foregroundColor(isPlaying ? .accent : .text)
                        .lineLimit(1)

                    if let albumTitle = track.albumTitle {
                        Text(albumTitle)
                            .textStyle(Typography.xs)
                            .foregroundColor(.textSubtle)
                            .lineLimit(1)
                    }
                }

                Spacer()

                // Duration
                Text(track.durationFormatted)
                    .textStyle(Typography.sm)
                    .foregroundColor(.textMuted)
                    .monospacedDigit()

                // Play button
                IconButton(
                    systemName: isPlaying ? "pause.fill" : "play.fill",
                    action: onTap,
                    size: 18,
                    color: isPlaying ? .accent : .textMuted,
                    accessibilityLabel: isPlaying ? "Pause" : "Play"
                )
            }
            .padding(.horizontal, Spacing.screenPadding)
            .padding(.vertical, Spacing.sm)
            .background(isPlaying ? Color.accentMuted : Color.clear)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99))
    }
}

// MARK: - Preview

#Preview("Library View") {
    LibraryView()
        .environmentObject(ServiceContainer())
        .environmentObject(AppState())
        .preferredColorScheme(.dark)
}