//
//  OnboardingView.swift
//  MDVinylClone
//
//  S01: Onboarding / Service Connect
//  First launch flow: Welcome → Service Picker → Permission Primer → Demo/Library Sync → Turntable
//

import SwiftUI
import MusicKit

struct OnboardingView: View {
    @EnvironmentObject var services: ServiceContainer
    @EnvironmentObject var appState: AppState

    @State private var currentStep: OnboardingStep = .welcome
    @State private var selectedService: StreamingService? = nil
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showDemoMode = false

    enum OnboardingStep: CaseIterable {
        case welcome, servicePicker, permissions, loading, complete

        var index: Int {
            OnboardingStep.allCases.firstIndex(of: self) ?? 0
        }

        var progress: Double {
            Double(index + 1) / Double(OnboardingStep.allCases.count)
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.bg.ignoresSafeArea()

                // Background animation
                BackgroundVinylAnimation()
                    .opacity(0.15)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Progress indicator
                    ProgressIndicator(currentStep: currentStep)
                        .padding(.top, Spacing.xl)
                        .padding(.horizontal, Spacing.screenPadding)

                    // Content
                    TabView(selection: $currentStep) {
                        WelcomeStep(onContinue: { advanceStep() })
                            .tag(OnboardingStep.welcome)

                        ServicePickerStep(selectedService: $selectedService, onContinue: { advanceStep() })
                            .tag(OnboardingStep.servicePicker)

                        PermissionsStep(onContinue: { advanceStep() }, onSkip: { skipToDemo() })
                            .tag(OnboardingStep.permissions)

                        LoadingStep(service: selectedService ?? .appleMusic, onComplete: { currentStep = .complete })
                            .tag(OnboardingStep.loading)

                        CompleteStep(onContinue: { finishOnboarding() })
                            .tag(OnboardingStep.complete)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .animation(.easeInOut(duration: Motion.pageTransition), value: currentStep)

                    // Bottom navigation
                    BottomNavigation(currentStep: currentStep, onBack: backStep, onNext: advanceStep)
                        .padding(.horizontal, Spacing.screenPadding)
                        .padding(.bottom, Spacing.xl)
                }
            }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil), presenting: errorMessage) { _ in
            Button("OK") { errorMessage = nil }
        } message: { message in
            Text(message)
        }
    }

    private func advanceStep() {
        guard currentStep != .complete else { return }
        let nextIndex = currentStep.index + 1
        if nextIndex < OnboardingStep.allCases.count {
            withAnimation(.easeInOut(duration: Motion.pageTransition)) {
                currentStep = OnboardingStep.allCases[nextIndex]
            }
        }
    }

    private func backStep() {
        guard currentStep != .welcome else { return }
        let prevIndex = currentStep.index - 1
        if prevIndex >= 0 {
            withAnimation(.easeInOut(duration: Motion.pageTransition)) {
                currentStep = OnboardingStep.allCases[prevIndex]
            }
        }
    }

    private func skipToDemo() {
        showDemoMode = true
        Task {
            do {
                _ = try await services.auth.signInWithAppleMusic(userToken: "demo_token")
                await MainActor.run { finishOnboarding() }
            } catch {
                errorMessage = "Failed to start demo mode. Please try again."
            }
        }
    }

    private func finishOnboarding() {
        appState.showingOnboarding = false
        services.analytics.trackEvent("onboarding_completed", properties: [
            "service": selectedService?.rawValue ?? "demo",
            "demo_mode": String(showDemoMode)
        ])
    }
}

// MARK: - Step Views

struct WelcomeStep: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: Spacing.sectionGap) {
            Spacer()

            // Logo / Brand
            VStack(spacing: Spacing.lg) {
                Image(systemName: "vinyl.fill")
                    .font(.system(size: 80, weight: .light))
                    .foregroundColor(.accent)
                    .symbolEffect(.pulse, options: .repeating)

                VStack(spacing: Spacing.sm) {
                    Text("Welcome to Vinyl")
                        .textStyle(Typography.xxxl)
                        .multilineTextAlignment(.center)

                    Text("Experience your music like never before — with a virtual turntable that brings the ritual of vinyl to your streaming library.")
                        .textStyle(Typography.lg)
                        .foregroundColor(.textMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Spacing.xl)
                }
            }

