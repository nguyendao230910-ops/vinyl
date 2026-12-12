//
//  DesignTokens.swift
//  MDVinylShared
//
//  Design system tokens converted from tokens.json
//  All values match the WCAG AA validated token set.
//

import SwiftUI

// MARK: - Color Tokens

extension Color {
    // Core roles
    static let bg = Color(hex: "0a0a0f")
    static let bgElevated = Color(hex: "111118")
    static let bgOverlay = Color(hex: "000000").opacity(0.8)
    static let surface = Color(hex: "16161f")
    static let surfaceHover = Color(hex: "1d1d28")
    static let surfaceActive = Color(hex: "242432")
    static let border = Color(hex: "2a2a3a")
    static let borderInput = Color(hex: "6a6a82")
    static let borderFocus = Color.accent
    static let text = Color(hex: "f0f0f5")
    static let textMuted = Color(hex: "8a8a9a")
    static let textSubtle = Color(hex: "6a6a7e")
    static let textInverse = Color(hex: "0a0a0f")

    // Brand / Accent (placeholder - replica-brand will replace)
    static let accent = Color(hex: "c0395a")
    static let accentHover = Color(hex: "a8304e")
    static let accentMuted = Color(hex: "c0395a").opacity(0.15)
    static let onAccent = Color.white

    // Status
    static let danger = Color(hex: "ef4444")
    static let dangerMuted = Color(hex: "ef4444").opacity(0.15)
    static let success = Color(hex: "22c55e")
    static let successMuted = Color(hex: "22c55e").opacity(0.15)
    static let warning = Color(hex: "f59e0b")
    static let warningMuted = Color(hex: "f59e0b").opacity(0.15)

    // Vinyl-specific
    static let vinylTrack = Color(hex: "0d0d12")
    static let vinylLabel = Color(hex: "1a1a2e")
    static let vinylRim = Color(hex: "1f1f2e")
    static let tonearm = Color(hex: "2d2d3d")
    static let tonearmAccent = Color(hex: "c0c0c0")
    static let needle = Color(hex: "1a1a1a")
    static let grooveHighlight = Color(hex: "2a2a3a")

    // Semantic aliases
    static let primary = Color.accent
    static let primaryHover = Color.accentHover
    static let primaryContainer = Color.accentMuted
    static let onPrimary = Color.onAccent
    static let secondary = Color.surface
    static let onSecondary = Color.text
    static let tertiary = Color.bgElevated
    static let onTertiary = Color.text
    static let error = Color.danger
    static let onError = Color.textInverse
    static let errorContainer = Color.dangerMuted
    static let successColor = Color.success
    static let onSuccess = Color.textInverse
    static let successContainer = Color.successMuted
    static let outline = Color.border
    static let outlineVariant = Color.borderInput
    static let surfaceVariant = Color.surfaceHover
    static let scrim = Color.bgOverlay
}

// MARK: - Hex Color Initializer

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Typography Tokens

enum Typography {
    // Font families
    static let sans = Font.custom("Geist", size: 15, relativeTo: .body)
    static let mono = Font.custom("Geist Mono", size: 13, relativeTo: .body)
    static let display = Font.custom("Geist", size: 28, relativeTo: .title)

    // Type scale (size, lineHeight, weight, tracking)
    struct Style {
        let size: CGFloat
        let lineHeight: CGFloat
        let weight: Font.Weight
        let tracking: CGFloat
        let font: Font

        init(size: CGFloat, lineHeight: CGFloat, weight: Font.Weight, tracking: CGFloat, relativeTo: Font.TextStyle = .body) {
            self.size = size
            self.lineHeight = lineHeight
            self.weight = weight
            self.tracking = tracking
            self.font = Font.custom("Geist", fixedSize: size).weight(weight)
        }
    }

