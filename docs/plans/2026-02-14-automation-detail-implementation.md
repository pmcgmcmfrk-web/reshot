# Automation Detail & Configuration Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement automation detail screens with configuration editing, duplicate prevention, and hybrid navigation (push from list, sheet from modal).

**Architecture:** Single reusable `AutomationDetailView` with type-specific configuration editors, wrapped in `AutomationDetailSheet` for modal presentation. `AutomationDetailViewModel` handles all business logic and Supabase operations. Duplicate detection added to `AutomationsViewModel`.

**Tech Stack:** SwiftUI, Supabase Swift SDK, async/await

---

## Task 1: Add Duplicate Detection to AutomationsViewModel

**Files:**
- Modify: `Reshot/Reshot/Features/Automations/AutomationsViewModel.swift:164`

**Step 1: Add checkForDuplicate method**

Add this method after the `dismissAutomation` method (around line 99):

```swift
func checkForDuplicate(type: String, screenshotId: UUID) -> Automation? {
    return automations.first { automation in
        automation.type == type
        && automation.screenshotId == screenshotId
        && automation.status != "completed"
    }
}
```

**Step 2: Verify code compiles**

Build the project: Cmd+B in Xcode
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Reshot/Reshot/Features/Automations/AutomationsViewModel.swift
git commit -m "feat: add duplicate automation detection

- Add checkForDuplicate method to AutomationsViewModel
- Check for same type + screenshot + not completed status

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 2: Create AutomationDetailViewModel

**Files:**
- Create: `Reshot/Reshot/Features/Automations/AutomationDetailViewModel.swift`

**Step 1: Create the ViewModel file**

Create new file with complete implementation:

```swift
import Foundation
import Supabase

@MainActor
final class AutomationDetailViewModel: ObservableObject {
    @Published var automation: Automation
    @Published var isLoading = false
    @Published var errorMessage: String?

    init(automation: Automation) {
        self.automation = automation
    }

    func updateAutomation(config: [String: AnyCodable]) async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            try await SupabaseManager.shared.client
                .from("automations")
                .update(["config": config])
                .eq("id", value: automation.id)
                .execute()

            // Update local state
            automation.config = config
            isLoading = false
            return true
        } catch {
            errorMessage = "Failed to save changes: \(error.localizedDescription)"
            isLoading = false
            return false
        }
    }

    func toggleStatus() async {
        let newStatus = automation.status == "active" ? "paused" : "active"
        isLoading = true

        do {
            try await SupabaseManager.shared.client
                .from("automations")
                .update(["status": newStatus])
                .eq("id", value: automation.id)
                .execute()

            automation.status = newStatus
        } catch {
            errorMessage = "Failed to update status: \(error.localizedDescription)"
        }
        isLoading = false
    }

    func deleteAutomation() async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            try await SupabaseManager.shared.client
                .from("automations")
                .delete()
                .eq("id", value: automation.id)
                .execute()

            isLoading = false
            return true
        } catch {
            errorMessage = "Failed to delete automation: \(error.localizedDescription)"
            isLoading = false
            return false
        }
    }
}
```

**Step 2: Add file to Xcode project**

1. In Xcode, right-click on `Features/Automations` folder
2. Choose "Add Files to Reshot..."
3. Select `AutomationDetailViewModel.swift`
4. Ensure target is checked

**Step 3: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Reshot/Reshot/Features/Automations/AutomationDetailViewModel.swift
git commit -m "feat: create AutomationDetailViewModel

- Add view model for automation detail screens
- Implement updateAutomation, toggleStatus, deleteAutomation
- Handle loading states and errors

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 3: Create Configuration Editor - Price Watch

**Files:**
- Create: `Reshot/Reshot/Features/Automations/ConfigurationEditors/PriceWatchConfigView.swift`

**Step 1: Create ConfigurationEditors directory**

```bash
mkdir -p Reshot/Reshot/Features/Automations/ConfigurationEditors
```

**Step 2: Create PriceWatchConfigView**

