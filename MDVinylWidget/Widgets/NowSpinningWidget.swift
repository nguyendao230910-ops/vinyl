//
//  NowSpinningWidget.swift
//  MDVinylWidget
//
//  Now Spinning widget - shows animated vinyl with track info
//

import WidgetKit
import SwiftUI

// Shared types for widget (duplicated from DomainModels to avoid cross-target dependency)
enum VinylStyleID: String, CaseIterable, Codable {
    case liquid, sparkle, glitter, holographic, pearl
}

enum WidgetSize: String, Codable {
    case small, medium, large, extraLarge
}

enum WidgetStyle: String, Codable {
    case classic, minimal, ambient
}

enum WidgetBackground: String, Codable {
    case blur, color, transparent
}

struct Track: Codable {
    let id: String
    let serviceID: String
    let service: String
    let title: String
    let artist: String
    let albumTitle: String?
    let artworkURL: String?
    let artworkData: Data?
    let durationMS: Int
    let trackNumber: Int?
    let discNumber: Int?
    let isExplicit: Bool
    let previewURL: String?
    let serviceURL: String?
    let createdAt: Date

    static let demoTrack = Track(
        id: "demo-1",
        serviceID: "demo-1",
        service: "appleMusic",
        title: "Midnight City",
        artist: "M83",
        albumTitle: "Hurry Up, We're Dreaming",
        artworkURL: nil,
        artworkData: nil,
        durationMS: 245000,
        trackNumber: 1,
        discNumber: 1,
        isExplicit: false,
        previewURL: nil,
        serviceURL: nil,
        createdAt: Date()
    )
}

struct WidgetTimelineEntry: Codable {
    let date: Date
    let track: Track?
    let isPlaying: Bool
    let progress: Double
    let vinylStyleID: VinylStyleID
    let size: WidgetSize
    let style: WidgetStyle
    let backgroundType: WidgetBackground
    let backgroundColor: String?
    let showArtwork: Bool
    let showControls: Bool
}

struct NowSpinningWidget: Widget {
    let kind: String = "NowSpinningWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: WidgetConfigurationIntent.self, provider: NowSpinningProvider()) { entry in
            NowSpinningWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Now Spinning")
        .description("See what's playing on your virtual turntable")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
    }
}

// MARK: - Timeline Provider

struct NowSpinningProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> NowSpinningEntry {
        NowSpinningEntry.placeholder
    }

    func snapshot(for configuration: WidgetConfigurationIntent, in context: Context) async -> NowSpinningEntry {
        NowSpinningEntry.placeholder
    }

    func timeline(for configuration: WidgetConfigurationIntent, in context: Context) async -> Timeline<NowSpinningEntry> {
        // Read from App Group shared storage
        let sharedData = WidgetDataStore.shared.getCurrentPlayback()

        var entries: [NowSpinningEntry] = []
        let now = Date()

        // Generate entries for next 8 hours (WidgetKit budget: 40-60 refreshes/day)
        for hour in 0..<8 {
            let date = now.addingTimeInterval(TimeInterval(hour * 3600))

            // Progress advances if playing
            let progress = sharedData.isPlaying
                ? min(1.0, sharedData.progress + Double(hour) * 0.125)
                : sharedData.progress

            let entry = NowSpinningEntry(
                date: date,
                track: sharedData.track,
                isPlaying: sharedData.isPlaying,
                progress: progress,
                vinylStyle: configuration.vinylStyle.toVinylStyleID(),
                size: configuration.size.toWidgetSize(),
                style: .classic,
                backgroundType: configuration.backgroundStyle.toWidgetBackground(),
                backgroundColor: nil,
                showArtwork: configuration.showArtwork,
                showControls: configuration.showControls
            )
            entries.append(entry)
        }

        return Timeline(entries: entries, policy: .atEnd)
    }
}

// MARK: - Timeline Entry

struct NowSpinningEntry: TimelineEntry {
    let date: Date
    let track: Track?
    let isPlaying: Bool
    let progress: Double
    let vinylStyle: VinylStyleID
    let size: WidgetSize
    let style: WidgetStyle
    let backgroundType: WidgetBackground
    let backgroundColor: String?
    let showArtwork: Bool
    let showControls: Bool

    static let placeholder = NowSpinningEntry(
        date: Date(),
        track: Track.demoTrack,
        isPlaying: true,
        progress: 0.3,
        vinylStyle: .liquid,
        size: .medium,
        style: .classic,
        backgroundType: .blur,
        backgroundColor: nil,
        showArtwork: true,
        showControls: true
    )
}

