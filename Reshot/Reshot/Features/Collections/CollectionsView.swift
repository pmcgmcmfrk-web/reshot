import SwiftUI

struct CollectionsView: View {
    @StateObject private var viewModel = CollectionsViewModel()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isDemoMode) private var isDemoMode
    @State private var showInsightSummary = false

    private let columns = [
        GridItem(.flexible(), spacing: AppSpacing.cardGap),
        GridItem(.flexible(), spacing: AppSpacing.cardGap),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                if viewModel.collections.isEmpty && !viewModel.isLoading {
                    VStack(spacing: AppSpacing.lg) {
                        Image(systemName: "folder")
                            .font(.system(size: 48))
                            .foregroundColor(AppColors.textTertiary)
                        Text("Smart collections appear\nautomatically as you save screenshots")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: AppSpacing.md) {
                            // AI Insight Banner (demo mode)
                            if isDemoMode {
                                AIInsightBanner(showSummary: $showInsightSummary)
                                    .padding(.horizontal, AppSpacing.lg)
                            }
                            
                            LazyVGrid(columns: columns, spacing: AppSpacing.cardGap) {
                                ForEach(viewModel.collections) { collection in
                                    CollectionCard(collection: collection)
                                }
                            }
                            .padding(.horizontal, AppSpacing.lg)
                            .padding(.bottom, AppSpacing.xxl)
                        }
                        .padding(.top, AppSpacing.md)
                    }
                }
            }
            .navigationTitle("Collections")
        }
        .task {
            viewModel.isDemoMode = isDemoMode
            await viewModel.loadCollections()
        }
        .sheet(isPresented: $showInsightSummary) {
            ArticleSummarySheet()
        }
    }
}

// MARK: - AI Insight Banner

struct AIInsightBanner: View {
    @Binding var showSummary: Bool
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        Button {
            showSummary = true
        } label: {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(AppColors.accentPrimary)
                    .frame(width: 3)
                
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    HStack(spacing: 4) {
                        Text("✨")
                        Text("You saved 3 articles about")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textPrimary)
                    }
                    Text("\"React & TypeScript\" this week")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppColors.textPrimary)
                    
                    Text("View Summary →")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppColors.accentPrimary)
                }
                .padding(AppSpacing.cardPadding)
                
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.accentPrimary.opacity(colorScheme == .dark ? 0.08 : 0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .stroke(AppColors.accentPrimary.opacity(0.2), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadius))
    }
}

// MARK: - Article Summary Sheet

struct ArticleSummarySheet: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    // Header
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("📚 Article Summary")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)
                        Text("3 articles about React & TypeScript")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                    }
                    
                    Divider()
                    
                    // Key takeaways
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("Key Takeaways")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(AppColors.textPrimary)
                        
                        TakeawayRow(number: 1, text: "React Server Components are becoming the default rendering model, enabling streaming and selective hydration for better performance.")
                        TakeawayRow(number: 2, text: "TypeScript 5.0's new decorator support fundamentally changes how we write component patterns and metadata.")
                        TakeawayRow(number: 3, text: "Compound components and custom hooks remain the gold standard for building scalable, reusable UI libraries.")
                    }
                    
                    Divider()
                    
                    // Sources
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("Sources")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(AppColors.textPrimary)
                        
                        SourceRow(title: "React Server Components: A Complete Guide", author: "Dan Abramov", publication: "Medium")
                        SourceRow(title: "What's New in TypeScript 5.0", author: "Matt Pocock", publication: "dev.to")
                        SourceRow(title: "Advanced React Patterns 2026", author: "Kent C. Dodds", publication: "kentcdodds.com")
                    }
                    
                    Divider()
                    
                    // Points of disagreement
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("⚡ Points of Disagreement")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(AppColors.textPrimary)
                        
                        Text("Dan Abramov advocates for server-first rendering by default, while Kent C. Dodds emphasizes that client-side compound components still offer superior composability for complex UI interactions. Both approaches are valid depending on your app's architecture.")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                    }
                }
                .padding(AppSpacing.lg)
            }
            .background(AppColors.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(AppColors.accentPrimary)
                }
            }
        }
    }
}

struct TakeawayRow: View {
    let number: Int
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            Text("\(number)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(AppColors.accentPrimary))
            
            Text(text)
                .font(AppTypography.body)
                .foregroundColor(AppColors.textSecondary)
        }
    }
}

struct SourceRow: View {
    let title: String
    let author: String
    let publication: String
    
    var body: some View {
        HStack(spacing: AppSpacing.md) {
            Image(systemName: "doc.text.fill")
                .foregroundColor(AppColors.accentSecondary)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(1)
                Text("\(author) · \(publication)")
                    .font(AppTypography.caption)
                    .foregroundColor(AppColors.textSecondary)
            }
        }
    }
}

struct CollectionCard: View {
    let collection: ScreenshotCollection
    @Environment(\.colorScheme) private var colorScheme

    private var thumbnails: [String] {
        DemoDataProvider.shared.thumbnailPaths(for: collection.category ?? "")
    }

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            // Thumbnail preview area
            ZStack {
                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                    .fill(AppColors.categoryColor(collection.category ?? "other").opacity(
                        colorScheme == .dark ? 0.15 : 0.10
                    ))
                    .frame(height: 80)

                if thumbnails.isEmpty {
                    Text(collection.icon ?? "📁")
                        .font(.system(size: 32))
                } else {
                    HStack(spacing: 4) {
                        ForEach(thumbnails.prefix(3), id: \.self) { path in
                            DemoThumbnail(path: path)
                                .aspectRatio(3.0/4.0, contentMode: .fill)
                                .frame(height: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .padding(.horizontal, 8)
                }
            }
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius))

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(collection.name)
                    .font(AppTypography.cardTitle)
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(1)

                Text("\(collection.itemCount ?? 0) items")
                    .font(AppTypography.caption)
                    .foregroundColor(AppColors.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.cardBackground)
        )
        .shadow(
            color: colorScheme == .dark ? .clear : .black.opacity(0.06),
            radius: 6, y: 2
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .stroke(
                    colorScheme == .dark ? AppColors.separator : .clear,
                    lineWidth: 0.5
                )
        )
    }
}
