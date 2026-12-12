//
//  PrimitiveComponents.swift
//  MDVinylShared
//
//  Reusable primitive components built from design tokens.
//  All components use tokens only - no hardcoded values.
//

import SwiftUI

// MARK: - Button

struct PrimaryButton: View {
    let title: String
    let action: () -> Void
    var isLoading: Bool = false
    var isDisabled: Bool = false
    var fullWidth: Bool = true

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .onAccent))
                        .scaleEffect(0.8)
                }
                Text(title)
                    .textStyle(Typography.base)
                    .fontWeight(.semibold)
            }
            .foregroundColor(.onAccent)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.vertical, Spacing.sm)
            .padding(.horizontal, Spacing.lg)
            .background(Color.accent)
            .cornerRadius(Radius.button)
            .opacity(isDisabled || isLoading ? Opacity.disabled : 1)
            .scaleEffect(isLoading ? 0.98 : 1)
            .animation(Motion.buttonPress, value: isLoading)
        }
        .disabled(isDisabled || isLoading)
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isLoading ? [.updatesFrequently] : [])
    }
}

struct SecondaryButton: View {
    let title: String
    let action: () -> Void
    var isLoading: Bool = false
    var isDisabled: Bool = false
    var fullWidth: Bool = true

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .accent))
                        .scaleEffect(0.8)
                }
                Text(title)
                    .textStyle(Typography.base)
                    .fontWeight(.semibold)
            }
            .foregroundColor(.accent)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.vertical, Spacing.sm)
            .padding(.horizontal, Spacing.lg)
            .background(Color.accentMuted)
            .cornerRadius(Radius.button)
            .opacity(isDisabled || isLoading ? Opacity.disabled : 1)
        }
        .disabled(isDisabled || isLoading)
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(title)
    }
}

struct GhostButton: View {
    let title: String
    let action: () -> Void
    var isLoading: Bool = false
    var isDisabled: Bool = false
    var fullWidth: Bool = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .text))
                        .scaleEffect(0.8)
                }
                Text(title)
                    .textStyle(Typography.base)
                    .fontWeight(.medium)
            }
            .foregroundColor(.text)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.vertical, Spacing.sm)
            .padding(.horizontal, Spacing.lg)
            .background(Color.clear)
            .cornerRadius(Radius.button)
            .opacity(isDisabled || isLoading ? Opacity.disabled : 1)
        }
        .disabled(isDisabled || isLoading)
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(title)
    }
}

struct IconButton: View {
    let systemName: String
    let action: () -> Void
    var size: CGFloat = 24
    var color: Color = .text
    var background: Color = .clear
    var isDisabled: Bool = false
    var accessibilityLabel: String

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .medium))
                .foregroundColor(color)
                .frame(width: 44, height: 44)
                .background(background)
                .cornerRadius(Radius.full)
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? Opacity.disabled : 1)
        .buttonStyle(PressableButtonStyle(scale: 0.95))
        .accessibilityLabel(accessibilityLabel)
    }
}

// Button press animation
struct PressableButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(Motion.buttonPress, value: configuration.isPressed)
    }
}

// MARK: - Card

struct Card<Content: View>: View {
    let content: Content
    var padding: CGFloat = Spacing.cardPadding
    var shadow: Shadow.Token = .card
    var background: Color = .surface
    var border: Color = .border
    var cornerRadius: CGFloat = Radius.card

    init(
        padding: CGFloat = Spacing.cardPadding,
        shadow: Shadow.Token = .card,
        background: Color = .surface,
        border: Color = .border,
        cornerRadius: CGFloat = Radius.card,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.shadow = shadow
        self.background = background
        self.border = border
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(background)
            .cornerRadius(cornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(border, lineWidth: BorderWidth.thin)
            )
            .shadow(shadow)
    }
}

struct InteractiveCard<Content: View>: View {
    let content: Content
    let action: () -> Void
    var isSelected: Bool = false
    var isPlaying: Bool = false

    init(isSelected: Bool = false, isPlaying: Bool = false, action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.isSelected = isSelected
        self.isPlaying = isPlaying
        self.action = action
        self.content = content()
    }

