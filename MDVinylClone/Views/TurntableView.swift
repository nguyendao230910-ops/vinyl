//
//  TurntableView.swift
//  MDVinylClone
//
//  S02: Main Turntable (Now Playing)
//  Primary interaction surface with virtual turntable, tonearm, metadata, and controls
//

import SwiftUI
import MusicKit

struct TurntableView: View {
    @EnvironmentObject var services: ServiceContainer
    @EnvironmentObject var appState: AppState

    @StateObject private var playbackVM = TurntableViewModel()
    @State private var showVinylGallery = false
    @State private var showQueue = false
    @State private var showShareSheet = false
    @State private var showSettings = false
    @State private var toasts: [ToastItem] = []

    var body: some View {
        NavigationStack {
            ZStack {
                Color.bg.ignoresSafeArea()

                // Background subtle pattern
                BackgroundVinylAnimation()
                    .opacity(0.08)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Top bar
                    TopBar(
                        onVinylTap: { showVinylGallery = true },
                        onSettingsTap: { showSettings = true },
                        vinylStyle: playbackVM.currentVinylStyle
                    )

                    Spacer()

                    // Main turntable area
                    TurntableArea(
                        currentTrack: playbackVM.currentTrack,
                        isPlaying: playbackVM.isPlaying,
                        progress: playbackVM.progress,
                        vinylStyle: playbackVM.currentVinylStyle,
                        onPlayPause: { Task { try? await playbackVM.togglePlayPause() } },
                        onNext: { Task { try? await playbackVM.next() } },
                        onPrevious: { Task { try? await playbackVM.previous() } },
                        onNeedleDrop: { Task { try? await playbackVM.togglePlayPause() } },
                        onNeedleLift: { Task { try? await playbackVM.togglePlayPause() } }
                    )
                    .frame(maxHeight: .infinity)

                    Spacer()

                    // Track metadata
                    TrackMetadataView(
                        track: playbackVM.currentTrack,
                        isPlaying: playbackVM.isPlaying,
                        onShare: { showShareSheet = true },
                        onQueue: { showQueue = true }
                    )

                    // Playback controls
                    PlaybackControlsView(
                        isPlaying: playbackVM.isPlaying,
                        shuffleEnabled: playbackVM.shuffleEnabled,
                        repeatMode: playbackVM.repeatMode,
                        onPlayPause: { Task { try? await playbackVM.togglePlayPause() } },
                        onNext: { Task { try? await playbackVM.next() } },
                        onPrevious: { Task { try? await playbackVM.previous() } },
                        onShuffle: { playbackVM.toggleShuffle() },
                        onRepeat: { playbackVM.toggleRepeat() }
                    )

                    // Progress bar
                    ProgressBarView(
                        progress: playbackVM.progress,
                        currentTime: playbackVM.currentTime,
                        duration: playbackVM.duration,
                        onSeek: { playbackVM.seek(to: $0) }
                    )

                    Spacer(minLength: Spacing.xl)
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showVinylGallery) {
                VinylStyleGalleryView(selectedStyle: playbackVM.currentVinylStyle) { style in
                    playbackVM.setVinylStyle(style)
                    showVinylGallery = false
                }
            }
            .sheet(isPresented: $showQueue) {
                QueueView(queue: playbackVM.queue, currentIndex: playbackVM.queueIndex) { index in
                    Task { try? await playbackVM.playQueueItem(at: index) }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                ShareCardView(track: playbackVM.currentTrack ?? Track.demoTrack)
            }
            .fullScreenCover(isPresented: $showSettings) {
                SettingsView()
            }
            .overlay(alignment: .top) {
                ToastHost(toasts: $toasts)
                    .padding(.top, Spacing.xl)
            }
            .onAppear {
                playbackVM.setup(services: services)
            }
        }
    }
}

// MARK: - View Model

@MainActor
final class TurntableViewModel: ObservableObject {
    @Published var currentTrack: Track?
    @Published var isPlaying = false
    @Published var progress: Double = 0
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var queue: [Track] = []
    @Published var queueIndex: Int = 0
    @Published var shuffleEnabled = false
    @Published var repeatMode: RepeatMode = .off
    @Published var currentVinylStyle: VinylStyleID = .liquid
    @Published var volume: Float = 0.8

    private var services: ServiceContainer?
    private var cancellables = Set<AnyCancellable>()

