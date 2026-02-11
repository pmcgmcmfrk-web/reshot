import SwiftUI

struct ThinkingOrb: View {
    @State private var scale: CGFloat = 0.8
    @State private var opacity: Double = 0.5

    var body: some View {
        Circle()
            .fill(AppColors.accentGradient)
            .frame(width: 40, height: 40)
            .scaleEffect(scale)
            .opacity(opacity)
            .blur(radius: 8)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    scale = 1.2
                    opacity = 1.0
                }
            }
    }
}