            Spacer()

            // Features preview
            VStack(spacing: Spacing.md) {
                FeatureRow(icon: "vinyl.fill", title: "Virtual Turntable", description: "Interactive vinyl with needle drop")
                FeatureRow(icon: "square.grid.2x2.fill", title: "Home Screen Widgets", description: "Control playback from your home screen")
                FeatureRow(icon: "paintbrush.fill", title: "Customizable Styles", description: "5 unique vinyl designs to choose from")
                FeatureRow(icon: "music.note.list", title: "Your Library", description: "Browse albums, artists, and playlists")
            }
            .padding(.horizontal, Spacing.screenPadding)

            Spacer()

            PrimaryButton(title: "Get Started", action: onContinue)
                .padding(.horizontal, Spacing.screenPadding)
                .padding(.bottom, Spacing.xl)
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .light))
                .foregroundColor(.accent)
                .frame(width: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).textStyle(Typography.base).foregroundColor(.text)
                Text(description).textStyle(Typography.sm).foregroundColor(.textMuted)
            }
            Spacer()
        }
        .padding(Spacing.md)
        .background(Color.surface)
        .cornerRadius(Radius.card)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card)
                .stroke(Color.border, lineWidth: BorderWidth.thin)
        )
    }
}

struct ServicePickerStep: View {
    @Binding var selectedService: StreamingService?
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: Spacing.sectionGap) {
            Spacer()

            VStack(spacing: Spacing.lg) {
                Text("Connect Your Music")
                    .textStyle(Typography.xxxl)
                    .multilineTextAlignment(.center)

                Text("Choose your streaming service to sync your library and start spinning.")
                    .textStyle(Typography.lg)
                    .foregroundColor(.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.xl)
            }

            Spacer()

            // Service cards
            VStack(spacing: Spacing.md) {
                ServiceCard(
                    service: .appleMusic,
                    isSelected: selectedService == .appleMusic,
                    onTap: { selectedService = .appleMusic }
                )

                ServiceCard(
                    service: .spotify,
                    isSelected: selectedService == .spotify,
                    onTap: { selectedService = .spotify }
                )
            }
            .padding(.horizontal, Spacing.screenPadding)

            Spacer()

            PrimaryButton(
                title: selectedService != nil ? "Continue with \(selectedService!.displayName)" : "Select a Service",
                action: onContinue,
                isDisabled: selectedService == nil
            )
            .padding(.horizontal, Spacing.screenPadding)
            .padding(.bottom, Spacing.xl)
        }
    }
}

struct ServiceCard: View {
    let service: StreamingService
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Spacing.md) {
                // Service icon
                ZStack {
                    RoundedRectangle(cornerRadius: Radius.md)
                        .fill(isSelected ? Color.accentMuted : Color.surface)
                        .frame(width: 60, height: 60)

                    if service == .appleMusic {
                        Image(systemName: "apple.logo")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundColor(isSelected ? .accent : .text)
                    } else {
                        Image(systemName: "waveform.circle.fill")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundColor(isSelected ? .accent : .text)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(service.displayName)
                        .textStyle(Typography.lg)
                        .foregroundColor(.text)

                    Text(service == .appleMusic ? "Sync with Apple Music library" : "Sync with Spotify library")
                        .textStyle(Typography.sm)
                        .foregroundColor(.textMuted)
                }

                Spacer()

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24))
                    .foregroundColor(isSelected ? .accent : .textMuted)
            }
            .padding(Spacing.md)
            .background(Color.surface)
            .cornerRadius(Radius.card)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card)
                    .stroke(isSelected ? Color.accent : Color.border, lineWidth: isSelected ? BorderWidth.thick : BorderWidth.thin)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99))
    }
}

struct PermissionsStep: View {
    let onContinue: () -> Void
    let onSkip: () -> Void

    @State private var musicPermissionGranted = false
    @State private var notificationPermissionGranted = false

