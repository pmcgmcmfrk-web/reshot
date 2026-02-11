import SwiftUI

struct CollectionsView: View {
    @StateObject private var viewModel = CollectionsViewModel()

    private let columns = [
        GridItem(.flexible(), spacing: AppSpacing.cardGap),
        GridItem(.flexible(), spacing: AppSpacing.cardGap),
    ]

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Text("Collections")
                        .font(AppTypography.screenTitle)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.sm)

                if viewModel.collections.isEmpty && !viewModel.isLoading {
                    Spacer()
                    VStack(spacing: AppSpacing.lg) {
                        Image(systemName: "folder")
                            .font(.system(size: 48))
                            .foregroundColor(AppColors.textDisabled)
                        Text("Smart collections appear\nautomatically as you save screenshots")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    Spacer()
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
        }
        .task {
            await viewModel.loadCollections()
        }
    }
}

struct CollectionCard: View {
    let collection: ScreenshotCollection

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                    .fill(AppColors.categoryColor(collection.category ?? "other").opacity(0.15))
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
                .fill(AppColors.bgSurface.opacity(0.6))
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }
}
