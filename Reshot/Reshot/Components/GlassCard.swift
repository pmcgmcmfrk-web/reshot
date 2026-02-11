import SwiftUI

struct GlassCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: AppSpacing.cornerRadius))
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .fill(AppColors.bgSurface.opacity(0.6))
                        .background(
                            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                                .fill(.ultraThinMaterial)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                                .stroke(Color.white.opacity(0.06), lineWidth: 1)
                        )
                )
        }
    }
}
