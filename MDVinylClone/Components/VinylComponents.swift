//
//  VinylComponents.swift
//  MDVinylClone
//
//  Core vinyl components: VinylRecord, Tonearm, AlbumArtLabel, Needle
//  Built for 60fps animation with CADisplayLink synchronization
//

import SwiftUI
import Combine

// MARK: - Vinyl Record

struct VinylRecord: View {
    let style: VinylStyleID
    let isPlaying: Bool
    let progress: Double // 0-1 for track progress
    let size: CGFloat
    var artwork: Image? = nil
    var onNeedleDrop: (() -> Void)? = nil
    var onNeedleLift: (() -> Void)? = nil

    @State private var rotation: Double = 0
    @State private var displayLink: CADisplayLink?
    @State private var lastTimestamp: CFTimeInterval = 0
    @State private var isNeedleDropping = false
    @State private var needleAngle: Double = -25 // Lifted position
    @State private var showGrooves = true

    private let rpm: Double = 33.33 // 33⅓ RPM
    private let degreesPerSecond: Double = 360 / 1.8 // ~200 deg/sec at 33⅓ RPM

    var body: some View {
        ZStack {
            // Outer rim
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.vinylRim, Color.vinylTrack],
                        center: .center,
                        startRadius: size * 0.3,
                        endRadius: size * 0.5
                    )
                )
                .frame(width: size, height: size)
                .shadow(Shadow.vinyl)

            // Vinyl surface with style shader
            VinylSurface(style: style, size: size * 0.85, rotation: rotation, progress: progress)

            // Grooves (subtle concentric circles)
            if showGrooves {
                GroovePattern(size: size * 0.8, rotation: rotation)
            }

            // Center label
            AlbumArtLabel(
                artwork: artwork,
                size: size * 0.35,
                labelColor: Color.vinylLabel,
                isPlaying: isPlaying
            )

            // Spindle hole
            Circle()
                .fill(Color.vinylTrack)
                .frame(width: size * 0.04, height: size * 0.04)
                .shadow(Shadow.inner)

            // Needle (positioned by Tonearm)
        }
        .rotationEffect(.degrees(rotation))
        .onAppear { startAnimation() }
        .onDisappear { stopAnimation() }
        .onChange(of: isPlaying) { _, playing in
            if playing {
                dropNeedle()
            } else {
                liftNeedle()
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Vinyl record, \(isPlaying ? "playing" : "paused")")
        .accessibilityValue("\(Int(progress * 100)) percent through track")
        .accessibilityAddTraits(isPlaying ? [.updatesFrequently] : [])
    }

    private func startAnimation() {
        guard displayLink == nil else { return }
        lastTimestamp = CACurrentMediaTime()

        displayLink = CADisplayLink(target: DisplayLinkTarget { timestamp in
            updateRotation(timestamp: timestamp)
        }, selector: #selector(DisplayLinkTarget.tick(_:)))
        displayLink?.add(to: .main, forMode: .common)
    }

    private func stopAnimation() {
        displayLink?.invalidate()
        displayLink = nil
    }

    private func updateRotation(timestamp: CFTimeInterval) {
        let deltaTime = timestamp - lastTimestamp
        lastTimestamp = timestamp

        // Only rotate when playing
        if isPlaying {
            let deltaRotation = degreesPerSecond * deltaTime
            rotation += deltaRotation
            if rotation >= 360 { rotation -= 360 }
        }
    }

    private func dropNeedle() {
        guard !isNeedleDropping else { return }
        isNeedleDropping = true

        withAnimation(Motion.needleDropAnim) {
            needleAngle = 0
        }

        // Haptic feedback
        let impact = UIImpactFeedbackGenerator(style: .light)
        impact.impactOccurred()

        onNeedleDrop?()

        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.needleDrop) {
            isNeedleDropping = false
        }
    }

    private func liftNeedle() {
        withAnimation(Motion.buttonRelease) {
            needleAngle = -25
        }

        let impact = UIImpactFeedbackGenerator(style: .light)
        impact.impactOccurred()

        onNeedleLift?()
    }
}

