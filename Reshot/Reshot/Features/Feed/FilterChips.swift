import SwiftUI

struct FilterChips: View {
    @Binding var selected: String?
    @Environment(\.colorScheme) private var colorScheme

    private let categories = ["All", "Products", "Articles", "Travel", "Recipes", "Social", "Other"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                ForEach(categories, id: \.self) { category in
                    let isSelected = (category == "All" && selected == nil) || selected == category.lowercased()

                    Button {
                        selected = category == "All" ? nil : category.lowercased()
                    } label: {
                        Text(category)
                            .font(AppTypography.badge)
                            .foregroundColor(isSelected ? .white : AppColors.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(
                                    isSelected
                                    ? AnyShapeStyle(AppColors.accentGradient)
                                    : AnyShapeStyle(AppColors.backgroundSecondary)
                                )
                            )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.lg)
        }
    }
}
