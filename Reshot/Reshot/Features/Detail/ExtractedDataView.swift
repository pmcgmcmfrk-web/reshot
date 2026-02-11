import SwiftUI

struct ExtractedDataView: View {
    let data: [String: AnyCodable]

    // Keys to skip (internal/dev fields)
    private let hiddenKeys: Set<String> = ["raw_text", "ocr_text", "debug", "confidence", "embedding"]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(displayKeys, id: \.self) { key in
                HStack(alignment: .top) {
                    Text(formatKey(key))
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                        .frame(width: 100, alignment: .leading)
                    Text(formatValue(key: key, value: data[key]))
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .fill(AppColors.backgroundTertiary)
        )
    }

    private var displayKeys: [String] {
        data.keys
            .filter { !hiddenKeys.contains($0) }
            .sorted { priorityOrder($0) < priorityOrder($1) }
    }

    private func priorityOrder(_ key: String) -> Int {
        let order = ["name", "title", "brand", "retailer", "price", "original_price", "discount",
                     "airline", "departure", "arrival", "date", "time", "author", "publication",
                     "ingredients", "servings", "cook_time", "venue", "location", "address"]
        if let idx = order.firstIndex(of: key) { return idx }
        return 100
    }

    private func formatKey(_ key: String) -> String {
        let mapped: [String: String] = [
            "price": "Price",
            "original_price": "Was",
            "cook_time": "Cook Time",
            "prep_time": "Prep Time",
            "source_url": "Link",
            "departure": "From",
            "arrival": "To",
            "flight_number": "Flight",
        ]
        return mapped[key] ?? key.replacingOccurrences(of: "_", with: " ").capitalized
    }

    private func formatValue(key: String, value: AnyCodable?) -> String {
        guard let value else { return "\u{2014}" }

        // Price formatting
        if key.contains("price") || key == "cost" || key == "total" {
            if case .double(let d) = value {
                return formatCurrency(d)
            }
            if case .int(let i) = value {
                return formatCurrency(Double(i))
            }
            if case .string(let s) = value {
                // Already formatted string like "$29.99"
                return s
            }
        }

        // Date formatting
        if key.contains("date") || key == "departure_date" || key == "arrival_date" {
            if case .string(let s) = value {
                return formatDateString(s)
            }
        }

        // Discount formatting
        if key == "discount" {
            if case .double(let d) = value {
                return "\(Int(d))% off"
            }
            if case .int(let i) = value {
                return "\(i)% off"
            }
        }

        // Array formatting (e.g., ingredients)
        if case .array(let arr) = value {
            let items = arr.compactMap { item -> String? in
                if case .string(let s) = item { return s }
                return nil
            }
            if !items.isEmpty {
                return items.joined(separator: ", ")
            }
        }

        // Default
        switch value {
        case .string(let s): return s
        case .double(let d):
            if d == d.rounded() { return "\(Int(d))" }
            return String(format: "%.2f", d)
        case .int(let i): return "\(i)"
        case .bool(let b): return b ? "Yes" : "No"
        default: return "\u{2014}"
        }
    }

    private func formatCurrency(_ amount: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: NSNumber(value: amount)) ?? "$\(String(format: "%.2f", amount))"
    }

    private func formatDateString(_ str: String) -> String {
        // Try ISO 8601 first
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoFormatter.date(from: str) {
            return date.formatted(date: .abbreviated, time: .omitted)
        }
        isoFormatter.formatOptions = [.withInternetDateTime]
        if let date = isoFormatter.date(from: str) {
            return date.formatted(date: .abbreviated, time: .omitted)
        }
        // Try common formats
        let formats = ["yyyy-MM-dd", "MM/dd/yyyy", "dd/MM/yyyy"]
        let parser = DateFormatter()
        for fmt in formats {
            parser.dateFormat = fmt
            if let date = parser.date(from: str) {
                return date.formatted(date: .abbreviated, time: .omitted)
            }
        }
        return str
    }
}
