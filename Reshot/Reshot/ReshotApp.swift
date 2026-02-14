import SwiftUI
import Supabase
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        return [.banner, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        if let _ = userInfo["automation_id"] as? String {
            NotificationCenter.default.post(
                name: .automationDeepLink,
                object: nil
            )
        }
    }
}

extension Notification.Name {
    static let automationDeepLink = Notification.Name("automationDeepLink")
}

@main
struct ReshotApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
    @State private var isAuthenticated = false
    @State private var isCheckingAuth = true

    var body: some Scene {
        WindowGroup {
            Group {
                if !hasCompletedOnboarding {
                    OnboardingView()
                } else if isCheckingAuth {
                    ZStack {
                        AppColors.background.ignoresSafeArea()
                        ProgressView()
                            .tint(AppColors.accentPrimary)
                    }
                } else if isAuthenticated {
                    ContentView()
                } else {
                    AuthView()
                }
            }
            .onOpenURL { url in
                SupabaseManager.shared.client.handle(url)
            }
            .task {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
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