    var body: some View {
        Button(action: action) {
            content
                .padding(Spacing.cardPadding)
                .background(isSelected ? Color.surfaceActive : Color.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.card)
                        .stroke(
                            isPlaying ? Color.accent :
                            isSelected ? Color.accent :
                            Color.border,
                            lineWidth: isPlaying || isSelected ? BorderWidth.thick : BorderWidth.thin
                        )
                )
                .cornerRadius(Radius.card)
                .shadow(Shadow.card)
                .scaleEffect(isSelected ? 0.98 : 1)
                .animation(Motion.buttonPress, value: isSelected)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Input Fields

struct TextFieldRow: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var error: String?
    var keyboardType: UIKeyboardType = .default
    var isSecure: Bool = false

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(label)
                .textStyle(Typography.sm)
                .foregroundColor(.textMuted)

            Group {
                if isSecure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .textStyle(Typography.base)
            .foregroundColor(.text)
            .padding(Spacing.sm)
            .background(Color.bg)
            .cornerRadius(Radius.input)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.input)
                    .stroke(
                        isFocused ? Color.accent : (error != nil ? Color.danger : Color.borderInput),
                        lineWidth: isFocused ? BorderWidth.focus : BorderWidth.thin
                    )
            )
            .keyboardType(keyboardType)
            .focused($isFocused)
            .animation(Motion.focus, value: isFocused)

            if let error = error {
                Text(error)
                    .textStyle(Typography.xs)
                    .foregroundColor(.danger)
            }
        }
    }
}

// MARK: - Toggle / Switch

struct ToggleRow: View {
    let title: String
    let subtitle: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textStyle(Typography.base)
                    .foregroundColor(.text)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .textStyle(Typography.xs)
                        .foregroundColor(.textMuted)
                }
            }
        }
        .toggleStyle(SwitchToggleStyle(tint: .accent))
        .padding(.vertical, Spacing.xs)
    }
}

// MARK: - Segmented Control

struct SegmentedControl<T: Hashable & CaseIterable & RawRepresentable>: View where T.RawValue == String {
    let title: String?
    @Binding var selection: T
    var displayNames: [T: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            if let title = title {
                Text(title)
                    .textStyle(Typography.sm)
                    .foregroundColor(.textMuted)
            }

            HStack(spacing: 0) {
                ForEach(Array(T.allCases), id: \.self) { option in
                    Button(action: { selection = option }) {
                        Text(displayNames[option] ?? option.rawValue.capitalized)
                            .textStyle(Typography.sm)
                            .fontWeight(.medium)
                            .foregroundColor(selection == option ? .onAccent : .textMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Spacing.sm)
                            .background(selection == option ? Color.accent : Color.clear)
                            .cornerRadius(Radius.button)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.98))
                }
            }
            .background(Color.surface)
            .cornerRadius(Radius.button)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.button)
                    .stroke(Color.border, lineWidth: BorderWidth.thin)
            )
        }
    }
}

// MARK: - Slider

struct VolumeSlider: View {
    @Binding var value: Float
    var range: ClosedRange<Float> = 0...1
    var onEditingChanged: (Bool) -> Void = { _ in }

    var body: some View {
        Slider(value: $value, in: range, onEditingChanged: onEditingChanged)
            .accentColor(.accent)
            .frame(height: 44) // Accessibility hit target
    }
}

// MARK: - Progress Ring

