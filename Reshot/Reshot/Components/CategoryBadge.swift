import SwiftUI

struct CategoryBadge: View {
    let category: String

    var body: some View {
        if #available(iOS 26, *) {
            Text(category.capitalized)
                .font(AppTypography.badge)
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .glassEffect(
                    .regular.tint(AppColors.categoryColor(category)),
                    in: .capsule
                )
        } else {
            Text(category.capitalized)
                .font(AppTypography.badge)
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(AppColors.categoryColor(category).opacity(0.3))
                )
                .overlay(
                    Capsule()
                        .stroke(AppColors.categoryColor(category).opacity(0.5), lineWidth: 1)
                )
        }
    }
}
