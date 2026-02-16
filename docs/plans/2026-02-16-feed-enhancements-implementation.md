# Feed & UX Enhancements Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement 8 UX enhancements: dynamic feed filters, semantic search, automation frequency control, automation sparkline, context menus on feed cards, screenshot-to-action quick bar, ask mode follow-up chips, and cross-screenshot intelligence.

**Architecture:** All features are independent — no cross-dependencies. Feed enhancements are iOS-only. Semantic search needs a new edge function. Automation frequency needs both cron and edge function changes. Follow-up chips need SSE changes to ask-screenshots.

**Tech Stack:** SwiftUI, Supabase Swift SDK, Supabase Edge Functions (Deno), Claude API, Swift Charts

---

### Task 1: Dynamic Feed Filters

Derive filter chips from actual screenshot categories instead of a hardcoded list.

**Files:**
- Modify: `Reshot/Reshot/Features/Feed/FilterChips.swift`
- Modify: `Reshot/Reshot/Features/Feed/FeedView.swift`
- Modify: `Reshot/Reshot/Features/Feed/FeedViewModel.swift`

**What to do:**

1. In `FeedViewModel.swift`, add a computed property that extracts unique categories from loaded screenshots:

```swift
var availableCategories: [String] {
    let cats = Set(screenshots.compactMap { $0.category })
    // Sort by count (most screenshots first), then alphabetically
    let counted = cats.map { cat in (cat, screenshots.filter { $0.category == cat }.count) }
    return counted.sorted { $0.1 > $1.1 }.map(\.0)
}
```

2. In `FilterChips.swift`, change from hardcoded to dynamic:

```swift
struct FilterChips: View {
    @Binding var selected: String?
    let categories: [String]  // ← NEW: accept dynamic list
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Always show "All" first
                chipButton(displayName: "All", filterValue: nil)

                ForEach(categories, id: \.self) { dbCategory in
                    chipButton(
                        displayName: Self.displayName(for: dbCategory),
                        filterValue: dbCategory
                    )
                }
            }
            .padding(.horizontal, AppSpacing.lg)
        }
    }

    private func chipButton(displayName: String, filterValue: String?) -> some View {
        let isSelected = selected == filterValue
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                selected = filterValue
            }
        } label: {
            Text(displayName)
                .font(AppTypography.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? AppColors.accentPrimary : AppColors.textSecondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(
                        isSelected
                        ? AnyShapeStyle(AppColors.accentPrimary.opacity(colorScheme == .dark ? 0.24 : 0.14))
                        : AnyShapeStyle(Color(.secondarySystemFill))
                    )
                )
                .overlay(
                    Capsule()
                        .stroke(
                            isSelected ? AppColors.accentPrimary.opacity(0.35) : AppColors.separator.opacity(0.35),
                            lineWidth: 0.5
                        )
                )
        }
        .buttonStyle(.plain)
    }

    static func displayName(for dbCategory: String) -> String {
        switch dbCategory {
        case "product": return "Products"
        case "article": return "Articles"
        case "flight": return "Travel"
        case "hotel": return "Hotels"
        case "recipe": return "Recipes"
        case "event": return "Events"
        case "receipt": return "Receipts"
        case "coupon": return "Coupons"
        case "social": return "Social"
        case "code": return "Code"
        case "map": return "Maps"
        case "contact": return "Contacts"
        case "conversation": return "Chats"
        default: return dbCategory.capitalized
        }
    }
}
```

3. In `FeedView.swift`, pass categories to FilterChips. Change `selectedCategory` tracking — when a filter is tapped, do a client-side filter instead of reloading from DB:

```swift
// Replace the old FilterChips line:
FilterChips(selected: $viewModel.selectedCategory, categories: viewModel.availableCategories)
    .padding(.vertical, AppSpacing.sm)
```

Also update `FeedViewModel.loadScreenshots()` to ALWAYS load all screenshots (no category filter in the query), and add a computed property for filtered display:

