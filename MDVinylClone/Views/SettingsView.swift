//
//  SettingsView.swift
//  MDVinylClone
//
//  S09: Settings / Connections
//  Manage connected services, Roon, notifications, appearance, about
//

import SwiftUI
import StoreKit

struct SettingsView: View {
    @EnvironmentObject var services: ServiceContainer
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @StateObject private var viewModel = SettingsViewModel()
    @State private var showVinylGallery = false
    @State private var showColorPicker = false
    @State private var showWidgetConfig = false
    @State private var showPurchase = false
    @State private var toasts: [ToastItem] = []

    var body: some View {
        NavigationStack {
            ZStack {
                Color.bg.ignoresSafeArea()

                List {
                    // Profile / Account
                    Section {
                        ProfileRow()
                    }
                    .listRowBackground(Color.surface)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))

                    // Connections
                    Section(header: SectionHeader("Connections")) {
                        ConnectionRow(
                            service: .appleMusic,
                            isConnected: viewModel.isAppleMusicConnected,
                            onToggle: { viewModel.toggleAppleMusic() }
                        )

                        ConnectionRow(
                            service: .spotify,
                            isConnected: viewModel.isSpotifyConnected,
                            onToggle: { viewModel.toggleSpotify() }
                        )

                        // Roon (stub)
                        NavigationLink {
                            RoonSettingsView()
                        } label: {
                            HStack {
                                Image(systemName: "speaker.wave.3")
                                    .font(.system(size: 20))
                                    .foregroundColor(.accent)
                                    .frame(width: 32)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Roon")
                                        .textStyle(Typography.base)
                                        .foregroundColor(.text)
                                    Text("Multi-room audio (coming soon)")
                                        .textStyle(Typography.xs)
                                        .foregroundColor(.textMuted)
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.textMuted)
                            }
                            .padding(.vertical, Spacing.xs)
                        }
                    }
                    .listRowBackground(Color.surface)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))

                    // Appearance
                    Section(header: SectionHeader("Appearance")) {
                        NavigationLink {
                            VinylStyleGalleryView(selectedStyle: viewModel.currentVinylStyle) { style in
                                viewModel.setVinylStyle(style)
                            }
                        } label: {
                            SettingsRow(
                                icon: "vinyl.fill",
                                title: "Vinyl Style",
                                subtitle: viewModel.currentVinylStyle.displayName,
                                trailing: Image(systemName: "chevron.right").foregroundColor(.textMuted)
                            )
                        }

                        Button(action: { showColorPicker = true }) {
                            SettingsRow(
                                icon: "paintbrush.fill",
                                title: "Theme Color",
                                subtitle: "Customize background & label",
                                trailing: ColorSwatch(color: viewModel.themeColor)
                            )
                        }

                        Button(action: { showWidgetConfig = true }) {
                            SettingsRow(
                                icon: "square.grid.2x2.fill",
                                title: "Widgets",
                                subtitle: "\(viewModel.widgetConfigs.count) configured",
                                trailing: Image(systemName: "chevron.right").foregroundColor(.textMuted)
                            )
                        }

                        Picker("Color Scheme", selection: $viewModel.colorScheme) {
                            Text("System").tag("system")
                            Text("Light").tag("light")
                            Text("Dark").tag("dark")
                        }
                        .pickerStyle(.segmented)
                        .padding(.vertical, Spacing.xs)
                        .onChange(of: viewModel.colorScheme) { _, newValue in
                            viewModel.setColorScheme(newValue)
                        }
                    }
                    .listRowBackground(Color.surface)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))

                    // Playback
                    Section(header: SectionHeader("Playback")) {
                        ToggleRow(title: "Crossfade", subtitle: "Smooth transitions between tracks", isOn: $viewModel.crossfadeEnabled)
                        ToggleRow(title: "Gapless Playback", subtitle: "No silence between tracks", isOn: $viewModel.gaplessEnabled)
                        ToggleRow(title: "Normalize Volume", subtitle: "Consistent volume across tracks", isOn: $viewModel.normalizeVolume)
                    }
                    .listRowBackground(Color.surface)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))

                    // Premium / Subscription
                    Section(header: SectionHeader("Premium")) {
                        PremiumStatusRow(tier: viewModel.premiumTier) {
                            showPurchase = true
                        }

                        Button(action: { viewModel.restorePurchases() }) {
                            SettingsRow(
                                icon: "arrow.clockwise",
                                title: "Restore Purchases",
                                subtitle: "Recover previous purchases"
                            )
                        }
                    }
                    .listRowBackground(Color.surface)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))

                    // About
                    Section(header: SectionHeader("About")) {
                        SettingsRow(
                            icon: "info.circle",
                            title: "Version",
                            subtitle: "1.0.0 (Build 1)"
                        )

                        Button(action: { viewModel.openPrivacyPolicy() }) {
                            SettingsRow(
                                icon: "hand.raised",
                                title: "Privacy Policy",
                                trailing: Image(systemName: "arrow.up.right").foregroundColor(.textMuted)
                            )
                        }

                        Button(action: { viewModel.openTermsOfService() }) {
                            SettingsRow(
                                icon: "doc.text",
                                title: "Terms of Service",
                                trailing: Image(systemName: "arrow.up.right").foregroundColor(.textMuted)
                            )
                        }

                        Button(action: { viewModel.openAcknowledgements() }) {
                            SettingsRow(
                                icon: "heart",
                                title: "Acknowledgements",
                                trailing: Image(systemName: "arrow.up.right").foregroundColor(.textMuted)
                            )
                        }
                    }
                    .listRowBackground(Color.surface)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))

                    // Danger zone
                    Section {
                        Button(role: .destructive, action: { viewModel.signOut() }) {
                            HStack {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                                    .font(.system(size: 20))
                                    .foregroundColor(.danger)
                                    .frame(width: 32)

                                Text("Sign Out")
                                    .textStyle(Typography.base)
                                    .foregroundColor(.danger)

                                Spacer()
                            }
                            .padding(.vertical, Spacing.xs)
                        }
                    }
                    .listRowBackground(Color.surface)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.screenPadding, bottom: Spacing.xs, trailing: Spacing.screenPadding))
                }
                .listStyle(.plain)
                .background(Color.bg)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showColorPicker) {
                ColorPickerView(
                    themeColor: $viewModel.themeColor,
                    labelColor: $viewModel.labelColor
                )
            }
            .sheet(isPresented: $showWidgetConfig) {
                WidgetConfigurationView()
            }
            .sheet(isPresented: $showPurchase) {
                PurchaseView()
            }
            .overlay(alignment: .top) {
                ToastHost(toasts: $toasts)
                    .padding(.top, Spacing.xl)
            }
            .onAppear {
                viewModel.setup(services: services)
            }
        }
    }
}

