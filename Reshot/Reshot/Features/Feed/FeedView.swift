import SwiftUI

struct FeedView: View {
    @StateObject private var viewModel = FeedViewModel()
    @State private var selectedScreenshot: Screenshot?

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar
                HStack {
                    Text("Reshot")
                        .font(AppTypography.screenTitle)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                    Image(systemName: "gearshape")
                        .foregroundColor(AppColors.textSecondary)
                        .font(.system(size: 20))
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.sm)
                .padding(.bottom, AppSpacing.xs)
                .modifier(GlassHeaderModifier())

                // Filter chips
                FilterChips(selected: $viewModel.selectedCategory)
                    .padding(.vertical, AppSpacing.md)
                    .onChange(of: viewModel.selectedCategory) {
                        Task { await viewModel.loadScreenshots() }
                    }

                // Screenshot feed
                if viewModel.screenshots.isEmpty && !viewModel.isLoading {
                    Spacer()
                    VStack(spacing: AppSpacing.lg) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 48))
                            .foregroundColor(AppColors.textDisabled)
                        Text("Take a screenshot anywhere \u{2014}\nwe'll handle the rest")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: AppSpacing.cardGap) {
                            ForEach(viewModel.screenshots) { screenshot in
                                ScreenshotCard(screenshot: screenshot) {
                                    selectedScreenshot = screenshot
                                }
                                .padding(.horizontal, AppSpacing.lg)
                            }
                        }
                        .padding(.bottom, AppSpacing.xxl)
                    }
                }
            }
        }
        .sheet(item: $selectedScreenshot) { screenshot in
            DetailSheet(screenshot: screenshot)
        }
        .task {
            await viewModel.loadScreenshots()
            await viewModel.subscribeToRealtime()
        }
        .onDisappear {
            viewModel.unsubscribe()
        }
    }
}