```swift
import SwiftUI

struct PriceWatchConfigView: View {
    @Binding var config: [String: AnyCodable]
    @State private var targetType: String
    @State private var targetAmount: String = ""
    @State private var frequency: String
    @State private var notificationsEnabled: Bool

    init(config: Binding<[String: AnyCodable]>) {
        self._config = config

        // Initialize from config
        let target = config.wrappedValue["target"]?.stringValue ?? "any_drop"
        _targetType = State(initialValue: target.hasPrefix("$") || target.hasSuffix("%") ? "custom" : target)
        _frequency = State(initialValue: config.wrappedValue["check_frequency"]?.stringValue ?? "daily")
        _notificationsEnabled = State(initialValue: config.wrappedValue["notifications"]?.boolValue ?? true)

        // Extract amount if custom target
        if target.hasPrefix("$") {
            _targetAmount = State(initialValue: String(target.dropFirst()))
        } else if target.hasSuffix("%") {
            _targetAmount = State(initialValue: String(target.dropLast()))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            // Target Price Section
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("Target Price")
                    .font(AppTypography.subheadline.weight(.semibold))
                    .foregroundColor(AppColors.textPrimary)

                VStack(spacing: AppSpacing.xs) {
                    targetOption(type: "any_drop", label: "Any price drop")
                    targetOption(type: "below", label: "Below", hasTextField: true, prefix: "$")
                    targetOption(type: "drop_by", label: "Drop by", hasTextField: true, suffix: "%")
                }
            }

            Divider()
                .background(AppColors.separator)

            // Check Frequency
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("Check Frequency")
                    .font(AppTypography.subheadline.weight(.semibold))
                    .foregroundColor(AppColors.textPrimary)

                Picker("Frequency", selection: $frequency) {
                    Text("Hourly").tag("hourly")
                    Text("Every 6 hours").tag("every_6h")
                    Text("Daily").tag("daily")
                    Text("Weekly").tag("weekly")
                }
                .pickerStyle(.segmented)
            }

            Divider()
                .background(AppColors.separator)

            // Notifications
            Toggle(isOn: $notificationsEnabled) {
                Text("Notifications")
                    .font(AppTypography.subheadline.weight(.semibold))
                    .foregroundColor(AppColors.textPrimary)
            }
            .tint(AppColors.accentPrimary)
        }
        .onChange(of: targetType) { _, _ in updateConfig() }
        .onChange(of: targetAmount) { _, _ in updateConfig() }
        .onChange(of: frequency) { _, _ in updateConfig() }
        .onChange(of: notificationsEnabled) { _, _ in updateConfig() }
    }

    private func targetOption(type: String, label: String, hasTextField: Bool = false, prefix: String = "", suffix: String = "") -> some View {
        HStack(spacing: AppSpacing.sm) {
            Button(action: { targetType = type }) {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: targetType == type ? "largecircle.fill.circle" : "circle")
                        .font(.system(size: 20))
                        .foregroundColor(targetType == type ? AppColors.accentPrimary : AppColors.textTertiary)

                    Text(label)
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textPrimary)
                }
            }
            .buttonStyle(.plain)

            if hasTextField && targetType == type {
                HStack(spacing: 2) {
                    if !prefix.isEmpty {
                        Text(prefix)
                            .foregroundColor(AppColors.textSecondary)
                    }
                    TextField("Amount", text: $targetAmount)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                    if !suffix.isEmpty {
                        Text(suffix)
                            .foregroundColor(AppColors.textSecondary)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, AppSpacing.xs)
    }

    private func updateConfig() {
        // Update target
        var target: String
        switch targetType {
        case "any_drop":
            target = "any_drop"
        case "below":
            target = targetAmount.isEmpty ? "any_drop" : "$\(targetAmount)"
        case "drop_by":
            target = targetAmount.isEmpty ? "any_drop" : "\(targetAmount)%"
        default:
            target = "any_drop"
        }
        config["target"] = .string(target)

        // Update frequency
        config["check_frequency"] = .string(frequency)

        // Update notifications
        config["notifications"] = .bool(notificationsEnabled)
    }
}
```

**Step 3: Add to Xcode project**

Add file to Xcode project in ConfigurationEditors group

**Step 4: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 5: Commit**

```bash
git add Reshot/Reshot/Features/Automations/ConfigurationEditors/PriceWatchConfigView.swift
git commit -m "feat: create PriceWatchConfigView component

- Add configuration editor for price watch automations
- Support target types: any drop, below $X, drop by X%
- Add frequency picker and notification toggle

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 4: Create Configuration Editor - Restock

**Files:**
- Create: `Reshot/Reshot/Features/Automations/ConfigurationEditors/RestockConfigView.swift`

**Step 1: Create RestockConfigView**

```swift
import SwiftUI