// MARK: - View Model

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var isAppleMusicConnected = false
    @Published var isSpotifyConnected = false
    @Published var currentVinylStyle: VinylStyleID = .liquid
    @Published var themeColor = "#1a1a2e"
    @Published var labelColor = "#ffffff"
    @Published var colorScheme = "dark"
    @Published var crossfadeEnabled = true
    @Published var gaplessEnabled = true
    @Published var normalizeVolume = false
    @Published var premiumTier: PremiumTier = .free
    @Published var widgetConfigs: [WidgetConfig] = []

    private weak var services: ServiceContainer?

    func setup(services: ServiceContainer) {
        self.services = services

        if let user = services.auth.currentUser {
            isAppleMusicConnected = user.appleMusicToken != nil
            isSpotifyConnected = user.spotifyAccessToken != nil
            currentVinylStyle = user.vinylStyleID
            themeColor = user.themeColor
            labelColor = user.labelColor
            colorScheme = user.colorScheme
            premiumTier = user.premiumTier
        }

        loadWidgetConfigs()
    }

    func toggleAppleMusic() {
        // TODO: Implement Apple Music connect/disconnect
    }

    func toggleSpotify() {
        // TODO: Implement Spotify connect/disconnect
    }

    func setVinylStyle(_ style: VinylStyleID) {
        currentVinylStyle = style
        Task {
            try? await services?.settings.updateVinylStyle(style)
        }
    }

    func setColorScheme(_ scheme: String) {
        colorScheme = scheme
        Task {
            try? await services?.settings.updateColorScheme(scheme)
            // Apply immediately
            await MainActor.run {
                // Would need to update appState.colorScheme
            }
        }
    }

    func restorePurchases() {
        Task {
            do {
                let purchases = try await services?.purchase.restorePurchases()
                // Update UI based on restored purchases
                await MainActor.run {
                    // Update premium tier
                }
            } catch {
                // Show error toast
            }
        }
    }

    func signOut() {
        Task {
            try? await services?.auth.signOut()
        }
    }

    func openPrivacyPolicy() {
        // TODO: Open URL
    }

    func openTermsOfService() {
        // TODO: Open URL
    }

    func openAcknowledgements() {
        // TODO: Open URL
    }

    private func loadWidgetConfigs() {
        Task {
            if let user = services?.auth.currentUser {
                widgetConfigs = try await services?.widget.fetchWidgetConfigs(for: user.id) ?? []
            }
        }
    }
}

