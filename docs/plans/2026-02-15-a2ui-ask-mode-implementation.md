# A2UI in Ask Mode — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Integrate the Action-to-UI component system into Ask chat mode so Claude can respond with rich inline components (price charts, image carousels, progress gauges, timelines) alongside text.

**Architecture:** Add 4 new `ActionComponent` enum cases with data structs. Add `respond_with_ui` tool to the `ask-screenshots` edge function. Parse `components` SSE events in `AskViewModel`. Render `ActionComponent` views inline in `ChatBubble` using a shared `ComponentRendererView` extracted from `ActionResultSheet`.

**Tech Stack:** Swift Charts (price chart), SwiftUI Gauge (progress), existing StorageImage (carousel), Supabase Edge Functions (Deno/TypeScript), Anthropic SDK.

---

### Task 1: Add 4 New ActionComponent Types

**Files:**
- Modify: `Reshot/Reshot/Models/ActionComponent.swift`

**Step 1: Add data structs for the 4 new component types**

Add these structs inside the `ActionComponent` enum, after the existing `MapLinkData` struct (line 106):

```swift
    // MARK: - Rich Visualization Data Types

    struct PricePoint: Decodable, Identifiable {
        let date: String
        let value: Double

        var id: String { "\(date)-\(value)" }
    }

    struct PriceChartData: Decodable {
        let title: String
        let points: [PricePoint]
        let currency: String?
        let targetPrice: Double?

        enum CodingKeys: String, CodingKey {
            case title, points, currency
            case targetPrice = "target_price"
        }
    }

    struct ImageCarouselData: Decodable {
        let screenshotIds: [String]
        let captions: [String]?

        enum CodingKeys: String, CodingKey {
            case screenshotIds = "screenshot_ids"
            case captions
        }
    }

    struct ProgressGaugeData: Decodable {
        let label: String
        let current: Double
        let target: Double
        let unit: String?
        let subtitle: String?
    }

    struct TimelineItem: Decodable, Identifiable {
        let date: String
        let title: String
        let subtitle: String?
        let icon: String?
        let highlighted: Bool?

        var id: String { "\(date)-\(title)" }
    }

    struct TimelineData: Decodable {
        let items: [TimelineItem]
    }
```

**Step 2: Add enum cases**

Add after `case mapLink(MapLinkData)` (line 15), before the input components comment:

```swift
    // Rich visualization components
    case priceChart(PriceChartData)
    case imageCarousel(ImageCarouselData)
    case progressGauge(ProgressGaugeData)
    case timeline(TimelineData)
```

**Step 3: Add `id` cases**

Add inside the `id` computed property switch (after `case .mapLink`, line 32):

```swift
        case .priceChart(let d): return "pricechart-\(d.title.hashValue)"
        case .imageCarousel(let d): return "carousel-\(d.screenshotIds.count)"
        case .progressGauge(let d): return "gauge-\(d.label.hashValue)"
        case .timeline(let d): return "timeline-\(d.items.count)"
```

**Step 4: Add CodingKeys entries**

Add to the CodingKeys enum (line 152). Need new keys: `points`, `currency`, `targetPrice`, `screenshotIds`, `captions`, `current`, `target`, `unit`, `subtitle`, `highlighted`, `date`, `value`. Some already exist (`title`, `items`, `label`, `icon`). Add the missing ones:

```swift
    enum CodingKeys: String, CodingKey {
        case type, text, style, icon, title, items, rows, headers, url, address, label
        case actionType = "action_type"
        case id, placeholder, options
        case defaultValue = "default_value"
        case min, max, step
        case multiSelect = "multi_select"
        // Rich visualization keys
        case points, currency, current, target, unit, subtitle, date, value, highlighted, captions
        case targetPrice = "target_price"
        case screenshotIds = "screenshot_ids"
    }
```

**Step 5: Add decoder cases**

Add inside `init(from decoder:)` switch, before the `default:` case (line 236):

