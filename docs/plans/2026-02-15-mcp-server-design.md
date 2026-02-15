# Reshot MCP Server — Design Document

**Date:** 2026-02-15
**Status:** Active

## Overview

Expose Reshot's screenshot data, automations, collections, and automation history to MCP clients (Claude Desktop, Claude Code, VS Code, ChatGPT) via a remote MCP server deployed as a Supabase Edge Function.

Users log into the iOS app with Supabase Auth, then connect their MCP client using the same account. Same user_id → same RLS rules → same data.

## Architecture

```
┌─────────────────────┐     ┌──────────────────────────┐
│   Claude Desktop    │     │       iOS App (Reshot)    │
│   / Claude Code     │     │                          │
│                     │     │  ScreenshotMonitor       │
│  MCP Client         │     │  Feed / Ask / Automations│
└────────┬────────────┘     └──────────┬───────────────┘
         │ Streamable HTTP             │ REST / SSE
         │ + Bearer Token (JWT)        │ + Supabase Auth
         ▼                             ▼
┌──────────────────────────────────────────────────────┐
│              Supabase Edge Functions                  │
│                                                      │
│  mcp-server/        (NEW — MCP protocol handler)     │
│    ├─ /mcp          Streamable HTTP endpoint         │
│    ├─ /authorize    OAuth → Supabase Auth redirect   │
│    └─ /token        OAuth → Supabase Auth proxy      │
│                                                      │
│  process-screenshot/ (existing)                      │
│  ask-screenshots/    (existing)                      │
│  run-automations/    (existing)                      │
└──────────────────────────────────────────────────────┘
         │
         ▼
┌──────────────────────────────────────────────────────┐
│                  Supabase Project                     │
│                                                      │
│  Postgres (+ pgvector)  │  Storage  │  Auth  │  RT   │
│  screenshots            │  images   │  JWT   │       │
│  automations            │           │  OAuth │       │
│  automation_checks      │           │        │       │
│  collections            │           │        │       │
│  collection_items       │           │        │       │
└──────────────────────────────────────────────────────┘
```

## Tech Stack