    static let xs = Style(size: 11, lineHeight: 16, weight: .regular, tracking: 0.02)
    static let sm = Style(size: 13, lineHeight: 20, weight: .regular, tracking: 0.01)
    static let base = Style(size: 15, lineHeight: 24, weight: .regular, tracking: 0)
    static let lg = Style(size: 17, lineHeight: 26, weight: .regular, tracking: -0.01)
    static let xl = Style(size: 20, lineHeight: 28, weight: .medium, tracking: -0.015)
    static let xxl = Style(size: 28, lineHeight: 36, weight: .semibold, tracking: -0.02)
    static let xxxl = Style(size: 40, lineHeight: 48, weight: .bold, tracking: -0.025)
    static let xxxxl = Style(size: 56, lineHeight: 64, weight: .bold, tracking: -0.03)

    // Font weights
    static let normal = Font.Weight.regular
    static let medium = Font.Weight.medium
    static let semibold = Font.Weight.semibold
    static let bold = Font.Weight.bold
}

// MARK: - Spacing Tokens

enum Spacing {
    static let base: CGFloat = 4

    static let zero: CGFloat = 0
    static let xxxs: CGFloat = 4
    static let xxs: CGFloat = 8
    static let xs: CGFloat = 12
    static let sm: CGFloat = 16
    static let md: CGFloat = 20
    static let lg: CGFloat = 24
    static let xl: CGFloat = 28
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 36
    static let xxxxl: CGFloat = 40
    static let huge: CGFloat = 48
    static let massive: CGFloat = 56
    static let giant: CGFloat = 64
    static let colossal: CGFloat = 80
    static let titanic: CGFloat = 96
    static let astronomical: CGFloat = 128

    // Semantic
    static let componentGap: CGFloat = 12
    static let sectionGap: CGFloat = 32
    static let screenPadding: CGFloat = 20
    static let cardPadding: CGFloat = 16
    static let modalPadding: CGFloat = 24
}

// MARK: - Radius Tokens

enum Radius {
    static let none: CGFloat = 0
    static let xs: CGFloat = 2
    static let sm: CGFloat = 6
    static let md: CGFloat = 10
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let full: CGFloat = 9999
    static let vinyl: CGFloat = 0.5 // Relative (50%)

    // Semantic
    static let button: CGFloat = 10
    static let card: CGFloat = 16
    static let modal: CGFloat = 24
    static let input: CGFloat = 10
    static let chip: CGFloat = 9999
    static let widget: CGFloat = 16
}

// MARK: - Shadow Tokens

enum Shadow {
    struct Token {
        let color: Color
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat
    }

    static let none = Token(color: .clear, radius: 0, x: 0, y: 0)
    static let xs = Token(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
    static let sm = Token(color: .black.opacity(0.4), radius: 8, x: 0, y: 2)
    static let md = Token(color: .black.opacity(0.5), radius: 24, x: 0, y: 8)
    static let lg = Token(color: .black.opacity(0.6), radius: 48, x: 0, y: 16)
    static let xl = Token(color: .black.opacity(0.7), radius: 64, x: 0, y: 24)
    static let inner = Token(color: .black.opacity(0.4), radius: 4, x: 0, y: 2)
    static let glow = Token(color: .accent.opacity(0.25), radius: 24, x: 0, y: 0)
    static let glowStrong = Token(color: .accent.opacity(0.375), radius: 48, x: 0, y: 0)

    // Semantic
    static let card = Token(color: .black.opacity(0.5), radius: 24, x: 0, y: 8)
    static let modal = Token(color: .black.opacity(0.7), radius: 64, x: 0, y: 24)
    static let dropdown = Token(color: .black.opacity(0.5), radius: 24, x: 0, y: 8)
    static let tooltip = Token(color: .black.opacity(0.6), radius: 12, x: 0, y: 4)
    static let vinyl = Token(color: .black.opacity(0.6), radius: 48, x: 0, y: 16)
    static let tonearm = Token(color: .black.opacity(0.5), radius: 16, x: 0, y: 4)
    static let focus = Token(color: .accent, radius: 0, x: 0, y: 0) // 2px ring handled separately
}

// MARK: - Motion Tokens

enum Motion {
    // Easing
    static let linear = Animation.linear
    static let easeOut = Animation.interpolatingSpring(stiffness: 300, damping: 30)
    static let easeIn = Animation.interpolatingSpring(stiffness: 200, damping: 10)
    static let easeInOut = Animation.interpolatingSpring(stiffness: 250, damping: 25)
    static let springGentle = Animation.interpolatingSpring(stiffness: 180, damping: 12)
    static let springSnappy = Animation.interpolatingSpring(stiffness: 350, damping: 20)

