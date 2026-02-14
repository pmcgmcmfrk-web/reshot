# End-to-End Automations Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Make price_watch automations fully functional end-to-end: create with populated config, check on a schedule, notify the user in real-time, and deep link from notifications.

**Architecture:** pg_cron calls run-automations Edge Function every 6 hours. Edge Function checks prices via Gemini + Google Search grounding, writes results to automation_checks table, updates automation status. Supabase Realtime pushes changes to iOS app. App posts local notification + in-app toast. Notification tap deep links to Automations tab.

**Tech Stack:** Supabase (pg_cron, pg_net, Realtime), Deno Edge Functions, Swift/SwiftUI, UNUserNotificationCenter

**Design Doc:** `docs/plans/2026-02-14-automations-e2e-design.md`

---

### Task 1: Database Migration — automation_checks table

**Files:**
- Create: `supabase/migrations/20260214100000_automation_checks.sql`

**Step 1: Write the migration**

```sql
-- automation_checks: stores every check result for audit trail + price history
CREATE TABLE IF NOT EXISTS automation_checks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    automation_id UUID NOT NULL REFERENCES automations(id) ON DELETE CASCADE,
    result JSONB NOT NULL,
    triggered BOOLEAN DEFAULT false,
    checked_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_automation_checks_automation_id
    ON automation_checks(automation_id);
CREATE INDEX IF NOT EXISTS idx_automation_checks_checked_at
    ON automation_checks(checked_at DESC);

-- RLS
ALTER TABLE automation_checks ENABLE ROW LEVEL SECURITY;

-- Users can read checks for their own automations
DO $$ BEGIN
CREATE POLICY "Users read own automation checks" ON automation_checks
    FOR SELECT TO authenticated
    USING (automation_id IN (
        SELECT id FROM automations WHERE user_id = auth.uid()
    ));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- Service role full access (for Edge Functions)
DO $$ BEGIN
CREATE POLICY "Service role full access automation_checks" ON automation_checks
    FOR ALL TO service_role USING (true);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
```

**Step 2: Apply migration**

Run via Supabase MCP: `apply_migration` with the SQL above.

**Step 3: Verify**

Run via Supabase MCP: `execute_sql` → `SELECT count(*) FROM automation_checks;` should return 0.

**Step 4: Commit**

```bash
git add supabase/migrations/20260214100000_automation_checks.sql
git commit -m "feat: add automation_checks table for price history"
```

---

### Task 2: pg_cron + pg_net scheduling

**Files:**
- Create: `supabase/migrations/20260214100100_automation_cron.sql`

**Step 1: Write the cron migration**

This uses Supabase Vault to securely store the service role key and project URL, then schedules a cron job.

```sql
-- Store secrets in Vault (idempotent — will update if exists)
SELECT vault.create_secret(
    'https://YOUR_PROJECT_REF.supabase.co',
    'project_url'
);

-- Schedule run-automations every 6 hours
SELECT cron.schedule(
    'run-automations-check',
    '0 */6 * * *',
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

> **Note:** The `service_role_key` secret must already exist in Vault. If not, add it via Dashboard → Settings → Vault, or run:
> `SELECT vault.create_secret('<SERVICE_ROLE_KEY>', 'service_role_key');`
> Do NOT commit the service role key to the migration file.

**Step 2: Apply migration**

Run via Supabase MCP: `apply_migration` with the SQL above. Or apply via Dashboard SQL editor if Vault secrets need manual setup.

**Step 3: Verify**

Run via Supabase MCP: `execute_sql` → `SELECT * FROM cron.job WHERE jobname = 'run-automations-check';` should show one row with schedule `0 */6 * * *`.

**Step 4: Commit**

```bash
git add supabase/migrations/20260214100100_automation_cron.sql
git commit -m "feat: schedule run-automations via pg_cron every 6h"
```

---

### Task 3: AutomationConfigBuilder (iOS)

**Files:**
- Create: `Reshot/Reshot/Core/AutomationConfigBuilder.swift`
- Modify: `Reshot/Reshot/Features/Detail/DetailSheet.swift:197-216`

**Step 1: Create AutomationConfigBuilder**

This helper maps `screenshot.extractedData` → typed config per automation type. Extensible via switch — adding a new automation type means adding one case.

```swift
import Foundation