    var body: some View {
        VStack(spacing: Spacing.sectionGap) {
            Spacer()

            VStack(spacing: Spacing.lg) {
                Text("We Need Permission")
                    .textStyle(Typography.xxxl)
                    .multilineTextAlignment(.center)

                Text("To show your music on the turntable, we need access to your library. We'll also send notifications for new releases if you allow it.")
                    .textStyle(Typography.lg)
                    .foregroundColor(.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.xl)
            }

            Spacer()

            // Permission cards
            VStack(spacing: Spacing.md) {
                PermissionCard(
                    icon: "music.note.list",
                    title: "Music Library",
                    description: "Read your albums, artists, and playlists to display on the turntable",
                    isGranted: musicPermissionGranted,
                    onRequest: { requestMusicPermission() }
                )

                PermissionCard(
                    icon: "bell.fill",
                    title: "Notifications",
                    description: "Get notified about new releases from artists you follow (optional)",
                    isGranted: notificationPermissionGranted,
                    isOptional: true,
                    onRequest: { requestNotificationPermission() }
                )
            }
            .padding(.horizontal, Spacing.screenPadding)

            Spacer()

            VStack(spacing: Spacing.md) {
                PrimaryButton(title: "Continue", action: onContinue, isDisabled: !musicPermissionGranted)
                    .padding(.horizontal, Spacing.screenPadding)

                GhostButton(title: "Try Demo Mode Instead", action: onSkip, fullWidth: true)
                    .padding(.horizontal, Spacing.screenPadding)
            }
            .padding(.bottom, Spacing.xl)
        }
    }

    private func requestMusicPermission() {
        Task {
            let status = await MusicAuthorization.request()
            await MainActor.run {
                musicPermissionGranted = status == .authorized
            }
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                notificationPermissionGranted = granted
            }
        }
    }
}

struct PermissionCard: View {
    let icon: String
    let title: String
    let description: String
    let isGranted: Bool
    var isOptional: Bool = false
    let onRequest: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .light))
                .foregroundColor(isGranted ? .success : .accent)
                .frame(width: 44)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title).textStyle(Typography.base).foregroundColor(.text)
                    if isOptional {
                        Text("Optional")
                            .textStyle(Typography.xs)
                            .foregroundColor(.textMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.surface)
                            .cornerRadius(Radius.chip)
                    }
                }
                Text(description).textStyle(Typography.sm).foregroundColor(.textMuted)
            }

            Spacer()

            if isGranted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.success)
            } else {
                SecondaryButton(title: "Allow", action: onRequest, fullWidth: false)
            }
        }
        .padding(Spacing.md)
        .background(Color.surface)
        .cornerRadius(Radius.card)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card)
                .stroke(isGranted ? Color.success : Color.border, lineWidth: isGranted ? BorderWidth.thick : BorderWidth.thin)
        )
    }
}

struct LoadingStep: View {
    let service: StreamingService
    let onComplete: () -> Void

    @State private var progress: Double = 0
    @State private var currentMessage = "Connecting to \(service.displayName)..."
    private let messages = [
        "Connecting to service...",
        "Authorizing access...",
        "Fetching your library...",
        "Loading album artwork...",
        "Preparing your turntable...",
        "Almost ready..."
    ]

    var body: some View {
        VStack(spacing: Spacing.sectionGap) {
            Spacer()

            // Animated vinyl
            ZStack {
                Circle()
                    .stroke(Color.accentMuted, lineWidth: 8)
                    .frame(width: 120, height: 120)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.5), value: progress)

                Image(systemName: "vinyl.fill")
                    .font(.system(size: 48, weight: .light))
                    .foregroundColor(.accent)
                    .rotationEffect(.degrees(progress * 360))
                    .animation(.linear(duration: 2).repeatForever(autoreverses: false), value: progress)
            }

            VStack(spacing: Spacing.md) {
                Text("Setting Up Your Turntable")
                    .textStyle(Typography.xxl)
                    .multilineTextAlignment(.center)

                Text(currentMessage)
                    .textStyle(Typography.base)
                    .foregroundColor(.textMuted)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            ProgressView(value: progress, total: 1.0)
                .progressViewStyle(LinearProgressViewStyle(tint: .accent))
                .frame(height: 4)
                .padding(.horizontal, Spacing.xl)
                .padding(.bottom, Spacing.xl)
        }
        .onAppear {
            simulateLoading()
        }
    }

    private func simulateLoading() {
        var messageIndex = 0
        Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { timer in
            progress += 0.15
            if messageIndex < messages.count {
                currentMessage = messages[messageIndex]
                messageIndex += 1
            }
            if progress >= 1.0 {
                timer.invalidate()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    onComplete()
                }
            }
        }
    }
}