struct ProgressRing: View {
    let progress: Double // 0-1
    let lineWidth: CGFloat
    let size: CGFloat
    var trackColor: Color = .border
    var progressColor: Color = .accent
    var showTimeLabels: Bool = false
    var currentTime: TimeInterval = 0
    var totalTime: TimeInterval = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(progressColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(Motion.trackTransition, value: progress)

            if showTimeLabels {
                VStack(spacing: 2) {
                    Text(formatTime(currentTime))
                        .textStyle(Typography.xs)
                        .foregroundColor(.text)
                    Text(formatTime(totalTime))
                        .textStyle(Typography.xs)
                        .foregroundColor(.textMuted)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityValue("\(Int(progress * 100)) percent")
        .accessibilityLabel("Playback progress")
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Toast

struct Toast: View {
    let message: String
    let type: ToastType
    let onDismiss: () -> Void

    enum ToastType {
        case info, success, warning, error

        var color: Color {
            switch self {
            case .info: return .accent
            case .success: return .success
            case .warning: return .warning
            case .error: return .danger
            }
        }

        var icon: String {
            switch self {
            case .info: return "info.circle.fill"
            case .success: return "checkmark.circle.fill"
            case .warning: return "exclamationmark.triangle.fill"
            case .error: return "xmark.circle.fill"
            }
        }
    }

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: type.icon)
                .foregroundColor(type.color)
                .font(.system(size: 20))

            Text(message)
                .textStyle(Typography.sm)
                .foregroundColor(.text)
                .multilineTextAlignment(.leading)

            Spacer()

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .foregroundColor(.textMuted)
                    .font(.system(size: 14, weight: .medium))
            }
            .accessibilityLabel("Dismiss")
        }
        .padding(Spacing.md)
        .background(Color.surface)
        .cornerRadius(Radius.card)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card)
                .stroke(type.color.opacity(0.5), lineWidth: BorderWidth.thin)
        )
        .shadow(Shadow.modal)
        .padding(.horizontal, Spacing.screenPadding)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct ToastHost: View {
    @Binding var toasts: [ToastItem]

    struct ToastItem: Identifiable {
        let id = UUID()
        let message: String
        let type: Toast.ToastType
        var duration: TimeInterval = 4
    }

    var body: some View {
        VStack(spacing: Spacing.sm) {
            ForEach(toasts) { toast in
                Toast(message: toast.message, type: toast.type) {
                    withAnimation(Motion.modalExit) {
                        toasts.removeAll { $0.id == toast.id }
                    }
                }
            }
        }
        .animation(Motion.modalEnter, value: toasts.count)
    }
}

// MARK: - Empty State

struct EmptyState: View {
    let title: String
    let message: String
    let systemImage: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: systemImage)
                .font(.system(size: 64, weight: .light))
                .foregroundColor(.textMuted)
                .accessibilityHidden(true)

            VStack(spacing: Spacing.xs) {
                Text(title)
                    .textStyle(Typography.xl)
                    .foregroundColor(.text)
                    .multilineTextAlignment(.center)

                Text(message)
                    .textStyle(Typography.base)
                    .foregroundColor(.textMuted)
                    .multilineTextAlignment(.center)
            }

            if let actionTitle = actionTitle, let action = action {
                PrimaryButton(title: actionTitle, action: action, fullWidth: false)
                    .padding(.top, Spacing.sm)
            }
        }
        .padding(Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.bg)
    }
}

// MARK: - Loading Skeleton

struct SkeletonView: View {
    var width: CGFloat? = nil
    var height: CGFloat
    var cornerRadius: CGFloat = Radius.sm

    @State private var isAnimating = false

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(
                LinearGradient(
                    colors: [Color.surfaceHover, Color.surfaceActive, Color.surfaceHover],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: width, height: height)
            .mask(
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .white, .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .offset(x: isAnimating ? 300 : -300)
            )
            .onAppear {
                withAnimation(Animation.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    isAnimating = true
                }
            }
    }
}

struct SkeletonCard: View {
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.md) {
                SkeletonView(width: nil, height: 160, cornerRadius: Radius.card)
                SkeletonView(width: 120, height: 20, cornerRadius: Radius.sm)
                SkeletonView(width: 80, height: 16, cornerRadius: Radius.sm)
                SkeletonView(width: 100, height: 16, cornerRadius: Radius.sm)
            }
        }
    }
}

// MARK: - Modal / Sheet

struct ModalView<Content: View>: View {
    let title: String
    let isPresented: Binding<Bool>
    let content: Content

    init(title: String, isPresented: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title
        self.isPresented = isPresented
        self.content = content()
    }

    var body: some View {
        ZStack {
            if isPresented.wrappedValue {
                Color.bgOverlay
                    .ignoresSafeArea()
                    .onTapGesture { isPresented.wrappedValue = false }
                    .transition(.opacity)
                    .zIndex(ZIndex.modalBackdrop)

                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Text(title)
                            .textStyle(Typography.xl)
                            .foregroundColor(.text)
                        Spacer()
                        IconButton(systemName: "xmark", action: { isPresented.wrappedValue = false }, accessibilityLabel: "Close")
                    }
                    .padding(Spacing.modalPadding)

                    Divider().background(Color.border)

                    // Content
                    ScrollView {
                        content
                            .padding(Spacing.modalPadding)
                    }
                }
                .background(Color.bgElevated)
                .cornerRadius(Radius.modal)
                .shadow(Shadow.modal)
                .padding(Spacing.screenPadding)
                .transition(.scale.combined(with: .opacity))
                .zIndex(ZIndex.modal)
            }
        }
        .animation(Motion.modalEnter, value: isPresented.wrappedValue)
    }
}

