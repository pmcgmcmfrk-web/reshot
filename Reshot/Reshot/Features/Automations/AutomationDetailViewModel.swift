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

            // Update local state by creating new instance
            automation = Automation(
                id: automation.id,
                userId: automation.userId,
                screenshotId: automation.screenshotId,
                type: automation.type,
                status: automation.status,
                config: config,
                lastCheckedAt: automation.lastCheckedAt,
                triggeredAt: automation.triggeredAt,
                triggerData: automation.triggerData,
                expiresAt: automation.expiresAt,
                createdAt: automation.createdAt
            )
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
        errorMessage = nil

        do {
            try await SupabaseManager.shared.client
                .from("automations")
                .update(["status": newStatus])
                .eq("id", value: automation.id)
                .execute()

            // Update local state by creating new instance
            automation = Automation(
                id: automation.id,
                userId: automation.userId,
                screenshotId: automation.screenshotId,
                type: automation.type,
                status: newStatus,
                config: automation.config,
                lastCheckedAt: automation.lastCheckedAt,
                triggeredAt: automation.triggeredAt,
                triggerData: automation.triggerData,
                expiresAt: automation.expiresAt,
                createdAt: automation.createdAt
            )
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