// MARK: - Settings Components

struct SectionHeader: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .textStyle(Typography.xs)
            .foregroundColor(.textMuted)
            .textCase(.uppercase)
            .padding(.vertical, Spacing.xs)
    }
}

struct ProfileRow: View {
    var body: some View {
        HStack(spacing: Spacing.md) {
            Circle()
                .fill(Color.accentMuted)
                .frame(width: 56, height: 56)
                .overlay(
                    Image(systemName: "person.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.accent)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text("Music Lover")
                    .textStyle(Typography.lg)
                    .foregroundColor(.text)

                Text("Free Tier")
                    .textStyle(Typography.sm)
                    .foregroundColor(.textMuted)
            }

            Spacer()
        }
        .padding(.vertical, Spacing.sm)
    }
}

struct ConnectionRow: View {
    let service: StreamingService
    let isConnected: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            // Service icon
            ZStack {
                Circle()
                    .fill(isConnected ? Color.successMuted : Color.surface)
                    .frame(width: 40, height: 40)

                if service == .appleMusic {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(isConnected ? .success : .textMuted)
                } else {
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(isConnected ? .success : .textMuted)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(service.displayName)
                    .textStyle(Typography.base)
                    .foregroundColor(.text)

                Text(isConnected ? "Connected" : "Not connected")
                    .textStyle(Typography.xs)
                    .foregroundColor(isConnected ? .success : .textMuted)
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { isConnected },
                set: { _ in onToggle() }
            ))
            .toggleStyle(SwitchToggleStyle(tint: .accent))
            .labelsHidden()
        }
        .padding(.vertical, Spacing.xs)
    }
}

struct SettingsRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(.accent)
                .frame(width: 32)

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

            Spacer()

            if let trailing = trailing {
                trailing
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.textMuted)
            }
        }
        .padding(.vertical, Spacing.xs)
    }
}

struct ColorSwatch: View {
    let color: String

    var body: some View {
        Circle()
            .fill(Color(hex: color))
            .frame(width: 24, height: 24)
            .overlay(
                Circle()
                    .stroke(Color.border, lineWidth: BorderWidth.thin)
            )
    }
}

struct ToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textStyle(Typography.base)
                    .foregroundColor(.text)

                Text(subtitle)
                    .textStyle(Typography.xs)
                    .foregroundColor(.textMuted)
            }

            Spacer()

            Toggle("", isOn: $isOn)
                .toggleStyle(SwitchToggleStyle(tint: .accent))
                .labelsHidden()
        }
        .padding(.vertical, Spacing.xs)
    }
}

struct PremiumStatusRow: View {
    let tier: PremiumTier
    let onUpgrade: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: tier == .free ? "crown.fill" : "crown.fill")
                .font(.system(size: 20))
                .foregroundColor(tier == .free ? .textMuted : .warning)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(tier.displayName)
                    .textStyle(Typography.base)
                    .foregroundColor(.text)

                Text(tier == .free ? "Upgrade for premium styles & features" : "Active subscription")
                    .textStyle(Typography.xs)
                    .foregroundColor(.textMuted)
            }

            Spacer()

            if tier == .free {
                SecondaryButton(title: "Upgrade", action: onUpgrade, fullWidth: false)
            } else {
                Text("Active")
                    .textStyle(Typography.sm)
                    .foregroundColor(.success)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(Color.successMuted)
                    .cornerRadius(Radius.chip)
            }
        }
        .padding(.vertical, Spacing.xs)
    }
}

// MARK: - Roon Settings (Stub)

