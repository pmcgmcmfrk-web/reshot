import SwiftUI

enum AppColors {
    // Backgrounds
    static let bgPrimary = Color(hex: "0D0D12")
    static let bgSurface = Color(hex: "1A1A24")
    static let bgSurfaceHover = Color(hex: "242435")

    // Accents
    static let accentPrimary = Color(hex: "7C5CFC")
    static let accentSecondary = Color(hex: "3B82F6")
    static let accentGradient = LinearGradient(
        colors: [Color(hex: "7C5CFC"), Color(hex: "3B82F6")],
        startPoint: .leading,
        endPoint: .trailing
    )

    // Text
    static let textPrimary = Color(hex: "F0F0F5")
    static let textSecondary = Color(hex: "8888A0")
    static let textDisabled = Color(hex: "4A4A5C")

    // Status
    static let success = Color(hex: "34D399")
    static let warning = Color(hex: "FBBF24")
    static let danger = Color(hex: "F87171")

    // Category badge tints
    static func categoryColor(_ category: String) -> Color {
        switch category.lowercased() {
        case "product": return Color(hex: "7C5CFC")
        case "article": return Color(hex: "3B82F6")
        case "travel", "flight", "hotel": return Color(hex: "14B8A6")
        case "recipe": return Color(hex: "F59E0B")
        case "social": return Color(hex: "EC4899")
        case "event": return Color(hex: "F97316")
        case "finance", "receipt": return Color(hex: "34D399")
        default: return Color(hex: "6B7280")
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