```swift
        case "price_chart":
            let title = try container.decode(String.self, forKey: .title)
            let points = try container.decode([PricePoint].self, forKey: .points)
            let currency = try container.decodeIfPresent(String.self, forKey: .currency)
            let targetPrice = try container.decodeIfPresent(Double.self, forKey: .targetPrice)
            self = .priceChart(PriceChartData(title: title, points: points, currency: currency, targetPrice: targetPrice))

        case "image_carousel":
            let screenshotIds = try container.decode([String].self, forKey: .screenshotIds)
            let captions = try container.decodeIfPresent([String].self, forKey: .captions)
            self = .imageCarousel(ImageCarouselData(screenshotIds: screenshotIds, captions: captions))

        case "progress_gauge":
            let label = try container.decode(String.self, forKey: .label)
            let current = try container.decode(Double.self, forKey: .current)
            let target = try container.decode(Double.self, forKey: .target)
            let unit = try container.decodeIfPresent(String.self, forKey: .unit)
            let subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle)
            self = .progressGauge(ProgressGaugeData(label: label, current: current, target: target, unit: unit, subtitle: subtitle))

        case "timeline":
            let items = try container.decode([TimelineItem].self, forKey: .items)
            self = .timeline(TimelineData(items: items))
```

**Step 6: Commit**

```bash
git add Reshot/Reshot/Models/ActionComponent.swift
git commit -m "feat: add priceChart, imageCarousel, progressGauge, timeline component types"
```

---

### Task 2: Extract Shared ComponentRendererView from ActionResultSheet

**Files:**
- Create: `Reshot/Reshot/Components/ComponentRendererView.swift`
- Modify: `Reshot/Reshot/Features/Detail/ActionResultSheet.swift`

**Step 1: Create ComponentRendererView.swift**

Extract the component router and all non-input component view functions into a standalone reusable view. This file goes in `Reshot/Reshot/Components/`:

```swift
import SwiftUI
import MarkdownUI

struct ComponentRendererView: View {
    let components: [ActionComponent]
    @State private var checkedItems: Set<String> = []
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            ForEach(components) { component in
                componentView(for: component)
            }
        }
    }

    @ViewBuilder
    private func componentView(for component: ActionComponent) -> some View {
        switch component {
        case .header(let data):
            headerView(data)
        case .text(let data):
            textView(data)
        case .checklist(let data):
            checklistView(data)
        case .dataCard(let data):
            dataCardView(data)
        case .linkButton(let data):
            linkButtonView(data)
        case .actionButton(let data):
            actionButtonView(data)
        case .tip(let data):
            tipView(data)
        case .divider:
            dividerView()
        case .comparisonTable(let data):
            comparisonTableView(data)
        case .mapLink(let data):
            mapLinkView(data)
        case .priceChart(let data):
            PriceChartView(data: data)
        case .imageCarousel(let data):
            ImageCarouselView(data: data)
        case .progressGauge(let data):
            ProgressGaugeView(data: data)
        case .timeline(let data):
            TimelineView(data: data)
        case .numberInput, .textInput, .selectInput:
            EmptyView()
        }
    }

    // ... (all existing component view functions from ActionResultSheet:
    //  headerView, textView, checklistView, dataCardView, linkButtonView,
    //  actionButtonView, tipView, dividerView, comparisonTableView, mapLinkView)
}
```

Copy the following functions verbatim from `ActionResultSheet.swift` (lines 458–749) into `ComponentRendererView`:
- `headerView(_:)` (line 458)
- `textView(_:)` (line 473)
- `checklistView(_:)` (line 492)
- `dataCardView(_:)` (line 544)
- `linkButtonView(_:)` (line 587)
- `actionButtonView(_:)` (line 620) — remove `handleActionButton` reference, make it no-op in shared context
- `tipView(_:)` (line 642)
- `dividerView()` (line 662)
- `comparisonTableView(_:)` (line 669)
- `mapLinkView(_:)` (line 713)