struct RestockConfigView: View {
    @Binding var config: [String: AnyCodable]
    @State private var frequency: String
    @State private var notificationsEnabled: Bool

    init(config: Binding<[String: AnyCodable]>) {
        self._config = config
        _frequency = State(initialValue: config.wrappedValue["check_frequency"]?.stringValue ?? "daily")
        _notificationsEnabled = State(initialValue: config.wrappedValue["notifications"]?.boolValue ?? true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            // Check Frequency
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("Check Frequency")
                    .font(AppTypography.subheadline.weight(.semibold))
                    .foregroundColor(AppColors.textPrimary)

                Picker("Frequency", selection: $frequency) {
                    Text("Every 6 hours").tag("every_6h")
                    Text("Daily").tag("daily")
                    Text("Weekly").tag("weekly")
                }
                .pickerStyle(.segmented)
            }

            Divider()
                .background(AppColors.separator)

            // Notifications
            Toggle(isOn: $notificationsEnabled) {
                Text("Notifications")
                    .font(AppTypography.subheadline.weight(.semibold))
                    .foregroundColor(AppColors.textPrimary)
            }
            .tint(AppColors.accentPrimary)
        }
        .onChange(of: frequency) { _, _ in updateConfig() }
        .onChange(of: notificationsEnabled) { _, _ in updateConfig() }
    }

    private func updateConfig() {
        config["check_frequency"] = .string(frequency)
        config["notifications"] = .bool(notificationsEnabled)
    }
}
```

**Step 2: Add to Xcode project**

Add file to ConfigurationEditors group

**Step 3: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Reshot/Reshot/Features/Automations/ConfigurationEditors/RestockConfigView.swift
git commit -m "feat: create RestockConfigView component

- Add configuration editor for restock automations
- Support frequency selection and notification toggle

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 5: Create Configuration Editor - Flight Status

**Files:**
- Create: `Reshot/Reshot/Features/Automations/ConfigurationEditors/FlightStatusConfigView.swift`

**Step 1: Create FlightStatusConfigView**

```swift
import SwiftUI

struct FlightStatusConfigView: View {
    @Binding var config: [String: AnyCodable]
    @State private var frequency: String

    init(config: Binding<[String: AnyCodable]>) {
        self._config = config
        _frequency = State(initialValue: config.wrappedValue["check_frequency"]?.stringValue ?? "hourly")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            // Check Frequency
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text("Check Frequency")
                    .font(AppTypography.subheadline.weight(.semibold))
                    .foregroundColor(AppColors.textPrimary)

                Picker("Frequency", selection: $frequency) {
                    Text("Hourly").tag("hourly")
                    Text("Every 6 hours").tag("every_6h")
                    Text("Daily").tag("daily")
                }
                .pickerStyle(.segmented)
            }
        }
        .onChange(of: frequency) { _, _ in updateConfig() }
    }

    private func updateConfig() {
        config["check_frequency"] = .string(frequency)
    }
}
```

**Step 2: Add to Xcode project**

Add file to ConfigurationEditors group

**Step 3: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Reshot/Reshot/Features/Automations/ConfigurationEditors/FlightStatusConfigView.swift
git commit -m "feat: create FlightStatusConfigView component

- Add configuration editor for flight status automations
- Support frequency selection (hourly, every 6h, daily)

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 6: Create AutomationDetailView (Core View)

**Files:**
- Create: `Reshot/Reshot/Features/Automations/AutomationDetailView.swift`

**Step 1: Create AutomationDetailView file**

This is a large file, so create it in sections. First, the structure and header:

```swift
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
                    .font(AppTypography.headline)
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
```

**Step 2: Add to Xcode project**

Add file to Features/Automations folder

**Step 3: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Reshot/Reshot/Features/Automations/AutomationDetailView.swift
git commit -m "feat: create AutomationDetailView

- Add comprehensive detail view for automations
- Include header, type badge, configuration editor
- Add screenshot preview and status sections
- Implement save and delete functionality
- Support all configuration editor types

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 7: Create AutomationDetailSheet (Modal Wrapper)

**Files:**
- Create: `Reshot/Reshot/Features/Automations/AutomationDetailSheet.swift`

**Step 1: Create AutomationDetailSheet**

```swift
import SwiftUI

