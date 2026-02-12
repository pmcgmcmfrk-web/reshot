import SwiftUI

struct FeedView: View {
    @StateObject private var viewModel = FeedViewModel()
    @EnvironmentObject private var screenshotMonitor: ScreenshotMonitor
    @Environment(\.isDemoMode) private var isDemoMode
    @State private var selectedScreenshot: Screenshot?
    @State private var cardsAppeared = false
    @State private var showSettings = false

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

                    // Processing indicator with batch progress
                    if !isDemoMode && screenshotMonitor.isProcessing {
                        HStack(spacing: AppSpacing.sm) {
                            ProgressView()
                                .tint(AppColors.accentPrimary)
                            if let progress = screenshotMonitor.processingProgress {
                                Text("Processing \(progress.current)/\(progress.total)...")
                                    .font(AppTypography.caption)
                                    .foregroundColor(AppColors.textSecondary)
                            } else {
                                Text("Processing screenshot...")
                                    .font(AppTypography.caption)
                                    .foregroundColor(AppColors.textSecondary)
                            }
                        }
                        .padding(AppSpacing.sm)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    if !isDemoMode, let error = screenshotMonitor.errorMessage {
                        Text(error)
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.danger)
                            .padding(.horizontal, AppSpacing.lg)
                            .padding(.vertical, AppSpacing.xs)
                    }

                    // Screenshot feed
                    if viewModel.isLoading && viewModel.screenshots.isEmpty {
                        Spacer()
                        ProgressView()
                            .tint(AppColors.accentPrimary)
                            .scaleEffect(1.2)
                        Spacer()
                    } else if viewModel.screenshots.isEmpty {
                        Spacer()
                        emptyState
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVGrid(columns: columns, spacing: AppSpacing.cardGap) {
                                ForEach(Array(viewModel.screenshots.enumerated()), id: \.element.id) { index, screenshot in
                                    ScreenshotCard(screenshot: screenshot) {
                                        selectedScreenshot = screenshot
                                    }
                                    .opacity(cardsAppeared ? 1 : 0)
                                    .scaleEffect(cardsAppeared ? 1 : 0.95)
                                    .animation(
                                        .spring(response: 0.4, dampingFraction: 0.8)
                                            .delay(Double(index) * 0.05),
                                        value: cardsAppeared
                                    )
                                }
                            }
                            .padding(.horizontal, AppSpacing.lg)
                            .padding(.bottom, 100)
                        }
                        .refreshable {
                            await viewModel.loadScreenshots()
                        }
                    }
                }
            }
            .navigationTitle("Reshot")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundColor(AppColors.textSecondary)
                    }
                }
            }
            .confirmationDialog("Settings", isPresented: $showSettings) {
                Button("About Reshot") { }
                Button("Manage Notifications") { }
                Button("Cancel", role: .cancel) { }
            }
        }
        .sheet(item: $selectedScreenshot) { screenshot in
            DetailSheet(screenshot: screenshot)
        }
        .task {
            viewModel.isDemoMode = isDemoMode
            await viewModel.loadScreenshots()
            withAnimation {
                cardsAppeared = true
            }
            if !isDemoMode {
                await viewModel.subscribeToRealtime()
            }
        }
        .onDisappear {
            if !isDemoMode {
                viewModel.unsubscribe()
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: AppSpacing.xl) {
            ZStack {
                Circle()
                    .fill(AppColors.accentPrimary.opacity(0.1))
                    .frame(width: 100, height: 100)
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 44, weight: .thin))
                    .foregroundStyle(AppColors.accentGradient)
            }

            VStack(spacing: AppSpacing.sm) {
                Text("Take a screenshot\nanywhere")
                    .font(AppTypography.title2)
                    .foregroundColor(AppColors.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Reshot will analyze it with AI,\nextract key info, and suggest actions.")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            
            // Hint chips
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    hintChip(icon: "bag", text: "Products")
                    hintChip(icon: "airplane", text: "Flights")
                    hintChip(icon: "fork.knife", text: "Recipes")
                }
                HStack(spacing: 6) {
                    hintChip(icon: "calendar", text: "Events")
                    hintChip(icon: "doc.text", text: "Articles")
                    hintChip(icon: "receipt", text: "Receipts")
                }
            }
        }
        .padding(.horizontal, AppSpacing.xxl)
    }
    
    private func hintChip(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
            Text(text)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundColor(AppColors.textTertiary)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(AppColors.backgroundSecondary)
        )
    }
}
