import SwiftUI

struct ExtractedDataView: View {
    let data: [String: AnyCodable]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(Array(data.keys.sorted()), id: \.self) { key in
                HStack {
                    Text(formatKey(key))
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                        .frame(width: 100, alignment: .leading)
                    Text(formatValue(data[key]))
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .fill(AppColors.bgSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }

    private func formatKey(_ key: String) -> String {
        key.replacingOccurrences(of: "_", with: " ").capitalized
    }

    private func formatValue(_ value: AnyCodable?) -> String {
        guard let value else { return "\u{2014}" }
        switch value {
        case .string(let s): return s
        case .double(let d): return String(format: "%.2f", d)
        case .int(let i): return "\(i)"
        case .bool(let b): return b ? "Yes" : "No"
        default: return "\u{2014}"
        }
    }
}