enum AutomationConfigBuilder {

    static func build(
        type: String,
        extractedData: [String: AnyCodable]?,
        screenshot: Screenshot
    ) -> [String: AnyCodable] {
        switch type {
        case "price_watch":
            return buildPriceWatch(extractedData: extractedData, screenshot: screenshot)
        case "restock":
            return buildRestock(extractedData: extractedData, screenshot: screenshot)
        case "flight_status":
            return buildFlightStatus(extractedData: extractedData, screenshot: screenshot)
        default:
            return buildGeneric(extractedData: extractedData, screenshot: screenshot)
        }
    }

    // MARK: - Price Watch

    private static func buildPriceWatch(
        extractedData: [String: AnyCodable]?,
        screenshot: Screenshot
    ) -> [String: AnyCodable] {
        var config: [String: AnyCodable] = [:]

        config["product_name"] = extractedData?["product_name"]
            ?? screenshot.title.map { .string($0) }
            ?? .string("Unknown Product")

        // Try multiple price field names from process-screenshot output
        let priceValue = extractedData?["price"]
            ?? extractedData?["current_price"]
            ?? extractedData?["live_price"]
        config["current_price"] = priceValue ?? .string("Unknown")

        config["target"] = .string("any_drop")

        config["retailer"] = extractedData?["retailer"]
            ?? extractedData?["store"]
            ?? .string("Unknown")

        if let url = screenshot.sourceUrl {
            config["url"] = .string(url)
        }

        config["check_frequency"] = .string("daily")
        config["currency"] = extractedData?["live_currency"]
            ?? extractedData?["currency"]
            ?? .string("USD")

        return config
    }

    // MARK: - Restock

    private static func buildRestock(
        extractedData: [String: AnyCodable]?,
        screenshot: Screenshot
    ) -> [String: AnyCodable] {
        var config: [String: AnyCodable] = [:]

        config["product_name"] = extractedData?["product_name"]
            ?? screenshot.title.map { .string($0) }
            ?? .string("Unknown Product")

        config["retailer"] = extractedData?["retailer"] ?? .string("Unknown")

        if let url = screenshot.sourceUrl {
            config["url"] = .string(url)
        }

        config["check_frequency"] = .string("daily")

        return config
    }

    // MARK: - Flight Status

    private static func buildFlightStatus(
        extractedData: [String: AnyCodable]?,
        screenshot: Screenshot
    ) -> [String: AnyCodable] {
        var config: [String: AnyCodable] = [:]

        config["product_name"] = extractedData?["flight_number"].map { flightNum in
            let airline = extractedData?["airline"]?.stringValue ?? ""
            return .string("Flight \(flightNum.stringValue ?? "") · \(airline)")
        } ?? screenshot.title.map { .string($0) } ?? .string("Unknown Flight")

        config["flight_number"] = extractedData?["flight_number"]
        config["airline"] = extractedData?["airline"]
        config["date"] = extractedData?["date"]
        config["departure"] = extractedData?["departure"]
        config["arrival"] = extractedData?["arrival"]
        config["passenger"] = extractedData?["passenger"]
        config["check_frequency"] = .string("hourly")

        return config
    }

    // MARK: - Generic fallback

