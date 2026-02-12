import Foundation
import Supabase

struct LocalChatMessage: Identifiable {
    let id = UUID()
    let role: String
    var content: String
    var toolActions: [ToolAction] = []
    var isStreaming: Bool = false
}

struct ToolAction: Identifiable {
    let id = UUID()
    let tool: String
    let description: String
    var result: String?
}

@MainActor
final class AskViewModel: ObservableObject {
    @Published var messages: [LocalChatMessage] = []
    @Published var inputText = ""
    @Published var isThinking = false
    @Published var currentToolAction: String?
    
    var isDemoMode = false
    private var streamTask: Task<Void, Never>?

    func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        inputText = ""
        messages.append(LocalChatMessage(role: "user", content: trimmed))
        isThinking = true
        currentToolAction = nil

        if isDemoMode {
            Task {
                // Brief thinking pause
                try? await Task.sleep(for: .milliseconds(Int.random(in: 600...1000)))
                isThinking = false

                let response = DemoDataProvider.shared.demoResponse(for: trimmed)
                let assistantIndex = messages.count
                messages.append(LocalChatMessage(role: "assistant", content: "", isStreaming: true))

                // Typing animation — reveal characters progressively
                var revealed = ""
                for char in response {
                    if Task.isCancelled { break }
                    revealed.append(char)
                    messages[assistantIndex].content = revealed
                    // Vary speed: faster for spaces/newlines, slower for content
                    let delay = char.isWhitespace ? 4 : Int.random(in: 6...14)
                    try? await Task.sleep(for: .milliseconds(delay))
                }

                messages[assistantIndex].content = response
                messages[assistantIndex].isStreaming = false
            }
            return
        }

        streamTask = Task {
            await streamResponse(message: trimmed)
        }
    }

    func clearChat() {
        streamTask?.cancel()
        streamTask = nil
        messages = []
        isThinking = false
        currentToolAction = nil
    }
    
    func loadSampleChat() {
        guard isDemoMode && messages.isEmpty else { return }
    }

    private func streamResponse(message: String) async {
        let url = Config.supabaseURL.appendingPathComponent("functions/v1/ask-screenshots")
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(Config.supabaseAnonKey)", forHTTPHeaderField: "apikey")
        
        // Get auth token
        do {
            let session = try await SupabaseManager.shared.client.auth.session
            request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        } catch {
            messages.append(LocalChatMessage(role: "assistant", content: "Please sign in to use Ask."))
            isThinking = false
            return
        }
        
        // Build conversation history
        let history = messages.dropLast().filter { $0.role == "user" || $0.role == "assistant" }
            .map { ["role": $0.role, "content": $0.content] }
        
        let body: [String: Any] = [
            "message": message,
            "conversation_history": history
        ]
        
        guard let jsonData = try? JSONSerialization.data(withJSONObject: body) else {
            messages.append(LocalChatMessage(role: "assistant", content: "Failed to encode request."))
            isThinking = false
            return
        }
        request.httpBody = jsonData
        
        // Add empty assistant message for streaming into
        let assistantIndex = messages.count
        messages.append(LocalChatMessage(role: "assistant", content: "", isStreaming: true))
        
        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                messages[assistantIndex].content = "Sorry, something went wrong. Please try again."
                messages[assistantIndex].isStreaming = false
                isThinking = false
                return
            }
            
            var fullText = ""
            var toolActions: [ToolAction] = []
            
            for try await line in bytes.lines {
                if Task.isCancelled { break }
                
                guard line.hasPrefix("data: ") else { continue }
                let jsonStr = String(line.dropFirst(6))
                
                guard let data = jsonStr.data(using: .utf8),
                      let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let type = event["type"] as? String else { continue }
                
                switch type {
                case "thinking":
                    if let content = event["content"] as? String {
                        currentToolAction = content
                    }
                    
                case "tool_call":
                    let description = event["description"] as? String ?? "Working..."
                    let tool = event["tool"] as? String ?? "unknown"
                    currentToolAction = description
                    toolActions.append(ToolAction(tool: tool, description: description))
                    messages[assistantIndex].toolActions = toolActions
                    
                case "tool_result":
                    let summary = event["summary"] as? String
                    if !toolActions.isEmpty {
                        toolActions[toolActions.count - 1].result = summary
                        messages[assistantIndex].toolActions = toolActions
                    }
                    currentToolAction = nil
                    
                case "text":
                    if let content = event["content"] as? String {
                        fullText += content
                        messages[assistantIndex].content = fullText
                    }
                    isThinking = false
                    
                case "error":
                    let errorMsg = event["message"] as? String ?? "Unknown error"
                    if fullText.isEmpty {
                        messages[assistantIndex].content = "Sorry, an error occurred: \(errorMsg)"
                    }
                    
                case "done":
                    break
                    
                default:
                    break
                }
            }
            
            if fullText.isEmpty && messages[assistantIndex].content.isEmpty {
                messages[assistantIndex].content = "I couldn't generate a response. Please try again."
            }
            
            messages[assistantIndex].isStreaming = false
            
        } catch {
            if !Task.isCancelled {
                if messages.indices.contains(assistantIndex) {
                    if messages[assistantIndex].content.isEmpty {
                        messages[assistantIndex].content = "Connection error. Please try again."
                    }
                    messages[assistantIndex].isStreaming = false
                }
            }
        }
        
        isThinking = false
        currentToolAction = nil
    }
}