```swift
@Published var allScreenshots: [Screenshot] = []

var screenshots: [Screenshot] {
    guard let category = selectedCategory else { return allScreenshots }
    return allScreenshots.filter { $0.category == category }
}

func loadScreenshots() async {
    isLoading = true
    do {
        let userId = try await SupabaseManager.shared.client.auth.session.user.id
        let query = SupabaseManager.shared.client
            .from("screenshots")
            .select("id, user_id, image_path, source_app, captured_at, processed_at, status, category, title, summary, extracted_data, source_url, created_at")
            .eq("user_id", value: userId)
        // No category filter — load all, filter client-side
        let response = try await query.order("created_at", ascending: false).execute()
        // ... decode ...
        allScreenshots = try decoder.decode([Screenshot].self, from: response.data)
    } catch { ... }
    isLoading = false
}
```

Remove the `.onChange(of: viewModel.selectedCategory)` reload — client-side filtering is instant.

**Commit:** `feat: dynamic feed filter chips derived from screenshot categories`

---

### Task 2: Feed Search Bar (AI-Powered Semantic Search)

Add a search bar to the Feed that calls an edge function for AI-powered semantic matching.

**Files:**
- Create: `supabase/functions/semantic-search/index.ts`
- Modify: `Reshot/Reshot/Features/Feed/FeedView.swift`
- Modify: `Reshot/Reshot/Features/Feed/FeedViewModel.swift`

**What to do:**

1. Create edge function `supabase/functions/semantic-search/index.ts`:

```typescript
import { createClient } from "jsr:@supabase/supabase-js@2";
import Anthropic from "npm:@anthropic-ai/sdk@0.39.0";

const anthropic = new Anthropic();

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers": "authorization, apikey, content-type",
      },
    });
  }

  const authHeader = req.headers.get("Authorization");
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: authHeader! } } }
  );

  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401 });
  }

  const { query } = await req.json();
  if (!query || typeof query !== "string") {
    return new Response(JSON.stringify({ error: "Missing query" }), { status: 400 });
  }

  // Fetch all user screenshots
  const { data: screenshots } = await supabase
    .from("screenshots")
    .select("id, title, category, summary, extracted_data")
    .eq("user_id", user.id)
    .eq("status", "done")
    .order("created_at", { ascending: false })
    .limit(200);

  if (!screenshots || screenshots.length === 0) {
    return new Response(JSON.stringify({ results: [] }), {
      headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
    });
  }

  // Build screenshot catalog for Claude
  const catalog = screenshots.map((s, i) => {
    const data = s.extracted_data || {};
    const details = Object.entries(data)
      .filter(([k]) => !["raw_text", "ocr_text", "embedding"].includes(k))
      .map(([k, v]) => `${k}: ${JSON.stringify(v)}`)
      .join(", ");
    return `[${i}] id=${s.id} | category=${s.category} | title=${s.title || "untitled"} | summary=${s.summary || ""} | ${details}`;
  }).join("\n");

  const response = await anthropic.messages.create({
    model: "claude-sonnet-4-5-20250929",
    max_tokens: 500,
    temperature: 0,
    system: "You are a semantic search engine. Given a user query and a catalog of screenshots, return the IDs of matching screenshots ranked by relevance. Return ONLY a JSON array of matching screenshot IDs (UUIDs). If nothing matches, return []. Be generous with matching — consider semantic similarity, not just exact keywords.",
    messages: [{
      role: "user",
      content: `Query: "${query}"\n\nScreenshots:\n${catalog}`,
    }],
  });

  const text = response.content[0].type === "text" ? response.content[0].text : "[]";
  // Extract JSON array from response
  const match = text.match(/\[[\s\S]*?\]/);
  const matchedIds: string[] = match ? JSON.parse(match[0]) : [];

  return new Response(JSON.stringify({ results: matchedIds }), {
    headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
  });
});
```

2. In `FeedViewModel.swift`, add search state and method:

