import SwiftUI

struct CollectionsView: View {
    @StateObject private var viewModel = CollectionsViewModel()
    @Environment(\.colorScheme) private var colorScheme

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
                        LazyVGrid(columns: columns, spacing: AppSpacing.cardGap) {
                            ForEach(viewModel.collections) { collection in
                                CollectionCard(collection: collection)
                            }
                        }
                        .padding(.horizontal, AppSpacing.lg)
                        .padding(.top, AppSpacing.md)
                        .padding(.bottom, AppSpacing.xxl)
                    }
                }
            }
            .navigationTitle("Collections")
        }
        .task {
            await viewModel.loadCollections()
        }
    }
}

struct CollectionCard: View {
    let collection: ScreenshotCollection
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                    .fill(AppColors.categoryColor(collection.category ?? "other").opacity(
                        colorScheme == .dark ? 0.15 : 0.10
                    ))
                    .frame(height: 80)

                Text(collection.icon ?? "\u{1F4C1}")
                    .font(.system(size: 32))
            }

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
