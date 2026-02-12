import SwiftUI

struct ScreenshotCard: View {
    let screenshot: Screenshot
    var onTap: () -> Void = {}
    @Environment(\.colorScheme) private var colorScheme

    private var isDemoImage: Bool {
        screenshot.imagePath.hasPrefix("demo://")
    }

    var body: some View {
        Button {
            let impact = UIImpactFeedbackGenerator(style: .light)
            impact.impactOccurred()
            onTap()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Thumbnail
                if screenshot.status != "done" {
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
                    .aspectRatio(3.0/4.0, contentMode: .fill)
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
                        Text(timeAgo(screenshot.createdAt ?? Date()))
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textTertiary)
                    }

                    // Title
                    if screenshot.status != "done" {
                        Text("Analyzing...")
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textPrimary.opacity(0.6))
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
            // Dark base
            LinearGradient(
                colors: [Color(hex: "1A1A2E"), Color(hex: "16213E")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Animated skeleton lines
            VStack(alignment: .leading, spacing: 10) {
                SkeletonLine(widthFraction: 0.6)
                SkeletonLine(widthFraction: 0.85)
                SkeletonLine(widthFraction: 0.45)
            }
            .padding(AppSpacing.lg)

            // Scanning indicator
            VStack(spacing: 6) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 28, weight: .ultraLight))
                    .foregroundColor(.white.opacity(0.4))
                Text("Analyzing")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.35))
            }
        }
        .aspectRatio(3.0/4.0, contentMode: .fit)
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

    // MARK: - Placeholder

    private var placeholder: some View {
        Rectangle()
            .fill(AppColors.backgroundSecondary)
            .aspectRatio(3.0/4.0, contentMode: .fit)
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
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "Just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Skeleton Line (for processing card)

private struct SkeletonLine: View {
    let widthFraction: CGFloat
    @State private var shimmer = false

    var body: some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 4)
                .fill(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.06),
                            .white.opacity(0.12),
                            .white.opacity(0.06)
                        ],
                        startPoint: .init(x: shimmer ? 1 : -1, y: 0.5),
                        endPoint: .init(x: shimmer ? 2 : 0, y: 0.5)
                    )
                )
                .frame(width: geo.size.width * widthFraction, height: 10)
        }
        .frame(height: 10)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: false)) {
                shimmer = true
            }
        }
    }
}