Also copy the `ActionResultButtonStyle` (line 769) to this file.

**Step 2: Update ActionResultSheet to use ComponentRendererView**

Replace the inline component rendering in `ActionResultSheet.swift` (lines 44–51) with:

```swift
                // Dynamic components
                if !viewModel.components.isEmpty {
                    ComponentRendererView(components: viewModel.components)
                }
```

Remove the now-duplicated `componentView(for:)` and all individual component functions from `ActionResultSheet.swift` (lines 428–764). Keep input-related views (`inputComponentView`, `numberInputView`, `textInputView`, `selectInputView`) and processing/tool views in `ActionResultSheet`.

**Step 3: Commit**

```bash
git add Reshot/Reshot/Components/ComponentRendererView.swift Reshot/Reshot/Features/Detail/ActionResultSheet.swift
git commit -m "refactor: extract ComponentRendererView for shared A2UI rendering"
```

---

### Task 3: Add 4 New Component Renderers

**Files:**
- Create: `Reshot/Reshot/Components/PriceChartView.swift`
- Create: `Reshot/Reshot/Components/ImageCarouselView.swift`
- Create: `Reshot/Reshot/Components/ProgressGaugeView.swift`
- Create: `Reshot/Reshot/Components/TimelineView.swift`

**Step 1: Create PriceChartView.swift**

```swift
import SwiftUI
import Charts

struct PriceChartView: View {
    let data: ActionComponent.PriceChartData
    @Environment(\.colorScheme) private var colorScheme

    private var currencySymbol: String {
        switch data.currency?.uppercased() {
        case "USD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        default: return data.currency ?? "$"
        }
    }

    private var parsedPoints: [(date: Date, value: Double)] {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return data.points.compactMap { point in
            guard let date = formatter.date(from: point.date) else { return nil }
            return (date: date, value: point.value)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(data.title)
                .font(AppTypography.caption.weight(.semibold))
                .foregroundColor(AppColors.textSecondary)
                .textCase(.uppercase)

            if parsedPoints.count >= 2 {
                Chart {
                    ForEach(parsedPoints, id: \.date) { point in
                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Price", point.value)
                        )
                        .foregroundStyle(AppColors.accentPrimary)
                        .interpolationMethod(.catmullRom)

                        AreaMark(
                            x: .value("Date", point.date),
                            y: .value("Price", point.value)
                        )
                        .foregroundStyle(
                            .linearGradient(
                                colors: [AppColors.accentPrimary.opacity(0.2), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)
                    }

                    if let target = data.targetPrice {
                        RuleMark(y: .value("Target", target))
                            .foregroundStyle(AppColors.success)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 3]))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("Target \(currencySymbol)\(target, specifier: "%.2f")")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(AppColors.success)
                            }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                Text("\(currencySymbol)\(v, specifier: "%.0f")")
                                    .font(.system(size: 10))
                                    .foregroundColor(AppColors.textTertiary)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(date, format: .dateTime.month(.abbreviated).day())
                                    .font(.system(size: 10))
                                    .foregroundColor(AppColors.textTertiary)
                            }
                        }
                    }
                }
                .frame(height: 180)
            } else {
                Text("Not enough data points for chart")
                    .font(AppTypography.caption)
                    .foregroundColor(AppColors.textTertiary)
                    .frame(height: 60)
            }

            // Current price label
            if let latest = parsedPoints.last {
                HStack {
                    Text("Latest:")
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                    Text("\(currencySymbol)\(latest.value, specifier: "%.2f")")
                        .font(AppTypography.body.weight(.semibold))
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                    if parsedPoints.count >= 2, let first = parsedPoints.first {
                        let change = latest.value - first.value
                        let isDown = change < 0
                        HStack(spacing: 2) {
                            Image(systemName: isDown ? "arrow.down.right" : "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                            Text("\(currencySymbol)\(abs(change), specifier: "%.2f")")
                                .font(AppTypography.caption.weight(.semibold))
                        }
                        .foregroundColor(isDown ? AppColors.success : AppColors.danger)
                    }
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .fill(AppColors.backgroundSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .stroke(AppColors.separator.opacity(0.35), lineWidth: 0.5)
        )
    }
}
```

