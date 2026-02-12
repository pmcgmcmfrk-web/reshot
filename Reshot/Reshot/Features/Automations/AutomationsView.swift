import SwiftUI

struct AutomationsView: View {
    @StateObject private var viewModel = AutomationsViewModel()
    @Environment(\.isDemoMode) private var isDemoMode
    @State private var selectedTab = 0

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    Picker("", selection: $selectedTab) {
                        Text("Active").tag(0)
                        Text("History").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.vertical, AppSpacing.md)

                    if viewModel.automations.isEmpty && !viewModel.isLoading {
                        Spacer()
                        VStack(spacing: AppSpacing.lg) {
                            Image(systemName: "bolt.circle")
                                .font(.system(size: 48))
                                .foregroundColor(AppColors.textTertiary)
                            Text("No automations yet.\nTap an action on any screenshot to create one.")
                                .font(AppTypography.body)
                                .foregroundColor(AppColors.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: AppSpacing.cardGap) {
                                ForEach(filteredAutomations) { automation in
                                    AutomationCard(automation: automation, isDemoMode: isDemoMode) {
                                        Task { await viewModel.toggleAutomation(automation) }
                                    }
                                    .padding(.horizontal, AppSpacing.lg)
                                }
                            }
                            .padding(.bottom, AppSpacing.xxl)
                        }
                    }
                }
            }
            .navigationTitle("Automations")
        }
        .task {
            viewModel.isDemoMode = isDemoMode
            await viewModel.loadAutomations()
        }
    }

    private var filteredAutomations: [Automation] {
        if selectedTab == 0 {
            return viewModel.automations.filter { $0.status == "active" }
        } else {
            return viewModel.automations.filter { $0.status == "triggered" || $0.status == "completed" || $0.status == "paused" }
        }
    }
}

struct AutomationCard: View {
    let automation: Automation
    var isDemoMode: Bool = false
    let onToggle: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                // Icon
                Text(iconForType(automation.type))
                    .font(.system(size: 28))
                    .frame(width: 44, height: 44)

                // Info
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    // Product/screenshot name
                    if let name = automation.config?["product_name"]?.stringValue {
                        Text(name)
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(1)
                    } else if isDemoMode {
                        Text(DemoDataProvider.shared.screenshotTitle(for: automation.screenshotId))
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(1)
                    }
                    
                    // Retailer/context
                    if let retailer = automation.config?["retailer"]?.stringValue {
                        Text(retailer)
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                    } else if let destination = automation.config?["destination"]?.stringValue {
                        Text("→ \(destination)")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                    }
                }

                Spacer()

                // Toggle
                if automation.status != "completed" {
                    Button {
                        let impact = UIImpactFeedbackGenerator(style: .medium)
                        impact.impactOccurred()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            onToggle()
                        }
                    } label: {
                        Image(systemName: automation.status == "active" ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(automation.status == "active" ? AppColors.warning : AppColors.success)
                            .contentTransition(.symbolEffect(.replace))
                    }
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(AppColors.success)
                }
            }
            
            // Automation type & details
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: systemIconForType(automation.type))
                        .font(.system(size: 12))
                        .foregroundColor(AppColors.accentPrimary)
                    Text(labelForType(automation.type))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppColors.accentPrimary)
                }
                
                // Price/config details
                if let price = automation.config?["current_price"]?.stringValue {
                    HStack(spacing: 4) {
                        Text("Current: \(price)")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                        Text("·")
                            .foregroundColor(AppColors.textTertiary)
                        Text("Target: \(automation.config?["target"]?.stringValue ?? "Any drop")")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                    }
                }
                
                if let date = automation.config?["date"]?.stringValue,
                   (automation.type == "reminder" || automation.type == "flight_status") {
                    Text(date)
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                }
                
                // Trigger data (for triggered automations)
                if automation.status == "triggered", let triggerData = automation.triggerData {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(AppColors.success)
                        if let drop = triggerData["drop_amount"]?.stringValue,
                           let newPrice = triggerData["new_price"]?.stringValue {
                            Text("Price dropped \(drop) → \(newPrice)")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(AppColors.success)
                        }
                    }
                }
                
                // Status row
                HStack(spacing: AppSpacing.xs) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                    Text(statusLabel)
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)

                    if let lastChecked = automation.lastCheckedAt {
                        Text("· Checked \(timeAgo(lastChecked))")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textTertiary)
                    }
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.cardBackground)
        )
        .shadow(
            color: colorScheme == .dark ? .clear : .black.opacity(0.06),
            radius: 6, y: 2
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .stroke(
                    colorScheme == .dark ? AppColors.separator : .clear,
                    lineWidth: 0.5
                )
        )
    }
    
    private var statusColor: Color {
        switch automation.status {
        case "active": return AppColors.success
        case "triggered": return AppColors.success
        case "completed": return AppColors.accentPrimary
        case "paused": return AppColors.warning
        default: return AppColors.textTertiary
        }
    }

    private var statusLabel: String {
        let frequency = automation.config?["check_frequency"]?.stringValue ?? "daily"
        switch automation.status {
        case "active": return "Active · Checking \(frequency)"
        case "triggered": return "Triggered!"
        case "completed": return "Completed"
        case "paused": return "Paused"
        default: return automation.status.capitalized
        }
    }

    private func iconForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "💰"
        case "restock": return "🔔"
        case "flight_status": return "✈️"
        case "add_calendar": return "📅"
        case "reminder": return "⏰"
        case "save_note": return "📝"
        default: return "⚡"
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

    private func labelForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "Price Drop Alert"
        case "restock": return "Restock Alert"
        case "flight_status": return "Flight Status"
        case "add_calendar": return "Calendar Event"
        case "reminder": return "Flight Reminder"
        case "save_note": return "Saved to Notes"
        default: return type.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    private func timeAgo(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
