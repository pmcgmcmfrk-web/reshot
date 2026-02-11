import Foundation
import Supabase

struct LocalChatMessage: Identifiable {
    let id = UUID()
    let role: String
    let content: String
}

@MainActor
final class AskViewModel: ObservableObject {
    @Published var messages: [LocalChatMessage] = []
    @Published var inputText = ""
    @Published var isThinking = false
    
    var isDemoMode = false

    func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        inputText = ""
        messages.append(LocalChatMessage(role: "user", content: trimmed))
        isThinking = true

        if isDemoMode {
            // Simulate thinking delay for realism
            Task {
                try? await Task.sleep(for: .milliseconds(Int.random(in: 800...1500)))
                let response = DemoDataProvider.shared.demoResponse(for: trimmed)
                messages.append(LocalChatMessage(role: "assistant", content: response))
                isThinking = false
            }
            return
        }

        Task {
            do {
                let response = try await callAskFunction(message: trimmed)
                messages.append(LocalChatMessage(role: "assistant", content: response))
            } catch {
                messages.append(LocalChatMessage(role: "assistant", content: "Sorry, I couldn't process that. Please try again."))
                print("Ask error: \(error)")
            }
            isThinking = false
        }
    }

    func clearChat() {
        messages = []
    }
    
    func loadSampleChat() {
        guard isDemoMode && messages.isEmpty else { return }
        // Don't pre-populate — let user interact fresh
    }

    private func callAskFunction(message: String) async throws -> String {
        struct AskRequest: Encodable {
            let message: String
        }
        struct AskResponse: Decodable {
            let response: String
        }

        let response: AskResponse = try await SupabaseManager.shared.client.functions
            .invoke(
                "ask-screenshots",
                options: .init(body: AskRequest(message: message))
            )

        return response.response
    }
}
