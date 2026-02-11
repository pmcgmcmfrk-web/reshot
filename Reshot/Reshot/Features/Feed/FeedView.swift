import SwiftUI

struct FeedView: View {
    @StateObject private var viewModel = FeedViewModel()
    @EnvironmentObject private var screenshotMonitor: ScreenshotMonitor
    @State private var selectedScreenshot: Screenshot?

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Filter chips
                    FilterChips(selected: $viewModel.selectedCategory)
                        .padding(.vertical, AppSpacing.sm)
                        .onChange(of: viewModel.selectedCategory) {
                            Task { await viewModel.loadScreenshots() }
                        }

                    // Processing indicator
                    if screenshotMonitor.isProcessing {
                        HStack(spacing: AppSpacing.sm) {
                            ProgressView()
                                .tint(AppColors.accentPrimary)
                            Text("Processing screenshot...")
                                .font(AppTypography.caption)
                                .foregroundColor(AppColors.textSecondary)
                        }
                        .padding(AppSpacing.sm)
                    }

                    if let error = screenshotMonitor.errorMessage {
                        Text(error)
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.danger)
                            .padding(.horizontal, AppSpacing.lg)
                            .padding(.vertical, AppSpacing.xs)
                    }

                    // Screenshot feed
                    if viewModel.screenshots.isEmpty && !viewModel.isLoading {
                        Spacer()
                        emptyState
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVGrid(columns: columns, spacing: AppSpacing.cardGap) {
                                ForEach(viewModel.screenshots) { screenshot in
                                    ScreenshotCard(screenshot: screenshot) {
                                        selectedScreenshot = screenshot
                                    }
                                }
                            }
                            .padding(.horizontal, AppSpacing.lg)
                            .padding(.bottom, AppSpacing.xxl)
                        }
                    }
                }
            }
            .navigationTitle("Reshot")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Image(systemName: "gearshape")
                        .foregroundColor(AppColors.textSecondary)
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

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: AppSpacing.xl) {
            Image(systemName: "camera.viewfinder")
                .font(.system(size: 56, weight: .thin))
                .foregroundStyle(AppColors.accentGradient)

            VStack(spacing: AppSpacing.sm) {
                Text("Take a screenshot\nanywhere \u{2014} we'll\nhandle the rest")
                    .font(AppTypography.title2)
                    .foregroundColor(AppColors.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Your screenshots will appear here\nwith AI analysis and actions.")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, AppSpacing.xxl)
    }
}
