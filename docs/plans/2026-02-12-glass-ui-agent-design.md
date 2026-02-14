# Reshot — Glass UI + Agentic Ask Mode Design

## Date: 2026-02-12

## Overview
Transform Reshot's UI to a frosted glass aesthetic (Apple-style `.ultraThinMaterial`) and rewrite the Ask mode edge function using Anthropic Agent SDK for a full agentic experience with tool-use visibility.

## 1. Frosted Glass UI System

### Material Palette
- **Cards:** `.ultraThinMaterial` + 0.5pt white/separator border, 16pt corner radius
- **Tab Bar:** `.regularMaterial` with subtle top separator
- **Input Bars:** `.thinMaterial` with rounded corners
- **Sheets:** `.ultraThinMaterial` background
- **Chips/Badges:** `.ultraThinMaterial` with category tint overlay (10% opacity)

### Depth Layers
- Layer 0: System background (opaque base)
- Layer 1: Glass cards (material + shadow)
- Layer 2: Glass overlays (sheets, modals)
- Layer 3: Glass input bar (pinned, material)

### Mode Behavior
- **Light:** White tint materials, soft shadows (0 2 8 rgba(0,0,0,0.06))
- **Dark:** Dark tint materials, no shadows, 0.5pt separator borders

## 2. Screen-by-Screen Changes

### Feed Tab
- Screenshot cards: glass material background
- Filter chips: glass material, selected = accent gradient fill
- Card press: scale(0.97) spring animation

### Collections Tab
- Collection cards: glass material with category-tinted gradient preview
- AI Insight Banner: glass card with gradient left border
- Empty state: glass card container

### Detail Sheet
- Full glass background
- Extracted data: grouped glass sections with icons
- Action rows: glass material with hover states
- Metadata: glass footer

### Ask Tab (Full Rewrite)
- Welcome: glass card with ThinkingOrb, frosted suggestion chips
- Agent thinking: pulsing orb + glass status card
- Tool execution: expandable glass cards per tool call
- Streaming: glass assistant bubble with live cursor
- Input: frosted glass bar pinned to bottom

### Tab Bar
- Standard `.regularMaterial` appearance
- Tint: accentPrimary

## 3. Agent SDK Rewrite (ask-screenshots Edge Function)

### Architecture
- Use `@anthropic-ai/claude-agent-sdk` with `createSdkMcpServer` + `tool()`
- Fallback: Enhanced manual Anthropic SDK loop if Agent SDK incompatible with Deno
- 6 tools: web_search, web_fetch, query_screenshots, get_screenshot_detail, create_automation, manage_collection
- SSE streaming with events: thinking, tool_call, tool_result, text_delta, done

## 4. GlassCard Fix
- Replace `.glassEffect` (iOS 26 only) with `.background(.ultraThinMaterial)`
- Works on iOS 15+