    private static func buildGeneric(
        extractedData: [String: AnyCodable]?,
        screenshot: Screenshot
    ) -> [String: AnyCodable] {
        var config: [String: AnyCodable] = [:]
        config["product_name"] = screenshot.title.map { .string($0) } ?? .string("Automation")
        config["check_frequency"] = .string("daily")
        return config
    }
}
```

**Step 2: Update DetailSheet.createAutomation()**

Replace `DetailSheet.swift` lines 211-216 — change `"config": "{}"` to use the builder:

```swift
private func createAutomation(type: String) {
    Task {
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id
            let config = AutomationConfigBuilder.build(
                type: type,
                extractedData: screenshot.extractedData,
                screenshot: screenshot
            )
            try await SupabaseManager.shared.client
                .from("automations")
                .insert([
                    "user_id": AnyCodable.string(userId.uuidString),
                    "screenshot_id": AnyCodable.string(screenshot.id.uuidString),
                    "type": AnyCodable.string(type),
                    "status": AnyCodable.string("active"),
                    "config": AnyCodable.dictionary(config),
                ])
                .execute()
        } catch {
            print("Error creating automation: \(error)")
        }
    }
}
```

> **Important:** The Supabase Swift SDK's `.insert()` accepts `Encodable` values. `AnyCodable` already conforms to `Encodable`. If the insert call has type issues, use a simple `[String: AnyEncodable]` wrapper or encode config as a JSON string first. Test and adjust as needed.

**Step 3: Add file to Xcode project**

Add `AutomationConfigBuilder.swift` to the Xcode project's `Core` group. Ensure it compiles.

**Step 4: Build and verify**

Run: `xcodebuild -project Reshot/Reshot.xcodeproj -scheme Reshot -sdk iphonesimulator -quiet build`

Expected: Build succeeds. No errors.

**Step 5: Commit**

```bash
git add Reshot/Reshot/Core/AutomationConfigBuilder.swift
git add Reshot/Reshot/Features/Detail/DetailSheet.swift
git add Reshot/Reshot.xcodeproj/project.pbxproj
git commit -m "feat: populate automation config from screenshot extracted data"
```

---

### Task 4: Update run-automations Edge Function

**Files:**
- Modify: `supabase/functions/run-automations/index.ts`

**Step 1: Add automation_checks insert after every check**

After each call to `checkAutomation()`, insert a row into `automation_checks`:

In the `try` block (after line 209), add before the if/else:

```typescript
// Insert check record for history/audit
await supabase.from("automation_checks").insert({
    automation_id: automation.id,
    result: {
        summary: checkResult.summary,
        ...checkResult.details,
    },
    triggered: checkResult.triggered,
});
```

In the `catch` block (after line 240), add:

```typescript
// Record failed check
await supabase.from("automation_checks").insert({
    automation_id: automation.id,
    result: { error: String(error) },
    triggered: false,
});
```

**Step 2: Enrich trigger_data with notification-friendly fields**

Update the trigger_data write (lines 219-224) to include fields the iOS notification needs:

```typescript
trigger_data: {
    summary: checkResult.summary,
    ...checkResult.details,
    checked_at: new Date().toISOString(),
    // Notification-friendly fields
    notification_title: buildNotificationTitle(automation, checkResult),
    notification_body: buildNotificationBody(automation, screenshot, checkResult),
},
```

Add helper functions before `Deno.serve()`:

```typescript
function buildNotificationTitle(automation: AutomationRow, result: CheckResult): string {
    switch (automation.type) {
        case "price_watch":
            return result.triggered ? "Price dropped!" : "Price unchanged";
        case "restock":
            return result.triggered ? "Back in stock!" : "Still unavailable";
        case "flight_status":
            return result.triggered ? "Flight update!" : "Flight on time";
        default:
            return result.triggered ? "Automation triggered!" : "No changes";
    }
}