    func setup(services: ServiceContainer) {
        self.services = services

        // Bind to playback service
        services.playback.statePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.isPlaying = state == .playing
                self?.updateWidget()
            }
            .store(in: &cancellables)

        services.playback.trackPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] track in
                self?.currentTrack = track
                if let track = track {
                    self?.duration = TimeInterval(track.durationMS) / 1000
                }
                self?.updateWidget()
            }
            .store(in: &cancellables)

        services.playback.positionPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] position in
                self?.currentTime = position
                if let duration = self?.duration, duration > 0 {
                    self?.progress = position / duration
                }
            }
            .store(in: &cancellables)

        // Load demo data if needed
        if currentTrack == nil {
            loadDemoQueue()
        }

        // Initial widget update
        updateWidget()
    }

    private func updateWidget() {
        WidgetDataUpdater.shared.updateNowPlaying(
            track: currentTrack,
            isPlaying: isPlaying,
            progress: progress
        )
    }

    private func loadDemoQueue() {
        queue = Track.demoTracks
        queueIndex = 0
        currentTrack = queue.first
        duration = TimeInterval(queue.first?.durationMS ?? 0) / 1000
    }

    func togglePlayPause() async throws {
        try await services?.playback.playPause()
    }

    func next() async throws {
        try await services?.playback.next()
    }

    func previous() async throws {
        try await services?.playback.previous()
    }

    func seek(to position: TimeInterval) {
        Task { try? await services?.playback.seek(to: position) }
    }

    func toggleShuffle() {
        shuffleEnabled.toggle()
        if shuffleEnabled {
            queue.shuffle()
            if let current = currentTrack, let newIndex = queue.firstIndex(where: { $0.id == current.id }) {
                queueIndex = newIndex
            }
        }
    }

    func toggleRepeat() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func setVinylStyle(_ style: VinylStyleID) {
        currentVinylStyle = style
        Task {
            try? await services?.settings.updateVinylStyle(style)
        }
    }

    func playQueueItem(at index: Int) async throws {
        guard index < queue.count else { return }
        queueIndex = index
        let track = queue[index]
        try await services?.playback.play(track: track, queue: queue, index: index)
    }
}

// MARK: - Top Bar

struct TopBar: View {
    let onVinylTap: () -> Void
    let onSettingsTap: () -> Void
    let vinylStyle: VinylStyleID

    var body: some View {
        HStack {
            // Vinyl style indicator
            Button(action: onVinylTap) {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "vinyl.fill")
                        .font(.system(size: 18, weight: .light))
                        .foregroundColor(.accent)
                    Text(vinylStyle.displayName)
                        .textStyle(Typography.sm)
                        .foregroundColor(.text)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.textMuted)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
                .background(Color.surface)
                .cornerRadius(Radius.chip)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.chip)
                        .stroke(Color.border, lineWidth: BorderWidth.thin)
                )
            }
            .buttonStyle(PressableButtonStyle(scale: 0.98))

            Spacer()

            // Settings
            IconButton(
                systemName: "gearshape",
                action: onSettingsTap,
                size: 22,
                accessibilityLabel: "Settings"
            )
        }
        .padding(.horizontal, Spacing.screenPadding)
        .padding(.top, Spacing.md)
        .padding(.bottom, Spacing.sm)
    }
}

// MARK: - Turntable Area

struct TurntableArea: View {
    let currentTrack: Track?
    let isPlaying: Bool
    let progress: Double
    let vinylStyle: VinylStyleID
    let onPlayPause: () -> Void
    let onNext: () -> Void
    let onPrevious: () -> Void
    let onNeedleDrop: () -> Void
    let onNeedleLift: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height) * 0.85

            ZStack {
                // Vinyl record
                VinylRecord(
                    style: vinylStyle,
                    isPlaying: isPlaying,
                    progress: progress,
                    size: size,
                    artwork: currentTrack?.artworkData.flatMap { Image(uiImage: UIImage(data: $0) ?? UIImage()) },
                    onNeedleDrop: onNeedleDrop,
                    onNeedleLift: onNeedleLift
                )
                .tiltEffect()
                .onTapGesture { onPlayPause() }

                // Tonearm (positioned top-right of vinyl)
                Tonearm(
                    isPlaying: isPlaying,
                    vinylSize: size,
                    onDrop: onNeedleDrop,
                    onLift: onNeedleLift
                )
                .offset(x: size * 0.25, y: -size * 0.15)

                // No track overlay
                if currentTrack == nil {
                    NoTrackOverlay(onPlay: onPlayPause)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(Spacing.xl)
    }
}

