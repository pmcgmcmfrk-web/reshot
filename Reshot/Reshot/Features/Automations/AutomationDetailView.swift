import SwiftUI

struct AutomationDetailView: View {
    @StateObject var viewModel: AutomationDetailViewModel
    @State private var editedConfig: [String: AnyCodable]
    @State private var hasUnsavedChanges = false
    @State private var showDeleteConfirmation = false
    @State private var showSaveError = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    init(automation: Automation) {
        _viewModel = StateObject(wrappedValue: AutomationDetailViewModel(automation: automation))
        _editedConfig = State(initialValue: automation.config ?? [:])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                // Header
                headerSection

                // Type Badge
                typeBadge

                // Configuration
                configurationSection

                // Screenshot Preview
                screenshotPreviewSection

                // Status
                statusSection

                // Action Buttons
                actionButtons
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.bottom, AppSpacing.xxl)
        }
        .background(AppColors.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Automation Details")
                    .font(AppTypography.cardTitle)
                    .foregroundColor(AppColors.textPrimary)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Toggle(isOn: Binding(
                    get: { viewModel.automation.status == "active" },
                    set: { _ in Task { await viewModel.toggleStatus() } }
                )) {
                    EmptyView()
                }
                .tint(AppColors.accentPrimary)
            }
        }
        .alert("Delete Automation?", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task {
                    if await viewModel.deleteAutomation() {
                        dismiss()
                    }
                }
            }
        } message: {
            Text("This action cannot be undone.")
        }
        .alert("Save Failed", isPresented: $showSaveError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(viewModel.errorMessage ?? "Failed to save changes")
        }
        .onChange(of: editedConfig) { _, _ in
            hasUnsavedChanges = editedConfig != viewModel.automation.config
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        HStack(spacing: AppSpacing.md) {
            // Thumbnail
            thumbnailView
                .frame(width: 80, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 16))

            VStack(alignment: .leading, spacing: 6) {
                Text(productName)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(2)

                if let retailer = viewModel.automation.config?["retailer"]?.stringValue,
                   retailer != "Unknown" {
                    Text(retailer)
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(AppColors.backgroundSecondary)
                        )
                }

                HStack(spacing: 4) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(viewModel.automation.status == "active" ? "Active" : "Paused")
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let imagePath = viewModel.automation.config?["image_path"]?.stringValue,
           !imagePath.isEmpty {
            StorageImage(path: imagePath, contentMode: .fill) {
                thumbnailPlaceholder
            }
            .aspectRatio(contentMode: .fill)
        } else {
            thumbnailPlaceholder
        }
    }

    private var thumbnailPlaceholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        colors: gradientForType(viewModel.automation.type),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: systemIconForType(viewModel.automation.type))
                .font(.system(size: 32, weight: .medium))
                .foregroundColor(.white.opacity(0.9))
        }
    }

    // MARK: - Type Badge

    private var typeBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: systemIconForType(viewModel.automation.type))
                .font(.system(size: 11, weight: .semibold))
            Text(labelForType(viewModel.automation.type))
                .font(AppTypography.caption.weight(.semibold))
        }
        .foregroundColor(colorForType(viewModel.automation.type))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(colorForType(viewModel.automation.type).opacity(
                    colorScheme == .dark ? 0.15 : 0.08
                ))
        )
    }

    // MARK: - Configuration Section

    private var configurationSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("Configuration")
                .font(AppTypography.subheadline.weight(.semibold))
                .foregroundColor(AppColors.textSecondary)
                .textCase(.uppercase)

            configurationEditor
        }
        .padding(AppSpacing.cardPadding)
        .glassBackground()
    }

    @ViewBuilder
    private var configurationEditor: some View {
        switch viewModel.automation.type {
        case "price_watch":
            PriceWatchConfigView(config: $editedConfig)
        case "restock":
            RestockConfigView(config: $editedConfig)
        case "flight_status":
            FlightStatusConfigView(config: $editedConfig)
        default:
            Text("No configuration available for this automation type.")
                .font(AppTypography.body)
                .foregroundColor(AppColors.textSecondary)
        }
    }

    // MARK: - Screenshot Preview Section

    private var screenshotPreviewSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Screenshot")
                .font(AppTypography.subheadline.weight(.semibold))
                .foregroundColor(AppColors.textSecondary)
                .textCase(.uppercase)

            HStack {
                if let imagePath = viewModel.automation.config?["image_path"]?.stringValue {
                    StorageImage(path: imagePath, contentMode: .fill) {
                        Rectangle()
                            .fill(AppColors.backgroundSecondary)
                    }
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                Text("View Original Screenshot")
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textPrimary)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColors.textTertiary)
            }
        }
        .padding(AppSpacing.cardPadding)
        .glassBackground()
    }

    // MARK: - Status Section

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Status")
                .font(AppTypography.subheadline.weight(.semibold))
                .foregroundColor(AppColors.textSecondary)
                .textCase(.uppercase)

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                if let lastChecked = viewModel.automation.lastCheckedAt {
                    HStack {
                        Text("Last checked:")
                            .foregroundColor(AppColors.textSecondary)
                        Text(timeAgo(lastChecked))
                            .foregroundColor(AppColors.textPrimary)
                    }
                    .font(AppTypography.body)
                }

                HStack {
                    Text("Monitoring:")
                        .foregroundColor(AppColors.textSecondary)
                    Text(formatFrequency(editedConfig["check_frequency"]?.stringValue))
                        .foregroundColor(AppColors.textPrimary)
                }
                .font(AppTypography.body)

                if viewModel.automation.status == "triggered",
                   let triggerData = viewModel.automation.triggerData {
                    Divider()
                        .background(AppColors.separator)
                        .padding(.vertical, AppSpacing.xs)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(AppColors.success)
                            Text("Triggered")
                                .font(AppTypography.body.weight(.semibold))
                                .foregroundColor(AppColors.success)
                        }

                        if let summary = triggerData["summary"]?.stringValue {
                            Text(summary)
                                .font(AppTypography.body)
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .glassBackground()
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.md) {
            // Save Button
            Button(action: {
                Task {
                    if await viewModel.updateAutomation(config: editedConfig) {
                        hasUnsavedChanges = false
                    } else {
                        showSaveError = true
                    }
                }
            }) {
                HStack {
                    if viewModel.isLoading {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Save Changes")
                            .font(AppTypography.body.weight(.semibold))
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(hasUnsavedChanges ? AppColors.accentPrimary : AppColors.textTertiary)
                )
            }
            .disabled(!hasUnsavedChanges || viewModel.isLoading)

            // Delete Button
            Button(action: {
                showDeleteConfirmation = true
            }) {
                Text("Delete Automation")
                    .font(AppTypography.body.weight(.semibold))
                    .foregroundColor(.red)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.red.opacity(0.1))
                    )
            }
            .disabled(viewModel.isLoading)
        }
    }

    // MARK: - Computed Properties

    private var productName: String {
        viewModel.automation.config?["product_name"]?.stringValue ?? "Automation"
    }

    private var statusColor: Color {
        viewModel.automation.status == "active" ? AppColors.success : AppColors.textTertiary
    }

    // MARK: - Helper Functions (reused from AutomationCard)

    private func labelForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "Price Alert"
        case "restock": return "Restock Alert"
        case "flight_status": return "Flight Tracker"
        case "add_calendar": return "Calendar"
        case "reminder": return "Reminder"
        case "save_note": return "Saved Note"
        default: return type.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    private func systemIconForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "chart.line.downtrend.xyaxis"
        case "restock": return "bell.badge"
        case "flight_status": return "airplane"
        case "reminder": return "clock"
        case "save_note": return "note.text"
        default: return "bolt"
        }
    }

    private func colorForType(_ type: String) -> Color {
        switch type {
        case "price_watch": return Color(hex: "7C5CFC")
        case "restock": return Color(hex: "06B6D4")
        case "flight_status": return Color(hex: "F59E0B")
        case "reminder": return Color(hex: "F97316")
        default: return AppColors.accentPrimary
        }
    }

    private func gradientForType(_ type: String) -> [Color] {
        switch type {
        case "price_watch": return [Color(hex: "7C5CFC"), Color(hex: "5B3CC4")]
        case "restock": return [Color(hex: "06B6D4"), Color(hex: "0891B2")]
        case "flight_status": return [Color(hex: "F59E0B"), Color(hex: "D97706")]
        case "reminder": return [Color(hex: "F97316"), Color(hex: "EA580C")]
        default: return [Color(hex: "6B7280"), Color(hex: "4B5563")]
        }
    }

    private func formatFrequency(_ freq: String?) -> String {
        switch freq {
        case "hourly": return "hourly"
        case "every_6h": return "every 6 hours"
        case "daily": return "daily"
        case "weekly": return "weekly"
        default: return freq ?? "periodically"
        }
    }

    private func timeAgo(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "just now" }
        if interval < 3600 {
            let mins = Int(interval / 60)
            return "\(mins)m ago"
        }
        if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)h ago"
        }
        let days = Int(interval / 86400)
        return "\(days)d ago"
    }
}