// MARK: - Widget Data Store (reads from App Group)

final class WidgetDataStore {
    static let shared = WidgetDataStore()

    private let appGroupID = "group.com.vinyl.mdvinyl"
    private let userDefaults: UserDefaults

    private init() {
        self.userDefaults = UserDefaults(suiteName: appGroupID) ?? .standard
    }

    struct PlaybackData {
        let track: Track?
        let isPlaying: Bool
        let progress: Double
    }

    func getCurrentPlayback() -> PlaybackData {
        // In production, this reads from shared UserDefaults written by the main app
        // For now, return demo data
        return PlaybackData(
            track: Track.demoTrack,
            isPlaying: true,
            progress: 0.3
        )
    }

    // Called by main app to update widget data
    func updatePlayback(track: Track?, isPlaying: Bool, progress: Double) {
        let data: [String: Any] = [
            "track": track != nil ? [
                "id": track!.id,
                "serviceID": track!.serviceID,
                "service": track!.service,
                "title": track!.title,
                "artist": track!.artist,
                "albumTitle": track!.albumTitle ?? "",
                "artworkURL": track!.artworkURL ?? "",
                "durationMS": track!.durationMS,
                "trackNumber": track!.trackNumber ?? 0,
                "discNumber": track!.discNumber ?? 0,
                "isExplicit": track!.isExplicit,
                "previewURL": track!.previewURL ?? "",
                "serviceURL": track!.serviceURL ?? "",
                "createdAt": ISO8601DateFormatter().string(from: track!.createdAt)
            ] : NSNull(),
            "isPlaying": isPlaying,
            "progress": progress,
            "updatedAt": ISO8601DateFormatter().string(from: Date())
        ]
        userDefaults.set(data, forKey: "currentPlayback")
        userDefaults.synchronize()
    }
}

// MARK: - Widget Views

struct NowSpinningWidgetEntryView: View {
    var entry: NowSpinningEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .systemMedium:
            MediumWidgetView(entry: entry)
        case .systemLarge:
            LargeWidgetView(entry: entry)
        case .systemExtraLarge:
            ExtraLargeWidgetView(entry: entry)
        @unknown default:
            MediumWidgetView(entry: entry)
        }
    }
}

// MARK: - Small Widget (155x155)

struct SmallWidgetView: View {
    let entry: NowSpinningEntry