struct AutomationDetailSheet: View {
    let automation: Automation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AutomationDetailView(automation: automation)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            dismiss()
                        }
                        .foregroundColor(AppColors.accentPrimary)
                    }
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
```

**Step 2: Add to Xcode project**

Add file to Features/Automations folder

**Step 3: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Reshot/Reshot/Features/Automations/AutomationDetailSheet.swift
git commit -m "feat: create AutomationDetailSheet modal wrapper

- Add sheet wrapper for modal presentation context
- Include Done button in toolbar
- Configure presentation detents

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 8: Update AutomationsView - Add Navigation

**Files:**
- Modify: `Reshot/Reshot/Features/Automations/AutomationsView.swift:41-45`

**Step 1: Wrap AutomationCard in NavigationLink**

Replace lines 41-45 (the ForEach loop) with:

```swift
ForEach(filteredAutomations) { automation in
    NavigationLink(destination: AutomationDetailView(automation: automation)) {
        AutomationCard(automation: automation) {
            Task { await viewModel.toggleAutomation(automation) }
        }
    }
    .buttonStyle(.plain)
    .padding(.horizontal, AppSpacing.lg)
}
```

**Step 2: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 3: Test navigation**

Run app (Cmd+R):
1. Go to Automations tab
2. Tap on any automation card
3. Expected: Pushes to detail view
4. Verify: Can navigate back

**Step 4: Commit**

```bash
git add Reshot/Reshot/Features/Automations/AutomationsView.swift
git commit -m "feat: add navigation from AutomationsView to detail

- Wrap AutomationCard in NavigationLink
- Push to AutomationDetailView on tap
- Use .plain button style to preserve card appearance

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 9: Update DetailSheet - Add Duplicate Detection

**Files:**
- Modify: `Reshot/Reshot/Features/Detail/DetailSheet.swift`

**Step 1: Add state variables and AutomationsViewModel**

Add after line 7 (after `@State private var showWhatsAppToast`):

```swift
@State private var showDuplicateAlert = false
@State private var duplicateAutomation: Automation?
@State private var showAutomationDetailSheet = false
@State private var createdAutomation: Automation?
@ObservedObject var automationsViewModel: AutomationsViewModel
```

**Step 2: Update init to accept AutomationsViewModel**

Replace the implicit init with explicit one at the top of the struct:

```swift
let screenshot: Screenshot
let automationsViewModel: AutomationsViewModel
@Environment(\.dismiss) private var dismiss
@Environment(\.colorScheme) private var colorScheme
@State private var showWhatsAppToast = false
@State private var showDuplicateAlert = false
@State private var duplicateAutomation: Automation?
@State private var showAutomationDetailSheet = false
@State private var createdAutomation: Automation?

init(screenshot: Screenshot, automationsViewModel: AutomationsViewModel) {
    self.screenshot = screenshot
    self.automationsViewModel = automationsViewModel
}
```

**Step 3: Update createAutomation method**

Replace the existing `createAutomation` method (lines 244-268) with:

```swift
private func createAutomation(type: String) {
    // Check for duplicate first
    if let duplicate = automationsViewModel.checkForDuplicate(type: type, screenshotId: screenshot.id) {
        duplicateAutomation = duplicate
        showDuplicateAlert = true
        return
    }

    // No duplicate, create new automation
    Task {
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id
            let config = AutomationConfigBuilder.build(
                type: type,
                extractedData: screenshot.extractedData,
                screenshot: screenshot
            )
            let row = AutomationInsert(
                user_id: userId.uuidString,
                screenshot_id: screenshot.id.uuidString,
                type: type,
                status: "active",
                config: config
            )

            // Insert and get the created automation
            let response: Automation = try await SupabaseManager.shared.client
                .from("automations")
                .insert(row)
                .select()
                .single()
                .execute()
                .value

            // Show detail sheet with new automation
            createdAutomation = response
            showAutomationDetailSheet = true

        } catch {
            print("Error creating automation: \(error)")
        }
    }
}
```

**Step 4: Add alert and sheet modifiers**

