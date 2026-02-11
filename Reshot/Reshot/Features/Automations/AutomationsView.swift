import SwiftUI

struct AutomationsView: View {
    @StateObject private var viewModel = AutomationsViewModel()
    @State private var selectedTab = 0

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Active / Triggered / History toggle
                    Picker("", selection: $selectedTab) {
                        Text("Active").tag(0)
                        Text("Triggered").tag(1)
                        Text("Paused").tag(2)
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
                    } else if filteredAutomations.isEmpty && !viewModel.isLoading {
                        Spacer()
                        VStack(spacing: AppSpacing.md) {
                            Image(systemName: emptyIconForTab)
                                .font(.system(size: 36))
                                .foregroundColor(AppColors.textTertiary)
                            Text(emptyTextForTab)
                                .font(AppTypography.body)
                                .foregroundColor(AppColors.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: AppSpacing.cardGap) {
                                ForEach(filteredAutomations) { automation in
                                    AutomationCard(automation: automation) {
                                        Task { await viewModel.toggleAutomation(automation) }
                                    }
                                    .padding(.horizontal, AppSpacing.lg)
                                }
                            }
                            .padding(.bottom, AppSpacing.xxl)
                        }
                    }
                }

                if viewModel.isLoading {
                    ProgressView()
                }
            }
            .navigationTitle("Automations")
            .refreshable {
                await viewModel.loadAutomations()
            }
        }
        .task {
            await viewModel.loadAutomations()
        }
    }

    private var filteredAutomations: [Automation] {
        switch selectedTab {
        case 0: return viewModel.automations.filter { $0.status == "active" }
        case 1: return viewModel.automations.filter { $0.status == "triggered" }
        case 2: return viewModel.automations.filter { $0.status == "paused" }
        default: return viewModel.automations
        }
    }

    private var emptyIconForTab: String {
        switch selectedTab {
        case 0: return "bolt.slash"
        case 1: return "bell.slash"
        case 2: return "pause.circle"
        default: return "tray"
        }
    }

    private var emptyTextForTab: String {
        switch selectedTab {
        case 0: return "No active automations"
        case 1: return "No triggered automations yet"
        case 2: return "No paused automations"
        default: return "Nothing here"
        }
    }
}

struct AutomationCard: View {
    let automation: Automation
    let onToggle: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(spacing: AppSpacing.md) {
                // Icon
                Text(iconForType(automation.type))
                    .font(.system(size: 28))
                    .frame(width: 44, height: 44)

                // Info
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text(descriptionText)
                        .font(AppTypography.cardTitle)
                        .foregroundColor(AppColors.textPrimary)
                        .lineLimit(2)

                    HStack(spacing: AppSpacing.xs) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 6, height: 6)
                        Text(statusLabel)
                            .font(AppTypography.caption)
                            .foregroundColor(statusColor)

                        if let lastChecked = automation.lastCheckedAt {
                            Text("· Checked \(timeAgo(lastChecked))")
                                .font(AppTypography.caption)
                                .foregroundColor(AppColors.textTertiary)
                        }
                    }
                }

                Spacer()

                // Toggle button
                if automation.status != "triggered" {
                    Button(action: onToggle) {
                        Image(systemName: automation.status == "active" ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(automation.status == "active" ? AppColors.warning : AppColors.success)
                    }
                }
            }

            // Trigger data banner for triggered automations
            if automation.status == "triggered", let triggerData = automation.triggerData {
                if let summary = triggerData["summary"]?.value as? String {
                    HStack(spacing: AppSpacing.sm) {
                        Image(systemName: "bell.badge.fill")
                            .foregroundColor(.orange)
                            .font(.system(size: 14))
                        Text(summary)
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(3)
                    }
                    .padding(AppSpacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.orange.opacity(0.1))
                    )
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
                    automation.status == "triggered"
                        ? Color.orange.opacity(0.3)
                        : (colorScheme == .dark ? AppColors.separator : .clear),
                    lineWidth: automation.status == "triggered" ? 1 : 0.5
                )
        )
    }

    private var descriptionText: String {
        // Try to get description from config
        if let config = automation.config,
           let desc = config["description"]?.value as? String {
            return desc
        }
        return labelForType(automation.type)
    }

    private var statusColor: Color {
        switch automation.status {
        case "active": return AppColors.success
        case "triggered": return .orange
        case "paused": return AppColors.textTertiary
        default: return AppColors.textTertiary
        }
    }

    private var statusLabel: String {
        switch automation.status {
        case "active": return "Active"
        case "triggered": return "Triggered!"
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
        case "expiry_alert": return "⏳"
        case "event": return "🎫"
        default: return "⚡"
        }
    }

    private func labelForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "Price Tracker"
        case "restock": return "Restock Alert"
        case "flight_status": return "Flight Tracker"
        case "add_calendar": return "Calendar Event"
        case "reminder": return "Reminder"
        case "expiry_alert": return "Expiry Alert"
        case "event": return "Event Tracker"
        default: return type.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    private func timeAgo(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