```swift
@Published var searchText: String = ""
@Published var searchResults: [UUID]? = nil  // nil = not searching, [] = no results
@Published var isSearching = false

var displayedScreenshots: [Screenshot] {
    var base = selectedCategory == nil ? allScreenshots : allScreenshots.filter { $0.category == selectedCategory }
    if let results = searchResults {
        // Maintain search ranking order
        let idOrder = Dictionary(uniqueKeysWithValues: results.enumerated().map { ($1, $0) })
        base = base.filter { idOrder[$0.id] != nil }.sorted { (idOrder[$0.id] ?? 999) < (idOrder[$1.id] ?? 999) }
    }
    return base
}

func semanticSearch() async {
    let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else {
        searchResults = nil
        return
    }
    isSearching = true
    do {
        let accessToken = try await SupabaseManager.shared.client.auth.session.accessToken
        let url = Config.supabaseURL.appendingPathComponent("functions/v1/semantic-search")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Config.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["query": query])

        let (data, _) = try await URLSession.shared.data(for: request)
        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
           let results = json["results"] as? [String] {
            searchResults = results.compactMap { UUID(uuidString: $0) }
        }
    } catch {
        print("Search error: \(error)")
    }
    isSearching = false
}

func clearSearch() {
    searchText = ""
    searchResults = nil
}
```

3. In `FeedView.swift`, add search bar below the nav title and update the grid to use `displayedScreenshots`:

```swift
// Add search bar between title and filter chips
TextField("Search screenshots...", text: $viewModel.searchText)
    .font(AppTypography.body)
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .background(RoundedRectangle(cornerRadius: 12).fill(AppColors.backgroundSecondary))
    .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColors.separator.opacity(0.35), lineWidth: 0.5))
    .padding(.horizontal, AppSpacing.lg)
    .submitLabel(.search)
    .onSubmit { Task { await viewModel.semanticSearch() } }
    .overlay(alignment: .trailing) {
        if !viewModel.searchText.isEmpty {
            Button { viewModel.clearSearch() } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(AppColors.textTertiary)
            }
            .padding(.trailing, AppSpacing.lg + 14)
        }
    }
```

Update MasonryGrid to use `viewModel.displayedScreenshots` instead of `viewModel.screenshots`.

**Deploy:** `npx supabase functions deploy semantic-search --no-verify-jwt`

**Commit:** `feat: add AI-powered semantic search bar to Feed`

---

### Task 3: Automation Frequency Control

Make the cron run hourly and skip automations whose frequency hasn't elapsed.

**Files:**
- Modify: `supabase/functions/run-automations/index.ts`
- Create: `supabase/migrations/20260216100000_cron_hourly.sql`

**What to do:**

1. Create migration to change cron from 6h to 1h:

```sql
-- Update cron schedule from every 6 hours to every hour
SELECT cron.unschedule('run-automations-check');

SELECT cron.schedule(
    'run-automations-check',
    '0 * * * *',
    $$
    SELECT net.http_post(
        url := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'project_url')
               || '/functions/v1/run-automations',
        headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'service_role_key')
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 30000
    ) AS request_id;
    $$
);
```

2. In `run-automations/index.ts`, after fetching automations, add frequency-based skip logic (insert after the `for (const automation of automations)` line):

```typescript
// Skip if not enough time has elapsed based on check_frequency
const freq = automation.config?.check_frequency as string || "every_6h";
const lastChecked = automation.last_checked_at ? new Date(automation.last_checked_at).getTime() : 0;
const now = Date.now();
const intervals: Record<string, number> = {
  "hourly": 60 * 60 * 1000,
  "every_6h": 6 * 60 * 60 * 1000,
  "daily": 24 * 60 * 60 * 1000,
  "weekly": 7 * 24 * 60 * 60 * 1000,
};
const interval = intervals[freq] || intervals["every_6h"];
if (lastChecked && (now - lastChecked) < interval * 0.9) {
  // Not yet time to check — use 0.9 multiplier to handle cron timing jitter
  results.push({ id: automation.id, type: automation.type, triggered: false, summary: "Skipped (not due)" });
  continue;
}
```

**Deploy:** `npx supabase functions deploy run-automations --no-verify-jwt`
**Apply migration:** `npx supabase db push` (or run SQL via dashboard for remote)

**Commit:** `feat: respect automation check_frequency with hourly cron`

---

### Task 4: Automation History Sparkline