- **Runtime:** Deno (Supabase Edge Functions)
- **MCP SDK:** `@modelcontextprotocol/sdk` — `McpServer` + `WebStandardStreamableHTTPServerTransport`
- **Router:** Hono (Deno-compatible, lightweight)
- **Schema:** Zod v4
- **Data:** `@supabase/supabase-js` (JS client within Edge Function, using user's JWT for RLS)
- **Widgets:** `@modelcontextprotocol/ext-apps` for MCP App price chart

## Transport

**Streamable HTTP** — the modern MCP transport protocol.

- Endpoint: `https://<project-ref>.supabase.co/functions/v1/mcp-server/mcp`
- Client sends `Accept: application/json, text/event-stream`
- Server responds with SSE for streaming results or JSON for simple responses
- Stateless per-request (new transport per request, no session persistence needed)

## Authentication

### Phase 1: Bearer Token (MVP)

1. User logs into iOS app → gets Supabase access token
2. iOS app settings: "Connect to Claude" → copies/displays access token
3. User adds MCP server to Claude Desktop config:
   ```json
   {
     "mcpServers": {
       "reshot": {
         "url": "https://<ref>.supabase.co/functions/v1/mcp-server/mcp",
         "headers": {
           "Authorization": "Bearer <supabase-access-token>"
         }
       }
     }
   }
   ```
4. Edge Function extracts JWT from Authorization header
5. Creates Supabase client with user's token → RLS enforced automatically

### Phase 2: OAuth 2.0 (Polish)

MCP server implements OAuth endpoints that proxy to Supabase Auth:

- `GET /authorize` → redirects to Supabase Auth login page
- `POST /token` → proxies to Supabase Auth token endpoint
- `GET /.well-known/oauth-authorization-server` → returns OAuth metadata

Claude Desktop handles the OAuth dance automatically — user just clicks "Connect" and logs in via browser.

## MCP Tools

### Read Tools

#### `search_screenshots`
Search user's screenshots by text, category, date range, or semantic similarity.

```typescript
inputSchema: {
  query: z.string().optional(),        // text search
  category: z.string().optional(),     // filter by category
  date_from: z.string().optional(),    // ISO date
  date_to: z.string().optional(),      // ISO date
  semantic_query: z.string().optional(), // pgvector similarity
  limit: z.number().default(20)
}
```

Returns: array of `{ id, title, category, summary, source_url, captured_at }`

#### `get_screenshot`
Get full details of a specific screenshot including all extracted data.

```typescript
inputSchema: {
  screenshot_id: z.string().uuid()
}
```

Returns: `{ id, title, category, summary, extracted_data, source_url, source_app, captured_at, image_url }`

Image URL is a signed Supabase Storage URL (temporary, RLS-gated).

#### `list_collections`
List all user collections with item counts.

```typescript
inputSchema: {
  type: z.enum(['all', 'smart', 'manual']).default('all')
}
```

Returns: array of `{ id, name, type, category, icon, item_count, created_at }`

#### `get_collection_items`
Get screenshots in a specific collection.

```typescript
inputSchema: {
  collection_id: z.string().uuid(),
  limit: z.number().default(20),
  offset: z.number().default(0)
}
```

Returns: array of screenshot summaries

#### `list_automations`
List user's automations filtered by status.

```typescript
inputSchema: {
  status: z.enum(['all', 'active', 'triggered', 'paused', 'expired']).default('all'),
  type: z.string().optional() // price_watch, restock, flight_status, etc.
}
```

Returns: array of `{ id, type, status, config, last_checked_at, triggered_at, screenshot_title }`

#### `get_automation_detail`
Get automation config, linked screenshot, and full check history.

```typescript
inputSchema: {
  automation_id: z.string().uuid(),
  include_checks: z.boolean().default(true),
  checks_limit: z.number().default(50)
}
```

Returns: `{ automation, screenshot, checks[] }`

#### `get_price_history`
Get price check history for a price_watch automation. Returns data AND an interactive chart widget.

```typescript
inputSchema: {
  automation_id: z.string().uuid(),
  days: z.number().default(30)
}
```

Returns:
- Structured data: `{ product_name, current_price, price_history: [{date, price}], min, max, trend }`
- MCP App widget: interactive line chart via `_meta.ui.resourceUri: "ui://reshot/price-chart"`

### Write Tools

#### `create_automation`
Create a new automation from an existing screenshot.

```typescript
inputSchema: {
  screenshot_id: z.string().uuid(),
  type: z.enum(['price_watch', 'restock', 'flight_status', 'reminder', 'expiry_alert']),
  config: z.object({}).passthrough() // type-specific config
}
```

Config examples:
- price_watch: `{ target_price: 99.99, direction: "below" }`
- restock: `{ check_url: "https://..." }`
- flight_status: `{ flight_number: "UA123", date: "2026-03-01" }`

#### `update_automation`
Pause, resume, or update an automation.

```typescript
inputSchema: {
  automation_id: z.string().uuid(),
  action: z.enum(['pause', 'resume', 'update_config']),
  config: z.object({}).passthrough().optional()
}
```

#### `create_collection`
Create a new manual collection.

```typescript
inputSchema: {
  name: z.string(),
  icon: z.string().optional()
}
```

#### `add_to_collection`
Add screenshots to a collection.

```typescript
inputSchema: {
  collection_id: z.string().uuid(),
  screenshot_ids: z.array(z.string().uuid())
}
```

## MCP Resources

Static/dynamic resources that provide ambient context:

| Resource | URI Pattern | Description |
|----------|-------------|-------------|
| Recent screenshots | `reshot://screenshots/recent` | Last 10 screenshots with summaries |
| Active automations | `reshot://automations/active` | Currently active automations with status |
| Triggered alerts | `reshot://automations/triggered` | Recently triggered automation alerts |
| Collection list | `reshot://collections` | All collections with item counts |

Resources are read-only and auto-refresh when the MCP client reconnects.

## MCP App Widget: Price Chart

Interactive price history chart rendered inline in Claude Desktop.

### Implementation

1. **Tool declares UI**: `get_price_history` returns `_meta.ui.resourceUri: "ui://reshot/price-chart"`
2. **Resource serves HTML**: The MCP server registers a `ui://reshot/price-chart` resource that returns self-contained HTML/JS
3. **Chart library**: Lightweight inline SVG or Chart.js (bundled, no CDN)
4. **Data flow**: Tool result contains `structuredContent` with price data → widget reads it via `@modelcontextprotocol/ext-apps` `App.ontoolresult`

### Widget Features

- Interactive line chart (dates × prices)
- Current price callout
- Min/max/average annotations
- Trend indicator (up/down/stable)
- Hover for exact values
- Light/dark theme support (reads host theme)

## Edge Function Structure

```
supabase/functions/mcp-server/
├── index.ts              # Hono router + MCP server setup
├── deno.json             # Deno import map
├── tools/
│   ├── screenshots.ts    # search_screenshots, get_screenshot
│   ├── collections.ts    # list_collections, get_collection_items, create_collection, add_to_collection
│   ├── automations.ts    # list_automations, get_automation_detail, get_price_history
│   └── write.ts          # create_automation, update_automation
├── resources/
│   └── index.ts          # Resource registrations
├── widgets/
│   └── price-chart.ts    # Price chart HTML/JS template
├── auth/
│   └── index.ts          # JWT validation + Supabase client factory
└── lib/
    └── supabase.ts       # Supabase client helper (creates client with user's JWT)
```

## Data Flow Examples

### "Any price fluctuations on product X?"

1. Claude Desktop calls `search_screenshots` with `query: "product X"`
2. Finds matching screenshot → gets automation linked to it
3. Calls `get_price_history` with the automation ID
4. Returns price data + renders interactive chart widget inline
5. Claude answers: "Product X was $129 on Feb 1, dropped to $99 on Feb 10, currently $105" with chart

### "Show me all my travel screenshots"

1. Claude Desktop calls `search_screenshots` with `category: "travel"`
2. Returns list of travel screenshots with summaries and URLs
3. Claude presents organized list with key details from `extracted_data`

### "Create a price alert for that laptop"

1. Claude calls `search_screenshots` to find the laptop screenshot
2. Calls `get_screenshot` for full extracted_data (including current price)
3. Calls `create_automation` with type `price_watch`, config from extracted data
4. Returns confirmation with automation details

## Deployment

```bash
# Local development
supabase functions serve --no-verify-jwt mcp-server

# Production
supabase functions deploy --no-verify-jwt mcp-server

# Connect Claude Desktop
# Add to ~/.config/claude/claude_desktop_config.json:
{
  "mcpServers": {
    "reshot": {
      "url": "https://<ref>.supabase.co/functions/v1/mcp-server/mcp",
      "headers": {
        "Authorization": "Bearer <token>"
      }
    }
  }
}

# Connect Claude Code
claude mcp add reshot -t http https://<ref>.supabase.co/functions/v1/mcp-server/mcp
```

## Testing Plan

1. **Local**: `supabase functions serve` + MCP Inspector (`npx @modelcontextprotocol/inspector`)
2. **Integration**: Add to Claude Code locally, test each tool end-to-end
3. **Production**: Deploy to Supabase, test from Claude Desktop with real user data