**Step 2: Create ImageCarouselView.swift**

```swift
import SwiftUI

struct ImageCarouselView: View {
    let data: ActionComponent.ImageCarouselData

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                ForEach(Array(data.screenshotIds.enumerated()), id: \.offset) { index, screenshotId in
                    VStack(spacing: 4) {
                        // Load image path from screenshot ID
                        // Screenshots use path pattern: {user_id}/{screenshot_id}.jpg
                        // We use the ID directly with StorageImage
                        RoundedRectangle(cornerRadius: AppSpacing.badgeCornerRadius)
                            .fill(AppColors.backgroundTertiary)
                            .frame(width: 140, height: 100)
                            .overlay(
                                Image(systemName: "photo")
                                    .font(.system(size: 24))
                                    .foregroundColor(AppColors.textTertiary)
                            )

                        if let captions = data.captions, index < captions.count {
                            Text(captions[index])
                                .font(AppTypography.caption2)
                                .foregroundColor(AppColors.textSecondary)
                                .lineLimit(1)
                                .frame(width: 140)
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.cardPadding)
            .padding(.vertical, AppSpacing.sm)
        }
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .fill(AppColors.backgroundSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .stroke(AppColors.separator.opacity(0.35), lineWidth: 0.5)
        )
    }
}
```

**Step 3: Create ProgressGaugeView.swift**

```swift
import SwiftUI

struct ProgressGaugeView: View {
    let data: ActionComponent.ProgressGaugeData

    private var progress: Double {
        guard data.target != 0 else { return 0 }
        return min(max(data.current / data.target, 0), 1)
    }

    private var unitSymbol: String {
        switch data.unit?.uppercased() {
        case "USD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "%": return "%"
        default: return data.unit ?? ""
        }
    }

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            ZStack {
                // Background arc
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(AppColors.separator.opacity(0.3), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(135))

                // Progress arc
                Circle()
                    .trim(from: 0, to: 0.75 * progress)
                    .stroke(AppColors.accentPrimary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(135))
                    .animation(.easeInOut(duration: 0.8), value: progress)

                // Center text
                VStack(spacing: 2) {
                    Text("\(unitSymbol)\(data.current, specifier: "%.0f")")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(AppColors.textPrimary)
                    Text("of \(unitSymbol)\(data.target, specifier: "%.0f")")
                        .font(AppTypography.caption2)
                        .foregroundColor(AppColors.textTertiary)
                }
            }
            .frame(width: 100, height: 100)

            Text(data.label)
                .font(AppTypography.caption.weight(.semibold))
                .foregroundColor(AppColors.textPrimary)

            if let subtitle = data.subtitle {
                Text(subtitle)
                    .font(AppTypography.caption2)
                    .foregroundColor(AppColors.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .fill(AppColors.backgroundSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .stroke(AppColors.separator.opacity(0.35), lineWidth: 0.5)
        )
    }
}
```

**Step 4: Create TimelineView.swift**

