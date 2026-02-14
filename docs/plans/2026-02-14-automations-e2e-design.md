# End-to-End Automations Design — Price Watch Hero Flow

**Date:** 2026-02-14
**Status:** Approved
**Scope:** Build the automation execution framework + price_watch as first implementation

## Overview

Reshot currently has automation UI, data model, and a `run-automations` Edge Function — but nothing connects them. Automations are created with empty configs, nothing schedules the checker, and no notifications reach the user. This design closes all the gaps for a working end-to-end flow.

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    pg_cron (every 6h)                    │
│                         │                               │
│                         ▼                               │
│              run-automations Edge Function               │
│                         │                               │
│         ┌───────────────┼───────────────┐               │
│         ▼               ▼               ▼               │
│   price_watch      flight_status    restock             │
│   (checker)        (future)         (future)            │
│         │               │               │               │
│         └───────┬───────┘───────────────┘               │
│                 ▼                                        │
│   ┌─ automation_checks table (history) ──┐              │
│   │  automation_id, result, checked_at   │              │
│   └──────────────────────────────────────┘              │
│                 │                                        │
│                 ▼                                        │
│   automations.status → "triggered"                      │
│                 │                                        │
│                 ▼ (Supabase Realtime)                    │
│           iOS app gets update                            │
│                 │                                        │
│                 ▼                                        │
│   Local notification + in-app toast                     │
└─────────────────────────────────────────────────────────┘
```

## Automation Framework

### Two Execution Models

**Model A: Periodic Checkers (Cron)**
Poll for real-world changes via `run-automations` on a schedule.

| Type | Trigger Condition | Screenshot Category |
|------|-------------------|---------------------|
| `price_watch` | Price drops below target / any drop | product |
| `restock` | Item back in stock | product |
| `flight_status` | Delay, gate change, cancellation | flight/travel |
| `expiry_alert` | Coupon/offer expires within N days | coupon, receipt |
| `event_update` | Event date/venue/cancellation change | event |

**Model B: Instant Actions (One-Shot)**
Execute immediately when user taps the action. No cron needed.

| Type | What It Does | Screenshot Category |
|------|-------------|---------------------|
| `add_calendar` | Creates iOS calendar event | flight, event |
| `set_reminder` | Creates iOS reminder | receipt, event, coupon |
| `save_note` | Saves to Apple Notes | recipe, article, any |
| `share_contact` | Shares details to matched contact | flight, event |
| `open_url` | Opens source URL in Safari | any with URL |

### Framework Contract Per Type

1. **Config Populator** (iOS): `screenshot.extractedData` → typed `config` JSONB
2. **Checker** (Edge Function): `{automation, screenshot}` → `{triggered, summary, details}`
3. **Display Renderer** (iOS): `{config, triggerData, checks}` → card UI

Adding a new automation type = add a config builder case + checker prompt case + card renderer case.

## Data Model

### New Table: `automation_checks`

```sql
CREATE TABLE automation_checks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    automation_id UUID NOT NULL REFERENCES automations(id) ON DELETE CASCADE,
    result JSONB NOT NULL,
    triggered BOOLEAN DEFAULT false,
    checked_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_automation_checks_automation_id ON automation_checks(automation_id);
CREATE INDEX idx_automation_checks_checked_at ON automation_checks(checked_at DESC);
```

### Config Shape: `price_watch`

```json
{
  "product_name": "Nike Air Max 90",
  "current_price": "$129.99",
  "target": "any_drop",
  "retailer": "Nike.com",
  "url": "https://nike.com/...",
  "check_frequency": "daily",
  "currency": "USD"
}
```

### Config Population

`AutomationConfigBuilder` maps `screenshot.extractedData` → typed config per automation type. Replaces the current empty `config: "{}"` in `DetailSheet.createAutomation()`.

## Scheduling: pg_cron

Use Supabase pg_cron to invoke `run-automations` every 6 hours:

```sql
SELECT cron.schedule(
    'run-automations',
    '0 */6 * * *',
    $$SELECT net.http_post(
        url := '<SUPABASE_URL>/functions/v1/run-automations',
        headers := jsonb_build_object(
            'Authorization', 'Bearer <SERVICE_ROLE_KEY>',
            'Content-Type', 'application/json'
        ),
        body := '{}'::jsonb
    )$$
);
```

## Notifications: Realtime + Local Notifications

### Why Not APNs

APNs doesn't work in the iOS Simulator. For hackathon demos, we use Supabase Realtime + local notifications — zero cert setup, works in simulator.

### Flow

```
run-automations updates DB: status="triggered"
         │
         ▼
Supabase Realtime delivers change to iOS app
         │
         ├─► App in foreground: in-app toast banner
         │
         └─► Post local notification via UNUserNotificationCenter
             (works in simulator)
             User taps → app opens → Automations tab
```

### Realtime Subscription (Swift)

```swift
let channel = supabase.channel("automation-triggers")
let updates = channel.postgresChange(
    UpdateAction.self,
    schema: "public",
    table: "automations",
    filter: "user_id=eq.\(userId)"
)

for await update in updates {
    if update.record["status"] == "triggered" {
        // Post local notification
        // Show in-app toast if foreground
        // Refresh automations list
    }
}
```

### Deep Link

Notification tap → app opens → navigate to Automations tab → scroll to triggered card.

## Notification UX

### Tab Badge
Automations tab gets a red badge dot when unread triggered automations exist.

### In-App Toast (foreground)
```
┌────────────────────────────────────────┐
│  💰 Price dropped!                      │
│  Nike Air Max 90 → $109.99 (-$20)      │
│                          [View]         │
└────────────────────────────────────────┘
```

### Triggered Card State
Shows price drop amount, new price, and action buttons (Open Link, Dismiss).

### State Machine
```
active → triggered → completed (user dismisses)
active → paused → active (user toggles)
active → expired (past expires_at)
```

## Edge Function Changes

Update `run-automations` to:
1. Insert a row into `automation_checks` for every check (not just triggers)
2. Include richer `trigger_data` with notification-friendly fields
3. Handle the new config structure for price_watch

## Scope: What We Build

- [x] `automation_checks` table + migration
- [x] pg_cron scheduling for `run-automations`
- [x] `AutomationConfigBuilder` — populate config from extracted data
- [x] Fix `DetailSheet.createAutomation()` to use config builder
- [x] Update `run-automations` to write `automation_checks` rows
- [x] Supabase Realtime subscription in `AutomationsViewModel`
- [x] Local notification posting on trigger
- [x] In-app toast banner
- [x] Deep link: notification tap → Automations tab
- [x] Tab badge for unread triggers
- [x] Update demo data to reflect new config shapes

## YAGNI: What We Don't Build

- No APNs / device_tokens (add later for production)
- No sparkline price chart (just "was $X → now $Y")
- No custom frequency picker (hardcode "daily")
- No editing automation config after creation
- No deletion UI (pause/resume/dismiss only)

## Research References

- [Why do people take Screenshots on their Smartphones? (DIS 2023)](https://dl.acm.org/doi/10.1145/3563657.3596067) — 9 themes of screenshot intent
- [iOS 26 screenshot → calendar](https://www.makeuseof.com/this-app-turns-my-screenshots-into-calendar-events-saves-me-time/) — Apple building same pattern natively
