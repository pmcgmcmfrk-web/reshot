import Foundation
import Supabase

@MainActor
final class CollectionsViewModel: ObservableObject {
    @Published var collections: [ScreenshotCollection] = []
    @Published var isLoading = false
    
    var isDemoMode = false

    func loadCollections() async {
        isLoading = true
        
        if isDemoMode {
            collections = DemoDataProvider.shared.collections
            isLoading = false
            return
        }
        
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id
            collections = try await SupabaseManager.shared.client
                .from("collections")
                .select()
                .eq("user_id", value: userId)
                .order("created_at", ascending: false)
                .execute()
                .value
        } catch {
            print("Error loading collections: \(error)")
        }
        isLoading = false
    }
}