    // Duration (as TimeInterval)
    static let instant: TimeInterval = 0
    static let fast: TimeInterval = 0.1
    static let normal: TimeInterval = 0.2
    static let slow: TimeInterval = 0.3
    static let slower: TimeInterval = 0.4
    static let vinylSpin: TimeInterval = 3.6 // 33⅓ RPM
    static let needleDrop: TimeInterval = 0.35
    static let sleeveOpen: TimeInterval = 0.5
    static let pageTransition: TimeInterval = 0.3

    // Semantic transitions
    static let buttonPress = Animation.easeOut(duration: fast)
    static let buttonRelease = Animation.easeOut(duration: normal)
    static let hover = Animation.easeOut(duration: fast)
    static let focus = Animation.linear(duration: instant)
    static let modalEnter = springGentle.speed(1 / slower)
    static let modalExit = Animation.easeIn(duration: normal)
    static let sheetEnter = springSnappy.speed(1 / slower)
    static let sheetExit = Animation.easeIn(duration: normal)
    static let tooltip = Animation.easeOut(duration: fast)
    static let vinylSpinAnim = Animation.linear(duration: vinylSpin).repeatForever(autoreverses: false)
    static let needleDropAnim = springSnappy.speed(1 / needleDrop)
    static let sleeveOpenAnim = springGentle.speed(1 / sleeveOpen)
    static let trackTransition = Animation.easeInOut(duration: normal)
    static let widgetUpdate = Animation.easeOut(duration: normal)
}

// MARK: - Layout Tokens

enum Layout {
    static let headerHeight: CGFloat = 56
    static let tabBarHeight: CGFloat = 83

    static let maxWidthContent: CGFloat = 680
    static let maxWidthModal: CGFloat = 520
    static let maxWidthWidgetXL: CGFloat = 360

    // Widget sizes (iOS standard)
    static let widgetSmall = CGSize(width: 155, height: 155)
    static let widgetMedium = CGSize(width: 329, height: 155)
    static let widgetLarge = CGSize(width: 329, height: 345)
    static let widgetExtraLarge = CGSize(width: 360, height: 380)

    // Breakpoints
    static let mobile: CGFloat = 375
    static let mobileLG: CGFloat = 428
    static let tablet: CGFloat = 768
    static let desktop: CGFloat = 1024
    static let wide: CGFloat = 1440
}

// MARK: - Z-Index Tokens

enum ZIndex {
    static let base: Double = 0
    static let dropdown: Double = 100
    static let sticky: Double = 200
    static let modalBackdrop: Double = 300
    static let modal: Double = 400
    static let sheet: Double = 500
    static let popover: Double = 600
    static let tooltip: Double = 700
    static let toast: Double = 800
    static let loading: Double = 900
}

// MARK: - Opacity Tokens

enum Opacity {
    static let disabled: Double = 0.4
    static let overlay: Double = 0.8
    static let hover: Double = 0.08
    static let active: Double = 0.12
    static let focusRing: Double = 1.0
}

// MARK: - Border Width Tokens

enum BorderWidth {
    static let none: CGFloat = 0
    static let thin: CGFloat = 1
    static let normal: CGFloat = 1.5
    static let thick: CGFloat = 2
    static let focus: CGFloat = 2
}

// MARK: - View Extensions for Token Usage

extension View {
    // Typography
    func textStyle(_ style: Typography.Style) -> some View {
        self.font(style.font)
            .lineSpacing(style.lineHeight - style.size)
            .tracking(style.tracking)
    }

    // Shadows
    func shadow(_ token: Shadow.Token) -> some View {
        self.shadow(color: token.color, radius: token.radius, x: token.x, y: token.y)
    }