Add a mini price/activity chart above the timeline in AutomationDetailView.

**Files:**
- Modify: `Reshot/Reshot/Features/Automations/AutomationDetailView.swift`
- Modify: `Reshot/Reshot/Features/Automations/AutomationDetailViewModel.swift`

**What to do:**

1. In `AutomationDetailViewModel.swift`, increase the check limit from 10 to 30 for chart data and add a computed property for chart points:

```swift
// Change .limit(10) to .limit(30) in loadChecks()

var priceChartData: ActionComponent.PriceChartData? {
    guard automation.type == "price_watch" else { return nil }
    let points: [ActionComponent.PricePoint] = checks.reversed().compactMap { check in
        guard let valueStr = check.result["current_value"]?.stringValue else { return nil }
        let numStr = valueStr.replacingOccurrences(of: "[^0-9.]", with: "", options: .regularExpression)
        guard let value = Double(numStr) else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return ActionComponent.PricePoint(date: formatter.string(from: check.checkedAt), value: value)
    }
    guard points.count >= 2 else { return nil }
    let targetStr = automation.config?["target"]?.stringValue ?? ""
    let targetNum = Double(targetStr.replacingOccurrences(of: "[^0-9.]", with: "", options: .regularExpression))
    return ActionComponent.PriceChartData(
        title: "PRICE HISTORY",
        points: points,
        currency: automation.config?["currency"]?.stringValue ?? "USD",
        targetPrice: targetNum
    )
}
```

2. In `AutomationDetailView.swift`, add the sparkline above the timeline in `activitySection`:

```swift
// Inside activitySection, after the "Activity" title and before the loading/empty/timeline:
if let chartData = viewModel.priceChartData {
    PriceChartView(data: chartData)
        .padding(.bottom, AppSpacing.sm)
}
```

Add `import Charts` at the top of the file if not already present.

**Commit:** `feat: add price history sparkline to automation detail`

---

### Task 5: Context Menu on Feed Cards

Since the Feed uses a custom MasonryGrid (not List), use `.contextMenu()` for long-press actions instead of swipe gestures.

**Files:**
- Modify: `Reshot/Reshot/Features/Feed/FeedView.swift`
- Modify: `Reshot/Reshot/Features/Feed/FeedViewModel.swift`

**What to do:**

1. In `FeedViewModel.swift`, add delete and share methods:

```swift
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
```

2. In `FeedView.swift`, add `.contextMenu()` to the ScreenshotCard inside the MasonryGrid:

```swift
ScreenshotCard(screenshot: screenshot) {
    if screenshot.status == "failed" {
        Task { await viewModel.retryScreenshot(screenshot) }
    } else {
        selectedScreenshot = screenshot
    }
}
.contextMenu {
    if screenshot.status == "done" {
        Button {
            // Share
            let text = [screenshot.title, screenshot.summary, screenshot.sourceUrl]
                .compactMap { $0 }.joined(separator: "\n")
            let av = UIActivityViewController(activityItems: [text], applicationActivities: nil)
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootVC = windowScene.windows.first?.rootViewController {
                rootVC.present(av, animated: true)
            }
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
        }

        if let url = screenshot.sourceUrl, let sourceURL = URL(string: url) {
            Button {
                UIApplication.shared.open(sourceURL)
            } label: {
                Label("Open Source", systemImage: "safari")
            }
        }

        Divider()
    }

    Button(role: .destructive) {
        Task { await viewModel.deleteScreenshot(screenshot) }
    } label: {
        Label("Delete", systemImage: "trash")
    }
}
```

**Commit:** `feat: add context menu (long-press) actions to feed cards`

---

### Task 6: Screenshot-to-Action Quick Bar

Show an in-app banner with 1-tap actions when a new screenshot finishes processing.

**Files:**
- Modify: `Reshot/Reshot/Features/Feed/FeedView.swift`
- Modify: `Reshot/Reshot/Features/Feed/FeedViewModel.swift`

**What to do:**

1. In `FeedViewModel.swift`, add state for the quick action banner:

