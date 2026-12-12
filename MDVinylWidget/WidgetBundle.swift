//
//  WidgetBundle.swift
//  MDVinylWidget
//
//  WidgetKit bundle for home screen widgets
//

import WidgetKit
import SwiftUI

@main
struct MDVinylWidgetBundle: WidgetBundle {
    var body: some Widget {
        NowSpinningWidget()
    }
}

// MARK: - Configuration Intent

struct WidgetConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Widget Configuration"
    static var description: LocalizedStringResource = "Configure your Vinyl widget"

    @Parameter(title: "Widget Size", default: .medium)
    var size: WidgetSizeOption

    @Parameter(title: "Vinyl Style", default: .liquid)
    var vinylStyle: VinylStyleOption

    @Parameter(title: "Show Controls", default: true)
    var showControls: Bool

    @Parameter(title: "Show Artwork", default: true)
    var showArtwork: Bool

    @Parameter(title: "Background Style", default: .blur)
    var backgroundStyle: BackgroundStyleOption
}

enum WidgetSizeOption: String, AppEnum {
    case small, medium, large, extraLarge

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Widget Size"
    static var caseDisplayRepresentations: [WidgetSizeOption: DisplayRepresentation] = [
        .small: "Small",
        .medium: "Medium",
        .large: "Large",
        .extraLarge: "Extra Large"
    ]
}

enum VinylStyleOption: String, AppEnum {
    case liquid, sparkle, glitter, holographic, pearl

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Vinyl Style"
    static var caseDisplayRepresentations: [VinylStyleOption: DisplayRepresentation] = [
        .liquid: "Liquid",
        .sparkle: "Sparkle",
        .glitter: "Glitter",
        .holographic: "Holographic",
        .pearl: "Pearl"
    ]
}

enum BackgroundStyleOption: String, AppEnum {
    case blur, color, transparent

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Background"
    static var caseDisplayRepresentations: [BackgroundStyleOption: DisplayRepresentation] = [
        .blur: "Blur",
        .color: "Color",
        .transparent: "Transparent"
    ]
}