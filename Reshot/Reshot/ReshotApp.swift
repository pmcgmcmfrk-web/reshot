import SwiftUI
import Supabase

@main
struct ReshotApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    #if DEBUG
    @AppStorage("isDemoMode") private var isDemoMode = false
    #else
    @AppStorage("isDemoMode") private var isDemoMode = true
    #endif
    @State private var isAuthenticated = false
    @State private var isCheckingAuth = true

    var body: some Scene {
        WindowGroup {
            Group {
                if isDemoMode {
                    // Demo mode — skip auth and onboarding
                    ContentView()
                        .environment(\.isDemoMode, true)
                } else if !hasCompletedOnboarding {
                    OnboardingView()
                } else if isCheckingAuth {
                    ZStack {
                        AppColors.background.ignoresSafeArea()
                        ProgressView()
                            .tint(AppColors.accentPrimary)
                    }
                } else if isAuthenticated {
                    ContentView()
                        .environment(\.isDemoMode, false)
                } else {
                    AuthView()
                }
            }
            .onOpenURL { url in
                SupabaseManager.shared.client.handle(url)
            }
            .task {
                guard !isDemoMode else { return }
                await checkAuth()
                for await (event, _) in SupabaseManager.shared.client.auth.authStateChanges {
                    switch event {
                    case .signedIn:
                        isAuthenticated = true
                    case .signedOut:
                        isAuthenticated = false
                    default:
                        break
                    }
                }
            }
        }
    }

    private func checkAuth() async {
        do {
            _ = try await SupabaseManager.shared.client.auth.session
            isAuthenticated = true
        } catch {
            // Auto-login for testing
            #if DEBUG
            do {
                try await SupabaseManager.shared.client.auth.signIn(
                    email: "test@reshot.app",
                    password: "CHANGE_ME"
                )
                isAuthenticated = true
            } catch {
                print("Auto-login failed: \(error)")
                isAuthenticated = false
            }
            #else
            isAuthenticated = false
            #endif
        }
        isCheckingAuth = false
    }
}

// MARK: - Demo Mode Environment Key

private struct DemoModeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isDemoMode: Bool {
        get { self[DemoModeKey.self] }
        set { self[DemoModeKey.self] = newValue }
    }
}
