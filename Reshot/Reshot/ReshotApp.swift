import SwiftUI
import Supabase

@main
struct ReshotApp: App {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var isAuthenticated = false
    @State private var isCheckingAuth = true

    var body: some Scene {
        WindowGroup {
            Group {
                if !hasCompletedOnboarding {
                    OnboardingView()
                } else if isCheckingAuth {
                    ZStack {
                        AppColors.bgPrimary.ignoresSafeArea()
                        ProgressView()
                            .tint(AppColors.accentPrimary)
                    }
                } else if isAuthenticated {
                    ContentView()
                } else {
                    AuthView()
                }
            }
            .preferredColorScheme(.dark)
            .onOpenURL { url in
                SupabaseManager.shared.client.handle(url)
            }
            .task {
                await checkAuth()
                // Listen for auth state changes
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
            isAuthenticated = false
        }
        isCheckingAuth = false
    }
}
