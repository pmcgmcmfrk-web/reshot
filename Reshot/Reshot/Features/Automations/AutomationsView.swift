import SwiftUI

struct AutomationsView: View {
    @StateObject private var viewModel = AutomationsViewModel()
    @State private var selectedTab = 0

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Active / History toggle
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
            }
            .navigationTitle("Automations")
        }
        .task {
            await viewModel.loadAutomations()
        }
    }

    private var filteredAutomations: [Automation] {
        if selectedTab == 0 {
            return viewModel.automations.filter { $0.status == "active" }
        } else {
            return viewModel.automations.filter { $0.status != "active" }
        }
    }
}

struct AutomationCard: View {
    let automation: Automation
    let onToggle: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            // Icon
            Text(iconForType(automation.type))
                .font(.system(size: 28))
                .frame(width: 44, height: 44)

            // Info
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(labelForType(automation.type))
                    .font(AppTypography.cardTitle)
                    .foregroundColor(AppColors.textPrimary)

                HStack(spacing: AppSpacing.xs) {
                    Circle()
                        .fill(automation.status == "active" ? AppColors.success : AppColors.textTertiary)
                        .frame(width: 6, height: 6)
                    Text(automation.status.capitalized)
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)

                    if let lastChecked = automation.lastCheckedAt {
                        Text("\u{00B7} Checked \(timeAgo(lastChecked))")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textTertiary)
                    }
                }
            }

            Spacer()

            // Toggle
            Button(action: onToggle) {
                Image(systemName: automation.status == "active" ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 24))
                    .foregroundColor(automation.status == "active" ? AppColors.warning : AppColors.success)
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

    private func iconForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "\u{1F4B0}"
        case "restock": return "\u{1F514}"
        case "flight_status": return "\u{2708}\u{FE0F}"
        case "add_calendar": return "\u{1F4C5}"
        case "reminder": return "\u{23F0}"
        default: return "\u{26A1}"
        }
    }

    private func labelForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "Price Tracker"
        case "restock": return "Restock Alert"
        case "flight_status": return "Flight Tracker"
        case "add_calendar": return "Calendar Event"
        case "reminder": return "Reminder"
        default: return type.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    private func timeAgo(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
