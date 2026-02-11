# Reshot - Design V2: "Clean Intelligence"

**Date:** 2026-02-11
**Status:** Active — replaces dark-only "Midnight Aurora" theme
**Direction:** Light-first, auto dark mode, image-hero cards, Apple-native feel

---

## 1. Design Philosophy

Let the screenshots be the hero. Everything else — typography, spacing, colours — exists to frame the content, not compete with it. The app should feel like Apple designed it.

**Principles:**
- Image-first: screenshots take 70%+ of card space
- System-native: SF Pro, system colours, native materials
- Breathing room: generous spacing, no cramped layouts
- Smart colour: purple accent for AI/intelligence, category tints for context
- Auto appearance: respect system light/dark mode

---

## 2. Color System (Light + Dark)

### Semantic Tokens (use these, not raw hex)

| Token | Light | Dark | Usage |
|---|---|---|---|
| `background` | `#FFFFFF` | `#000000` | Primary background |
| `backgroundSecondary` | `#F2F2F7` | `#1C1C1E` | Grouped/card backgrounds |
| `backgroundTertiary` | `#FFFFFF` | `#2C2C2E` | Elevated surfaces |
| `cardBackground` | `#FFFFFF` | `#1C1C1E` | Card surfaces |
| `textPrimary` | `#000000` | `#FFFFFF` | Headings, titles |
| `textSecondary` | `#3C3C43` (60%) | `#EBEBF5` (60%) | Subtitles, timestamps |
| `textTertiary` | `#3C3C43` (30%) | `#EBEBF5` (30%) | Disabled, hints |
| `separator` | `#3C3C43` (12%) | `#545458` (24%) | Dividers |
| `accentPrimary` | `#7C5CFC` | `#8B6FFF` | Primary actions, active states |
| `accentSecondary` | `#3B82F6` | `#5B9BFF` | Links, secondary highlights |
| `accentGradient` | `#7C5CFC → #3B82F6` | `#8B6FFF → #5B9BFF` | CTAs, processing animations |
| `success` | `#34C759` | `#30D158` | Active automations, price drops |
| `warning` | `#FF9500` | `#FFB340` | Expiring items |
| `danger` | `#FF3B30` | `#FF453A` | Errors, failed |

### Category Badge Colors

| Category | Light Tint | Dark Tint |
|---|---|---|
| Product | `#7C5CFC` (10% bg) | `#8B6FFF` (15% bg) |
| Article | `#3B82F6` (10% bg) | `#5B9BFF` (15% bg) |
| Travel | `#06B6D4` (10% bg) | `#22D3EE` (15% bg) |
| Recipe | `#F59E0B` (10% bg) | `#FBBF24` (15% bg) |
| Social | `#EC4899` (10% bg) | `#F472B6` (15% bg) |
| Event | `#F97316` (10% bg) | `#FB923C` (15% bg) |
| Finance | `#10B981` (10% bg) | `#34D399` (15% bg) |
| Other | `#6B7280` (10% bg) | `#9CA3AF` (15% bg) |

Badge style: rounded pill, tinted background + bold text in category colour.

---

## 3. Typography

Use SF Pro (system font). Dynamic Type enabled.

| Style | Weight | Size | Usage |
|---|---|---|---|
| `largeTitle` | Bold | 34pt | Screen titles (Feed, Collections, etc.) |
| `title2` | Bold | 22pt | Section headers |
| `headline` | Semibold | 17pt | Card titles |
| `subheadline` | Regular | 15pt | Card subtitles, extracted data |
| `footnote` | Regular | 13pt | Timestamps, captions |
| `caption2` | Regular | 11pt | Badge text |

---

## 4. Spacing & Layout

- **Base grid:** 8pt
- **Screen horizontal padding:** 16pt
- **Card padding:** 12pt
- **Card gap (in grid):** 8pt
- **Card corner radius:** 16pt
- **Badge corner radius:** 8pt (full pill)
- **Thumbnail corner radius:** 12pt (top corners), 0 (bottom, bleeds into card info)

---

## 5. Feed Tab — 2-Column Masonry Grid

The heart of the app. Pinterest-style variable-height grid.

### Layout