Add these modifiers before the final closing brace of the body (after the `.animation` modifier around line 125):

```swift
.alert("Automation Already Exists", isPresented: $showDuplicateAlert) {
    Button("View Existing") {
        if let duplicate = duplicateAutomation {
            createdAutomation = duplicate
            showAutomationDetailSheet = true
        }
    }
    Button("Cancel", role: .cancel) { }
} message: {
    if let duplicate = duplicateAutomation {
        Text("You already have a \(labelForType(duplicate.type)) automation for this item.")
    }
}
.sheet(isPresented: $showAutomationDetailSheet) {
    if let automation = createdAutomation {
        AutomationDetailSheet(automation: automation)
    }
}
```

**Step 5: Add helper method for type label**

Add this method at the end of the struct (before the closing brace):

```swift
private func labelForType(_ type: String) -> String {
    switch type {
    case "price_watch": return "Price Alert"
    case "restock": return "Restock Alert"
    case "flight_status": return "Flight Tracker"
    default: return type.replacingOccurrences(of: "_", with: " ").capitalized
    }
}
```

**Step 6: Update all DetailSheet call sites**

Find all places where DetailSheet is created and add the automationsViewModel parameter. You'll need to search the codebase, but typical locations are FeedView and other places showing screenshot details.

In FeedView, for example, change from:
```swift
.sheet(item: $selectedScreenshot) { screenshot in
    DetailSheet(screenshot: screenshot)
}
```

To:
```swift
.sheet(item: $selectedScreenshot) { screenshot in
    DetailSheet(screenshot: screenshot, automationsViewModel: automationsViewModel)
}
```

**Step 7: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 8: Test duplicate detection**

Run app (Cmd+R):
1. Open a product screenshot
2. Tap "Track Price Drop"
3. Expected: Shows AutomationDetailSheet
4. Dismiss sheet
5. Tap "Track Price Drop" again
6. Expected: Shows duplicate alert
7. Tap "View Existing"
8. Expected: Shows detail of existing automation

**Step 9: Commit**

```bash
git add Reshot/Reshot/Features/Detail/DetailSheet.swift Reshot/Reshot/Features/Feed/FeedView.swift
git commit -m "feat: add duplicate detection and sheet presentation

- Check for duplicates before creating automation
- Show alert with 'View Existing' option if duplicate found
- Present AutomationDetailSheet after creation for configuration
- Update DetailSheet to accept AutomationsViewModel parameter

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 10: Update FeedView to Pass AutomationsViewModel

**Files:**
- Modify: `Reshot/Reshot/Features/Feed/FeedView.swift`

**Step 1: Find the DetailSheet presentation**

Search for `.sheet(item: $selectedScreenshot)` in FeedView.swift

**Step 2: Add AutomationsViewModel to FeedView**

If FeedView doesn't already have access to AutomationsViewModel, add it as a parameter:

```swift
@ObservedObject var automationsViewModel: AutomationsViewModel
```

**Step 3: Update the sheet modifier**

Change from:
```swift
.sheet(item: $selectedScreenshot) { screenshot in
    DetailSheet(screenshot: screenshot)
}
```

To:
```swift
.sheet(item: $selectedScreensheet) { screenshot in
    DetailSheet(screenshot: screenshot, automationsViewModel: automationsViewModel)
}
```

**Step 4: Update ContentView to pass AutomationsViewModel**

In ContentView.swift, ensure FeedView receives the automationsViewModel:

```swift
FeedView(viewModel: feedViewModel, automationsViewModel: automationsViewModel)
```

**Step 5: Verify code compiles**

Build: Cmd+B
Expected: Build succeeds

**Step 6: Commit**

```bash
git add Reshot/Reshot/Features/Feed/FeedView.swift Reshot/Reshot/ContentView.swift
git commit -m "feat: wire AutomationsViewModel through to DetailSheet

