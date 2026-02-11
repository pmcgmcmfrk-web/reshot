import SwiftUI

struct ContentView: View {
    @StateObject private var screenshotMonitor = ScreenshotMonitor()
    @Environment(\.isDemoMode) private var isDemoMode

    var body: some View {
        TabView {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "square.grid.2x2")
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
        .tint(AppColors.accentPrimary)
        .onAppear {
            if !isDemoMode {
                screenshotMonitor.startMonitoring()
            }
        }
        .environmentObject(screenshotMonitor)
    }
}