function buildNotificationBody(
    automation: AutomationRow,
    screenshot: ScreenshotRow,
    result: CheckResult
): string {
    const name = (automation.config as Record<string, string>).product_name
        || screenshot.title
        || "Item";
    if (result.triggered) {
        const details = result.details as Record<string, string>;
        if (automation.type === "price_watch" && details.current_value) {
            return `${name} → ${details.current_value}`;
        }
        return `${name}: ${result.summary}`;
    }
    return `${name}: ${result.summary}`;
}
```

**Step 3: Deploy and verify**

Deploy: `supabase functions deploy run-automations`

Verify by invoking manually (curl or Supabase dashboard). Check that `automation_checks` table has rows.

**Step 4: Commit**

```bash
git add supabase/functions/run-automations/index.ts
git commit -m "feat: write automation_checks history + notification-friendly trigger data"
```

---

### Task 5: Realtime Subscription in AutomationsViewModel

**Files:**
- Modify: `Reshot/Reshot/Features/Automations/AutomationsViewModel.swift`

**Step 1: Add Realtime channel and triggered state**

Replace the entire file with:

```swift
import Foundation
import Supabase
import Realtime

@MainActor
final class AutomationsViewModel: ObservableObject {
    @Published var automations: [Automation] = []
    @Published var isLoading = false
    @Published var latestTrigger: Automation? = nil  // for toast notification
    @Published var unreadTriggerCount: Int = 0

    var isDemoMode = false
    private var realtimeChannel: RealtimeChannelV2?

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

