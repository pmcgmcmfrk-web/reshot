import Foundation
import Supabase

@MainActor
final class FeedViewModel: ObservableObject {
    @Published var allScreenshots: [Screenshot] = []
    @Published var selectedCategory: String? = nil
    @Published var isLoading = false
    @Published var quickActionScreenshot: Screenshot? = nil

    private var realtimeChannel: RealtimeChannelV2?

    /// Filtered screenshots based on selected category (client-side filtering)
    var screenshots: [Screenshot] {
        guard let category = selectedCategory else {
            return allScreenshots
        }
        return allScreenshots.filter { $0.category == category }
    }

    /// Unique categories from all screenshots, sorted by count (most first)
    var availableCategories: [String] {
        let categoryCounts = allScreenshots
            .compactMap { $0.category }
            .reduce(into: [String: Int]()) { counts, category in
                counts[category, default: 0] += 1
            }
        return categoryCounts
            .sorted { $0.value > $1.value }
            .map { $0.key }
    }

    func loadScreenshots() async {
        isLoading = true

        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id

            let query = SupabaseManager.shared.client
                .from("screenshots")
                .select("id, user_id, image_path, source_app, captured_at, processed_at, status, category, title, summary, extracted_data, source_url, created_at")
                .eq("user_id", value: userId)

            let response = try await query.order("created_at", ascending: false).execute()
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .custom { decoder in
                let container = try decoder.singleValueContainer()
                let dateString = try container.decode(String.self)
                // Try multiple formatters for Supabase timestamps
                let fmt1 = ISO8601DateFormatter()
                fmt1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                if let date = fmt1.date(from: dateString) { return date }
                let fmt2 = ISO8601DateFormatter()
                fmt2.formatOptions = [.withInternetDateTime]
                if let date = fmt2.date(from: dateString) { return date }
                // Fallback: strip microseconds to milliseconds
                let trimmed = dateString.replacingOccurrences(
                    of: #"(\.\d{3})\d+"#, with: "$1", options: .regularExpression
                )
                if let date = fmt1.date(from: trimmed) { return date }
                if let date = fmt2.date(from: trimmed) { return date }
                return Date()
            }
            allScreenshots = try decoder.decode([Screenshot].self, from: response.data)
        } catch {
            print("Error loading screenshots: \(error)")
        }
        isLoading = false
    }

    func subscribeToRealtime() async {
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id

            let channel = SupabaseManager.shared.client.channel("screenshots")

            let insertions = channel.postgresChange(
                InsertAction.self,
                schema: "public",
                table: "screenshots",
                filter: .eq("user_id", value: userId)
            )

            let updates = channel.postgresChange(
                UpdateAction.self,
                schema: "public",
                table: "screenshots",
                filter: .eq("user_id", value: userId)
            )

            self.realtimeChannel = channel
            try await channel.subscribeWithError()

            Task {
                for await insertion in insertions {
                    if let new: Screenshot = try? insertion.decodeRecord(as: Screenshot.self, decoder: .iso8601) {
                        self.allScreenshots.insert(new, at: 0)
                    }
                }
            }

            for await update in updates {
                if let updated: Screenshot = try? update.decodeRecord(as: Screenshot.self, decoder: .iso8601) {
                    if let idx = self.allScreenshots.firstIndex(where: { $0.id == updated.id }) {
                        let wasProcessing = self.allScreenshots[idx].status == "processing"
                        self.allScreenshots[idx] = updated

                        if wasProcessing && updated.status == "done" {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                self.quickActionScreenshot = updated
                            }
                            Task {
                                try? await Task.sleep(nanoseconds: 8_000_000_000)
                                if self.quickActionScreenshot?.id == updated.id {
                                    withAnimation { self.quickActionScreenshot = nil }
                                }
                            }
                        }
                    }
                }
            }
        } catch {
            print("Realtime error: \(error)")
        }
    }

    func retryScreenshot(_ screenshot: Screenshot) async {
        // Set status back to processing locally for immediate UI feedback
        if let idx = allScreenshots.firstIndex(where: { $0.id == screenshot.id }) {
            allScreenshots[idx] = Screenshot(
                id: screenshot.id,
                userId: screenshot.userId,
                imagePath: screenshot.imagePath,
                sourceApp: screenshot.sourceApp,
                capturedAt: screenshot.capturedAt,
                processedAt: nil,
                status: "processing",
                category: nil,
                title: nil,
                summary: nil,
                extractedData: nil,
                sourceUrl: nil,
                createdAt: screenshot.createdAt
            )
        }

        do {
            // Delete the failed record and re-invoke the edge function
            let userId = try await SupabaseManager.shared.client.auth.session.user.id
            try await SupabaseManager.shared.client
                .from("screenshots")
                .delete()
                .eq("id", value: screenshot.id)
                .execute()

            struct ProcessRequest: Encodable {
                let imagePath: String
                let sourceApp: String?
                enum CodingKeys: String, CodingKey {
                    case imagePath = "image_path"
                    case sourceApp = "source_app"
                }
            }

            try await SupabaseManager.shared.client.functions
                .invoke(
                    "process-screenshot",
                    options: .init(body: ProcessRequest(
                        imagePath: screenshot.imagePath,
                        sourceApp: screenshot.sourceApp
                    ))
                )

            // Reload to get the new record
            await loadScreenshots()
        } catch {
            print("Retry failed: \(error)")
            // Reload to show current state
            await loadScreenshots()
        }
    }

    func deleteScreenshot(_ screenshot: Screenshot) async {
        do {
            try await SupabaseManager.shared.client
                .from("screenshots")
                .delete()
                .eq("id", value: screenshot.id)
                .execute()
            allScreenshots.removeAll { $0.id == screenshot.id }
        } catch {
            print("Delete error: \(error)")
        }
    }

    func unsubscribe() {
        Task {
            await realtimeChannel?.unsubscribe()
        }
    }
}

extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)
            if let date = formatter.date(from: dateString) {
                return date
            }
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: dateString) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date: \(dateString)")
        }
        return decoder
    }
}