// DisplayLink target helper
private final class DisplayLinkTarget: NSObject {
    let onTick: (CFTimeInterval) -> Void

    init(onTick: @escaping (CFTimeInterval) -> Void) {
        self.onTick = onTick
        super.init()
    }

    @objc func tick(_ link: CADisplayLink) {
        onTick(link.timestamp)
    }
}

// MARK: - Vinyl Surface (Style-specific rendering)

struct VinylSurface: View {
    let style: VinylStyleID
    let size: CGFloat
    let rotation: Double
    let progress: Double

    var body: some View {
        Circle()
            .fill(Color.vinylTrack)
            .frame(width: size, height: size)
            .overlay(styleOverlay)
            .overlay(progressIndicator)
    }

    @ViewBuilder
    private var styleOverlay: some View {
        switch style {
        case .liquid:
            LiquidVinylOverlay(size: size, rotation: rotation)
        case .sparkle:
            SparkleVinylOverlay(size: size, rotation: rotation)
        case .glitter:
            GlitterVinylOverlay(size: size, rotation: rotation)
        case .holographic:
            HolographicVinylOverlay(size: size, rotation: rotation)
        case .pearl:
            PearlVinylOverlay(size: size, rotation: rotation)
        }
    }

    private var progressIndicator: some View {
        // Subtle progress ring at outer edge
        Circle()
            .trim(from: 0, to: progress)
            .stroke(Color.accent.opacity(0.6), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .frame(width: size + 8, height: size + 8)
            .rotationEffect(.degrees(-90))
            .allowsHitTesting(false)
    }
}

// MARK: - Style Overlays (simplified shader approximations)

struct LiquidVinylOverlay: View {
    let size: CGFloat
    let rotation: Double
    @State private var phase: Double = 0

    var body: some View {
        Circle()
            .fill(
                AngularGradient(
                    colors: [
                        Color.accent.opacity(0.3),
                        Color.accent.opacity(0.1),
                        Color.purple.opacity(0.2),
                        Color.blue.opacity(0.15),
                        Color.accent.opacity(0.3)
                    ],
                    center: .center,
                    angle: .degrees(rotation + phase)
                )
            )
            .frame(width: size, height: size)
            .blur(radius: size * 0.02)
            .opacity(0.6)
            .onAppear {
                withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
                    phase = 360
                }
            }
    }
}

struct SparkleVinylOverlay: View {
    let size: CGFloat
    let rotation: Double
    @State private var sparklePhase: Double = 0

    var body: some View {
        ZStack {
            ForEach(0..<30) { i in
                let angle = Double(i) * 12 + rotation + sparklePhase
                let radius = size * 0.35 * (0.3 + Double(i % 3) * 0.2)

                Circle()
                    .fill(Color.white.opacity(0.8))
                    .frame(width: CGFloat.random(in: 1...3), height: CGFloat.random(in: 1...3))
                    .offset(
                        x: cos(angle * .pi / 180) * radius,
                        y: sin(angle * .pi / 180) * radius
                    )
                    .opacity(Double.random(in: 0.3...1))
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) {
                sparklePhase = 360
            }
        }
    }
}

struct GlitterVinylOverlay: View {
    let size: CGFloat
    let rotation: Double

    var body: some View {
        ZStack {
            ForEach(0..<50) { i in
                let angle = Double(i) * 7.2 + rotation
                let radius = size * 0.38 * Double.random(in: 0.1...0.95)

                RoundedRectangle(cornerRadius: 0.5)
                    .fill(Color.white.opacity(Double.random(in: 0.4...0.9)))
                    .frame(
                        width: CGFloat.random(in: 2...6),
                        height: CGFloat.random(in: 1...3)
                    )
                    .rotationEffect(.degrees(Double.random(in: 0...360)))
                    .offset(
                        x: cos(angle * .pi / 180) * radius,
                        y: sin(angle * .pi / 180) * radius
                    )
            }
        }
        .frame(width: size, height: size)
    }
}