    var body: some View {
        ZStack {
            widgetBackground

            VStack(spacing: 8) {
                // Mini vinyl
                MiniVinylView(
                    style: entry.vinylStyle,
                    isPlaying: entry.isPlaying,
                    progress: entry.progress,
                    size: 80,
                    artwork: entry.track?.artworkData
                )

                if let track = entry.track {
                    VStack(spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)

                        Text(track.artist)
                            .font(.system(size: 9, weight: .regular))
                            .foregroundColor(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                } else {
                    Text("Nothing Playing")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            .padding(12)
        }
        .widgetURL(URL(string: "vinyl://play"))
    }

    @ViewBuilder
    var widgetBackground: some View {
        switch entry.backgroundType {
        case .blur:
            Rectangle().fill(.ultraThinMaterial)
        case .color:
            Rectangle().fill(Color(hex: entry.backgroundColor ?? "#1a1a2e"))
        case .transparent:
            Rectangle().fill(Color.clear)
        }
    }
}

// MARK: - Medium Widget (329x155)

struct MediumWidgetView: View {
    let entry: NowSpinningEntry

    var body: some View {
        ZStack {
            widgetBackground

            HStack(spacing: 16) {
                // Vinyl
                MiniVinylView(
                    style: entry.vinylStyle,
                    isPlaying: entry.isPlaying,
                    progress: entry.progress,
                    size: 110,
                    artwork: entry.track?.artworkData
                )

                // Track info + controls
                VStack(alignment: .leading, spacing: 8) {
                    if let track = entry.track {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(2)

                            Text(track.artist)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .lineLimit(1)

                            if let album = track.albumTitle {
                                Text(album)
                                    .font(.system(size: 11, weight: .regular))
                                    .foregroundColor(.white.opacity(0.6))
                                    .lineLimit(1)
                            }
                        }

                        Spacer()

                        // Progress
                        VStack(spacing: 4) {
                            ProgressRingWidget(progress: entry.progress, size: 40, lineWidth: 3)
                                .overlay(
                                    Text("\(Int(entry.progress * 100))%")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(.white)
                                )

                            Text("\(formatTime(entry.track?.durationMS ?? 0))")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                                .monospacedDigit()
                        }

                        // Controls
                        if entry.showControls {
                            HStack(spacing: 16) {
                                WidgetButton(systemName: "backward.fill", action: "vinyl://previous")
                                WidgetButton(systemName: entry.isPlaying ? "pause.fill" : "play.fill", action: "vinyl://playpause", isPrimary: true)
                                WidgetButton(systemName: "forward.fill", action: "vinyl://next")
                            }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Nothing Playing")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)

                            Text("Open app to start")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.7))
                        }
                        Spacer()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
        }
        .widgetURL(URL(string: "vinyl://play"))
    }

    @ViewBuilder
    var widgetBackground: some View {
        switch entry.backgroundType {
        case .blur:
            Rectangle().fill(.ultraThinMaterial)
        case .color:
            Rectangle().fill(Color(hex: entry.backgroundColor ?? "#1a1a2e"))
        case .transparent:
            Rectangle().fill(Color.clear)
        }
    }
}

// MARK: - Large Widget (329x345)

struct LargeWidgetView: View {
    let entry: NowSpinningEntry

    var body: some View {
        ZStack {
            widgetBackground

            VStack(spacing: 16) {
                // Large vinyl
                MiniVinylView(
                    style: entry.vinylStyle,
                    isPlaying: entry.isPlaying,
                    progress: entry.progress,
                    size: 180,
                    artwork: entry.track?.artworkData
                )

                if let track = entry.track {
                    VStack(spacing: 8) {
                        Text(track.title)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        Text(track.artist)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(.white.opacity(0.8))

                        if let album = track.albumTitle {
                            Text(album)
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.6))
                        }

                        // Progress bar
                        ProgressBarWidget(progress: entry.progress)
                            .frame(height: 4)
                            .padding(.horizontal, 20)

                        HStack {
                            Text("0:00")
                            Spacer()
                            Text(formatTime(track.durationMS))
                        }
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.6))
                        .padding(.horizontal, 20)

                        // Controls
                        if entry.showControls {
                            HStack(spacing: 24) {
                                WidgetButton(systemName: "shuffle", action: "vinyl://shuffle")
                                WidgetButton(systemName: "backward.fill", action: "vinyl://previous")
                                WidgetButton(systemName: entry.isPlaying ? "pause.fill" : "play.fill", action: "vinyl://playpause", isPrimary: true, size: 50)
                                WidgetButton(systemName: "forward.fill", action: "vinyl://next")
                                WidgetButton(systemName: "repeat", action: "vinyl://repeat")
                            }
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        Text("Nothing Playing")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)

                        Text("Open the app to connect your music service")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                }
            }
            .padding(20)
        }
        .widgetURL(URL(string: "vinyl://play"))
    }

    @ViewBuilder
    var widgetBackground: some View {
        switch entry.backgroundType {
        case .blur:
            Rectangle().fill(.ultraThinMaterial)
        case .color:
            Rectangle().fill(Color(hex: entry.backgroundColor ?? "#1a1a2e"))
        case .transparent:
            Rectangle().fill(Color.clear)
        }
    }
}

// MARK: - Extra Large Widget (360x380)

struct ExtraLargeWidgetView: View {
    let entry: NowSpinningEntry

    var body: some View {
        ZStack {
            widgetBackground

            VStack(spacing: 12) {
                // Full-size vinyl with tonearm
                LargeVinylWithTonearm(
                    style: entry.vinylStyle,
                    isPlaying: entry.isPlaying,
                    progress: entry.progress,
                    size: 220,
                    artwork: entry.track?.artworkData
                )

                if let track = entry.track {
                    VStack(spacing: 6) {
                        Text(track.title)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        Text(track.artist)
                            .font(.system(size: 17))
                            .foregroundColor(.white.opacity(0.8))

                        // Progress
                        ProgressBarWidget(progress: entry.progress)
                            .frame(height: 3)
                            .padding(.horizontal, 30)
                    }
                }
            }
            .padding(16)
        }
        .widgetURL(URL(string: "vinyl://play"))
    }

    @ViewBuilder
    var widgetBackground: some View {
        switch entry.backgroundType {
        case .blur:
            Rectangle().fill(.ultraThinMaterial)
        case .color:
            Rectangle().fill(Color(hex: entry.backgroundColor ?? "#1a1a2e"))
        case .transparent:
            Rectangle().fill(Color.clear)
        }
    }
}

// MARK: - Mini Vinyl View

struct MiniVinylView: View {
    let style: VinylStyleID
    let isPlaying: Bool
    let progress: Double
    let size: CGFloat
    let artwork: Data?

    @State private var rotation: Double = 0

