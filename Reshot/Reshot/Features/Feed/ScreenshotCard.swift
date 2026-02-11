import SwiftUI

struct ScreenshotCard: View {
    let screenshot: Screenshot
    var onTap: () -> Void = {}

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                // Thumbnail
                if let url = screenshotImageURL {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable()
                                .aspectRatio(3/2, contentMode: .fill)
                                .clipped()
                        case .failure:
                            placeholder
                        default:
                            placeholder
                        }
                    }
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: AppSpacing.smallCornerRadius,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: AppSpacing.smallCornerRadius
                        )
                    )
                } else {
                    placeholder
                }

                // Content
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    // Category + timestamp
                    HStack {
                        if let category = screenshot.category {
                            CategoryBadge(category: category)
                        }
                        Spacer()
                        Text(timeAgo(screenshot.createdAt))
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                    }

                    // Title
                    if screenshot.status == "processing" {
                        ShimmerView()
                            .frame(height: 20)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    } else {
                        Text(screenshot.title ?? "Analyzing...")
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(1)
                    }

                    // Subtitle
                    if let data = screenshot.extractedData {
                        let subtitle = extractSubtitle(data: data, category: screenshot.category)
                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(AppTypography.body)
                                .foregroundColor(AppColors.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(AppSpacing.cardPadding)
            }
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.bgSurface.opacity(0.6))
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }

    private var screenshotImageURL: URL? {
        let path = screenshot.imagePath
        return Config.supabaseURL
            .appendingPathComponent("storage/v1/object/public/screenshots")
            .appendingPathComponent(path)
    }

    private var placeholder: some View {
        Rectangle()
            .fill(AppColors.bgSurfaceHover)
            .aspectRatio(3/2, contentMode: .fill)
    }

    private func extractSubtitle(data: [String: AnyCodable]?, category: String?) -> String {
        guard let data else { return "" }
        switch category {
        case "product":
            let retailer = data["retailer"]?.stringValue ?? ""
            let price = data["price"]?.doubleValue.map { String(format: "$%.2f", $0) } ?? ""
            return [retailer, price].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
        case "flight":
            let airline = data["airline"]?.stringValue ?? ""
            let route = [data["departure"]?.stringValue, data["arrival"]?.stringValue]
                .compactMap { $0 }.joined(separator: " -> ")
            return [airline, route].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ")
        case "article":
            return data["publication"]?.stringValue ?? data["author"]?.stringValue ?? ""
        default:
            return ""
        }
    }

    private func timeAgo(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
