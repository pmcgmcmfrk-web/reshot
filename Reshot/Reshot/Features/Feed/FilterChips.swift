import SwiftUI

struct FilterChips: View {
    @Binding var selected: String?
    @Environment(\.colorScheme) private var colorScheme

    private let categories = ["All", "Products", "Articles", "Travel", "Recipes", "Events", "Receipts"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                ForEach(categories, id: \.self) { category in
                    let filterValue = Self.filterValue(for: category)
                    let isSelected = (category == "All" && selected == nil) || selected == filterValue

                    Button {
                        selected = category == "All" ? nil : filterValue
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
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? Color.clear : AppColors.separator, lineWidth: 0.5)
                            )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.lg)
        }
    }

    private static func filterValue(for category: String) -> String {
        switch category {
        case "Products": return "product"
        case "Articles": return "article"
        case "Travel": return "flight"
        case "Recipes": return "recipe"
        case "Events": return "event"
        case "Receipts": return "receipt"
        default: return category.lowercased()
        }
    }
}