struct HolographicVinylOverlay: View {
    let size: CGFloat
    let rotation: Double
    @State private var hueShift: Double = 0

    var body: some View {
        Circle()
            .fill(
                AngularGradient(
                    colors: (0..<12).map { i in
                        Color(hue: (Double(i) / 12 + hueShift / 360).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 0.8)
                    },
                    center: .center,
                    angle: .degrees(rotation)
                )
            )
            .frame(width: size, height: size)
            .opacity(0.4)
            .blendMode(.overlay)
            .onAppear {
                withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) {
                    hueShift = 360
                }
            }
    }
}

struct PearlVinylOverlay: View {
    let size: CGFloat
    let rotation: Double

    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color.white.opacity(0.3),
                        Color.white.opacity(0.1),
                        Color.clear,
                        Color.white.opacity(0.05)
                    ],
                    center: UnitPoint(x: 0.3, y: 0.3),
                    startRadius: 0,
                    endRadius: size * 0.5
                )
            )
            .frame(width: size, height: size)
            .overlay(
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.clear, Color.black.opacity(0.1)],
                            center: .center,
                            startRadius: size * 0.4,
                            endRadius: size * 0.5
                        )
                    )
            )
    }
}

// MARK: - Groove Pattern

struct GroovePattern: View {
    let size: CGFloat
    let rotation: Double

    var body: some View {
        ZStack {
            ForEach(0..<60) { i in
                Circle()
                    .stroke(Color.grooveHighlight.opacity(0.15), lineWidth: 0.5)
                    .frame(width: size * (0.15 + Double(i) * 0.012), height: size * (0.15 + Double(i) * 0.012))
            }
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(rotation))
        .allowsHitTesting(false)
    }
}

// MARK: - Album Art Label

struct AlbumArtLabel: View {
    let artwork: Image?
    let size: CGFloat
    let labelColor: Color
    let isPlaying: Bool

    @State private var pulseScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            // Label background
            Circle()
                .fill(labelColor)
                .frame(width: size, height: size)
                .shadow(Shadow.inner)

            // Artwork or placeholder
            Group {
                if let artwork = artwork {
                    artwork
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.3, weight: .light))
                        .foregroundColor(.textMuted)
                }
            }
            .frame(width: size * 0.85, height: size * 0.85)
            .clipShape(Circle())
            .scaleEffect(pulseScale)

            // Playing pulse
            if isPlaying {
                Circle()
                    .stroke(Color.accent, lineWidth: 2)
                    .frame(width: size * 0.95, height: size * 0.95)
                    .scaleEffect(pulseScale)
                    .opacity(2 - pulseScale)
            }
        }
        .onChange(of: isPlaying) { _, playing in
            if playing {
                withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                    pulseScale = 1.03
                }
            } else {
                withAnimation(.easeOut(duration: 0.3)) {
                    pulseScale = 1.0
                }
            }
        }
    }
}

// MARK: - Tonearm

struct Tonearm: View {
    let isPlaying: Bool
    let vinylSize: CGFloat
    var onDrag: ((DragGesture.Value) -> Void)? = nil
    var onDrop: (() -> Void)? = nil
    var onLift: (() -> Void)? = nil

    @State private var armAngle: Double = -25 // Degrees from vertical (resting)
    @State private var isDragging = false
    @State private var dragOffset: CGSize = .zero

    private let armLength: CGFloat
    private let pivotOffset: CGSize