struct CompleteStep: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: Spacing.sectionGap) {
            Spacer()

            VStack(spacing: Spacing.lg) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 80, weight: .light))
                    .foregroundColor(.success)
                    .symbolEffect(.bounce, value: true)

                Text("You're All Set!")
                    .textStyle(Typography.xxxl)
                    .multilineTextAlignment(.center)

                Text("Your turntable is ready. Drop the needle and enjoy your music.")
                    .textStyle(Typography.lg)
                    .foregroundColor(.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.xl)
            }

            Spacer()

            // Tips
            VStack(spacing: Spacing.sm) {
                TipRow(tip: "Tap the vinyl to play/pause")
                TipRow(tip: "Drag the tonearm to control playback")
                TipRow(tip: "Add a widget to your home screen")
            }
            .padding(.horizontal, Spacing.screenPadding)

            Spacer()

            PrimaryButton(title: "Start Spinning", action: onContinue)
                .padding(.horizontal, Spacing.screenPadding)
                .padding(.bottom, Spacing.xl)
        }
    }
}

struct TipRow: View {
    let tip: String

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 16))
                .foregroundColor(.warning)
            Text(tip).textStyle(Typography.sm).foregroundColor(.textMuted)
            Spacer()
        }
    }
}

// MARK: - Shared Components

struct ProgressIndicator: View {
    let currentStep: OnboardingView.OnboardingStep

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(OnboardingView.OnboardingStep.allCases, id: \.self) { step in
                Circle()
                    .fill(step.index <= currentStep.index ? Color.accent : Color.border)
                    .frame(width: 8, height: 8)
                    .overlay(
                        Circle()
                            .stroke(Color.accent, lineWidth: 2)
                            .opacity(step.index == currentStep.index ? 1 : 0)
                    )
                    .animation(.easeInOut(duration: 0.3), value: currentStep)

                if step != OnboardingView.OnboardingStep.allCases.last {
                    Rectangle()
                        .fill(step.index < currentStep.index ? Color.accent : Color.border)
                        .frame(height: 2)
                        .animation(.easeInOut(duration: 0.3), value: currentStep)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(currentStep.index + 1) of \(OnboardingView.OnboardingStep.allCases.count)")
    }
}

struct BottomNavigation: View {
    let currentStep: OnboardingView.OnboardingStep
    let onBack: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack {
            if currentStep != .welcome && currentStep != .complete {
                GhostButton(title: "Back", action: onBack, fullWidth: false)
            } else {
                Spacer().frame(width: 80)
            }

            Spacer()

            if currentStep == .complete {
                Text("Step \(currentStep.index + 1) of \(OnboardingView.OnboardingStep.allCases.count)")
                    .textStyle(Typography.xs)
                    .foregroundColor(.textMuted)
            } else {
                Text("Step \(currentStep.index + 1) of \(OnboardingView.OnboardingStep.allCases.count)")
                    .textStyle(Typography.xs)
                    .foregroundColor(.textMuted)
            }

            Spacer()

            if currentStep != .complete {
                PrimaryButton(title: "Next", action: onNext, fullWidth: false)
            } else {
                Spacer().frame(width: 80)
            }
        }
    }
}

// Background animation
struct BackgroundVinylAnimation: View {
    @State private var rotation: Double = 0

    var body: some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle()
                    .stroke(Color.accent.opacity(0.05), lineWidth: 1)
                    .frame(width: CGFloat(200 + i * 150), height: CGFloat(200 + i * 150))
                    .rotationEffect(.degrees(rotation + Double(i * 120)))
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 20).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }
}

// MARK: - Preview

#Preview("Onboarding") {
    OnboardingView()
        .environmentObject(ServiceContainer())
        .environmentObject(AppState())
        .preferredColorScheme(.dark)
}