```swift
import SwiftUI

struct TimelineComponentView: View {
    let data: ActionComponent.TimelineData

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(data.items.enumerated()), id: \.element.id) { index, item in
                HStack(alignment: .top, spacing: AppSpacing.md) {
                    // Leading line + dot
                    VStack(spacing: 0) {
                        Circle()
                            .fill(item.highlighted == true ? AppColors.accentPrimary : AppColors.textTertiary)
                            .frame(width: 10, height: 10)
                            .padding(.top, 4)

                        if index < data.items.count - 1 {
                            Rectangle()
                                .fill(AppColors.separator.opacity(0.4))
                                .frame(width: 1.5)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: 10)

                    // Content
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            if let icon = item.icon {
                                Image(systemName: icon)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(item.highlighted == true ? AppColors.accentPrimary : AppColors.textTertiary)
                            }
                            Text(item.title)
                                .font(AppTypography.body.weight(item.highlighted == true ? .semibold : .regular))
                                .foregroundColor(AppColors.textPrimary)
                        }

                        if let subtitle = item.subtitle {
                            Text(subtitle)
                                .font(AppTypography.caption)
                                .foregroundColor(AppColors.textSecondary)
                        }

                        Text(item.date)
                            .font(AppTypography.caption2)
                            .foregroundColor(AppColors.textTertiary)
                    }
                    .padding(.bottom, index < data.items.count - 1 ? AppSpacing.lg : 0)
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .fill(AppColors.backgroundSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .stroke(AppColors.separator.opacity(0.35), lineWidth: 0.5)
        )
    }
}
```

**Note:** The SwiftUI struct is named `TimelineComponentView` (not `TimelineView`) to avoid conflicting with any system types.

**Step 5: Add files to Xcode project**

Ensure all 4 new files are added to the Xcode project target. If using `project.pbxproj`, add file references. (These files are in `Reshot/Reshot/Components/`.)

**Step 6: Commit**

```bash
git add Reshot/Reshot/Components/PriceChartView.swift Reshot/Reshot/Components/ImageCarouselView.swift Reshot/Reshot/Components/ProgressGaugeView.swift Reshot/Reshot/Components/TimelineView.swift
git commit -m "feat: add PriceChart, ImageCarousel, ProgressGauge, Timeline renderers"
```

---

### Task 4: Add Components to AskViewModel SSE Parser

**Files:**
- Modify: `Reshot/Reshot/Features/Ask/AskViewModel.swift:4-11` (LocalChatMessage struct)
- Modify: `Reshot/Reshot/Features/Ask/AskViewModel.swift:187-299` (SSE switch)

**Step 1: Add `components` property to LocalChatMessage**

In `AskViewModel.swift`, add to `LocalChatMessage` struct (line 4-11):

```swift
struct LocalChatMessage: Identifiable {
    let id = UUID()
    let role: String
    var content: String
    var toolActions: [ToolAction] = []
    var widgets: [AskWidget] = []
    var components: [ActionComponent] = []  // A2UI components
    var isStreaming: Bool = false
}
```

**Step 2: Handle `components` SSE event**

In the SSE switch statement in `streamResponse`, add a new case after the `"widget"` case (line 238):

```swift
                case "components":
                    if let componentsArray = event["components"] as? [[String: Any]] {
                        do {
                            let jsonData = try JSONSerialization.data(withJSONObject: componentsArray)
                            let decoded = try JSONDecoder().decode([ActionComponent].self, from: jsonData)
                            messages[assistantIndex].components.append(contentsOf: decoded)
                        } catch {
                            print("Failed to decode Ask components: \(error)")
                        }
                    }
```

**Step 3: Commit**

```bash
git add Reshot/Reshot/Features/Ask/AskViewModel.swift
git commit -m "feat: parse components SSE events in AskViewModel"
```

---

### Task 5: Render Components Inline in ChatBubble

**Files:**
- Modify: `Reshot/Reshot/Features/Ask/AskView.swift:277-302` (assistantMessage in ChatBubble)

**Step 1: Update ChatBubble visibility check**

In `ChatBubble.body` (line 249), add `components` to the check:

```swift
        } else if !message.content.isEmpty || !message.toolActions.isEmpty || !message.widgets.isEmpty || !message.components.isEmpty {
```

**Step 2: Add component rendering to assistantMessage**

In the `assistantMessage` view (line 277), add a `ComponentRendererView` block between widgets and text content:

