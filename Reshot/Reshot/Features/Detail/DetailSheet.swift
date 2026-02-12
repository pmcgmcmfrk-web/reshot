import SwiftUI

struct DetailSheet: View {
    let screenshot: Screenshot
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var showWhatsAppToast = false

    private var isDemoImage: Bool {
        screenshot.imagePath.hasPrefix("demo://")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                // Drag handle
                HStack {
                    Spacer()
                    RoundedRectangle(cornerRadius: 3)
                        .fill(AppColors.textTertiary)
                        .frame(width: 40, height: 5)
                    Spacer()
                }
                .padding(.top, AppSpacing.sm)

                // Screenshot image
                if isDemoImage {
                    DemoThumbnail(path: screenshot.imagePath)
                        .frame(height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius))
                } else {
                    StorageImage(path: screenshot.imagePath) {
                        Rectangle()
                            .fill(AppColors.backgroundSecondary)
                            .aspectRatio(9.0/16.0, contentMode: ContentMode.fit)
                    }
                    .aspectRatio(contentMode: ContentMode.fit)
                    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius))
                }

                // AI Analysis section
                VStack(alignment: .leading, spacing: AppSpacing.md) {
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
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)

                    if let summary = screenshot.summary {
                        Text(summary)
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                    }

                    // Extracted data
                    if let data = screenshot.extractedData, !data.isEmpty {
                        ExtractedDataView(data: data)
                    }
                }
                .padding(AppSpacing.cardPadding)
                .background(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .fill(AppColors.backgroundSecondary)
                )

                // Contact match for flight (demo feature)
                if screenshot.category == "flight",
                   let passenger = screenshot.extractedData?["passenger"]?.stringValue {
                    ContactMatchView(name: passenger) {
                        showWhatsAppToast = true
                    }
                }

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
                .background(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .fill(AppColors.backgroundSecondary)
                )

                // Metadata footer
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text("Saved \((screenshot.createdAt ?? Date()).formatted())")
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textTertiary)
                    if let source = screenshot.sourceApp {
                        Text("Source: \(source)")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textTertiary)
                    }
                }
                .padding(.top, AppSpacing.lg)
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.bottom, AppSpacing.xxl)
        }
        .background(AppColors.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        .overlay(alignment: .bottom) {
            if showWhatsAppToast {
                ToastView(message: "✅ Flight details sent to Sarah Mitchell")
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            withAnimation { showWhatsAppToast = false }
                        }
                    }
            }
        }
        .animation(.spring(response: 0.3), value: showWhatsAppToast)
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
                SuggestedAction(icon: "📉", label: "Track Price Drop", type: "price_watch"),
                SuggestedAction(icon: "🔔", label: "Notify Back in Stock", type: "restock"),
                SuggestedAction(icon: "🔗", label: "Open in Safari", type: "open_url"),
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        case "flight", "travel":
            return [
                SuggestedAction(icon: "📅", label: "Add to Calendar", type: "add_calendar"),
                SuggestedAction(icon: "🔔", label: "Set Departure Reminder", type: "reminder"),
                SuggestedAction(icon: "📲", label: "Forward to Contact", type: "share"),
                SuggestedAction(icon: "🛫", label: "Check Flight Status", type: "flight_status"),
            ]
        case "article":
            return [
                SuggestedAction(icon: "📝", label: "Read Summary", type: "summary"),
                SuggestedAction(icon: "💡", label: "Key Points", type: "key_points"),
                SuggestedAction(icon: "🔗", label: "Open Original", type: "open_url"),
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        case "recipe":
            return [
                SuggestedAction(icon: "🛒", label: "Generate Shopping List", type: "shopping_list"),
                SuggestedAction(icon: "👥", label: "Scale Servings", type: "scale"),
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        case "event":
            return [
                SuggestedAction(icon: "📅", label: "Add to Calendar", type: "add_calendar"),
                SuggestedAction(icon: "📍", label: "Get Directions", type: "directions"),
                SuggestedAction(icon: "📤", label: "Share with Friends", type: "share"),
            ]
        case "receipt", "finance":
            return [
                SuggestedAction(icon: "📊", label: "Add to Expenses", type: "expense"),
                SuggestedAction(icon: "🔔", label: "Return Deadline Reminder", type: "reminder"),
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        default:
            return [
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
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

// MARK: - Contact Match View

struct ContactMatchView: View {
    let name: String
    let onSend: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                // Avatar
                ZStack {
                    Circle()
                        .fill(AppColors.accentPrimary.opacity(0.15))
                        .frame(width: 40, height: 40)
                    Text(String(name.prefix(1)))
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(AppColors.accentPrimary)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Passenger: \(name)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppColors.textPrimary)
                    HStack(spacing: 4) {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.success)
                        Text("Found in your contacts")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.success)
                    }
                }
            }
            
            Button(action: onSend) {
                HStack(spacing: 8) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 14))
                    Text("Send to \(name.components(separatedBy: " ").first ?? name) via WhatsApp")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(hex: "25D366")) // WhatsApp green
                )
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.success.opacity(colorScheme == .dark ? 0.08 : 0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .stroke(AppColors.success.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - Toast View

struct ToastView: View {
    let message: String
    
    var body: some View {
        Text(message)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.85))
            )
            .padding(.bottom, 32)
    }
}