    var body: some View {
        ZStack {
            // Vinyl surface
            Circle()
                .fill(Color.black)
                .frame(width: size, height: size)

            // Style overlay
            styleOverlay
                .frame(width: size * 0.85, height: size * 0.85)

            // Grooves
            GroovePatternWidget(size: size * 0.8, count: 30)

            // Center label
            Circle()
                .fill(Color(hex: "#1a1a2e"))
                .frame(width: size * 0.3, height: size * 0.3)
                .overlay(
                    Group {
                        if let artwork = artwork, let uiImage = UIImage(data: artwork) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Image(systemName: "music.note")
                                .font(.system(size: size * 0.1, weight: .light))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                    .frame(width: size * 0.25, height: size * 0.25)
                    .clipShape(Circle())
                )

            // Progress ring
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color(hex: "#c0395a"), style: StrokeStyle(lineWidth: max(1, size * 0.015), lineCap: .round))
                .frame(width: size + 6, height: size + 6)
                .rotationEffect(.degrees(-90))
        }
        .rotationEffect(.degrees(rotation))
        .onAppear {
            if isPlaying {
                withAnimation(.linear(duration: 3.6).repeatForever(autoreverses: false)) {
                    rotation = 360
                }
            }
        }
        .onChange(of: isPlaying) { _, playing in
            if playing {
                withAnimation(.linear(duration: 3.6).repeatForever(autoreverses: false)) {
                    rotation = 360
                }
            } else {
                rotation = 0
            }
        }
    }

    @ViewBuilder
    var styleOverlay: some View {
        switch style {
        case .liquid:
            Circle()
                .fill(
                    AngularGradient(
                        colors: [Color(hex: "#c0395a").opacity(0.3), Color.purple.opacity(0.2), Color.blue.opacity(0.15), Color(hex: "#c0395a").opacity(0.3)],
                        center: .center
                    )
                )
                .opacity(0.6)
        case .sparkle:
            SparkleOverlayWidget(size: size * 0.85)
        case .glitter:
            GlitterOverlayWidget(size: size * 0.85)
        case .holographic:
            Circle()
                .fill(
                    AngularGradient(
                        colors: (0..<12).map { i in Color(hue: Double(i)/12, saturation: 0.6, brightness: 0.8) },
                        center: .center
                    )
                )
                .opacity(0.4)
                .blendMode(.overlay)
        case .pearl:
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.3), Color.clear, Color.white.opacity(0.05)],
                        center: UnitPoint(x: 0.3, y: 0.3),
                        startRadius: 0,
                        endRadius: size * 0.4
                    )
                )
        }
    }
}

// MARK: - Large Vinyl with Tonearm

struct LargeVinylWithTonearm: View {
    let style: VinylStyleID
    let isPlaying: Bool
    let progress: Double
    let size: CGFloat
    let artwork: Data?

    @State private var rotation: Double = 0
    @State private var tonearmAngle: Double = -25

    var body: some View {
        ZStack {
            // Vinyl
            MiniVinylView(
                style: style,
                isPlaying: isPlaying,
                progress: progress,
                size: size,
                artwork: artwork
            )

            // Tonearm
            TonearmWidget(
                isPlaying: isPlaying,
                vinylSize: size,
                armAngle: $tonearmAngle
            )
            .offset(x: size * 0.25, y: -size * 0.15)
        }
        .onChange(of: isPlaying) { _, playing in
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                tonearmAngle = playing ? 0 : -25
            }
        }
    }
}

struct TonearmWidget: View {
    let isPlaying: Bool
    let vinylSize: CGFloat
    @Binding var armAngle: Double

    var body: some View {
        let armLength = vinylSize * 0.7

        ZStack {
            // Arm
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                let control = CGPoint(
                    x: cos((armAngle - 10) * .pi / 180) * armLength * 0.5,
                    y: sin((armAngle - 10) * .pi / 180) * armLength * 0.5
                )
                let end = CGPoint(
                    x: cos(armAngle * .pi / 180) * armLength,
                    y: sin(armAngle * .pi / 180) * armLength
                )
                path.addQuadCurve(to: end, control: control)
            }
            .stroke(
                LinearGradient(colors: [Color.gray, Color.white.opacity(0.8), Color.gray], startPoint: .leading, endPoint: .trailing),
                style: StrokeStyle(lineWidth: 4, lineCap: .round)
            )

            // Counterweight
            Circle()
                .fill(Color.gray)
                .frame(width: 24, height: 24)
                .offset(
                    x: cos((armAngle - 180) * .pi / 180) * 30,
                    y: sin((armAngle - 180) * .pi / 180) * 30
                )

            // Needle
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.black)
                .frame(width: 2, height: 12)
                .offset(
                    x: cos(armAngle * .pi / 180) * (armLength - 10),
                    y: sin(armAngle * .pi / 180) * (armLength - 10)
                )
        }
    }
}

