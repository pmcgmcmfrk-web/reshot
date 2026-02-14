import SwiftUI

struct FilterChips: View {
    @Binding var selected: String?
    @Environment(\.colorScheme) private var colorScheme

    private let categories = ["All", "Products", "Articles", "Travel", "Recipes", "Events", "Receipts"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { category in
                    let filterValue = Self.filterValue(for: category)
                    let isSelected = (category == "All" && selected == nil) || selected == filterValue

                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selected = category == "All" ? nil : filterValue
                        }
                    } label: {
                        Text(category)
                            .font(AppTypography.subheadline.weight(isSelected ? .semibold : .regular))
                            .foregroundColor(isSelected ? AppColors.accentPrimary : AppColors.textSecondary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(
                                    isSelected
                                    ? AnyShapeStyle(AppColors.accentPrimary.opacity(colorScheme == .dark ? 0.24 : 0.14))
                                    : AnyShapeStyle(Color(.secondarySystemFill))
                                )
                            )
                            .overlay(
                                Capsule()
                                    .stroke(
                                        isSelected
                                            ? AppColors.accentPrimary.opacity(0.35)
                                            : AppColors.separator.opacity(0.35),
                                        lineWidth: 0.5
                                    )
                            )
                    }
                    .buttonStyle(.plain)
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
