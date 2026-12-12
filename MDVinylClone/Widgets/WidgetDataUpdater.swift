//
//  WidgetDataUpdater.swift
//  MDVinylClone
//
//  Updates widget data from the main app to App Group shared storage
//

import Foundation
import WidgetKit

final class WidgetDataUpdater {
    static let shared = WidgetDataUpdater()

    private let appGroupID = "group.com.vinyl.mdvinyl"
    private let userDefaults: UserDefaults

    private init() {
        self.userDefaults = UserDefaults(suiteName: appGroupID) ?? .standard
    }

    func updateNowPlaying(track: Track?, isPlaying: Bool, progress: Double) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        let trackData: [String: Any]?
        if let track = track {
            trackData = [
                "id": track.id,
                "serviceID": track.serviceID,
                "service": track.service.rawValue,
                "title": track.title,
                "artist": track.artist,
                "albumTitle": track.albumTitle ?? "",
                "artworkURL": track.artworkURL ?? "",
                "durationMS": track.durationMS,
                "trackNumber": track.trackNumber ?? 0,
                "discNumber": track.discNumber ?? 0,
                "isExplicit": track.isExplicit,
                "previewURL": track.previewURL ?? "",
                "serviceURL": track.serviceURL ?? "",
                "createdAt": ISO8601DateFormatter().string(from: track.createdAt)
            ]
        } else {
            trackData = nil
        }

        let data: [String: Any] = [
            "track": trackData ?? NSNull(),
            "isPlaying": isPlaying,
            "progress": progress,
            "updatedAt": ISO8601DateFormatter().string(from: Date())
        ]

        userDefaults.set(data, forKey: "currentPlayback")
        userDefaults.synchronize()

        // Trigger widget timeline reload
        WidgetCenter.shared.reloadAllTimelines()
    }

    func updateWidgetConfig(_ config: WidgetConfig) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        if let data = try? encoder.encode(config) {
            userDefaults.set(data, forKey: "widgetConfig_\(config.size.rawValue)")
            userDefaults.synchronize()
        }

        WidgetCenter.shared.reloadAllTimelines()
    }

    func getWidgetConfig(for size: WidgetSize) -> WidgetConfig? {
        guard let data = userDefaults.data(forKey: "widgetConfig_\(size.rawValue)") else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetConfig.self, from: data)
    }
}

// Extension to integrate with playback service
extension PlaybackServiceProtocol {
    func updateWidget() {
        Task { @MainActor in
            WidgetDataUpdater.shared.updateNowPlaying(
                track: currentTrack,
                isPlaying: playbackState == .playing,
                progress: progress
            )
        }
    }
}