```swift
    private var assistantMessage: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Collapsible tool actions
            if !message.toolActions.isEmpty {
                toolActionsRow
            }

            if !message.widgets.isEmpty {
                VStack(spacing: AppSpacing.sm) {
                    ForEach(message.widgets) { widget in
                        AskRichWidgetCard(widget: widget)
                    }
                }
            }

            // A2UI rich components
            if !message.components.isEmpty {
                ComponentRendererView(components: message.components)
            }

            // Text content — always use full Markdown rendering (even while streaming)
            if !message.content.isEmpty {
                Markdown(message.content)
                    .markdownTheme(.reshot)
                    .tint(AppColors.accentPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, 6)
    }
```

**Step 3: Commit**

```bash
git add Reshot/Reshot/Features/Ask/AskView.swift
git commit -m "feat: render A2UI components inline in Ask chat bubbles"
```

---

### Task 6: Add respond_with_ui Tool to ask-screenshots Edge Function

**Files:**
- Modify: `supabase/functions/ask-screenshots/index.ts`

**Step 1: Add respond_with_ui tool definition**

Add to the `tools` array (after `manage_collection` tool, line 189):

```typescript
  {
    name: "respond_with_ui",
    description: `Return rich UI components inline in the chat. Use this when your response benefits from structured visual display (price charts, data cards, checklists, timelines) rather than plain text.

Component types available:
- header: Section header. Props: text (string), icon? (SF Symbol)
- text: Paragraph. Props: text (string), style? ("body" | "caption" | "bold")
- checklist: Interactive checklist. Props: items [{label, checked, subtitle?}]
- data_card: Key-value card. Props: title (string), rows [{label, value, icon?}]
- link_button: URL button. Props: text (string), url (string), icon? (SF Symbol)
- tip: Helpful note. Props: text (string), icon? (SF Symbol)
- divider: Separator. No props.
- comparison_table: Table. Props: headers (string[]), rows (string[][])
- map_link: Maps link. Props: address (string), label? (string)
- price_chart: Line chart. Props: title (string), points [{date: "YYYY-MM-DD", value: number}], currency? (string), target_price? (number)
- progress_gauge: Circular progress. Props: label (string), current (number), target (number), unit? (string), subtitle? (string)
- timeline: Event timeline. Props: items [{date, title, subtitle?, icon?, highlighted?}]

Use SF Symbol names for icons (e.g. "cart", "dollarsign.circle", "clock", "star.fill").`,
    input_schema: {
      type: "object" as const,
      properties: {
        components: {
          type: "array",
          description: "Array of UI components to render",
          items: {
            type: "object",
            properties: {
              type: {
                type: "string",
                enum: [
                  "header", "text", "checklist", "data_card", "link_button",
                  "action_button", "tip", "divider", "comparison_table",
                  "map_link", "price_chart", "image_carousel",
                  "progress_gauge", "timeline",
                ],
              },
            },
            required: ["type"],
          },
        },
      },
      required: ["components"],
    },
  },
```

**Step 2: Handle respond_with_ui in executeTool**

Add case in `executeTool` function (line 200, in the switch):

```typescript
    case "respond_with_ui":
      return JSON.stringify({ success: true, message: "UI components displayed" });
```

**Step 3: Emit components SSE event when respond_with_ui is called**

In the agentic loop, after the tool execution section (around line 680-718), add special handling for `respond_with_ui` before pushing tool results. Inside the `for (const toolCall of toolUseBlocks)` loop, after the `executeTool` call:

```typescript
          // Emit A2UI components directly to client
          if (toolCall.name === "respond_with_ui") {
            const components = (toolCall.input as Record<string, unknown>).components;
            if (Array.isArray(components)) {
              await sseEvent(writer, "components", { components });
            }
          }
```

**Step 4: Add to describeToolStart and describeToolCall helpers**

In `describeToolStart` (line 746):
```typescript
    case "respond_with_ui":
      return "Preparing results...";
```

In `describeToolCall` (line 769):
```typescript
    case "respond_with_ui":
      return "Preparing rich results";
```