    init(isPlaying: Bool, vinylSize: CGFloat, onDrag: ((DragGesture.Value) -> Void)? = nil, onDrop: (() -> Void)? = nil, onLift: (() -> Void)? = nil) {
        self.isPlaying = isPlaying
        self.vinylSize = vinylSize
        self.onDrag = onDrag
        self.onDrop = onDrop
        self.onLift = onLift
        self.armLength = vinylSize * 0.75
        self.pivotOffset = CGSize(width: vinylSize * 0.55, height: -vinylSize * 0.15)
    }

    var body: some View {
        ZStack {
            // Arm shadow
            TonearmPath(armLength: armLength, angle: armAngle)
                .stroke(Color.black.opacity(0.3), lineWidth: 8)
                .blur(radius: 4)
                .offset(x: 4, y: 4)

            // Arm
            TonearmPath(armLength: armLength, angle: armAngle)
                .stroke(
                    LinearGradient(
                        colors: [Color.tonearm, Color.tonearmAccent, Color.tonearm],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                )
                .shadow(Shadow.tonearm)

            // Counterweight
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.tonearmAccent, Color.tonearm],
                        center: .center,
                        startRadius: 0,
                        endRadius: 20
                    )
                )
                .frame(width: 36, height: 36)
                .offset(counterweightOffset)
                .shadow(Shadow.tonearm)

            // Headshell (cartridge mount)
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.tonearm)
                .frame(width: 40, height: 14)
                .offset(headshellOffset)
                .rotationEffect(.degrees(armAngle + 90))
                .shadow(Shadow.tonearm)

            // Needle
            NeedleView(isPlaying: isPlaying)
                .offset(needleOffset)
        }
        .offset(x: pivotOffset.width, y: pivotOffset.height)
        .rotationEffect(.degrees(isDragging ? 0 : 0), anchor: .topLeading)
        .gesture(
            DragGesture()
                .onChanged { value in
                    isDragging = true
                    dragOffset = value.translation
                    onDrag?(value)
                    updateArmAngle(from: value.location)
                }
                .onEnded { value in
                    isDragging = false
                    dragOffset = .zero
                    handleDragEnd(value)
                }
        )
        .animation(Motion.needleDropAnim, value: armAngle)
        .onChange(of: isPlaying) { _, playing in
            if playing {
                withAnimation(Motion.needleDropAnim) {
                    armAngle = 0
                }
            } else {
                withAnimation(Motion.buttonRelease) {
                    armAngle = -25
                }
            }
        }
    }

    private var counterweightOffset: CGSize {
        let angle = armAngle - 180 // Opposite side
        let distance: CGFloat = 40
        return CGSize(
            width: cos(angle * .pi / 180) * distance,
            height: sin(angle * .pi / 180) * distance
        )
    }

    private var headshellOffset: CGSize {
        let angle = armAngle
        let distance = armLength - 30
        return CGSize(
            width: cos(angle * .pi / 180) * distance,
            height: sin(angle * .pi / 180) * distance
        )
    }

    private var needleOffset: CGSize {
        let angle = armAngle
        let distance = armLength - 10
        return CGSize(
            width: cos(angle * .pi / 180) * distance,
            height: sin(angle * .pi / 180) * distance
        )
    }

    private func updateArmAngle(from location: CGPoint) {
        // Calculate angle from pivot to touch location
        let relativeX = location.x - pivotOffset.width
        let relativeY = location.y - pivotOffset.height
        let newAngle = atan2(relativeY, relativeX) * 180 / .pi

        // Clamp to valid range (-45 to 45 degrees from vertical)
        armAngle = max(-45, min(45, newAngle - 90))
    }

    private func handleDragEnd(_ value: DragGesture.Value) {
        // Determine if dropped on vinyl or lifted
        let distanceFromCenter = sqrt(
            pow(value.location.x - pivotOffset.width, 2) +
            pow(value.location.y - pivotOffset.height, 2)
        )

        let vinylRadius = vinylSize * 0.5

        if distanceFromCenter < vinylRadius * 0.9 && distanceFromCenter > vinylRadius * 0.15 {
            // Dropped on vinyl
            withAnimation(Motion.needleDropAnim) {
                armAngle = 0
            }
            onDrop?()
        } else {
            // Lifted away
            withAnimation(Motion.buttonRelease) {
                armAngle = -25
            }
            onLift?()
        }
    }
}

