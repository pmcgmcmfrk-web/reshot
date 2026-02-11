import SwiftUI

struct ScreenshotCard: View {
    let screenshot: Screenshot
    var onTap: () -> Void = {}
    @Environment(\.colorScheme) private var colorScheme

    private var isDemoImage: Bool {
        screenshot.imagePath.hasPrefix("demo://")
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                // Thumbnail
                if screenshot.status == "processing" {
                    processingImage
                } else if isDemoImage {
                    DemoThumbnail(path: screenshot.imagePath)
                        .clipShape(
                            UnevenRoundedRectangle(
                                topLeadingRadius: AppSpacing.smallCornerRadius,
                                bottomLeadingRadius: 0,
                                bottomTrailingRadius: 0,
                                topTrailingRadius: AppSpacing.smallCornerRadius
                            )
                        )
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
            if isDemoImage {
                DemoThumbnail(path: screenshot.imagePath)
                    .blur(radius: 6)
            } else {
                StorageImage(path: screenshot.imagePath) {
                    placeholder
                }
                .aspectRatio(contentMode: .fit)
                .frame(maxHeight: 280)
                .frame(maxWidth: .infinity)
                .blur(radius: 6)
            }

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
            let price = data["price"]?.stringValue ?? ""
            return [retailer, price].filter { !$0.isEmpty }.joined(separator: " · ")
        case "flight":
            let airline = data["airline"]?.stringValue ?? ""
            let route = [data["departure"]?.stringValue, data["arrival"]?.stringValue]
                .compactMap { $0 }
                .map { $0.components(separatedBy: " (").first ?? $0 }
                .joined(separator: " → ")
            return [airline, route].filter { !$0.isEmpty }.joined(separator: " · ")
        case "article":
            return data["publication"]?.stringValue ?? data["author"]?.stringValue ?? ""
        case "recipe":
            let cuisine = data["cuisine"]?.stringValue ?? ""
            let time = data["cook_time"]?.stringValue ?? ""
            return [cuisine, time].filter { !$0.isEmpty }.joined(separator: " · ")
        case "event":
            let venue = data["venue"]?.stringValue ?? ""
            let date = data["date"]?.stringValue ?? ""
            return [venue, date].filter { !$0.isEmpty }.joined(separator: " · ")
        case "receipt", "finance":
            let store = data["store"]?.stringValue ?? ""
            let total = data["total"]?.stringValue ?? ""
            return [store, total].filter { !$0.isEmpty }.joined(separator: " · ")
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