            // Count existing unread triggers
            unreadTriggerCount = automations.filter { $0.status == "triggered" }.count
        } catch {
            print("Error loading automations: \(error)")
        }
        isLoading = false
    }

    func subscribeToChanges() async {
        guard !isDemoMode else { return }

        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id

            let channel = SupabaseManager.shared.client.realtimeV2.channel("automation-triggers")
            let updates = channel.postgresChange(
                UpdateAction.self,
                schema: "public",
                table: "automations",
                filter: "user_id=eq.\(userId)"
            )

            await channel.subscribe()
            self.realtimeChannel = channel

            for await update in updates {
                await handleRealtimeUpdate(update)
            }
        } catch {
            print("Realtime subscription error: \(error)")
        }
    }

    func unsubscribe() async {
        if let channel = realtimeChannel {
            await SupabaseManager.shared.client.realtimeV2.removeChannel(channel)
            realtimeChannel = nil
        }
    }

    func clearUnreadCount() {
        unreadTriggerCount = 0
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

    func dismissAutomation(_ automation: Automation) async {
        if isDemoMode { return }
        do {
            try await SupabaseManager.shared.client
                .from("automations")
                .update(["status": "completed"])
                .eq("id", value: automation.id)
                .execute()
            if let idx = automations.firstIndex(where: { $0.id == automation.id }) {
                automations[idx].status = "completed"
            }
        } catch {
            print("Error dismissing automation: \(error)")
        }
    }

    // MARK: - Realtime Handling

    private func handleRealtimeUpdate(_ update: UpdateAction) async {
        // Try to decode the updated automation
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let data = try JSONSerialization.data(withJSONObject: update.record)
            let updated = try decoder.decode(Automation.self, from: data)

            // Update local list
            if let idx = automations.firstIndex(where: { $0.id == updated.id }) {
                automations[idx] = updated
            } else {
                automations.insert(updated, at: 0)
            }

            // If newly triggered, notify
            if updated.status == "triggered" {
                latestTrigger = updated
                unreadTriggerCount += 1
                await postLocalNotification(for: updated)
            }
        } catch {
            // Fallback: just reload
            print("Failed to decode realtime update: \(error)")
            await loadAutomations()
        }
    }

    private func postLocalNotification(for automation: Automation) async {
        let content = UNMutableNotificationContent()

        // Use notification-friendly fields from trigger_data if available
        let title = automation.triggerData?["notification_title"]?.stringValue
            ?? notificationTitle(for: automation)
        let body = automation.triggerData?["notification_body"]?.stringValue
            ?? notificationBody(for: automation)

        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["automation_id": automation.id.uuidString]

        let request = UNNotificationRequest(
            identifier: automation.id.uuidString,
            content: content,
            trigger: nil  // deliver immediately
        )

        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            print("Failed to post local notification: \(error)")
        }
    }

    private func notificationTitle(for automation: Automation) -> String {
        switch automation.type {
        case "price_watch": return "Price dropped!"
        case "restock": return "Back in stock!"
        case "flight_status": return "Flight update!"
        default: return "Automation triggered!"
        }
    }

    private func notificationBody(for automation: Automation) -> String {
        let name = automation.config?["product_name"]?.stringValue ?? "Item"
        if let newPrice = automation.triggerData?["current_value"]?.stringValue {
            return "\(name) → \(newPrice)"
        }
        return automation.triggerData?["summary"]?.stringValue ?? "\(name) has an update"
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -project Reshot/Reshot.xcodeproj -scheme Reshot -sdk iphonesimulator -quiet build`

> **Note:** If `import Realtime` causes issues, it may not be needed — the Supabase Swift SDK re-exports Realtime types. Try removing that import if it doesn't compile. The `UpdateAction`, `RealtimeChannelV2` types come from the Supabase package.

**Step 3: Commit**

```bash
git add Reshot/Reshot/Features/Automations/AutomationsViewModel.swift
git commit -m "feat: Realtime subscription + local notifications for automation triggers"
```

---

### Task 6: Notification Permission + Deep Link Setup

**Files:**
- Modify: `Reshot/Reshot/ReshotApp.swift`
- Modify: `Reshot/Reshot/ContentView.swift`

**Step 1: Request notification permission in ReshotApp**

Add notification permission request in `ReshotApp.swift`. Inside the `.task` modifier (after `guard !isDemoMode else { return }`, around line 37), add:

```swift
// Request notification permission
UNUserNotificationCenter.current().requestAuthorization(
    options: [.alert, .sound, .badge]
) { _, _ in }
```

Also add `import UserNotifications` at the top of the file.

**Step 2: Add deep link state to ContentView**

Add `@State private var selectedTab = 0` to `ContentView` and make the TabView selection-bound. Also add `@StateObject` for shared view model:

Replace `ContentView` body to use programmatic tab selection:

```swift
import SwiftUI

struct ContentView: View {
    @StateObject private var screenshotMonitor = ScreenshotMonitor()
    @StateObject private var automationsViewModel = AutomationsViewModel()
    @Environment(\.isDemoMode) private var isDemoMode
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "square.grid.2x2")
                }
                .tag(0)

            CollectionsView()
                .tabItem {
                    Label("Collections", systemImage: "folder")
                }
                .tag(1)

            AutomationsView(viewModel: automationsViewModel)
                .tabItem {
                    Label("Automations", systemImage: "bolt")
                }
                .badge(automationsViewModel.unreadTriggerCount)
                .tag(2)

            AskView()
                .tabItem {
                    Label("Ask", systemImage: "bubble.left")
                }
                .tag(3)
        }
        .tint(AppColors.accentPrimary)
        .onAppear {
            let appearance = UITabBarAppearance()
            appearance.configureWithDefaultBackground()
            appearance.backgroundEffect = UIBlurEffect(style: .systemThinMaterial)
            UITabBar.appearance().scrollEdgeAppearance = appearance
            UITabBar.appearance().standardAppearance = appearance

            if !isDemoMode {
                screenshotMonitor.startMonitoring()
            }
        }
        .onChange(of: selectedTab) { newTab in
            if newTab == 2 {
                automationsViewModel.clearUnreadCount()
            }
        }
        .environmentObject(screenshotMonitor)
        .environmentObject(automationsViewModel)
        .overlay(alignment: .top) {
            // In-app toast for triggered automation
            if let trigger = automationsViewModel.latestTrigger {
                AutomationToastBanner(automation: trigger) {
                    selectedTab = 2
                    automationsViewModel.latestTrigger = nil
                } onDismiss: {
                    automationsViewModel.latestTrigger = nil
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.spring(response: 0.4), value: automationsViewModel.latestTrigger?.id)
                .padding(.top, 50)
            }
        }
    }
}
```

**Step 3: Update AutomationsView to accept external viewModel**

Change `AutomationsView` to accept the viewModel as a parameter instead of creating its own:

```swift
struct AutomationsView: View {
    @ObservedObject var viewModel: AutomationsViewModel
    @Environment(\.isDemoMode) private var isDemoMode
    @State private var selectedTab = 0
    // ... rest stays the same
```

Remove the `@StateObject private var viewModel = AutomationsViewModel()` line. The `.task` modifier stays the same but also starts the Realtime subscription:

```swift
.task {
    viewModel.isDemoMode = isDemoMode
    await viewModel.loadAutomations()
    await viewModel.subscribeToChanges()
}
```

**Step 4: Build and verify**

Build the project. Expect compiler errors from `AutomationToastBanner` (created in next task). Comment it out temporarily if needed to verify the rest compiles.

**Step 5: Commit**

```bash
git add Reshot/Reshot/ReshotApp.swift
git add Reshot/Reshot/ContentView.swift
git add Reshot/Reshot/Features/Automations/AutomationsView.swift
git add Reshot/Reshot.xcodeproj/project.pbxproj
git commit -m "feat: notification permission, deep link tab selection, Realtime subscription startup"
```

---

### Task 7: In-App Toast Banner

**Files:**
- Create: `Reshot/Reshot/Components/AutomationToastBanner.swift`

**Step 1: Create the toast banner component**

```swift
import SwiftUI

struct AutomationToastBanner: View {
    let automation: Automation
    let onTap: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            Text(iconForType(automation.type))
                .font(.system(size: 24))