struct NoTrackOverlay: View {
    let onPlay: () -> Void

    var body: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: "music.note")
                .font(.system(size: 48, weight: .light))
                .foregroundColor(.textMuted)

            Text("Nothing Playing")
                .textStyle(Typography.xl)
                .foregroundColor(.text)

            Text("Tap to browse your library")
                .textStyle(Typography.base)
                .foregroundColor(.textMuted)

            PrimaryButton(title: "Browse Library", action: onPlay, fullWidth: false)
        }
        .padding(Spacing.xl)
        .background(Color.bg.opacity(0.9))
        .cornerRadius(Radius.card)
    }
}

// MARK: - Track Metadata

struct TrackMetadataView: View {
    let track: Track?
    let isPlaying: Bool
    let onShare: () -> Void
    let onQueue: () -> Void

    var body: some View {
        VStack(spacing: Spacing.xs) {
            if let track = track {
                HStack(spacing: Spacing.md) {
                    // Artwork thumbnail
                    if let artworkData = track.artworkData,
                       let uiImage = UIImage(data: artworkData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        RoundedRectangle(cornerRadius: Radius.sm)
                            .fill(Color.surface)
                            .overlay(Image(systemName: "music.note").foregroundColor(.textMuted))
                    }
                    .frame(width: 56, height: 56)
                    .cornerRadius(Radius.sm)

                    // Track info
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .textStyle(Typography.lg)
                            .foregroundColor(.text)
                            .lineLimit(1)

                        Text(track.artist)
                            .textStyle(Typography.sm)
                            .foregroundColor(.textMuted)
                            .lineLimit(1)

                        if let albumTitle = track.albumTitle {
                            Text(albumTitle)
                                .textStyle(Typography.xs)
                                .foregroundColor(.textSubtle)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    // Actions
                    HStack(spacing: Spacing.sm) {
                        IconButton(
                            systemName: "square.and.arrow.up",
                            action: onShare,
                            size: 20,
                            accessibilityLabel: "Share"
                        )

                        IconButton(
                            systemName: "list.bullet",
                            action: onQueue,
                            size: 20,
                            accessibilityLabel: "Queue"
                        )
                    }
                }
            } else {
                Text("Select a track to start playing")
                    .textStyle(Typography.base)
                    .foregroundColor(.textMuted)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, Spacing.screenPadding)
        .padding(.vertical, Spacing.md)
    }
}

// MARK: - Playback Controls

struct PlaybackControlsView: View {
    let isPlaying: Bool
    let shuffleEnabled: Bool
    let repeatMode: RepeatMode
    let onPlayPause: () -> Void
    let onNext: () -> Void
    let onPrevious: () -> Void
    let onShuffle: () -> Void
    let onRepeat: () -> Void

    var body: some View {
        HStack(spacing: Spacing.xl) {
            // Shuffle
            IconButton(
                systemName: shuffleEnabled ? "shuffle" : "shuffle",
                action: onShuffle,
                size: 20,
                color: shuffleEnabled ? .accent : .textMuted,
                accessibilityLabel: shuffleEnabled ? "Shuffle on" : "Shuffle off"
            )

            // Previous
            IconButton(
                systemName: "backward.fill",
                action: onPrevious,
                size: 28,
                accessibilityLabel: "Previous track"
            )

            // Play/Pause (larger)
            Button(action: onPlayPause) {
                ZStack {
                    Circle()
                        .fill(Color.accent)
                        .frame(width: 64, height: 64)
                        .shadow(Shadow.glow)

                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundColor(.onAccent)
                        .offset(x: isPlaying ? 0 : 2)
                }
            }
            .buttonStyle(PressableButtonStyle(scale: 0.92))
            .accessibilityLabel(isPlaying ? "Pause" : "Play")

            // Next
            IconButton(
                systemName: "forward.fill",
                action: onNext,
                size: 28,
                accessibilityLabel: "Next track"
            )

            // Repeat
            IconButton(
                systemName: repeatMode.iconName,
                action: onRepeat,
                size: 20,
                color: repeatMode == .off ? .textMuted : .accent,
                accessibilityLabel: repeatLabel
            )
        }
        .padding(.vertical, Spacing.md)
    }

    private var repeatLabel: String {
        switch repeatMode {
        case .off: return "Repeat off"
        case .one: return "Repeat one"
        case .all: return "Repeat all"
        }
    }
}

// MARK: - Progress Bar

struct ProgressBarView: View {
    let progress: Double
    let currentTime: TimeInterval
    let duration: TimeInterval
    let onSeek: (TimeInterval) -> Void

    @State private var isDragging = false
    @State private var dragProgress: Double = 0

    var body: some View {
        VStack(spacing: Spacing.xs) {
            // Scrubber
            GeometryReader { geometry in
                let width = geometry.size.width
                let dragX = dragProgress * width

                ZStack(alignment: .leading) {
                    // Track
                    Capsule()
                        .fill(Color.border)
                        .frame(height: 4)

                    // Progress
                    Capsule()
                        .fill(Color.accent)
                        .frame(width: max(4, (isDragging ? dragProgress : progress) * width), height: 4)

                    // Thumb
                    Circle()
                        .fill(Color.accent)
                        .frame(width: 16, height: 16)
                        .shadow(Shadow.sm)
                        .offset(x: max(8, min(width - 8, isDragging ? dragX : progress * width)) - 8)
                        .opacity(isDragging ? 1 : 0.6)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            dragProgress = max(0, min(1, value.location.x / width))
                        }
                        .onEnded { value in
                            isDragging = false
                            let seekTime = dragProgress * duration
                            onSeek(seekTime)
                        }
                )
            }
            .frame(height: 20)

            // Time labels
            HStack {
                Text(formatTime(currentTime))
                    .textStyle(Typography.xs)
                    .foregroundColor(.textMuted)
                    .monospacedDigit()

                Spacer()

                Text(formatTime(duration))
                    .textStyle(Typography.xs)
                    .foregroundColor(.textMuted)
                    .monospacedDigit()
            }
            .padding(.horizontal, Spacing.xs)
        }
        .padding(.horizontal, Spacing.screenPadding)
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Vinyl Style Gallery (Sheet)

struct VinylStyleGalleryView: View {
    let selectedStyle: VinylStyleID
    let onSelect: (VinylStyleID) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Spacing.componentGap)], spacing: Spacing.componentGap) {
                    ForEach(VinylStyle.allStyles) { style in
                        VinylStyleCard(
                            style: style,
                            isSelected: style.id == selectedStyle,
                            isOwned: !style.isPremium || style.id == .pearl, // Demo: liquid + pearl free
                            onTap: { onSelect(style.id) }
                        )
                    }
                }
                .padding(Spacing.screenPadding)
            }
            .background(Color.bg)
            .navigationTitle("Vinyl Styles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct VinylStyleCard: View {
    let style: VinylStyle
    let isSelected: Bool
    let isOwned: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Spacing.md) {
                // Mini vinyl preview
                VinylRecord(
                    style: style.id,
                    isPlaying: isSelected,
                    progress: 0,
                    size: 120
                )
                .frame(width: 120, height: 120)

                // Info
                VStack(spacing: 4) {
                    HStack(spacing: Spacing.xs) {
                        Text(style.name)
                            .textStyle(Typography.base)
                            .foregroundColor(.text)

                        if !isOwned && style.isPremium {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.accent)
                        }
                    }

                    Text(style.description)
                        .textStyle(Typography.xs)
                        .foregroundColor(.textMuted)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(Spacing.md)
            .background(Color.surface)
            .cornerRadius(Radius.card)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card)
                    .stroke(isSelected ? Color.accent : (isOwned ? Color.border : Color.border.opacity(0.5)), lineWidth: isSelected ? BorderWidth.thick : BorderWidth.thin)
            )
            .opacity(isOwned || isSelected ? 1 : 0.7)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.98))
        .disabled(!isOwned && !isSelected)
    }
}