    // Focus ring
    func focusRing(_ color: Color = .accent, width: CGFloat = 2) -> some View {
        self.overlay(
            RoundedRectangle(cornerRadius: Radius.button)
                .stroke(color, lineWidth: width)
                .opacity(0) // Only visible via accessibility focus
        )
    }
}

// MARK: - Preview

#Preview("Design Tokens") {
    ScrollView {
        VStack(alignment: .leading, spacing: Spacing.sectionGap) {
            // Colors
            Group {
                Text("Colors").textStyle(Typography.xxl)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: Spacing.componentGap) {
                    ForEach([
                        ("bg", Color.bg), ("surface", Color.surface), ("border", Color.border),
                        ("text", Color.text), ("textMuted", Color.textMuted), ("accent", Color.accent),
                        ("accentMuted", Color.accentMuted), ("onAccent", Color.onAccent),
                        ("danger", Color.danger), ("success", Color.success), ("warning", Color.warning),
                        ("vinylTrack", Color.vinylTrack), ("vinylLabel", Color.vinylLabel),
                        ("tonearm", Color.tonearm), ("needle", Color.needle)
                    ], id: \.0) { name, color in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: Radius.sm)
                                .fill(color)
                                .frame(height: 60)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Radius.sm)
                                        .stroke(Color.border, lineWidth: BorderWidth.thin)
                                )
                            Text(name).textStyle(Typography.xs).foregroundColor(.textMuted)
                        }
                    }
                }
            }

            // Typography
            Group {
                Text("Typography").textStyle(Typography.xxl)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach([
                        ("xs", Typography.xs), ("sm", Typography.sm), ("base", Typography.base),
                        ("lg", Typography.lg), ("xl", Typography.xl), ("xxl", Typography.xxl),
                        ("xxxl", Typography.xxxl), ("xxxxl", Typography.xxxxl)
                    ], id: \.0) { name, style in
                        Text("\(name): The quick brown fox jumps over the lazy dog")
                            .textStyle(style)
                            .foregroundColor(.text)
                    }
                }
            }

            // Spacing
            Group {
                Text("Spacing").textStyle(Typography.xxl)
                HStack(spacing: 0) {
                    ForEach([4, 8, 12, 16, 20, 24, 32, 48, 64], id: \.self) { value in
                        VStack(spacing: 4) {
                            Rectangle()
                                .fill(Color.accent)
                                .frame(width: 20, height: CGFloat(value))
                            Text("\(value)").textStyle(Typography.xs).foregroundColor(.textMuted)
                        }
                    }
                }
            }

            // Shadows
            Group {
                Text("Shadows").textStyle(Typography.xxl)
                HStack(spacing: Spacing.componentGap) {
                    ForEach([
                        ("xs", Shadow.xs), ("sm", Shadow.sm), ("md", Shadow.md),
                        ("card", Shadow.card), ("vinyl", Shadow.vinyl)
                    ], id: \.0) { name, shadow in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: Radius.card)
                                .fill(Color.surface)
                                .frame(width: 80, height: 80)
                                .shadow(shadow)
                            Text(name).textStyle(Typography.xs).foregroundColor(.textMuted)
                        }
                    }
                }
            }

            // Radius
            Group {
                Text("Radius").textStyle(Typography.xxl)
                HStack(spacing: Spacing.componentGap) {
                    ForEach([
                        ("none", Radius.none), ("xs", Radius.xs), ("sm", Radius.sm),
                        ("md", Radius.md), ("lg", Radius.lg), ("xl", Radius.xl),
                        ("full", Radius.full), ("card", Radius.card), ("button", Radius.button)
                    ], id: \.0) { name, radius in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: radius == Radius.full ? 9999 : radius)
                                .fill(Color.accent)
                                .frame(width: 60, height: 60)
                            Text(name).textStyle(Typography.xs).foregroundColor(.textMuted)
                        }
                    }
                }
            }
        }
        .padding(Spacing.screenPadding)
        .background(Color.bg)
    }
    .background(Color.bg)
    .preferredColorScheme(.dark)
}