            VStack(alignment: .leading, spacing: 2) {
                Text(titleText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColors.textPrimary)
                Text(bodyText)
                    .font(.system(size: 13))
                    .foregroundColor(AppColors.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Button("View") {
                onTap()
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(AppColors.accentPrimary)
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, AppSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    colorScheme == .dark ? .white.opacity(0.15) : .white.opacity(0.4),
                    lineWidth: 0.5
                )
        )
        .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
        .padding(.horizontal, AppSpacing.lg)
        .onAppear {
            // Auto-dismiss after 5 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                withAnimation { onDismiss() }
            }
        }
    }

    private var titleText: String {
        automation.triggerData?["notification_title"]?.stringValue ?? "Automation triggered!"
    }

    private var bodyText: String {
        let name = automation.config?["product_name"]?.stringValue ?? "Item"
        if let newPrice = automation.triggerData?["current_value"]?.stringValue {
            return "\(name) → \(newPrice)"
        }
        return automation.triggerData?["summary"]?.stringValue ?? name
    }

    private func iconForType(_ type: String) -> String {
        switch type {
        case "price_watch": return "💰"
        case "restock": return "🔔"
        case "flight_status": return "✈️"
        default: return "⚡"
        }
    }
}
```

**Step 2: Add to Xcode project, build, verify**

Add file to Xcode project's Components group. Build:
`xcodebuild -project Reshot/Reshot.xcodeproj -scheme Reshot -sdk iphonesimulator -quiet build`

**Step 3: Commit**

```bash
git add Reshot/Reshot/Components/AutomationToastBanner.swift
git add Reshot/Reshot.xcodeproj/project.pbxproj
git commit -m "feat: in-app toast banner for automation triggers"
```

---

### Task 8: Notification Tap → Deep Link Handler

**Files:**
- Modify: `Reshot/Reshot/ReshotApp.swift`

**Step 1: Add UNUserNotificationCenterDelegate**

Add an AppDelegate class to handle notification taps. In `ReshotApp.swift`, add:

```swift
// Add at top of file
import UserNotifications