// MARK: - Queue View (Sheet)

struct QueueView: View {
    let queue: [Track]
    let currentIndex: Int
    let onSelect: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(queue.enumerated()), id: \.element.id) { index, track in
                    QueueRow(
                        track: track,
                        isPlaying: index == currentIndex,
                        isCurrent: index == currentIndex,
                        onTap: { onSelect(index) }
                    )
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))
                }
                .onMove { indices, newOffset in
                    // TODO: Implement queue reorder
                }
            }
            .listStyle(.plain)
            .background(Color.bg)
            .navigationTitle("Up Next")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Clear", role: .destructive) {
                        // TODO: Clear queue
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct QueueRow: View {
    let track: Track
    let isPlaying: Bool
    let isCurrent: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                // Artwork
                if let artworkData = track.artworkData,
                   let uiImage = UIImage(data: artworkData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(Color.surface)
                        .overlay(Image(systemName: "music.note").foregroundColor(.textMuted))
                }
                .frame(width: 50, height: 50)
                .cornerRadius(Radius.sm)

                // Info
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .textStyle(Typography.sm)
                        .foregroundColor(isCurrent ? .accent : .text)
                        .lineLimit(1)

                    Text(track.artist)
                        .textStyle(Typography.xs)
                        .foregroundColor(.textMuted)
                        .lineLimit(1)
                }

                Spacer()

                // Playing indicator
                if isPlaying {
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.accent)
                        .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing)
                }

                // Duration
                Text(track.durationFormatted)
                    .textStyle(Typography.xs)
                    .foregroundColor(.textSubtle)
                    .monospacedDigit()
            }
            .padding(.vertical, Spacing.xs)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99))
    }
}

