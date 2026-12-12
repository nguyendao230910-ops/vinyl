//
//  SearchView.swift
//  MDVinylClone
//
//  Search screen for finding tracks, albums, artists, playlists
//

import SwiftUI

struct SearchView: View {
    @EnvironmentObject var services: ServiceContainer
    @EnvironmentObject var appState: AppState

    @StateObject private var viewModel = SearchViewModel()
    @State private var searchText = ""
    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.bg.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Search bar
                    SearchBar(text: $searchText, placeholder: "Search Apple Music / Spotify")
                        .padding(.horizontal, Spacing.screenPadding)
                        .padding(.vertical, Spacing.md)
                        .onSubmit {
                            performSearch()
                        }

                    // Content
                    if searchText.isEmpty {
                        // Recent searches / suggestions
                        RecentSearchesView(onSelect: { query in
                            searchText = query
                            performSearch()
                        })
                    } else if viewModel.isLoading {
                        LoadingState()
                    } else if let error = viewModel.error {
                        ErrorState(message: error, onRetry: performSearch)
                    } else if viewModel.results.isEmpty {
                        EmptyState(
                            title: "No Results",
                            message: "No matches found for \"\(searchText)\"",
                            systemImage: "magnifyingglass"
                        )
                        .frame(maxHeight: .infinity)
                    } else {
                        SearchResultsView(results: viewModel.results)
                    }
                }
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func performSearch() {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        Task {
            await viewModel.search(query: searchText, service: services.auth.currentUser?.preferredService ?? .appleMusic)
        }
    }
}

// MARK: - View Model

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var results: SearchResults = SearchResults()
    @Published var isLoading = false
    @Published var error: String?
    @Published var recentSearches: [String] = []

    private weak var services: ServiceContainer?

    func search(query: String, service: StreamingService) async {
        guard let services = services else { return }
        isLoading = true
        error = nil

        do {
            let (albums, artists, playlists, tracks) = try await services.library.search(query: query, service: service)
            results = SearchResults(albums: albums, artists: artists, playlists: playlists, tracks: tracks)

            // Add to recent searches
            if !recentSearches.contains(query) {
                recentSearches.insert(query, at: 0)
                if recentSearches.count > 10 { recentSearches.removeLast() }
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }
}

struct SearchResults {
    var albums: [Album] = []
    var artists: [Artist] = []
    var playlists: [Playlist] = []
    var tracks: [Track] = []

    var isEmpty: Bool {
        albums.isEmpty && artists.isEmpty && playlists.isEmpty && tracks.isEmpty
    }
}

// MARK: - Recent Searches

struct RecentSearchesView: View {
    let onSelect: (String) -> Void
    @EnvironmentObject var services: ServiceContainer
    @State private var recentSearches: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.sectionGap) {
                if !recentSearches.isEmpty {
                    SectionHeader("Recent Searches")
                        .padding(.horizontal, Spacing.screenPadding)

                    LazyVStack(spacing: Spacing.xs) {
                        ForEach(recentSearches, id: \.self) { query in
                            Button(action: { onSelect(query) }) {
                                HStack {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .foregroundColor(.textMuted)
                                    Text(query)
                                        .textStyle(Typography.base)
                                        .foregroundColor(.text)
                                    Spacer()
                                }
                                .padding(.horizontal, Spacing.screenPadding)
                                .padding(.vertical, Spacing.sm)
                                .background(Color.surface)
                                .cornerRadius(Radius.card)
                                .padding(.horizontal, Spacing.screenPadding)
                            }
                            .buttonStyle(PressableButtonStyle(scale: 0.99))
                        }
                    }
                }

                // Browse categories
                SectionHeader("Browse Categories")
                    .padding(.horizontal, Spacing.screenPadding)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Spacing.md) {
                    CategoryCard(icon: "music.note", title: "Top Charts", color: .accent)
                    CategoryCard(icon: "waveform", title: "New Releases", color: .blue)
                    CategoryCard(icon: "person.2", title: "Artists", color: .purple)
                    CategoryCard(icon: "square.stack", title: "Genres", color: .orange)
                    CategoryCard(icon: "music.note.list", title: "Playlists", color: .green)
                    CategoryCard(icon: "radio", title: "Radio", color: .red)
                }
                .padding(.horizontal, Spacing.screenPadding)
            }
            .padding(.vertical, Spacing.md)
        }
    }
}

struct CategoryCard: View {
    let icon: String
    let title: String
    let color: Color