struct RoonSettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Spacing.sectionGap) {
            Image(systemName: "speaker.wave.3")
                .font(.system(size: 64, weight: .light))
                .foregroundColor(.accent)

            Text("Roon Integration")
                .textStyle(Typography.xxxl)

            Text("Roon multi-room audio support is coming in a future update. This feature requires a Roon partnership agreement.")
                .textStyle(Typography.lg)
                .foregroundColor(.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.xl)

            Spacer()

            PrimaryButton(title: "Notify Me When Available", action: {}, fullWidth: false)
        }
        .padding(Spacing.sectionGap)
        .background(Color.bg)
        .navigationTitle("Roon")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Color Picker View

struct ColorPickerView: View {
    @Binding var themeColor: String
    @Binding var labelColor: String
    @Environment(\.dismiss) private var dismiss

    let presets = [
        "#1a1a2e", "#0f3460", "#16213e", "#1a1a2e",
        "#2d1b3d", "#3d1a3d", "#1a3d2e", "#3d2e1a",
        "#0d1b2a", "#1b263b", "#415a77", "#778da9"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.sectionGap) {
                    // Live preview
                    VStack(spacing: Spacing.md) {
                        Text("Preview")
                            .textStyle(Typography.lg)
                            .foregroundColor(.textMuted)

                        RoundedRectangle(cornerRadius: Radius.lg)
                            .fill(Color(hex: themeColor))
                            .frame(height: 120)
                            .overlay(
                                VStack {
                                    Circle()
                                        .fill(Color(hex: labelColor))
                                        .frame(width: 60, height: 60)
                                    Text("VINYL")
                                        .textStyle(Typography.xl)
                                        .fontWeight(.bold)
                                        .foregroundColor(Color(hex: labelColor))
                                }
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Radius.lg)
                                    .stroke(Color.border, lineWidth: BorderWidth.thin)
                            )
                    }
                    .padding(Spacing.screenPadding)

                    // Presets
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text("Presets")
                            .textStyle(Typography.lg)
                            .foregroundColor(.textMuted)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 50))], spacing: Spacing.sm) {
                            ForEach(presets, id: \.self) { color in
                                ColorPresetSwatch(
                                    color: color,
                                    isSelected: themeColor == color,
                                    onTap: { themeColor = color }
                                )
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.screenPadding)

                    // Custom color
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text("Custom")
                            .textStyle(Typography.lg)
                            .foregroundColor(.textMuted)

                        HStack {
                            TextField("Hex color", text: $themeColor)
                                .textStyle(Typography.base)
                                .foregroundColor(.text)
                                .padding(Spacing.md)
                                .background(Color.surface)
                                .cornerRadius(Radius.input)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Radius.input)
                                        .stroke(Color.borderInput, lineWidth: BorderWidth.thin)
                                )
                                .textInputAutocapitalization(.characters)
                        }
                    }
                    .padding(.horizontal, Spacing.screenPadding)

                    // Label color
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text("Label Color")
                            .textStyle(Typography.lg)
                            .foregroundColor(.textMuted)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 50))], spacing: Spacing.sm) {
                            ForEach(["#ffffff", "#f0f0f5", "#e8e8e8", "#c0c0c0", "#a0a0a0", "#808080"], id: \.self) { color in
                                ColorPresetSwatch(
                                    color: color,
                                    isSelected: labelColor == color,
                                    onTap: { labelColor = color }
                                )
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.screenPadding)
                }
            }
            .background(Color.bg)
            .navigationTitle("Customize Colors")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}

struct ColorPresetSwatch: View {
    let color: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Circle()
                .fill(Color(hex: color))
                .frame(width: 44, height: 44)
                .overlay(
                    Circle()
                        .stroke(isSelected ? Color.accent : Color.clear, lineWidth: 3)
                )
                .overlay(
                    Circle()
                        .stroke(Color.border, lineWidth: BorderWidth.thin)
                )
                .shadow(isSelected ? Shadow.glow : Shadow.none)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.95))
    }
}

// MARK: - Widget Configuration View

struct WidgetConfigurationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var configs: [WidgetConfig] = [
        WidgetConfig(id: UUID(), userID: UUID(), size: .medium, style: .classic, showControls: true, showArtwork: true, backgroundType: .blur, vinylStyleID: .liquid, sortOrder: 0, createdAt: Date(), updatedAt: Date())
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(configs) { config in
                    WidgetConfigRow(config: config)
                }
                .onDelete { _ in }
                .onMove { _, _ in }
            }
            .listStyle(.plain)
            .background(Color.bg)
            .navigationTitle("Widgets")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Widget", action: { /* Add new config */ })
                }
            }
        }
    }
}

