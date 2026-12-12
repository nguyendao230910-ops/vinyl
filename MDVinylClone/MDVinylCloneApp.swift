//
//  MDVinylCloneApp.swift
//  MDVinylClone
//
//  Main app entry point with service container and routing.
//

import SwiftUI
import MusicKit

@main
struct MDVinylCloneApp: App {
    @StateObject private var services: ServiceContainer
    @StateObject private var appState = AppState()

    init() {
        // Check if Supabase is configured (via Info.plist or environment)
        let supabaseURL = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String
        let supabaseKey = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String

        let container: ServiceContainer
        if let url = supabaseURL, let key = supabaseKey, !url.contains("YOUR_PROJECT") {
            // Production mode with real services
            container = ServiceContainer.production(supabaseURL: url, supabaseKey: key)
        } else {
            // Demo mode with mock services
            container = ServiceContainer()
        }

        _services = StateObject(wrappedValue: container)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(services)
                .environmentObject(appState)
                .preferredColorScheme(appState.colorScheme)
                .onAppear {
                    // Initialize services
                    if !appState.hasLaunchedBefore {
                        appState.hasLaunchedBefore = true
                        // Enter demo mode for first launch if not authenticated
                        if services.auth.currentUser == nil {
                            _ = services.auth.enterDemoMode()
                        }
                    }
                }
        }
    }
}

// MARK: - App State

@MainActor
final class AppState: ObservableObject {
    @Published var selectedTab: Tab = .home
    @Published var colorScheme: ColorScheme? = .dark
    @Published var hasLaunchedBefore: Bool = false
    @Published var showingOnboarding: Bool = false

    enum Tab: Hashable {
        case home, library, search, settings
    }
}

// MARK: - Root View

struct RootView: View {
    @EnvironmentObject var services: ServiceContainer
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if services.auth.currentUser == nil {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: services.auth.currentUser != nil)
    }
}

// MARK: - Main Tab View

struct MainTabView: View {
    @EnvironmentObject var services: ServiceContainer
    @EnvironmentObject var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            TurntableView()
                .tabItem {
                    Label("Home", systemImage: "music.note")
                }
                .tag(AppState.Tab.home)

            LibraryView()
                .tabItem {
                    Label("Library", systemImage: "square.stack")
                }
                .tag(AppState.Tab.library)

            SearchView()
                .tabItem {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .tag(AppState.Tab.search)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
                .tag(AppState.Tab.settings)
        }
        .accentColor(.accent)
        .onAppear {
            // Customize tab bar appearance
            let appearance = UITabBarAppearance()
            appearance.configureWithTransparentBackground()
            appearance.backgroundColor = UIColor(Color.bg.opacity(0.9))
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
}

// MARK: - Preview

#Preview("App Root") {
    RootView()
        .environmentObject(ServiceContainer())
        .environmentObject(AppState())
        .preferredColorScheme(.dark)
}