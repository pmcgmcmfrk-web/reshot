import SwiftUI

struct ContentView: View {
    @StateObject private var screenshotMonitor = ScreenshotMonitor()

    var body: some View {
        TabView {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "rectangle.stack")
                }

            CollectionsView()
                .tabItem {
                    Label("Collections", systemImage: "folder")
                }

            AutomationsView()
                .tabItem {
                    Label("Automations", systemImage: "bolt")
                }

            AskView()
                .tabItem {
                    Label("Ask", systemImage: "bubble.left")
                }
        }
        .preferredColorScheme(.dark)
        .tint(AppColors.accentPrimary)
        .onAppear {
            if #unavailable(iOS 26) {
                let appearance = UITabBarAppearance()
                appearance.configureWithOpaqueBackground()
                appearance.backgroundColor = UIColor(AppColors.bgPrimary)
                UITabBar.appearance().standardAppearance = appearance
                UITabBar.appearance().scrollEdgeAppearance = appearance
            }

            screenshotMonitor.startMonitoring()
        }
        .environmentObject(screenshotMonitor)
    }
}