```
+------ Screen ------+
| Reshot        [⚙️]  |
| [All] [Products] [Articles] [Travel] ...  <- horizontal scroll chips
|                     |
| +--------+ +--------+
| |        | |        |
| | Screen | | Screen |
| | shot   | | shot   |  <- image fills card, variable height
| |        | |        |
| |--------|  |--------|
| |🟣 Product| |🔵 Article|  <- category badge
| |Nike Air  | |React Pat..|  <- title (max 2 lines)
| |$129.99   | |medium.com |  <- subtitle
| +--------+ +--------+
|                     |
| +--------+ +--------+
| |        | |        |
| | ...    | | ...    |
```

### Card Component (ScreenshotCard)

```
+---------------------------+
|                           |
|   Screenshot Image        |  <- fills width, natural aspect ratio
|   (rounded top corners)   |     max height: 280pt
|                           |
+---------------------------+
| [🟣 Product]  · 2m ago    |  <- badge + relative timestamp
| Nike Air Max 90           |  <- title (semibold, max 2 lines)
| Nike.com · $129.99        |  <- subtitle (secondary text)
+---------------------------+
```

- Card: `cardBackground`, corner radius 16pt, subtle shadow in light mode (`0 2 8 rgba(0,0,0,0.08)`), no shadow in dark (use 1pt border `separator`)
- Image: aspect fill, top corners rounded, bottom flat (bleeds into info area)
- 12pt padding on info section
- Category badge: tiny pill, top-left of info area

### Processing Card (new screenshot detected)

Same layout but:
- Image area shows blurred/dimmed thumbnail
- Shimmer gradient overlay (accentGradient, animated left-to-right)
- Instead of title: "Analyzing..." in textSecondary
- Pulse animation on the gradient

### Empty State

```
+---------------------------+
|                           |
|     [soft gradient        |
|      camera icon,         |
|      purple → blue]       |
|                           |
|  Take a screenshot        |
|  anywhere — we'll         |
|  handle the rest          |
|                           |
|  Your screenshots will    |
|  appear here with AI      |
|  analysis and actions.    |
+---------------------------+
```

---

## 6. Collections Tab

### Smart Collections Grid (2 columns)

```
+---------------------------+
| Collections         [+]   |
|                           |
| +--------+ +--------+    |
| | 🟣     | | 🔵     |    |
| | [stack  | | [stack  |    |  <- 3 stacked screenshot previews (fanned)
| |  of 3]  | |  of 3]  |    |
| |         | |         |    |
| | Products| | Articles|    |
| | 12 items| | 8 items |    |
| +--------+ +--------+    |
```

### AI Insight Banner

```
+-----------------------------------+
| ✨ You saved 4 articles about     |
|    "TypeScript" this week         |
|    [View Summary →]               |
+-----------------------------------+
```

- Light: white card with subtle purple left border (3pt) + light purple tinted background
- Dark: backgroundTertiary with purple left border + subtle gradient glow

---

## 7. Automations Tab

### Automation Card

```
+-----------------------------------+
| [thumb] Nike Air Max 90           |
|         Nike.com                  |
|                                   |
| 📉 Price Drop Watch              |  <- automation type icon + label
| Current: $129.99 · Target: Any   |
| 🟢 Active · Checking daily       |
|                                   |
| [Edit]            [Pause]         |
+-----------------------------------+
```

- Segment control: Active | History
- Active dot: `success` colour
- Card style same as Feed cards but horizontal layout (thumbnail left, info right)

---

## 8. Ask Tab (Chat)

Keep the existing orb animation — it's great.

### Light Mode Adjustments
- Orb: softer purple glow on white background
- User messages: `backgroundSecondary` (grey) bubble, right-aligned
- AI messages: white bubble with thin `separator` border, left-aligned, `accentPrimary` left accent bar (3pt)
- Suggestion chips: `backgroundSecondary` pills with `textSecondary` text

### Inline Screenshot References
When Claude references a screenshot in a response:
```
+-----------------------------------+
| [mini thumb] Nike Air Max 90      |
|              Saved 2 days ago     |
+-----------------------------------+
```
Tappable — opens detail sheet.

### Inline Action Buttons
```
| [Track this price?] [Open URL]   |
```
Pill buttons in accentPrimary, below the relevant response paragraph.

---

## 9. Detail Sheet (Bottom Sheet → 95% height)