// Add before ReshotApp struct
class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // Show notification even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        return [.banner, .sound]
    }

    // Handle notification tap
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        if let automationId = userInfo["automation_id"] as? String {
            // Post notification for ContentView to handle
            NotificationCenter.default.post(
                name: .automationDeepLink,
                object: nil,
                userInfo: ["automation_id": automationId]
            )
        }
    }
}

extension Notification.Name {
    static let automationDeepLink = Notification.Name("automationDeepLink")
}
```

In the `ReshotApp` struct, add the delegate:

```swift
@main
struct ReshotApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    // ... rest stays the same
```

**Step 2: Handle deep link in ContentView**

Add a `.onReceive` modifier in `ContentView` to switch tabs when the notification is tapped:

```swift
.onReceive(NotificationCenter.default.publisher(for: .automationDeepLink)) { notification in
    selectedTab = 2  // Switch to Automations tab
    automationsViewModel.clearUnreadCount()
}
```

**Step 3: Build and verify**

Build the project. Run in simulator. Verify notification permission prompt appears on first launch.

**Step 4: Commit**

```bash
git add Reshot/Reshot/ReshotApp.swift
git add Reshot/Reshot/ContentView.swift
git commit -m "feat: notification tap deep links to Automations tab"
```

---

### Task 9: Deploy + Manual End-to-End Test

This is a verification task. No new code — just testing the full flow.

**Step 1: Deploy the updated Edge Function**

```bash
cd supabase && supabase functions deploy run-automations
```

**Step 2: Ensure an active automation exists**

Either create one through the app (screenshot a product → tap "Track Price Drop") or insert directly:

```sql
INSERT INTO automations (user_id, screenshot_id, type, status, config)
VALUES (
    '<your-user-id>',
    '<a-screenshot-id>',
    'price_watch',
    'active',
    '{"product_name": "Nike Air Max 90", "current_price": "$129.99", "target": "any_drop", "retailer": "Nike.com", "check_frequency": "daily"}'::jsonb
);
```

**Step 3: Manually invoke run-automations**

```bash
curl -X POST 'https://YOUR_PROJECT_REF.supabase.co/functions/v1/run-automations' \
  -H 'Authorization: Bearer <SERVICE_ROLE_KEY>' \
  -H 'Content-Type: application/json'
```

**Step 4: Verify end-to-end**

Check:
- [ ] `automation_checks` table has a new row
- [ ] If triggered: `automations` row has `status = 'triggered'` and `trigger_data` is populated
- [ ] If app is open: toast banner appears + Automations tab badge shows
- [ ] If app is in background: local notification appears
- [ ] Tapping notification opens app → Automations tab

**Step 5: Final commit**

```bash
git add -A
git commit -m "feat: end-to-end automations pipeline — price watch hero flow"
```

---

## Summary of All Files Changed

| File | Action | Purpose |
|------|--------|---------|
| `supabase/migrations/20260214100000_automation_checks.sql` | Create | automation_checks table + RLS |
| `supabase/migrations/20260214100100_automation_cron.sql` | Create | pg_cron + pg_net scheduling |
| `Reshot/Reshot/Core/AutomationConfigBuilder.swift` | Create | Maps extracted data → typed config |
| `Reshot/Reshot/Components/AutomationToastBanner.swift` | Create | In-app toast for triggers |
| `supabase/functions/run-automations/index.ts` | Modify | Write check history + notification fields |
| `Reshot/Reshot/Features/Automations/AutomationsViewModel.swift` | Modify | Realtime + local notifications |
| `Reshot/Reshot/Features/Automations/AutomationsView.swift` | Modify | Accept external viewModel |
| `Reshot/Reshot/ContentView.swift` | Modify | Tab selection + badge + toast overlay |
| `Reshot/Reshot/ReshotApp.swift` | Modify | Notification permission + deep link |
| `Reshot/Reshot/Features/Detail/DetailSheet.swift` | Modify | Use config builder |