// MARK: - Share Card View (Sheet)

struct ShareCardView: View {
    let track: Track
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTemplate = "vinyl_classic"
    @State private var isGenerating = false

    let templates = [
        ("vinyl_classic", "Vinyl Classic"),
        ("minimal", "Minimal"),
        ("stories", "Stories")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.sectionGap) {
                // Preview
                ShareCardPreview(track: track, template: selectedTemplate)

                // Template picker
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text("Choose Style")
                        .textStyle(Typography.lg)
                        .foregroundColor(.text)

                    HStack(spacing: Spacing.md) {
                        ForEach(templates, id: \.0) { id, name in
                            Button(action: { selectedTemplate = id }) {
                                VStack(spacing: Spacing.xs) {
                                    RoundedRectangle(cornerRadius: Radius.md)
                                        .fill(Color.surface)
                                        .frame(height: 80)
                                        .overlay(
                                            Image(systemName: id == "stories" ? "rectangle.portrait" : "square")
                                                .foregroundColor(.textMuted)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: Radius.md)
                                                .stroke(selectedTemplate == id ? Color.accent : Color.border, lineWidth: selectedTemplate == id ? BorderWidth.thick : BorderWidth.thin)
                                        )

                                    Text(name)
                                        .textStyle(Typography.xs)
                                        .foregroundColor(.textMuted)
                                }
                            }
                            .buttonStyle(PressableButtonStyle(scale: 0.98))
                        }
                    }
                }

                Spacer()

                // Actions
                VStack(spacing: Spacing.md) {
                    PrimaryButton(
                        title: isGenerating ? "Generating..." : "Save Image",
                        action: generateAndSave,
                        isLoading: isGenerating,
                        isDisabled: isGenerating
                    )

                    GhostButton(title: "Cancel", action: { dismiss() }, fullWidth: true)
                }
            }
            .padding(Spacing.screenPadding)
            .background(Color.bg)
            .navigationTitle("Share Track")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
    }

    private func generateAndSave() {
        isGenerating = true
        Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            await MainActor.run {
                isGenerating = false
                dismiss()
            }
        }
    }
}

struct ShareCardPreview: View {
    let track: Track
    let template: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.card)
                .fill(Color.surface)
                .aspectRatio(template == "stories" ? 9/16 : 1, contentMode: .fit)

            VStack {
                if let artworkData = track.artworkData,
                   let uiImage = UIImage(data: artworkData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 200)
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 60, weight: .light))
                        .foregroundColor(.textMuted)
                }

                VStack(spacing: Spacing.xs) {
                    Text(track.title)
                        .textStyle(Typography.xl)
                        .foregroundColor(.text)

                    Text(track.artist)
                        .textStyle(Typography.base)
                        .foregroundColor(.textMuted)
                }
                .padding(.top, Spacing.md)
            }
            .padding(Spacing.xl)
        }
        .shadow(Shadow.card)
    }
}

// MARK: - Preview

#Preview("Turntable View") {
    TurntableView()
        .environmentObject(ServiceContainer())
        .environmentObject(AppState())
        .preferredColorScheme(.dark)
}