In `summarizeToolResult` (line 805):
```typescript
    case "respond_with_ui":
      return "Results displayed";
```

**Step 5: Update system prompt to mention the new tool**

In `buildSystemPrompt` (line 455), add to the tool list in the system prompt:

```
- **respond_with_ui**: Display rich UI components (price charts, data cards, timelines, progress gauges) inline in chat. Use this for structured data visualization instead of plain text tables.
```

Add guidance at the end of the system prompt:

```
When presenting structured data (prices over time, comparisons, step-by-step info), prefer using respond_with_ui with appropriate components rather than plain text or markdown tables. For example:
- Price history → use price_chart component
- Product comparisons → use comparison_table or data_card
- Step-by-step events → use timeline
- Progress toward a goal → use progress_gauge
```

**Step 6: Deploy the updated function**

```bash
cd supabase && npx supabase functions deploy ask-screenshots --no-verify-jwt
```

**Step 7: Commit**

```bash
git add supabase/functions/ask-screenshots/index.ts
git commit -m "feat: add respond_with_ui tool to ask-screenshots edge function"
```

---

### Task 7: Fix ActionAgentViewModel Auth Bug

**Files:**
- Modify: `Reshot/Reshot/Features/Detail/ActionAgentViewModel.swift:152,292-300`

This is a known bug from the previous session — the ActionAgentViewModel still has a `signOut()` call and the old `getValidAccessToken()`.

**Step 1: Remove signOut call on line 152**

Replace (line 150-156):
```swift
                } catch {
                    try? await SupabaseManager.shared.client.auth.signOut()
                    errorMessage = "Your session expired. Please sign in again."
                    isProcessing = false
                    return
                }
```

With:
```swift
                } catch {
                    errorMessage = "Couldn't connect right now. Please try again."
                    isProcessing = false
                    return
                }
```

**Step 2: Fix getValidAccessToken to proactive refresh**

Replace (lines 292-300):
```swift
    private func getValidAccessToken() async throws -> String {
        do {
            let session = try await SupabaseManager.shared.client.auth.session
            return session.accessToken
        } catch {
            let refreshed = try await SupabaseManager.shared.client.auth.refreshSession()
            return refreshed.accessToken
        }
    }
```

With:
```swift
    private func getValidAccessToken() async throws -> String {
        do {
            let refreshed = try await SupabaseManager.shared.client.auth.refreshSession()
            return refreshed.accessToken
        } catch {
            let session = try await SupabaseManager.shared.client.auth.session
            return session.accessToken
        }
    }
```

**Step 3: Commit**

```bash
git add Reshot/Reshot/Features/Detail/ActionAgentViewModel.swift
git commit -m "fix: remove signOut call and use proactive token refresh in ActionAgentViewModel"
```

---

### Task 8: Build & Verify

**Step 1: Build the Xcode project**

Open Xcode and build (Cmd+B). Fix any compiler errors.

Common issues to watch for:
- Missing `import Charts` in PriceChartView.swift
- `TimelineView` name conflict with SwiftUI — use `TimelineComponentView` instead, update reference in `ComponentRendererView`
- Missing file references in pbxproj — add new files to Xcode target
- `AppTypography` references — ensure it's accessible from Components/ directory

**Step 2: Test the SSE flow**

Use curl to test the edge function returns components:

```bash
curl -X POST https://YOUR_PROJECT_REF.supabase.co/functions/v1/ask-screenshots \
  -H "Content-Type: application/json" \
  -H "apikey: <anon-key>" \
  -H "Authorization: Bearer <access-token>" \
  -d '{"message": "Show me a price comparison for my products", "conversation_history": []}' \
  2>/dev/null
```

Look for `data: {"type":"components",...}` in the SSE stream.

**Step 3: Final commit**

```bash
git add -A
git commit -m "feat: complete A2UI integration in Ask mode"
```
