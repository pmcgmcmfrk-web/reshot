# Claude-Powered Screenshot Analysis Pipeline

**Date:** 2026-02-14
**Status:** Approved
**Replaces:** Gemini 2.5 Flash vision + Gemini function-calling URL resolver (v18)

## Problem

The current `process-screenshot` edge function (v18) has three problems:

1. **Fragile URL resolution**: The Gemini function-calling agent crashes (v17 returned 500), and even when wrapped in try/catch (v18), it often fails to find correct product URLs (e.g., Wella bundle vs. individual shampoo SKU)
2. **Complexity**: Three separate steps (Gemini vision + Gemini agent URL resolver + scraper) totaling ~400 lines with two separate Gemini API calls
3. **Weak reasoning**: Gemini Flash is fast but struggles with nuanced intent mapping (e.g., identifying a bundle product vs. individual items)

## Solution

Replace the entire pipeline with a single Claude Sonnet 4.5 agent that handles vision analysis, web search, URL verification, and structured data extraction in one call.

## Architecture

```
BEFORE (v18):
  Screenshot
    → Step 1: Gemini Flash (vision + Google Search grounding)
    → Step 2: Gemini Agent (function-calling URL resolver, 5 turns)
    → Step 3: Scrape verified URL
    → Save to DB
  ~400 lines, 2 Gemini API calls, fragile

AFTER:
  Screenshot
    → Claude Sonnet 4.5 (vision + web_search + fetch_and_verify_url)
    → Save to DB
  ~150 lines, 1 Claude API call, reliable
```

## Tools

### 1. `web_search` (Anthropic built-in)

Server-side tool executed by Anthropic's infrastructure. Claude decides when to search and what query to use.

```json
{
  "type": "web_search_20250305",
  "name": "web_search",
  "max_uses": 3
}
```

- Cost: $10/1,000 searches (~$0.01/screenshot)
- Claude sees the full search results and can cite sources

### 2. `fetch_and_verify_url` (custom tool)

Wraps the existing `fetchAndVerifyPage()` function. Claude calls this to verify candidate URLs from web search.

Returns: HTTP status, page title, H1, meta description, product schema (JSON-LD), price, currency, availability, canonical URL, soft-404 detection.

Input schema (Zod):
```typescript
z.object({
  url: z.string().describe("The full URL to fetch and verify")
})
```

## System Prompt

```
You are Reshot's screenshot analysis engine. Analyze the screenshot and identify what the user captured.

Your task:
1. Look at the screenshot and identify the content type
2. Extract key information visible in the screenshot
3. Use web_search to find the actual page URL for this content
4. Use fetch_and_verify_url to verify the URL works and matches
5. Return structured JSON

Categories: product, article, flight, hotel, event, recipe, receipt, coupon, contact, social, conversation, code, map, other

Return ONLY valid JSON:
{
  "category": "string",
  "confidence": 0.0-1.0,
  "title": "concise title",
  "summary": "1-2 sentence description",
  "extracted_data": { ... category-specific fields ... },
  "source_url": "verified direct URL or null",
  "suggested_actions": [{ "type": "string", "label": "string" }]
}

IMPORTANT:
- source_url must be a VERIFIED working URL to the specific page
- NEVER return a homepage URL
- Always verify URLs with fetch_and_verify_url before returning them
- If you can't find a working URL, set source_url to null
- For products: include product_name, retailer, price, availability
- For flights: include airline, flight_number, departure, arrival, date, passenger
- For articles: include author, publication, published_date
- For recipes: include dish_name, cuisine, cook_time, servings, ingredients
- For events: include event_name, venue, date, location
- For receipts: include store, total, items, date
```

## Model

**Claude Sonnet 4.5** (`claude-sonnet-4-5-20250929`)

- Strong vision + reasoning balance
- $3/M input tokens, $15/M output tokens
- Web search: $10/1,000 searches
- Estimated cost per screenshot: ~$0.02
- Estimated latency: 3-5 seconds

## SDK Integration

Primary approach: `toolRunner` with `max_iterations`

```typescript
import Anthropic from "npm:@anthropic-ai/sdk";
import { betaZodTool } from "npm:@anthropic-ai/sdk/helpers/zod";
import { z } from "npm:zod";

const anthropic = new Anthropic({ apiKey: ANTHROPIC_API_KEY });

const fetchTool = betaZodTool({
  name: "fetch_and_verify_url",
  description: "Fetch a URL and verify it is a valid page...",
  inputSchema: z.object({ url: z.string() }),
  run: async ({ url }) => JSON.stringify(await fetchAndVerifyPage(url)),
});

const result = await anthropic.beta.messages.toolRunner({
  model: "claude-sonnet-4-5-20250929",
  max_tokens: 2048,
  max_iterations: 10,
  messages: [{
    role: "user",
    content: [
      { type: "image", source: { type: "base64", media_type: "image/jpeg", data: base64Image } },
      { type: "text", text: systemPrompt },
    ],
  }],
  tools: [
    { type: "web_search_20250305", name: "web_search", max_uses: 3 },
    fetchTool,
  ],
});
```

Fallback: If `toolRunner` doesn't support the server-side `web_search` tool alongside custom tools, implement a manual tool dispatch loop that handles both `server_tool_use` (passthrough) and `tool_use` (local execution) blocks.

## What Changes

| Component | Action |
|-----------|--------|
| Gemini vision call (~80 lines) | Remove |
| Gemini agentic URL resolver (~150 lines) | Remove |
| Scraper step (~40 lines) | Remove |
| `mergeAnalysis()` function (~100 lines) | Remove |
| Grounding URL collection (~30 lines) | Remove |
| `GEMINI_API_KEY` env var | No longer needed |
| Anthropic SDK import | Add |
| `fetchAndVerifyPage()` | Keep (wrapped as tool) |
| Collection assignment | Keep |
| Error handling (try/catch → "failed") | Keep |
| DB schema | No changes |
| iOS app | No changes |

## Error Handling

1. **SDK import fails**: Caught at function startup, return 500
2. **Claude API error**: Catch, mark screenshot as "failed"
3. **web_search error**: Server-side error returned in response, Claude adapts
4. **fetch_and_verify_url error**: Tool returns error JSON, Claude tries another URL
5. **Timeout**: 25s overall (Supabase limit), 8s per URL fetch
6. **JSON parse failure**: Extract JSON from Claude's text response with regex fallback

## Testing Plan

1. Re-process existing screenshots (Wella bundle, flights, articles)
2. Compare result quality vs. Gemini v18
3. Verify URL accuracy on challenging cases
4. Check latency stays within 3-5s target