struct WidgetConfigRow: View {
    let config: WidgetConfig

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(config.size.displayName)
                    .textStyle(Typography.base)
                Text(config.style.rawValue.capitalized)
                    .textStyle(Typography.xs)
                    .foregroundColor(.textMuted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(.textMuted)
        }
        .padding(.vertical, Spacing.xs)
    }
}

// MARK: - Purchase View

struct PurchaseView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var products: [PurchaseProduct: ProductInfo] = [:]
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.sectionGap) {
                    // Header
                    VStack(spacing: Spacing.md) {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 64, weight: .light))
                            .foregroundColor(.warning)

                        Text("Unlock Premium")
                            .textStyle(Typography.xxxl)

                        Text("Get all vinyl styles, advanced widgets, and more")
                            .textStyle(Typography.lg)
                            .foregroundColor(.textMuted)
                            .multilineTextAlignment(.center)
                    }

                    // Product cards
                    if isLoading {
                        ForEach(0..<3) { _ in
                            SkeletonView(width: nil, height: 180, cornerRadius: Radius.card)
                                .padding(.horizontal, Spacing.screenPadding)
                        }
                    } else {
                        ForEach(PurchaseProduct.allCases, id: \.self) { product in
                            if let info = products[product] {
                                PurchaseTierCardView(info: info) {
                                    // Purchase action
                                }
                            }
                        }
                    }

                    // Restore
                    GhostButton(title: "Restore Purchases", action: {}, fullWidth: true)
                        .padding(.horizontal, Spacing.screenPadding)
                }
                .padding(.vertical, Spacing.sectionGap)
            }
            .background(Color.bg)
            .navigationTitle("Premium")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                await loadProducts()
            }
        }
    }

    private func loadProducts() async {
        // Mock data
        products = [
            .proLifetime: ProductInfo(id: .proLifetime, displayName: "Pro Lifetime", description: "All vinyl styles, no ads, forever", price: "$14.99", isSubscription: false),
            .premiumMonthly: ProductInfo(id: .premiumMonthly, displayName: "Premium Monthly", description: "Premium styles + features monthly", price: "$5.99/mo", isSubscription: true),
            .premiumCYearly: ProductInfo(id: .premiumCYearly, displayName: "Premium C Yearly", description: "Premium C features yearly", price: "$9.99/yr", isSubscription: true),
        ]
        isLoading = false
    }
}

struct PurchaseTierCardView: View {
    let info: ProductInfo
    let onPurchase: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(info.displayName)
                        .textStyle(Typography.xl)
                        .foregroundColor(.text)

                    Text(info.description)
                        .textStyle(Typography.sm)
                        .foregroundColor(.textMuted)
                }

                Spacer()

                Text(info.price)
                    .textStyle(Typography.xxl)
                    .fontWeight(.bold)
                    .foregroundColor(.accent)
            }

            // Features
            VStack(spacing: Spacing.xs) {
                FeatureCheck(text: "All 5 vinyl styles")
                FeatureCheck(text: "Advanced widget customization")
                FeatureCheck(text: "Custom theme colors")
                FeatureCheck(text: "Share card templates")
                FeatureCheck(text: "Priority support")
            }

            PrimaryButton(title: info.isSubscription ? "Subscribe" : "Buy Now", action: onPurchase, fullWidth: true)
        }
        .padding(Spacing.md)
        .background(Color.surface)
        .cornerRadius(Radius.card)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card)
                .stroke(Color.border, lineWidth: BorderWidth.thin)
        )
        .padding(.horizontal, Spacing.screenPadding)
    }
}

struct FeatureCheck: View {
    let text: String

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.success)
                .font(.system(size: 16))
            Text(text)
                .textStyle(Typography.sm)
                .foregroundColor(.text)
            Spacer()
        }
    }
}

// MARK: - Preview

#Preview("Settings View") {
    SettingsView()
        .environmentObject(ServiceContainer())
        .environmentObject(AppState())
        .preferredColorScheme(.dark)
}