- Pass AutomationsViewModel to FeedView
- Pass through to DetailSheet for duplicate detection
- Update ContentView to provide automationsViewModel

Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>"
```

---

## Task 11: Manual Testing & Verification

**Files:**
- None (testing only)

**Step 1: Test navigation from AutomationsView**

Run app (Cmd+R):
1. Go to Automations tab
2. Tap any automation card
3. Expected: Pushes to detail view
4. Verify all sections render correctly
5. Tap back button
6. Expected: Returns to automations list

**Step 2: Test configuration editing**

1. Navigate to an automation detail
2. Change frequency picker
3. Expected: "Save Changes" button becomes enabled
4. Tap "Save Changes"
5. Expected: Button shows loading, then returns to disabled
6. Navigate back and return
7. Expected: Changes are persisted

**Step 3: Test toggle in nav bar**

1. Navigate to automation detail
2. Toggle the switch in nav bar
3. Expected: Status updates (Active ↔ Paused)
4. Status dot color changes
5. Navigate back to list
6. Expected: Card reflects new status

**Step 4: Test duplicate detection**

1. Go to Feed tab
2. Open a product screenshot (that has an automation)
3. Tap "Track Price Drop"
4. Expected: Alert shows "Automation Already Exists"
5. Tap "View Existing"
6. Expected: DetailSheet presents showing existing automation
7. Verify configuration is editable

**Step 5: Test creation flow**

1. Find a screenshot without automations
2. Tap "Track Price Drop" or "Notify Back in Stock"
3. Expected: AutomationDetailSheet presents
4. Verify default configuration is set
5. Change configuration settings
6. Tap "Save Changes"
7. Dismiss sheet
8. Go to Automations tab
9. Expected: New automation appears in list

**Step 6: Test delete functionality**

1. Navigate to any automation detail
2. Tap "Delete Automation"
3. Expected: Confirmation alert appears
4. Tap "Cancel"
5. Expected: Returns to detail, automation still exists
6. Tap "Delete Automation" again
7. Tap "Delete"
8. Expected: Navigates back to list, automation removed

**Step 7: Test type-specific configurations**

For Price Watch:
1. Navigate to price watch automation
2. Verify three target options: Any drop, Below $X, Drop by X%
3. Select "Below $X", enter amount
4. Expected: Input field appears and accepts value
5. Save and verify

For Restock:
1. Navigate to restock automation
2. Verify frequency picker (6h, daily, weekly)
3. Verify notification toggle
4. Save and verify

For Flight Status:
1. Navigate to flight automation (if available)
2. Verify frequency picker (hourly, 6h, daily)
3. Save and verify

**Step 8: Document any issues**

If any issues found:
1. Note the exact steps to reproduce
2. Check console for errors
3. Fix issues and re-test
4. Commit fixes with clear descriptions

---

## Success Criteria

- [ ] Automation cards in AutomationsView are tappable and navigate to detail
- [ ] AutomationDetailView displays all automation information correctly
- [ ] Configuration editors render correctly for each automation type
- [ ] Users can edit configuration and save changes
- [ ] Toggle in nav bar works to pause/resume
- [ ] Delete functionality works with confirmation
- [ ] Duplicate detection prevents creating duplicate automations
- [ ] Alert offers "View Existing" option that navigates correctly
- [ ] Creating new automation shows detail sheet for configuration
- [ ] All navigation contexts work (push from list, sheet from modal)
- [ ] Realtime updates reflect in automation list after changes
- [ ] No crashes or data loss during any operations

---

## Notes for Implementer

- **Follow TDD principles**: While SwiftUI doesn't have traditional unit tests in this codebase, test each component as you build it in the simulator
- **Commit frequently**: Each task has a commit step - don't skip it
- **DRY**: Reuse helper functions from AutomationCard where appropriate
- **YAGNI**: Don't add features beyond the spec (no editing product names, no bulk operations, etc.)
- **Glass design**: Use `.glassBackground()` modifier for all card sections
- **Color tokens**: Always use `AppColors.*` and `AppTypography.*` tokens
- **Error handling**: Always show user-friendly error messages, never crash
- **Loading states**: Show loading indicators during async operations

## Troubleshooting

**If build fails:**
- Check that all files are added to the Xcode target
- Verify imports are correct
- Check for typos in property names

**If navigation doesn't work:**
- Ensure NavigationStack wraps the view
- Check NavigationLink destination is correct
- Verify buttonStyle(.plain) is applied

**If sheet doesn't present:**
- Check @State binding is correct
- Verify isPresented or item binding
- Check sheet content isn't nil

**If Supabase calls fail:**
- Check network connection
- Verify user is authenticated
- Check table permissions in Supabase dashboard
- Review error messages in console