```swift
@Published var quickActionScreenshot: Screenshot? = nil

// In the realtime update handler, detect newly processed screenshots:
// Inside the `for await update in updates` block, after updating the screenshot:
if updated.status == "done",
   let old = self.allScreenshots.first(where: { $0.id == updated.id }),
   old.status == "processing" {
    self.quickActionScreenshot = updated
    // Auto-dismiss after 8 seconds
    Task {
        try? await Task.sleep(nanoseconds: 8_000_000_000)
        if self.quickActionScreenshot?.id == updated.id {
            withAnimation { self.quickActionScreenshot = nil }
        }
    }
}
```

2. In `FeedView.swift`, add the quick action banner above the feed content (after processingBanner):

```swift
// Quick action banner for newly processed screenshot
if let qs = viewModel.quickActionScreenshot {
    quickActionBanner(for: qs)
        .transition(.move(edge: .top).combined(with: .opacity))
}
```

Add the banner view:

```swift
private func quickActionBanner(for screenshot: Screenshot) -> some View {
    VStack(spacing: 8) {
        HStack(spacing: 10) {
            Image(systemName: categoryIcon(screenshot.category))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppColors.accentPrimary)

            VStack(alignment: .leading, spacing: 2) {
                Text(screenshot.title ?? "Screenshot analyzed")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(1)
                Text("\(FilterChips.displayName(for: screenshot.category ?? "other")) detected")
                    .font(.system(size: 11))
                    .foregroundColor(AppColors.textTertiary)
            }

            Spacer()

            Button {
                withAnimation { viewModel.quickActionScreenshot = nil }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(AppColors.textTertiary)
                    .padding(6)
                    .background(Circle().fill(AppColors.backgroundTertiary))
            }
        }

        // Quick action chips
        HStack(spacing: 8) {
            quickActionChip(icon: "eye", text: "View Details") {
                viewModel.quickActionScreenshot = nil
                selectedScreenshot = screenshot
            }
            if screenshot.category == "product" {
                quickActionChip(icon: "bell", text: "Track Price") {
                    viewModel.quickActionScreenshot = nil
                    selectedScreenshot = screenshot
                }
            } else if screenshot.category == "flight" {
                quickActionChip(icon: "calendar.badge.plus", text: "Add to Calendar") {
                    viewModel.quickActionScreenshot = nil
                    selectedScreenshot = screenshot
                }
            } else if screenshot.category == "recipe" {
                quickActionChip(icon: "cart", text: "Shopping List") {
                    viewModel.quickActionScreenshot = nil
                    selectedScreenshot = screenshot
                }
            }
        }
    }
    .padding(.horizontal, AppSpacing.lg)
    .padding(.vertical, AppSpacing.sm)
    .background(
        RoundedRectangle(cornerRadius: 16)
            .fill(AppColors.cardBackground)
            .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
    )
    .padding(.horizontal, AppSpacing.lg)
    .padding(.vertical, AppSpacing.xs)
}

private func quickActionChip(icon: String, text: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 11))
            Text(text)
                .font(.system(size: 12, weight: .medium))
        }
        .foregroundColor(AppColors.accentPrimary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Capsule().fill(AppColors.accentPrimary.opacity(0.12)))
    }
    .buttonStyle(.plain)
}

private func categoryIcon(_ category: String?) -> String {
    switch category {
    case "product": return "bag"
    case "flight": return "airplane"
    case "recipe": return "fork.knife"
    case "article": return "doc.text"
    case "event": return "calendar"
    case "receipt": return "receipt"
    default: return "sparkles"
    }
}
```

**Commit:** `feat: add screenshot-to-action quick bar on new analysis`

---

### Task 7: Ask Mode Follow-Up Chips

Have the edge function return suggested follow-up prompts, render as tappable chips after each response.

**Files:**
- Modify: `supabase/functions/ask-screenshots/index.ts`
- Modify: `Reshot/Reshot/Features/Ask/AskViewModel.swift`
- Modify: `Reshot/Reshot/Features/Ask/AskView.swift`

**What to do:**

1. In `ask-screenshots/index.ts`, after the agentic loop completes (after sending `done` event), add a `suggestions` event. Insert this right before the `done` event emission:

```typescript
// Generate follow-up suggestions based on conversation
try {
  const suggestionResponse = await anthropic.messages.create({
    model: "claude-sonnet-4-5-20250929",
    max_tokens: 200,
    temperature: 0.7,
    system: "Generate 2-3 short follow-up question suggestions (max 6 words each) based on the conversation. Return ONLY a JSON array of strings.",
    messages: [
      ...conversationMessages.slice(-4),
      { role: "assistant", content: fullAssistantText },
    ],
  });
  const sugText = suggestionResponse.content[0].type === "text" ? suggestionResponse.content[0].text : "[]";
  const sugMatch = sugText.match(/\[[\s\S]*?\]/);
  if (sugMatch) {
    const suggestions = JSON.parse(sugMatch[0]);
    await sseEvent(writer, "suggestions", { suggestions });
  }
} catch {
  // Non-critical — skip suggestions silently
}
```

2. In `AskViewModel.swift`, add suggestions state to `LocalChatMessage`:

```swift
struct LocalChatMessage: Identifiable {
    // ... existing fields ...
    var suggestions: [String] = []
}
```

Add SSE parsing in the streaming handler:

```swift
case "suggestions":
    if let sugArray = event["suggestions"] as? [String] {
        messages[assistantIndex].suggestions = sugArray
    }
```

3. In `AskView.swift`, add suggestion chips after the assistant message content in `ChatBubble.assistantMessage`:

```swift
// After the markdown text content, add:
if !message.suggestions.isEmpty && !message.isStreaming {
    followUpChips
}
```

Add the chips view inside ChatBubble:

```swift
private var followUpChips: some View {
    ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
            ForEach(message.suggestions, id: \.self) { suggestion in
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    NotificationCenter.default.post(
                        name: .askFollowUp,
                        object: suggestion
                    )
                } label: {
                    Text(suggestion)
                        .font(AppTypography.caption.weight(.medium))
                        .foregroundColor(AppColors.accentPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(AppColors.accentPrimary.opacity(0.1))
                        )
                        .overlay(
                            Capsule()
                                .stroke(AppColors.accentPrimary.opacity(0.25), lineWidth: 0.5)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
    .padding(.top, 4)
}
```

In AskView (the parent), listen for the notification:

```swift
.onReceive(NotificationCenter.default.publisher(for: .askFollowUp)) { notification in
    if let suggestion = notification.object as? String {
        viewModel.sendMessage(suggestion)
    }
}
```

Add the notification name extension:

```swift
extension Notification.Name {
    static let askFollowUp = Notification.Name("askFollowUp")
}
```

**Deploy:** `npx supabase functions deploy ask-screenshots --no-verify-jwt`

**Commit:** `feat: add AI-generated follow-up suggestion chips in Ask mode`

---

### Task 8: Cross-Screenshot Intelligence

Add a proactive insight card at the top of the Feed that surfaces connections across screenshots.

**Files:**
- Modify: `Reshot/Reshot/Features/Feed/FeedView.swift`
- Modify: `Reshot/Reshot/Features/Feed/FeedViewModel.swift`

**What to do:**

1. In `FeedViewModel.swift`, add intelligence state and method:

```swift
@Published var insightCard: InsightCard? = nil

struct InsightCard: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let subtitle: String
    let actionLabel: String
    let actionPrompt: String  // Ask mode query
}

func generateInsight() {
    let done = allScreenshots.filter { $0.status == "done" }
    guard done.count >= 3 else { return }

    // Check for travel connections (flight + hotel in same city)
    let flights = done.filter { $0.category == "flight" }
    let hotels = done.filter { $0.category == "hotel" }
    if let flight = flights.first, let hotel = hotels.first {
        let dest = flight.extractedData?["arrival"]?.stringValue ?? flight.extractedData?["destination"]?.stringValue
        if dest != nil {
            insightCard = InsightCard(
                icon: "sparkles",
                title: "Trip detected",
                subtitle: "You have a flight and hotel saved — want me to organize a trip collection?",
                actionLabel: "Create Trip",
                actionPrompt: "Create a trip collection with my flight and hotel screenshots"
            )
            return
        }
    }

    // Check for multiple recipes
    let recipes = done.filter { $0.category == "recipe" }
    if recipes.count >= 2 {
        insightCard = InsightCard(
            icon: "fork.knife",
            title: "\(recipes.count) recipes saved",
            subtitle: "Want a combined shopping list for all your recipes?",
            actionLabel: "Shopping List",
            actionPrompt: "Generate a combined shopping list from all my saved recipes"
        )
        return
    }

    // Check for duplicate products (price comparison opportunity)
    let products = done.filter { $0.category == "product" }
    if products.count >= 3 {
        insightCard = InsightCard(
            icon: "tag",
            title: "\(products.count) products tracked",
            subtitle: "Want me to find the best deals across your saved products?",
            actionLabel: "Compare Prices",
            actionPrompt: "Compare prices for all the products I've saved and find the best deals"
        )
        return
    }

    // Weekly summary if 5+ screenshots this week
    let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
    let thisWeek = done.filter { ($0.createdAt ?? Date.distantPast) > weekAgo }
    if thisWeek.count >= 5 {
        insightCard = InsightCard(
            icon: "chart.bar",
            title: "Busy week!",
            subtitle: "You saved \(thisWeek.count) screenshots — want a summary?",
            actionLabel: "Summarize",
            actionPrompt: "Summarize what I saved this week"
        )
    }
}
```

2. In `FeedView.swift`, call `generateInsight()` after screenshots load, and display the card:

```swift
// Inside .task { ... } after loadScreenshots:
viewModel.generateInsight()

// In the VStack, after filter chips and before the scroll view, add:
if let insight = viewModel.insightCard, viewModel.selectedCategory == nil, viewModel.searchResults == nil {
    insightCardView(insight)
        .transition(.move(edge: .top).combined(with: .opacity))
        .padding(.horizontal, AppSpacing.lg)
        .padding(.bottom, AppSpacing.sm)
}
```

Add the insight card view:

```swift
@State private var navigateToAsk = false
@State private var askPrompt: String? = nil

private func insightCardView(_ insight: FeedViewModel.InsightCard) -> some View {
    HStack(spacing: 12) {
        Image(systemName: insight.icon)
            .font(.system(size: 20))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(AppColors.accentGradient)

        VStack(alignment: .leading, spacing: 2) {
            Text(insight.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(AppColors.textPrimary)
            Text(insight.subtitle)
                .font(.system(size: 12))
                .foregroundColor(AppColors.textSecondary)
                .lineLimit(2)
        }

        Spacer()

        Button {
            withAnimation { viewModel.insightCard = nil }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(AppColors.textTertiary)
                .padding(5)
                .background(Circle().fill(AppColors.backgroundTertiary))
        }
    }
    .padding(12)
    .background(
        RoundedRectangle(cornerRadius: 14)
            .fill(AppColors.cardBackground)
    )
    .overlay(
        RoundedRectangle(cornerRadius: 14)
            .stroke(AppColors.accentPrimary.opacity(0.2), lineWidth: 0.5)
    )
}
```

Note: The insight card's action button can either navigate to Ask mode or trigger the action inline. For simplicity, tapping the card dismisses it (the user sees the suggestion and can go to Ask themselves). The `actionPrompt` field is available for future deeplink integration.

**Commit:** `feat: add cross-screenshot intelligence insight cards in Feed`

---

## Execution Order

Tasks are independent and can be parallelized. Recommended batches:

**Batch 1 (iOS-only, no deploys):**
- Task 1: Dynamic Feed Filters
- Task 4: Automation Sparkline
- Task 5: Context Menu on Feed Cards

**Batch 2 (Edge function + iOS):**
- Task 3: Automation Frequency Control
- Task 7: Ask Follow-Up Chips

**Batch 3 (iOS-only):**
- Task 6: Screenshot-to-Action Quick Bar
- Task 8: Cross-Screenshot Intelligence

**Batch 4 (Edge function + iOS):**
- Task 2: Semantic Search
