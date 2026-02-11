import SwiftUI

struct DetailSheet: View {
    let screenshot: Screenshot
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    // Drag handle
                    HStack {
                        Spacer()
                        RoundedRectangle(cornerRadius: 3)
                            .fill(AppColors.textDisabled)
                            .frame(width: 40, height: 5)
                        Spacer()
                    }
                    .padding(.top, AppSpacing.sm)

                    // Screenshot image
                    if let url = screenshotImageURL {
                        AsyncImage(url: url) { phase in
                            if let image = phase.image {
                                image.resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius))
                            }
                        }
                    }

                    // AI Analysis
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("AI Analysis")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                            .textCase(.uppercase)

                        HStack {
                            if let category = screenshot.category {
                                CategoryBadge(category: category)
                            }
                            if let sourceApp = screenshot.sourceApp {
                                Text(sourceApp)
                                    .font(AppTypography.caption)
                                    .foregroundColor(AppColors.textSecondary)
                            }
                        }

                        Text(screenshot.title ?? "Unknown")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        if let summary = screenshot.summary {
                            Text(summary)
                                .font(AppTypography.body)
                                .foregroundColor(AppColors.textSecondary)
                        }

                        if let data = screenshot.extractedData, !data.isEmpty {
                            ExtractedDataView(data: data)
                        }
                    }
                    .padding(AppSpacing.cardPadding)
                    .modifier(GlassBackgroundModifier(cornerRadius: AppSpacing.cornerRadius))

                    // Suggested Actions
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("Suggested Actions")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                            .textCase(.uppercase)

                        ForEach(suggestedActions, id: \.label) { action in
                            ActionRow(icon: action.icon, label: action.label) {
                                handleAction(action)
                            }
                        }
                    }
                    .padding(AppSpacing.cardPadding)
                    .modifier(GlassBackgroundModifier(cornerRadius: AppSpacing.cornerRadius))

                    // Metadata footer
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text("Saved \(screenshot.createdAt.formatted())")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textDisabled)
                        if let source = screenshot.sourceApp {
                            Text("Source: \(source)")
                                .font(AppTypography.caption)
                                .foregroundColor(AppColors.textDisabled)
                        }
                    }
                    .padding(.top, AppSpacing.lg)
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }

    private var screenshotImageURL: URL? {
        Config.supabaseURL
            .appendingPathComponent("storage/v1/object/public/screenshots")
            .appendingPathComponent(screenshot.imagePath)
    }

    private struct SuggestedAction {
        let icon: String
        let label: String
        let type: String
    }

    private var suggestedActions: [SuggestedAction] {
        switch screenshot.category {
        case "product":
            return [
                SuggestedAction(icon: "\u{1F4B0}", label: "Track Price Drop", type: "price_watch"),
                SuggestedAction(icon: "\u{1F514}", label: "Notify Back in Stock", type: "restock"),
                SuggestedAction(icon: "\u{1F517}", label: "Open in Safari", type: "open_url"),
                SuggestedAction(icon: "\u{1F4E4}", label: "Share", type: "share"),
            ]
        case "flight", "travel":
            return [
                SuggestedAction(icon: "\u{1F4C5}", label: "Add to Calendar", type: "add_calendar"),
                SuggestedAction(icon: "\u{1F514}", label: "Set Reminder", type: "reminder"),
                SuggestedAction(icon: "\u{1F4F2}", label: "Forward to Contact", type: "share"),
            ]
        case "article":
            return [
                SuggestedAction(icon: "\u{1F4DD}", label: "Read Summary", type: "summary"),
                SuggestedAction(icon: "\u{1F517}", label: "Open Original", type: "open_url"),
                SuggestedAction(icon: "\u{1F4E4}", label: "Share", type: "share"),
            ]
        case "recipe":
            return [
                SuggestedAction(icon: "\u{1F6D2}", label: "Generate Shopping List", type: "shopping_list"),
                SuggestedAction(icon: "\u{1F4E4}", label: "Share", type: "share"),
            ]
        case "event":
            return [
                SuggestedAction(icon: "\u{1F4C5}", label: "Add to Calendar", type: "add_calendar"),
                SuggestedAction(icon: "\u{1F4CD}", label: "Get Directions", type: "directions"),
                SuggestedAction(icon: "\u{1F4E4}", label: "Share with Friends", type: "share"),
            ]
        default:
            return [
                SuggestedAction(icon: "\u{1F4E4}", label: "Share", type: "share"),
            ]
        }
    }

    private func handleAction(_ action: SuggestedAction) {
        switch action.type {
        case "price_watch", "restock":
            createAutomation(type: action.type)
        case "open_url":
            if let urlString = screenshot.sourceUrl, let url = URL(string: urlString) {
                UIApplication.shared.open(url)
            }
        case "share":
            break
        default:
            break
        }
    }

    private func createAutomation(type: String) {
        Task {
            do {
                let userId = try await SupabaseManager.shared.client.auth.session.user.id
                try await SupabaseManager.shared.client
                    .from("automations")
                    .insert([
                        "user_id": userId.uuidString,
                        "screenshot_id": screenshot.id.uuidString,
                        "type": type,
                        "status": "active",
                        "config": "{}",
                    ])
                    .execute()
            } catch {
                print("Error creating automation: \(error)")
            }
        }
    }
}