```
+-----------------------------------+
| ─── (drag handle)                 |
|                                   |
| +-------------------------------+ |
| |                               | |
| |    Full Screenshot            | |
| |    (pinch to zoom)            | |
| |                               | |
| +-------------------------------+ |
|                                   |
| [🟣 Product]                      |
| Nike Air Max 90                   |  <- large title
| Nike.com                          |  <- subtitle
|                                   |
| ┌─ Extracted Data ─────────────┐  |
| │ Price      $129.99            │  |
| │ Color      White/Black        │  |
| │ Size       Available          │  |
| │ URL        nike.com/...       │  |
| └───────────────────────────────┘  |
|                                   |
| Suggested Actions                 |
| ┌───────────────────────────────┐ |
| │ 📉 Track Price Drop        → │ |
| │ 🔗 Open in Browser         → │ |
| │ 📤 Share                    → │ |
| └───────────────────────────────┘ |
|                                   |
| 📁 In: Products                   |
| 🕐 Feb 11, 2026 at 9:41 PM       |
+-----------------------------------+
```

- Extracted data: grouped in a rounded rect (backgroundSecondary)
- Actions: list rows with chevrons, tappable
- Full bleed image at top

---

## 10. SwiftUI Implementation Notes

### Color Scheme Support

```swift
// Theme/Colors.swift
import SwiftUI

enum AppColors {
    static let accentPrimary = Color("AccentPrimary") // defined in asset catalog
    static let accentSecondary = Color("AccentSecondary")
    
    // Use system semantic colors for auto light/dark
    static let background = Color(.systemBackground)
    static let backgroundSecondary = Color(.secondarySystemBackground)
    static let backgroundTertiary = Color(.tertiarySystemBackground)
    static let cardBackground = Color(.secondarySystemGroupedBackground)
    static let textPrimary = Color(.label)
    static let textSecondary = Color(.secondaryLabel)
    static let textTertiary = Color(.tertiaryLabel)
    static let separator = Color(.separator)
}
```

### Masonry Grid

Use a `LazyVGrid` with two flexible columns, or a custom `WaterfallGrid` package for true masonry. For hackathon speed, two equal columns with `LazyVGrid` + varying image heights works well enough:

```swift
let columns = [
    GridItem(.flexible(), spacing: 8),
    GridItem(.flexible(), spacing: 8)
]

LazyVGrid(columns: columns, spacing: 8) {
    ForEach(screenshots) { screenshot in
        ScreenshotCard(screenshot: screenshot)
    }
}
```

### Card Shadows

```swift
// Light mode: soft shadow
// Dark mode: subtle border
.shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.08), radius: 8, y: 2)
.overlay(
    RoundedRectangle(cornerRadius: 16)
        .stroke(colorScheme == .dark ? Color(.separator) : .clear, lineWidth: 0.5)
)
```

### Glassmorphism (for Ask tab orb, processing states)

```swift
.background(.ultraThinMaterial)
.clipShape(RoundedRectangle(cornerRadius: 16))
```

---

## 11. Tab Bar

Standard SwiftUI `TabView` with SF Symbols:

| Tab | Icon | Active Icon |
|---|---|---|
| Feed | `square.grid.2x2` | `square.grid.2x2.fill` |
| Collections | `folder` | `folder.fill` |
| Automations | `bolt` | `bolt.fill` |
| Ask | `bubble.left` | `bubble.left.fill` |

Active tint: `accentPrimary`

---

## 12. Animations

| Element | Animation |
|---|---|
| New card appearing | Scale from 0.95 + fade in (0.3s spring) |
| Processing shimmer | Linear gradient sweep left→right (1.5s repeat) |
| Ask orb | Radial pulse, breathing scale 0.9→1.1 (2s ease-in-out repeat) |
| Detail sheet | Native `.sheet` presentation |
| Category badge | Fade in after image loads (0.2s) |
| Tab switch | Native TabView crossfade |

---

## Reference Apps Summary

| App | What to steal |
|---|---|
| **Pixel Screenshots** | Grid layout, screenshot-as-hero, AI text below |
| **Pinterest** | Masonry variable-height grid, image-first cards |
| **Things 3** | Spacing, typography, card clarity |
| **Flighty** | Data-dense dark cards, accent colour usage |
| **Apple Photos** | Light/dark transitions, native feel |
| **ChatGPT iOS** | Chat bubble layout, suggestion chips |
| **Perplexity** | Inline citations in AI responses |
