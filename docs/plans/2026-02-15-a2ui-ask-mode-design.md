# A2UI in Ask Mode — Design Document

## Status: Approved
**Date:** 2026-02-15

## Problem

The Ask chat interface currently renders only plain text and simple widgets (AskRichWidgetCard). Meanwhile, the Action Agent (DetailSheet) has a rich A2UI component system that renders dynamic SwiftUI views from AI-generated JSON. Ask mode should leverage the same system so the AI can respond with rich, interactive UI inline in chat.

## Solution

Integrate the existing A2UI component pipeline into Ask mode by:
1. Adding `respond_with_ui` tool to the `ask-screenshots` edge function
2. Adding 4 new ActionComponent types for richer data visualization
3. Rendering ActionComponent views inline within Ask chat bubbles

## New Component Types

### 1. Price Chart
Line chart showing price history from automation check data.

```json
{
  "type": "priceChart",
  "title": "AirPods Pro Price History",
  "points": [
    { "date": "2026-02-01", "value": 249.99 },
    { "date": "2026-02-08", "value": 229.99 },
    { "date": "2026-02-15", "value": 219.99 }
  ],
  "currency": "USD",
  "target_price": 199.99
}
```

**Rendering:** Swift Charts `LineMark` with optional target price dashed line. Compact height (~180pt) for inline chat display.

### 2. Image Carousel
Horizontal scrollable strip of screenshot thumbnails.

```json
{
  "type": "imageCarousel",
  "screenshot_ids": ["uuid-1", "uuid-2", "uuid-3"],
  "captions": ["Feb 1 check", "Feb 8 check", "Latest"]
}
```

**Rendering:** Horizontal `ScrollView` with `StorageImage` views (~120pt tall). Tap opens full detail.

### 3. Progress Gauge
Circular gauge for tracking progress toward a goal (e.g., price drop target).

```json
{
  "type": "progressGauge",
  "label": "Price Target",
  "current": 219.99,
  "target": 199.99,
  "unit": "USD",
  "subtitle": "12% away from goal"
}
```

**Rendering:** SwiftUI `Gauge` or custom arc view with label and subtitle. Compact (~100pt height).

### 4. Timeline
Vertical timeline of events/checks.

```json
{
  "type": "timeline",
  "items": [
    { "date": "2026-02-15", "title": "Price dropped to $219", "subtitle": "Down $10 from last week", "icon": "arrow.down", "highlighted": true },
    { "date": "2026-02-08", "title": "Price at $229", "subtitle": null, "icon": null, "highlighted": false },
    { "date": "2026-02-01", "title": "Started tracking", "subtitle": "Initial price $249", "icon": "flag.fill", "highlighted": false }
  ]
}
```

**Rendering:** `VStack` with leading vertical line, circles at each node. Highlighted items use accent color.

## Architecture

### Backend Changes (ask-screenshots edge function)

Add `respond_with_ui` tool definition alongside existing tools:

```typescript
{
  name: "respond_with_ui",
  description: "Respond with rich UI components inline in the chat",
  input_schema: {
    type: "object",
    properties: {
      components: {
        type: "array",
        items: { /* ActionComponent JSON schema */ }
      }
    },
    required: ["components"]
  }
}
```

When Claude calls this tool, emit an SSE `components` event:

```
data: {"type":"components","components":[...]}
```

### iOS Changes

**AskViewModel.swift:**
- Add `case "components"` handler to SSE parser (same pattern as ActionAgentViewModel)
- Store components on `LocalChatMessage.components: [ActionComponent]`

**AskView.swift / ChatBubble:**
- When a message has `.components`, render them inline below the text using existing `ActionResultSheet` component renderers
- Reuse `ComponentRendererView` (extract from ActionResultSheet if needed)

**ActionComponent.swift:**
- Add 4 new enum cases: `priceChart`, `imageCarousel`, `progressGauge`, `timeline`
- Add corresponding data structs with `Decodable` conformance

**New renderers (in ActionResultSheet or shared):**
- `PriceChartView` — Swift Charts LineMark
- `ImageCarouselView` — horizontal ScrollView + StorageImage
- `ProgressGaugeView` — Gauge or custom arc
- `TimelineView` — VStack with leading line

## Data Flow

```
User asks question in Ask chat
  → ask-screenshots edge function receives message
  → Claude decides to use respond_with_ui tool
  → Edge function emits SSE: {"type":"components","components":[...]}
  → AskViewModel parses components event
  → Stores [ActionComponent] on LocalChatMessage
  → AskView renders components inline in chat bubble
```

## Scope

- All existing ActionComponent types (header, text, checklist, dataCard, etc.) work in Ask mode too
- No two-phase input flow in Ask mode (that stays in Action Agent only)
- Rich components render read-only in chat bubbles
- Same glass/card styling adapted for chat bubble context
