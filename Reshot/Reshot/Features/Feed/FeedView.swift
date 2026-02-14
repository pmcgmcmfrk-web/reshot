import SwiftUI

struct FeedView: View {
    @StateObject private var viewModel = FeedViewModel()
    @ObservedObject var automationsViewModel: AutomationsViewModel
    @EnvironmentObject private var screenshotMonitor: ScreenshotMonitor
    @State private var selectedScreenshot: Screenshot?
    @State private var cardsAppeared = false
    @State private var showSettings = false
    @State private var signOutError: String?
    @State private var isSigningOut = false

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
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
                        processingBanner
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    if let error = screenshotMonitor.errorMessage {
                        Text(error)
                            .font(.system(size: 13))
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
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(Array(viewModel.screenshots.enumerated()), id: \.element.id) { index, screenshot in
                                    ScreenshotCard(screenshot: screenshot) {
                                        if screenshot.status == "failed" {
                                            Task { await viewModel.retryScreenshot(screenshot) }
                                        } else {
                                            selectedScreenshot = screenshot
                                        }
                                    }
                                    .opacity(cardsAppeared ? 1 : 0)
                                    .offset(y: cardsAppeared ? 0 : 20)
                                    .animation(
                                        .spring(response: 0.5, dampingFraction: 0.8)
                                            .delay(Double(index) * 0.04),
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
                Button("Sign Out", role: .destructive) {
                    Task { await signOut() }
                }
                Button("Cancel", role: .cancel) { }
            }
            .alert("Couldn't Sign Out", isPresented: Binding(
                get: { signOutError != nil },
                set: { isPresented in
                    if !isPresented { signOutError = nil }
                }
            )) {
                Button("OK", role: .cancel) { signOutError = nil }
            } message: {
                Text(signOutError ?? "Something went wrong. Please try again.")
            }
            .overlay {
                if isSigningOut {
                    ZStack {
                        Color.black.opacity(0.18).ignoresSafeArea()
                        ProgressView("Signing out...")
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(AppColors.backgroundSecondary)
                            )
                    }
                }
            }
        }
        .sheet(item: $selectedScreenshot) { screenshot in
            DetailSheet(screenshot: screenshot, automationsViewModel: automationsViewModel)
        }
        .task {
            await viewModel.loadScreenshots()
            withAnimation {
                cardsAppeared = true
            }
            await viewModel.subscribeToRealtime()
        }
        .onDisappear {
            viewModel.unsubscribe()
        }
    }

    // MARK: - Processing Banner

    private var processingBanner: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(AppColors.accentPrimary.opacity(0.1))
                    .frame(width: 32, height: 32)
                ProgressView()
                    .scaleEffect(0.8)
                    .tint(AppColors.accentPrimary)
            }

            VStack(alignment: .leading, spacing: 2) {
                if let progress = screenshotMonitor.processingProgress {
                    Text("Analyzing \(progress.current) of \(progress.total)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppColors.textPrimary)
                } else {
                    Text("Analyzing screenshot")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppColors.textPrimary)
                }
                Text("AI is extracting information...")
                    .font(.system(size: 11))
                    .foregroundColor(AppColors.textTertiary)
            }

            Spacer()
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, AppSpacing.sm)
        .background(Color(.systemBackground))
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: AppSpacing.xl) {
            ZStack {
                Circle()
                    .fill(AppColors.accentPrimary.opacity(0.08))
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
                .fill(Color(.systemGray6))
        )
    }

    // MARK: - Auth

    private func signOut() async {
        if isSigningOut { return }
        isSigningOut = true
        defer { isSigningOut = false }

        do {
            try await SupabaseManager.shared.client.auth.signOut()
        } catch {
            signOutError = "Please check your connection and try again."
        }
    }
}