// Tonearm path shape
struct TonearmPath: Shape {
    let armLength: CGFloat
    let angle: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))

        // Slight curve for realism
        let controlPoint = CGPoint(
            x: cos((angle - 10) * .pi / 180) * armLength * 0.5,
            y: sin((angle - 10) * .pi / 180) * armLength * 0.5
        )
        let endPoint = CGPoint(
            x: cos(angle * .pi / 180) * armLength,
            y: sin(angle * .pi / 180) * armLength
        )

        path.addQuadCurve(to: endPoint, control: controlPoint)
        return path
    }
}

// Needle view
struct NeedleView: View {
    let isPlaying: Bool
    @State private var vibration: CGFloat = 0

    var body: some View {
        ZStack {
            // Needle body
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.needle)
                .frame(width: 3, height: 18)

            // Tip
            Circle()
                .fill(Color.needle)
                .frame(width: 4, height: 4)
                .offset(y: 10)
        }
        .offset(x: vibration, y: 0)
        .onChange(of: isPlaying) { _, playing in
            if playing {
                // Subtle vibration on beat
                withAnimation(.easeInOut(duration: 0.1).repeatForever(autoreverses: true)) {
                    vibration = 0.5
                }
            } else {
                vibration = 0
            }
        }
    }
}

// MARK: - Tilt Effect (CoreMotion)

class MotionManager: ObservableObject {
    @Published var tiltX: Double = 0 // -1 to 1
    @Published var tiltY: Double = 0 // -1 to 1
    @Published var shakeDetected = false

    private var motionManager: CMMotionManager?

    init() {
        startUpdates()
    }

    private func startUpdates() {
        guard motionManager == nil else { return }
        let manager = CMMotionManager()
        manager.deviceMotionUpdateInterval = 1.0 / 60.0

        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let motion = motion, error == nil else { return }

            // Extract tilt from gravity
            let gravity = motion.gravity
            self?.tiltX = gravity.x
            self?.tiltY = gravity.y

            // Detect shake
            let userAccel = motion.userAcceleration
            let magnitude = sqrt(userAccel.x * userAccel.x + userAccel.y * userAccel.y + userAccel.z * userAccel.z)
            self?.shakeDetected = magnitude > 2.5
        }

        self.motionManager = manager
    }

    deinit {
        motionManager?.stopDeviceMotionUpdates()
    }
}

// Tilt modifier for vinyl
struct TiltEffect: ViewModifier {
    @StateObject private var motion = MotionManager()
    let intensity: CGFloat

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(motion.tiltY * intensity),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.5
            )
            .rotation3DEffect(
                .degrees(-motion.tiltX * intensity),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.5
            )
            .animation(.interactiveSpring(response: 0.3, dampingFraction: 0.8), value: motion.tiltX)
            .animation(.interactiveSpring(response: 0.3, dampingFraction: 0.8), value: motion.tiltY)
    }
}

extension View {
    func tiltEffect(intensity: CGFloat = 8) -> some View {
        modifier(TiltEffect(intensity: intensity))
    }
}

// MARK: - Preview

#Preview("Vinyl Components") {
    VStack(spacing: Spacing.sectionGap) {
        // Vinyl Record
        VinylRecord(
            style: .liquid,
            isPlaying: true,
            progress: 0.3,
            size: 280,
            artwork: nil
        )
        .tiltEffect()

        // Tonearm (standalone preview)
        Tonearm(isPlaying: true, vinylSize: 280)
            .frame(width: 300, height: 300)
    }
    .padding(Spacing.sectionGap)
    .background(Color.bg)
    .preferredColorScheme(.dark)
}