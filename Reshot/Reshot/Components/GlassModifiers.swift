import SwiftUI

/// Applies a glass background to a view, falling back to a filled surface on older iOS.
struct GlassBackgroundModifier: ViewModifier {
    var cornerRadius: CGFloat = AppSpacing.cornerRadius

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(AppColors.backgroundSecondary)
                )
        }
    }
}

/// Applies a glass effect to a header bar, falling back to nothing on older iOS.
struct GlassHeaderModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: 0))
        } else {
            content
        }
    }
}

/// Applies a glass background to the input bar area.
struct GlassInputBarModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: 0))
        } else {
            content
                .background(AppColors.background)
        }
    }
}
