import SwiftUI

struct FilterChips: View {
    @Binding var selected: String?

    private let categories = ["All", "Products", "Articles", "Travel", "Recipes", "Social", "Other"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            if #available(iOS 26, *) {
                GlassEffectContainer(spacing: AppSpacing.sm) {
                    chipContent
                }
                .padding(.horizontal, AppSpacing.lg)
            } else {
                chipContent
                    .padding(.horizontal, AppSpacing.lg)
            }
        }
    }

    private var chipContent: some View {
        HStack(spacing: AppSpacing.sm) {
            ForEach(categories, id: \.self) { category in
                let isSelected = (category == "All" && selected == nil) || selected == category.lowercased()

                Button {
                    selected = category == "All" ? nil : category.lowercased()
                } label: {
                    chipLabel(category: category, isSelected: isSelected)
                }
            }
        }
    }

    private func chipLabel(category: String, isSelected: Bool) -> some View {
        Group {
            if #available(iOS 26, *) {
                Text(category)
                    .font(AppTypography.badge)
                    .foregroundColor(isSelected ? .white : AppColors.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(
                        isSelected
                            ? .regular.tint(AppColors.accentPrimary).interactive()
                            : .regular.interactive(),
                        in: .capsule
                    )
            } else {
                Text(category)
                    .font(AppTypography.badge)
                    .foregroundColor(isSelected ? .white : AppColors.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule().fill(
                            isSelected ? AnyShapeStyle(AppColors.accentGradient) : AnyShapeStyle(AppColors.bgSurface)
                        )
                    )
            }
        }
    }
}
