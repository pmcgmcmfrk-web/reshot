# Collections Tab Overhaul — "Smart Shelves" Design

**Date:** 2026-02-14
**Status:** Active
**Approach:** Smart Shelves — intelligent topic pages with AI-suggested collections

---

## 1. Design Philosophy

Collections becomes the "brain" of Reshot — equal parts organization and intelligence. Zero manual work: smart collections auto-populate by category, AI suggests cross-category groupings, and a weekly digest surfaces patterns the user didn't notice.

**Key decisions:**
- Smart + AI-suggested collections (no manual creation)
- Dashboard drill-down per collection (research-backed: visual + textual multimodal recall)
- Weekly digest drives re-engagement
- Follows existing "Clean Intelligence" design system

---

## 2. Top-Level Collections View

### Layout (top to bottom)

1. **Navigation title** "Collections" with search icon (top-right)
2. **AI Weekly Digest** — full-width glass card (collapsible)
3. **AI-Suggested Collection** — full-width card with accept/dismiss (max 1 visible)
4. **Smart Collection Grid** — 2-column LazyVGrid with mosaic thumbnails

### 2a. Search

- Magnifying glass icon in navigation bar
- Expands inline search field
- Searches across all collections by screenshot title, extracted data, category
- Results as flat list grouped by collection name

### 2b. AI Weekly Digest Card

- Full-width glass card with 3pt accent-gradient left border
- Header: sparkle icon + "Weekly Digest"
- Body: "You captured N screenshots this week across M categories"
- 2-3 bullet highlights (price changes, topic clusters, activity)
- "View Full Digest" link opens digest sheet
- Hidden when no recent activity (< 7 days)

### 2c. AI-Suggested Collection Card

- Full-width, dashed accent border (0.3 opacity)
- Sparkle icon + suggested name in bold
- Brief explanation: "Combines N items from X, Y, Z categories"
- Two pill buttons: Accept (accent gradient fill) / Dismiss (secondary)
- Accept creates collection, adds to grid with animated entrance
- Dismiss hides permanently (stored in UserDefaults)
- Max 1 suggestion visible; queue others
- Spring animation in/out

### 2d. Smart Collection Cards (2-column grid)

- **Mosaic thumbnail area** (100pt height): up to 3 actual screenshot thumbnails side by side, category tint background behind gaps
- **Collection name**: cardTitle (17pt semibold)
- **Meta line**: "N items" + weekly delta ("↑3" in success green)
- Glass card styling matching ScreenshotCard pattern
- Tap → NavigationLink to CollectionDetailView
- Sort: most recently updated first

---

## 3. Collection Detail View (Dashboard Drill-Down)

### Layout (top to bottom)

1. **Header**: collection icon + name + item count + date range
2. **AI Insight Cards** — horizontal scroll of collection-specific insights
3. **Quick Filters** — horizontal chips (date range, source app, price range for products)
4. **Screenshot Grid** — 2-column masonry grid (reuses ScreenshotCard)
5. Tap card → opens existing DetailSheet

### 3a. Header

- Back button (standard NavigationStack)
- Category icon (emoji) + collection name as large title
- Subtitle: "N items · First saved [date] — Last [date]"

### 3b. AI Insight Cards (horizontal ScrollView)

Collection-type-specific insights in compact glass cards:

**Products:**
- "Price Changes" — "2 of 5 products dropped in price"
- "Budget" — "Total tracked: $478.99 · Avg: $95.80"

**Articles:**
- "Reading Time" — "Total: 35 min across 3 articles"
- "Topics" — "All about React & TypeScript"

**Flights/Travel:**
- "Next Trip" — "LH441 in 14 days"

**Receipts:**
- "Spending" — "£24.90 this week"

**Generic fallback:**
- "Activity" — "N new this week"

### 3c. Quick Filters

- Horizontal ScrollView of filter chips
- "All" (default selected), then contextual: source app, date (This week / This month / All time)
- Products get: price range chips ("Under $50", "$50-100", "$100+")

### 3d. Screenshot Grid

- Same 2-column LazyVGrid as Feed tab
- Reuses existing ScreenshotCard component
- Filtered by collection category (+ any active quick filters)
- Tap opens existing DetailSheet

---

## 4. Full Digest Sheet

Presented as a sheet from the Weekly Digest card.

### Layout

- Title: "Weekly Digest" + date range
- Section per active category with:
  - Category icon + name + count
  - Key highlight (e.g., "AirPods Pro 2 dropped $30")
  - Mini thumbnails (horizontal scroll, tappable)
- "Across Collections" section:
  - Cross-category patterns
  - AI-generated observation (e.g., "You're researching a trip to Munich — flight + hotel + events")

---

## 5. Data Model Changes

### ScreenshotCollection (extended)

```swift
struct ScreenshotCollection: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    let name: String
    let type: String          // "smart" | "ai_suggested"
    let category: String?
    let icon: String?
    let createdAt: Date
    var itemCount: Int?
    var recentScreenshots: [Screenshot]?  // For mosaic thumbnails (transient, not persisted)
    var weeklyDelta: Int?                 // New items this week (transient)
}
```

### DemoDataProvider additions

- `demoDigest` — weekly digest data
- `demoSuggestion` — AI-suggested collection
- `screenshotsForCategory(_:)` — filter screenshots by category
- `insightsForCategory(_:)` — category-specific insight data

---

## 6. New Files

| File | Purpose |
|------|---------|
| `CollectionsView.swift` | Rewritten top-level view |
| `CollectionDetailView.swift` | New dashboard drill-down |
| `WeeklyDigestCard.swift` | Digest card component |
| `WeeklyDigestSheet.swift` | Full digest sheet |
| `AISuggestionCard.swift` | AI-suggested collection card |
| `CollectionInsightCard.swift` | Insight cards for detail view |
| `CollectionsViewModel.swift` | Extended with digest/suggestion logic |

---

## 7. Styling Reference

All components use existing design system tokens:
- Glass: `.ultraThinMaterial` + white 0.15 opacity stroke
- Spacing: AppSpacing (xs=4, sm=8, md=12, lg=16, xl=24, xxl=32)
- Typography: AppTypography
- Colors: AppColors with categoryColor() for tints
- Card pattern: same as ScreenshotCard (press scale 0.97, shadow in light, border in dark)
- Corner radius: 16pt cards, 12pt images, 8pt badges