struct SheetView<Content: View>: View {
    let isPresented: Binding<Bool>
    let content: Content
    var detents: [UISheetPresentationController.Detent] = [.medium(), .large()]

    init(isPresented: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.isPresented = isPresented
        self.content = content()
    }

    var body: some View {
        ZStack {
            if isPresented.wrappedValue {
                Color.bgOverlay
                    .ignoresSafeArea()
                    .onTapGesture { isPresented.wrappedValue = false }
                    .transition(.opacity)
                    .zIndex(ZIndex.sheet - 1)

                // Content wrapped in a custom sheet presentation
                // Note: Full implementation uses .sheet() modifier on parent
                VStack(spacing: 0) {
                    // Drag indicator
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(Color.textSubtle)
                        .frame(width: 36, height: 5)
                        .padding(.top, Spacing.sm)

                    content
                        .padding(.horizontal, Spacing.screenPadding)
                        .padding(.bottom, Spacing.xxl)
                }
                .background(Color.bgElevated)
                .cornerRadius(Radius.modal, corners: [.topLeft, .topRight])
                .shadow(Shadow.modal)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(ZIndex.sheet)
            }
        }
        .animation(Motion.sheetEnter, value: isPresented.wrappedValue)
    }
}

// MARK: - Rounded Corner Extension

extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat
    var corners: UIRectCorner

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// MARK: - Preview

#Preview("Primitive Components") {
    ScrollView {
        VStack(alignment: .leading, spacing: Spacing.sectionGap) {
            Group {
                Text("Buttons").textStyle(Typography.xxl)
                VStack(spacing: Spacing.md) {
                    PrimaryButton(title: "Primary Button", action: {})
                    SecondaryButton(title: "Secondary Button", action: {})
                    GhostButton(title: "Ghost Button", action: {})
                    HStack {
                        IconButton(systemName: "play.fill", action: {}, accessibilityLabel: "Play")
                        IconButton(systemName: "pause.fill", action: {}, accessibilityLabel: "Pause")
                        IconButton(systemName: "forward.fill", action: {}, accessibilityLabel: "Next")
                    }
                }
            }

            Group {
                Text("Card").textStyle(Typography.xl)
                Card {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Card Title").textStyle(Typography.xl)
                        Text("Card content goes here with some description text.").textStyle(Typography.base).foregroundColor(.textMuted)
                    }
                }
            }

            Group {
                Text("Inputs").textStyle(Typography.xl)
                VStack(spacing: Spacing.md) {
                    TextFieldRow(label: "Email", text: .constant(""), placeholder: "you@example.com", keyboardType: .emailAddress)
                    TextFieldRow(label: "Password", text: .constant(""), placeholder: "••••••••", isSecure: true)
                }
            }

            Group {
                Text("Toggle").textStyle(Typography.xl)
                ToggleRow(title: "Enable Feature", subtitle: "Description of what this does", isOn: .constant(true))
            }

            Group {
                Text("Progress Ring").textStyle(Typography.xl)
                HStack(spacing: Spacing.lg) {
                    ProgressRing(progress: 0.3, lineWidth: 4, size: 80, showTimeLabels: true, currentTime: 45, totalTime: 150)
                    ProgressRing(progress: 0.7, lineWidth: 6, size: 100, showTimeLabels: true, currentTime: 120, totalTime: 180)
                }
            }

            Group {
                Text("Empty State").textStyle(Typography.xl)
                EmptyState(
                    title: "No Music Playing",
                    message: "Connect Apple Music or Spotify to start spinning vinyl",
                    systemImage: "music.note",
                    actionTitle: "Connect Service",
                    action: {}
                )
                .frame(height: 200)
            }
        }
        .padding(Spacing.screenPadding)
        .background(Color.bg)
    }
    .background(Color.bg)
    .preferredColorScheme(.dark)
}