// MARK: - Widget Helpers

struct GroovePatternWidget: View {
    let size: CGFloat
    let count: Int

    var body: some View {
        ZStack {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .stroke(Color.white.opacity(0.05), lineWidth: 0.5)
                    .frame(width: size * (0.15 + Double(i) * 0.012), height: size * (0.15 + Double(i) * 0.012))
            }
        }
    }
}

struct SparkleOverlayWidget: View {
    let size: CGFloat
    @State private var phase: Double = 0

    var body: some View {
        ZStack {
            ForEach(0..<20) { i in
                let angle = Double(i) * 18 + phase
                let radius = size * 0.4 * (0.3 + Double(i % 3) * 0.2)

                Circle()
                    .fill(Color.white.opacity(0.8))
                    .frame(width: CGFloat.random(in: 1...2), height: CGFloat.random(in: 1...2))
                    .offset(
                        x: cos(angle * .pi / 180) * radius,
                        y: sin(angle * .pi / 180) * radius
                    )
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) {
                phase = 360
            }
        }
    }
}

struct GlitterOverlayWidget: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<30) { i in
                let angle = Double(i) * 12
                let radius = size * 0.38 * Double.random(in: 0.1...0.95)

                RoundedRectangle(cornerRadius: 0.5)
                    .fill(Color.white.opacity(Double.random(in: 0.4...0.9)))
                    .frame(
                        width: CGFloat.random(in: 1...4),
                        height: CGFloat.random(in: 1...2)
                    )
                    .rotationEffect(.degrees(Double.random(in: 0...360)))
                    .offset(
                        x: cos(angle * .pi / 180) * radius,
                        y: sin(angle * .pi / 180) * radius
                    )
            }
        }
    }
}

struct ProgressRingWidget: View {
    let progress: Double
    let size: CGFloat
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.2), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color(hex: "#c0395a"), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.5), value: progress)
        }
        .frame(width: size, height: size)
    }
}

struct ProgressBarWidget: View {
    let progress: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.2))

                Capsule()
                    .fill(Color(hex: "#c0395a"))
                    .frame(width: geometry.size.width * progress)
                    .animation(.easeInOut(duration: 0.3), value: progress)
            }
        }
    }
}

struct WidgetButton: View {
    let systemName: String
    let action: String
    var isPrimary: Bool = false
    var size: CGFloat = 36

    var body: some View {
        Link(destination: URL(string: action)!) {
            Image(systemName: systemName)
                .font(.system(size: isPrimary ? size * 0.5 : size * 0.4, weight: .medium))
                .foregroundColor(isPrimary ? .black : .white)
                .frame(width: size, height: size)
                .background(isPrimary ? Color(hex: "#c0395a") : Color.white.opacity(0.15))
                .clipShape(Circle())
        }
    }
}

private func formatTime(_ ms: Int) -> String {
    let totalSeconds = ms / 1000
    let minutes = totalSeconds / 60
    let seconds = totalSeconds % 60
    return String(format: "%d:%02d", minutes, seconds)
}

// MARK: - Configuration Extensions

extension WidgetSizeOption {
    func toWidgetSize() -> WidgetSize {
        switch self {
        case .small: return .small
        case .medium: return .medium
        case .large: return .large
        case .extraLarge: return .extraLarge
        }
    }
}

extension VinylStyleOption {
    func toVinylStyleID() -> VinylStyleID {
        switch self {
        case .liquid: return .liquid
        case .sparkle: return .sparkle
        case .glitter: return .glitter
        case .holographic: return .holographic
        case .pearl: return .pearl
        }
    }
}

extension BackgroundStyleOption {
    func toWidgetBackground() -> WidgetBackground {
        switch self {
        case .blur: return .blur
        case .color: return .color
        case .transparent: return .transparent
        }
    }
}

// MARK: - Preview

#Preview("Widget Small", as: .systemSmall) {
    NowSpinningWidget()
} timeline: {
    NowSpinningEntry.placeholder
}

#Preview("Widget Medium", as: .systemMedium) {
    NowSpinningWidget()
} timeline: {
    NowSpinningEntry.placeholder
}

#Preview("Widget Large", as: .systemLarge) {
    NowSpinningWidget()
} timeline: {
    NowSpinningEntry.placeholder
}