    var body: some View {
        VStack(spacing: Spacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.lg)
                    .fill(color.opacity(0.2))
                    .frame(height: 100)

                Image(systemName: icon)
                    .font(.system(size: 32, weight: .light))
                    .foregroundColor(color)
            }

            Text(title)
                .textStyle(Typography.base)
                .foregroundColor(.text)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Search Results

struct SearchResultsView: View {
    let results: SearchResults

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.sectionGap) {
                if !results.tracks.isEmpty {
                    ResultSection(title: "Tracks", items: results.tracks.prefix(5)) { track in
                        TrackSearchRow(track: track)
                    }
                }

                if !results.albums.isEmpty {
                    ResultSection(title: "Albums", items: results.albums.prefix(5)) { album in
                        AlbumSearchRow(album: album)
                    }
                }

                if !results.artists.isEmpty {
                    ResultSection(title: "Artists", items: results.artists.prefix(5)) { artist in
                        ArtistSearchRow(artist: artist)
                    }
                }

                if !results.playlists.isEmpty {
                    ResultSection(title: "Playlists", items: results.playlists.prefix(5)) { playlist in
                        PlaylistSearchRow(playlist: playlist)
                    }
                }
            }
            .padding(.horizontal, Spacing.screenPadding)
            .padding(.vertical, Spacing.md)
        }
    }
}

struct ResultSection<Item: Identifiable, Content: View>: View {
    let title: String
    let items: ArraySlice<Item>
    let content: (Item) -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(title)
                .textStyle(Typography.xl)
                .foregroundColor(.text)

            LazyVStack(spacing: Spacing.componentGap) {
                ForEach(items) { item in
                    content(item)
                }
            }
        }
    }
}

struct TrackSearchRow: View {
    let track: Track

    var body: some View {
        HStack(spacing: Spacing.md) {
            ArtworkView(artworkData: track.artworkData, size: 50, cornerRadius: Radius.sm)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).textStyle(Typography.base).foregroundColor(.text).lineLimit(1)
                Text(track.artist).textStyle(Typography.sm).foregroundColor(.textMuted).lineLimit(1)
            }

            Spacer()

            Text(track.durationFormatted)
                .textStyle(Typography.sm)
                .foregroundColor(.textMuted)
                .monospacedDigit()
        }
        .padding(.vertical, Spacing.xs)
    }
}

struct AlbumSearchRow: View {
    let album: Album

    var body: some View {
        HStack(spacing: Spacing.md) {
            ArtworkView(artworkData: album.artworkData, size: 50, cornerRadius: Radius.sm)

            VStack(alignment: .leading, spacing: 2) {
                Text(album.title).textStyle(Typography.base).foregroundColor(.text).lineLimit(1)
                Text(album.artist).textStyle(Typography.sm).foregroundColor(.textMuted).lineLimit(1)
            }

            Spacer()

            Text("\(album.trackCount) tracks")
                .textStyle(Typography.sm)
                .foregroundColor(.textMuted)
        }
        .padding(.vertical, Spacing.xs)
    }
}

struct ArtistSearchRow: View {
    let artist: Artist

    var body: some View {
        HStack(spacing: Spacing.md) {
            ZStack {
                Circle()
                    .fill(Color.accentMuted)
                    .frame(width: 50, height: 50)
                Image(systemName: "person.2.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(artist.name).textStyle(Typography.base).foregroundColor(.text).lineLimit(1)
                Text("Artist").textStyle(Typography.sm).foregroundColor(.textMuted)
            }

            Spacer()
        }
        .padding(.vertical, Spacing.xs)
    }
}

struct PlaylistSearchRow: View {
    let playlist: Playlist

    var body: some View {
        HStack(spacing: Spacing.md) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(
                        LinearGradient(
                            colors: [Color.accent.opacity(0.3), Color.purple.opacity(0.3)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)
                Image(systemName: "music.note.list")
                    .font(.system(size: 20))
                    .foregroundColor(.accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(playlist.name).textStyle(Typography.base).foregroundColor(.text).lineLimit(1)
                if let owner = playlist.ownerName {
                    Text("by \(owner)").textStyle(Typography.sm).foregroundColor(.textMuted)
                }
            }

            Spacer()

            Text("\(playlist.trackIDs.count) tracks")
                .textStyle(Typography.sm)
                .foregroundColor(.textMuted)
        }
        .padding(.vertical, Spacing.xs)
    }
}

// MARK: - Preview

#Preview("Search View") {
    SearchView()
        .environmentObject(ServiceContainer())
        .environmentObject(AppState())
        .preferredColorScheme(.dark)
}