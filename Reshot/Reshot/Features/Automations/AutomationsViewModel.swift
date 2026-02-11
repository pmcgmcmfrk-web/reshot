import Foundation
import Supabase

@MainActor
final class AutomationsViewModel: ObservableObject {
    @Published var automations: [Automation] = []
    @Published var isLoading = false
    
    var isDemoMode = false

    func loadAutomations() async {
        isLoading = true
        
        if isDemoMode {
            automations = DemoDataProvider.shared.automations
            isLoading = false
            return
        }
        
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id
            automations = try await SupabaseManager.shared.client
                .from("automations")
                .select()
                .eq("user_id", value: userId)
                .order("created_at", ascending: false)
                .execute()
                .value
        } catch {
            print("Error loading automations: \(error)")
        }
        isLoading = false
    }

    func toggleAutomation(_ automation: Automation) async {
        if isDemoMode {
            if let idx = automations.firstIndex(where: { $0.id == automation.id }) {
                automations[idx].status = automation.status == "active" ? "paused" : "active"
            }
            return
        }
        
        let newStatus = automation.status == "active" ? "paused" : "active"
        do {
            try await SupabaseManager.shared.client
                .from("automations")
                .update(["status": newStatus])
                .eq("id", value: automation.id)
                .execute()
            if let idx = automations.firstIndex(where: { $0.id == automation.id }) {
                automations[idx].status = newStatus
            }
        } catch {
            print("Error toggling automation: \(error)")
        }
    }
}
