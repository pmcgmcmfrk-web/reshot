import SwiftUI

struct ScreenshotCard: View {
    let screenshot: Screenshot
    var onTap: () -> Void = {}
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                // Thumbnail — image-first, natural aspect ratio, max 280pt
                if screenshot.status == "processing" {
                    processingImage
                } else {
                    StorageImage(path: screenshot.imagePath) {
                        placeholder
                    }
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 280)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: AppSpacing.smallCornerRadius,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: AppSpacing.smallCornerRadius
                        )
                    )
                }

                // Info section
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    // Category badge + timestamp
                    HStack {
                        if let category = screenshot.category {
                            CategoryBadge(category: category)
                        }
                        Spacer()
                        Text(timeAgo(screenshot.createdAt))
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textTertiary)
                    }

                    // Title
                    if screenshot.status == "processing" {
                        Text("Analyzing...")
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textSecondary)
                    } else {
                        Text(screenshot.title ?? "Screenshot")
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(2)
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
                .fill(AppColors.cardBackground)
        )
        .shadow(
            color: colorScheme == .dark ? .clear : .black.opacity(0.08),
            radius: 8, y: 2
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .stroke(
                    colorScheme == .dark ? AppColors.separator : .clear,
                    lineWidth: 0.5
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadius))
    }

    // MARK: - Processing State

    private var processingImage: some View {
        ZStack {
            StorageImage(path: screenshot.imagePath) {
                placeholder
            }
            .aspectRatio(contentMode: .fit)
            .frame(maxHeight: 280)
            .frame(maxWidth: .infinity)
            .blur(radius: 6)

            ShimmerView()
                .opacity(0.6)
        }
        .clipped()
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: AppSpacing.smallCornerRadius,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: AppSpacing.smallCornerRadius
            )
        )
    }

    // MARK: - Placeholder

    private var placeholder: some View {
        Rectangle()
            .fill(AppColors.backgroundSecondary)
            .aspectRatio(3/4, contentMode: .fit)
    }

    // MARK: - Helpers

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
                .compactMap { $0 }.joined(separator: " \u{2192} ")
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
