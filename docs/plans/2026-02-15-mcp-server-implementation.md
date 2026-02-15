# Reshot MCP Server — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Deploy a remote MCP server on Supabase Edge Functions that exposes Reshot's screenshots, automations, and collections to Claude Desktop/Code via Streamable HTTP.

**Architecture:** Single Supabase Edge Function (`mcp-server`) using the official MCP TypeScript SDK with `WebStandardStreamableHTTPServerTransport` and Hono router. Auth via Bearer JWT validated against Supabase Auth. Supabase JS client created per-request with user's token for RLS enforcement.

**Tech Stack:** Deno, `@modelcontextprotocol/sdk`, Hono, Zod v4, `@supabase/supabase-js`

**Design doc:** `docs/plans/2026-02-15-mcp-server-design.md`

---

### Task 1: Scaffold MCP Edge Function with Hello World Tool

**Files:**
- Create: `supabase/functions/mcp-server/index.ts`
- Create: `supabase/functions/mcp-server/deno.json`

**Step 1: Create deno.json with import map**

```json
{
  "imports": {
    "hono": "npm:hono@^4.9.7",
    "@modelcontextprotocol/sdk/server/mcp.js": "npm:@modelcontextprotocol/sdk@^1.25.3/server/mcp.js",
    "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js": "npm:@modelcontextprotocol/sdk@^1.25.3/server/webStandardStreamableHttp.js",
    "zod": "npm:zod@^4.1.13",
    "@supabase/supabase-js": "npm:@supabase/supabase-js@2"
  }
}
```

**Step 2: Create index.ts with minimal MCP server + one test tool**

```typescript
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import { Hono } from "hono";
import { z } from "zod";

const app = new Hono().basePath("/mcp-server");

const server = new McpServer({
  name: "reshot",
  version: "0.1.0",
});

server.registerTool("hello", {
  title: "Hello",
  description: "Test tool — returns a greeting",
  inputSchema: { name: z.string() },
}, ({ name }) => ({
  content: [{ type: "text", text: `Hello from Reshot, ${name}!` }],
}));

app.all("/mcp", async (c) => {
  const transport = new WebStandardStreamableHTTPServerTransport();
  await server.connect(transport);
  return transport.handleRequest(c.req.raw);
});

app.get("/health", (c) => c.json({ status: "ok", server: "reshot-mcp" }));

Deno.serve(app.fetch);
```

**Step 3: Test locally**

Run: `supabase functions serve --no-verify-jwt mcp-server`

Test with curl:
```bash
curl -X POST 'http://localhost:54321/functions/v1/mcp-server/mcp' \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"test","version":"1.0.0"}}}'
```

Expected: SSE response with server capabilities.

Then test the tool:
```bash
curl -X POST 'http://localhost:54321/functions/v1/mcp-server/mcp' \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"hello","arguments":{"name":"World"}}}'
```

Expected: `{"result":{"content":[{"type":"text","text":"Hello from Reshot, World!"}]}}`

**Step 4: Test with MCP Inspector**

Run: `npx -y @modelcontextprotocol/inspector`

Enter URL: `http://localhost:54321/functions/v1/mcp-server/mcp`

Verify: `hello` tool appears in the tool list, can be called.

**Step 5: Commit**

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: scaffold MCP server Edge Function with hello tool"
```

---

### Task 2: Add Auth — JWT Validation + Supabase Client Factory

**Files:**
- Modify: `supabase/functions/mcp-server/index.ts`

**Context:**
- Existing Edge Functions use service role key + `supabase.auth.getUser(token)` for validation
- For MCP, we create a Supabase client with the user's JWT so RLS is enforced automatically
- DB columns: `user_id` on all tables matches `auth.uid()`

**Step 1: Add auth helper function to index.ts**

Add before the Hono routes:

```typescript
import { createClient } from "@supabase/supabase-js";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

async function getAuthenticatedClient(req: Request) {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    throw new Error("Missing or invalid Authorization header");
  }
  const token = authHeader.replace("Bearer ", "");

  // Validate token using service role client
  const serviceClient = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
  const { data: { user }, error } = await serviceClient.auth.getUser(token);
  if (error || !user) {
    throw new Error("Invalid or expired token");
  }

  // Create user-scoped client (RLS enforced)
  const userClient = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: `Bearer ${token}` } },
  });

  return { supabase: userClient, user };
}
```

**Step 2: Wire auth into MCP tool registration**

The MCP server needs access to the request's auth context. Since `WebStandardStreamableHTTPServerTransport` is stateless per-request, we create the server + tools dynamically per request:

Refactor `app.all("/mcp", ...)` to create server per request with auth context:

```typescript
app.all("/mcp", async (c) => {
  // Auth check
  let supabase, user;
  try {
    ({ supabase, user } = await getAuthenticatedClient(c.req.raw));
  } catch (err) {
    return c.json({ error: (err as Error).message }, 401);
  }

  // Create MCP server per request with auth context
  const mcpServer = createMcpServer(supabase, user);
  const transport = new WebStandardStreamableHTTPServerTransport();
  await mcpServer.connect(transport);
  return transport.handleRequest(c.req.raw);
});
```

Extract server creation to a function:

```typescript
function createMcpServer(supabase: ReturnType<typeof createClient>, user: { id: string }) {
  const server = new McpServer({
    name: "reshot",
    version: "0.1.0",
  });

  // Test tool that proves auth works
  server.registerTool("whoami", {
    title: "Who Am I",
    description: "Returns the authenticated user's ID",
    inputSchema: {},
  }, async () => ({
    content: [{ type: "text", text: `Authenticated as user: ${user.id}` }],
  }));

  return server;
}
```

**Step 3: Test auth locally**

Get a valid Supabase JWT (from the iOS app or via Supabase Dashboard > Authentication > API).

Test without auth (should fail):
```bash
curl -X POST 'http://localhost:54321/functions/v1/mcp-server/mcp' \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"whoami","arguments":{}}}'
```

Expected: `{"error":"Missing or invalid Authorization header"}` with 401.

Test with auth:
```bash
curl -X POST 'http://localhost:54321/functions/v1/mcp-server/mcp' \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -H 'Authorization: Bearer <your-jwt>' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"whoami","arguments":{}}}'
```

Expected: Response containing your user ID.

**Step 4: Commit**

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: add JWT auth to MCP server with user-scoped Supabase client"
```

---

### Task 3: Implement Screenshot Tools

**Files:**
- Modify: `supabase/functions/mcp-server/index.ts`

**Context:**
- DB table: `screenshots` with columns: `id`, `user_id`, `image_path`, `source_app`, `captured_at`, `processed_at`, `status`, `category`, `title`, `summary`, `extracted_data` (JSONB), `source_url`, `created_at`
- Storage bucket: `screenshots` — images at `{user_id}/{uuid}.jpg`
- RLS: `user_id = auth.uid()` enforced by user-scoped Supabase client

**Step 1: Add `search_screenshots` tool**

Add inside `createMcpServer()`:

```typescript
server.registerTool("search_screenshots", {
  title: "Search Screenshots",
  description: "Search your screenshots by text query, category, or date range. Returns matching screenshots with titles, summaries, and categories.",
  inputSchema: {
    query: z.string().optional().describe("Text search across title and summary"),
    category: z.string().optional().describe("Filter by category (e.g. products, travel, recipes, articles)"),
    date_from: z.string().optional().describe("Filter from this date (ISO format YYYY-MM-DD)"),
    date_to: z.string().optional().describe("Filter to this date (ISO format YYYY-MM-DD)"),
    limit: z.number().optional().default(20).describe("Max results to return"),
  },
}, async ({ query, category, date_from, date_to, limit }) => {
  let q = supabase
    .from("screenshots")
    .select("id, title, category, summary, source_url, source_app, captured_at, status")
    .eq("status", "done")
    .order("captured_at", { ascending: false })
    .limit(limit ?? 20);

  if (category) q = q.eq("category", category);
  if (date_from) q = q.gte("captured_at", date_from);
  if (date_to) q = q.lte("captured_at", date_to);
  if (query) q = q.or(`title.ilike.%${query}%,summary.ilike.%${query}%`);

  const { data, error } = await q;
  if (error) return { content: [{ type: "text", text: `Error: ${error.message}` }], isError: true };

  if (!data?.length) {
    return { content: [{ type: "text", text: "No screenshots found matching your criteria." }] };
  }

  const text = data.map((s: Record<string, unknown>) =>
    `**${s.title || "Untitled"}** (${s.category || "uncategorized"})\n` +
    `ID: ${s.id}\n` +
    `Summary: ${s.summary || "No summary"}\n` +
    `Source: ${s.source_url || "N/A"} | App: ${s.source_app || "unknown"}\n` +
    `Captured: ${s.captured_at || "unknown"}`
  ).join("\n\n---\n\n");

  return { content: [{ type: "text", text: `Found ${data.length} screenshots:\n\n${text}` }] };
});
```

**Step 2: Add `get_screenshot` tool**

```typescript
server.registerTool("get_screenshot", {
  title: "Get Screenshot Details",
  description: "Get full details of a specific screenshot including all extracted data (prices, product names, addresses, etc.) and a temporary image URL.",
  inputSchema: {
    screenshot_id: z.string().describe("UUID of the screenshot"),
  },
}, async ({ screenshot_id }) => {
  const { data, error } = await supabase
    .from("screenshots")
    .select("*")
    .eq("id", screenshot_id)
    .single();

  if (error || !data) {
    return { content: [{ type: "text", text: `Screenshot not found: ${error?.message || "no data"}` }], isError: true };
  }

  // Generate signed URL for the image (valid 1 hour)
  let imageUrl = null;
  if (data.image_path) {
    const { data: signedData } = await supabase.storage
      .from("screenshots")
      .createSignedUrl(data.image_path, 3600);
    imageUrl = signedData?.signedUrl;
  }

  const detail = {
    id: data.id,
    title: data.title,
    category: data.category,
    summary: data.summary,
    extracted_data: data.extracted_data,
    source_url: data.source_url,
    source_app: data.source_app,
    captured_at: data.captured_at,
    processed_at: data.processed_at,
    image_url: imageUrl,
  };

  return {
    content: [{ type: "text", text: JSON.stringify(detail, null, 2) }],
  };
});
```

**Step 3: Test locally**

```bash
supabase functions serve --no-verify-jwt mcp-server
```

Test `search_screenshots`:
```bash
curl -X POST 'http://localhost:54321/functions/v1/mcp-server/mcp' \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -H 'Authorization: Bearer <jwt>' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"search_screenshots","arguments":{"limit":5}}}'
```

Expected: List of up to 5 screenshots.

Test `get_screenshot` with an ID from the search results.

**Step 4: Commit**

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: add search_screenshots and get_screenshot MCP tools"
```

---

### Task 4: Implement Collection Tools

**Files:**
- Modify: `supabase/functions/mcp-server/index.ts`

**Context:**
- DB tables: `collections` (`id`, `user_id`, `name`, `type`, `category`, `icon`, `created_at`) and `collection_items` (`id`, `collection_id`, `screenshot_id`, `added_at`)
- Collection types: `smart` (auto-created by category) or `manual` (user-created)

**Step 1: Add `list_collections` tool**

```typescript
server.registerTool("list_collections", {
  title: "List Collections",
  description: "List your screenshot collections. Collections group screenshots by topic (e.g. Products, Travel, Recipes).",
  inputSchema: {
    type: z.enum(["all", "smart", "manual"]).optional().default("all").describe("Filter by collection type"),
  },
}, async ({ type }) => {
  let q = supabase.from("collections").select("id, name, type, category, icon, created_at");
  if (type && type !== "all") q = q.eq("type", type);
  q = q.order("created_at", { ascending: false });

  const { data: collections, error } = await q;
  if (error) return { content: [{ type: "text", text: `Error: ${error.message}` }], isError: true };

  if (!collections?.length) {
    return { content: [{ type: "text", text: "No collections found." }] };
  }

  // Get item counts per collection
  const counts: Record<string, number> = {};
  for (const col of collections) {
    const { count } = await supabase
      .from("collection_items")
      .select("*", { count: "exact", head: true })
      .eq("collection_id", col.id);
    counts[col.id] = count || 0;
  }

  const text = collections.map((c: Record<string, unknown>) =>
    `${c.icon || "📁"} **${c.name}** (${c.type})\nID: ${c.id} | Items: ${counts[c.id as string] || 0} | Category: ${c.category || "—"}`
  ).join("\n\n");

  return { content: [{ type: "text", text: `${collections.length} collections:\n\n${text}` }] };
});
```

**Step 2: Add `get_collection_items` tool**

```typescript
server.registerTool("get_collection_items", {
  title: "Get Collection Items",
  description: "Get screenshots in a specific collection.",
  inputSchema: {
    collection_id: z.string().describe("UUID of the collection"),
    limit: z.number().optional().default(20),
    offset: z.number().optional().default(0),
  },
}, async ({ collection_id, limit, offset }) => {
  const { data, error } = await supabase
    .from("collection_items")
    .select("screenshot_id, added_at, screenshots(id, title, category, summary, source_url, captured_at)")
    .eq("collection_id", collection_id)
    .order("added_at", { ascending: false })
    .range(offset ?? 0, (offset ?? 0) + (limit ?? 20) - 1);

  if (error) return { content: [{ type: "text", text: `Error: ${error.message}` }], isError: true };
  if (!data?.length) return { content: [{ type: "text", text: "No items in this collection." }] };

  const text = data.map((item: Record<string, unknown>) => {
    const s = item.screenshots as Record<string, unknown>;
    return `**${s?.title || "Untitled"}** (${s?.category || "—"})\nID: ${s?.id}\nSummary: ${s?.summary || "—"}\nAdded: ${item.added_at}`;
  }).join("\n\n---\n\n");

  return { content: [{ type: "text", text: `${data.length} items:\n\n${text}` }] };
});
```

**Step 3: Add `create_collection` tool**

```typescript
server.registerTool("create_collection", {
  title: "Create Collection",
  description: "Create a new manual collection to organize screenshots.",
  inputSchema: {
    name: z.string().describe("Collection name"),
    icon: z.string().optional().describe("Emoji icon for the collection"),
  },
}, async ({ name, icon }) => {
  const { data, error } = await supabase
    .from("collections")
    .insert({ user_id: user.id, name, type: "manual", icon: icon || "📁" })
    .select()
    .single();

  if (error) return { content: [{ type: "text", text: `Error creating collection: ${error.message}` }], isError: true };

  return { content: [{ type: "text", text: `Collection created: ${icon || "📁"} **${name}** (ID: ${data.id})` }] };
});
```

**Step 4: Add `add_to_collection` tool**

```typescript
server.registerTool("add_to_collection", {
  title: "Add to Collection",
  description: "Add one or more screenshots to an existing collection.",
  inputSchema: {
    collection_id: z.string().describe("UUID of the collection"),
    screenshot_ids: z.array(z.string()).describe("Array of screenshot UUIDs to add"),
  },
}, async ({ collection_id, screenshot_ids }) => {
  const rows = screenshot_ids.map((sid: string) => ({
    collection_id,
    screenshot_id: sid,
  }));

  const { error } = await supabase.from("collection_items").insert(rows);
  if (error) return { content: [{ type: "text", text: `Error: ${error.message}` }], isError: true };

  return { content: [{ type: "text", text: `Added ${screenshot_ids.length} screenshot(s) to collection.` }] };
});
```

**Step 5: Test and commit**

Test with MCP Inspector or curl. Verify list, get, create, and add operations.

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: add collection tools to MCP server"
```

---

### Task 5: Implement Automation Tools

**Files:**
- Modify: `supabase/functions/mcp-server/index.ts`

**Context:**
- DB table `automations`: `id`, `user_id`, `screenshot_id`, `type`, `status`, `config` (JSONB), `last_checked_at`, `triggered_at`, `trigger_data` (JSONB), `expires_at`, `created_at`
- DB table `automation_checks`: `id`, `automation_id`, `result` (JSONB), `triggered`, `checked_at`
- Automation types: `price_watch`, `restock`, `flight_status`, `reminder`, `expiry_alert`
- Status values: `active`, `triggered`, `paused`, `expired`

**Step 1: Add `list_automations` tool**

```typescript
server.registerTool("list_automations", {
  title: "List Automations",
  description: "List your automations (price watches, restock alerts, flight tracking, etc.). Filter by status or type.",
  inputSchema: {
    status: z.enum(["all", "active", "triggered", "paused", "expired"]).optional().default("all"),
    type: z.string().optional().describe("Filter by type: price_watch, restock, flight_status, reminder, expiry_alert"),
  },
}, async ({ status, type }) => {
  let q = supabase
    .from("automations")
    .select("id, type, status, config, last_checked_at, triggered_at, trigger_data, created_at, screenshot_id, screenshots(title, category)")
    .order("created_at", { ascending: false });

  if (status && status !== "all") q = q.eq("status", status);
  if (type) q = q.eq("type", type);

  const { data, error } = await q;
  if (error) return { content: [{ type: "text", text: `Error: ${error.message}` }], isError: true };
  if (!data?.length) return { content: [{ type: "text", text: "No automations found." }] };

  const text = data.map((a: Record<string, unknown>) => {
    const s = a.screenshots as Record<string, unknown> | null;
    const statusEmoji = a.status === "active" ? "🟢" : a.status === "triggered" ? "🔔" : a.status === "paused" ? "⏸️" : "⏹️";
    return `${statusEmoji} **${a.type}** — ${s?.title || "Unknown screenshot"}\n` +
      `ID: ${a.id} | Status: ${a.status}\n` +
      `Config: ${JSON.stringify(a.config)}\n` +
      `Last checked: ${a.last_checked_at || "never"} | Triggered: ${a.triggered_at || "never"}`;
  }).join("\n\n---\n\n");

  return { content: [{ type: "text", text: `${data.length} automations:\n\n${text}` }] };
});
```

**Step 2: Add `get_automation_detail` tool**

```typescript
server.registerTool("get_automation_detail", {
  title: "Get Automation Detail",
  description: "Get full details of an automation including its linked screenshot and check history. Use this to see price history, check results, and trigger data.",
  inputSchema: {
    automation_id: z.string().describe("UUID of the automation"),
    include_checks: z.boolean().optional().default(true).describe("Include check history"),
    checks_limit: z.number().optional().default(50).describe("Max check results to return"),
  },
}, async ({ automation_id, include_checks, checks_limit }) => {
  // Get automation with linked screenshot
  const { data: automation, error } = await supabase
    .from("automations")
    .select("*, screenshots(id, title, category, summary, source_url, extracted_data)")
    .eq("id", automation_id)
    .single();

  if (error || !automation) {
    return { content: [{ type: "text", text: `Automation not found: ${error?.message || "no data"}` }], isError: true };
  }

  const result: Record<string, unknown> = { automation };

  // Get check history if requested
  if (include_checks) {
    const { data: checks } = await supabase
      .from("automation_checks")
      .select("id, result, triggered, checked_at")
      .eq("automation_id", automation_id)
      .order("checked_at", { ascending: false })
      .limit(checks_limit ?? 50);

    result.checks = checks || [];
    result.total_checks = checks?.length || 0;
  }

  return { content: [{ type: "text", text: JSON.stringify(result, null, 2) }] };
});
```

**Step 3: Add `get_price_history` tool**

```typescript
server.registerTool("get_price_history", {
  title: "Get Price History",
  description: "Get price check history for a price_watch automation. Shows price over time, min/max, and trend. Useful for answering 'any price changes on X?'",
  inputSchema: {
    automation_id: z.string().describe("UUID of a price_watch automation"),
    days: z.number().optional().default(30).describe("Number of days of history to return"),
  },
}, async ({ automation_id, days }) => {
  // Verify it's a price_watch automation
  const { data: automation, error: autoErr } = await supabase
    .from("automations")
    .select("id, type, config, screenshots(title, extracted_data)")
    .eq("id", automation_id)
    .single();

  if (autoErr || !automation) {
    return { content: [{ type: "text", text: `Automation not found: ${autoErr?.message}` }], isError: true };
  }

  const since = new Date();
  since.setDate(since.getDate() - (days ?? 30));

  const { data: checks } = await supabase
    .from("automation_checks")
    .select("result, triggered, checked_at")
    .eq("automation_id", automation_id)
    .gte("checked_at", since.toISOString())
    .order("checked_at", { ascending: true });

  if (!checks?.length) {
    return { content: [{ type: "text", text: "No check history found for this automation in the specified period." }] };
  }

  // Extract prices from check results
  const priceHistory = checks.map((c: Record<string, unknown>) => {
    const result = c.result as Record<string, unknown>;
    const details = result?.details as Record<string, unknown>;
    return {
      date: c.checked_at,
      price: details?.current_price ?? details?.price ?? null,
      triggered: c.triggered,
      summary: result?.summary,
    };
  }).filter((p: Record<string, unknown>) => p.price !== null);

  const prices = priceHistory.map((p: Record<string, unknown>) => p.price as number);
  const screenshot = automation.screenshots as Record<string, unknown>;

  const summary = {
    product: screenshot?.title || "Unknown product",
    automation_type: automation.type,
    period_days: days,
    total_checks: checks.length,
    price_points: priceHistory.length,
    current_price: prices.length > 0 ? prices[prices.length - 1] : null,
    min_price: prices.length > 0 ? Math.min(...prices) : null,
    max_price: prices.length > 0 ? Math.max(...prices) : null,
    avg_price: prices.length > 0 ? +(prices.reduce((a: number, b: number) => a + b, 0) / prices.length).toFixed(2) : null,
    trend: prices.length >= 2 ? (prices[prices.length - 1] > prices[0] ? "up" : prices[prices.length - 1] < prices[0] ? "down" : "stable") : "insufficient_data",
    price_history: priceHistory,
  };

  return {
    content: [{ type: "text", text: JSON.stringify(summary, null, 2) }],
  };
});
```

**Step 4: Test and commit**

Test `list_automations`, `get_automation_detail`, and `get_price_history` via MCP Inspector.

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: add automation tools with price history to MCP server"
```

---

### Task 6: Implement Write Tools (Create/Update Automation)

**Files:**
- Modify: `supabase/functions/mcp-server/index.ts`

**Step 1: Add `create_automation` tool**

```typescript
server.registerTool("create_automation", {
  title: "Create Automation",
  description: "Create a new automation (price watch, restock alert, etc.) linked to an existing screenshot. The automation will periodically check for changes.",
  inputSchema: {
    screenshot_id: z.string().describe("UUID of the screenshot to monitor"),
    type: z.enum(["price_watch", "restock", "flight_status", "reminder", "expiry_alert"]).describe("Automation type"),
    config: z.record(z.unknown()).optional().describe("Type-specific config. price_watch: {target_price, direction}. restock: {check_url}. flight_status: {flight_number, date}."),
  },
}, async ({ screenshot_id, type, config }) => {
  // Verify screenshot exists and belongs to user
  const { data: screenshot, error: ssErr } = await supabase
    .from("screenshots")
    .select("id, title")
    .eq("id", screenshot_id)
    .single();

  if (ssErr || !screenshot) {
    return { content: [{ type: "text", text: `Screenshot not found: ${ssErr?.message}` }], isError: true };
  }

  const { data, error } = await supabase
    .from("automations")
    .insert({
      user_id: user.id,
      screenshot_id,
      type,
      status: "active",
      config: config || {},
    })
    .select()
    .single();

  if (error) return { content: [{ type: "text", text: `Error creating automation: ${error.message}` }], isError: true };

  return {
    content: [{
      type: "text",
      text: `✅ Automation created!\nType: ${type}\nScreenshot: ${screenshot.title}\nID: ${data.id}\nStatus: active\nConfig: ${JSON.stringify(config || {})}`,
    }],
  };
});
```

**Step 2: Add `update_automation` tool**

```typescript
server.registerTool("update_automation", {
  title: "Update Automation",
  description: "Pause, resume, or update the config of an existing automation.",
  inputSchema: {
    automation_id: z.string().describe("UUID of the automation"),
    action: z.enum(["pause", "resume", "update_config"]).describe("Action to take"),
    config: z.record(z.unknown()).optional().describe("New config (only for update_config action)"),
  },
}, async ({ automation_id, action, config }) => {
  const updates: Record<string, unknown> = {};

  switch (action) {
    case "pause":
      updates.status = "paused";
      break;
    case "resume":
      updates.status = "active";
      break;
    case "update_config":
      if (!config) return { content: [{ type: "text", text: "Config required for update_config action" }], isError: true };
      updates.config = config;
      break;
  }

  const { data, error } = await supabase
    .from("automations")
    .update(updates)
    .eq("id", automation_id)
    .select("id, type, status, config")
    .single();

  if (error) return { content: [{ type: "text", text: `Error: ${error.message}` }], isError: true };

  return {
    content: [{
      type: "text",
      text: `Automation ${data.id} updated: ${action} → status: ${data.status}`,
    }],
  };
});
```

**Step 3: Test and commit**

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: add create/update automation write tools to MCP server"
```

---

### Task 7: Add MCP Resources

**Files:**
- Modify: `supabase/functions/mcp-server/index.ts`

**Context:**
- MCP Resources provide ambient context to the LLM without explicit tool calls
- Clients may read resources at connection time for background context
- Use `server.registerResource()` with URI patterns

**Step 1: Add resources inside `createMcpServer()`**

```typescript
server.registerResource("recent-screenshots", "reshot://screenshots/recent", {
  title: "Recent Screenshots",
  description: "Your 10 most recent analyzed screenshots",
}, async () => {
  const { data } = await supabase
    .from("screenshots")
    .select("id, title, category, summary, captured_at")
    .eq("status", "done")
    .order("captured_at", { ascending: false })
    .limit(10);

  return {
    contents: [{
      uri: "reshot://screenshots/recent",
      text: JSON.stringify(data || [], null, 2),
      mimeType: "application/json",
    }],
  };
});

server.registerResource("active-automations", "reshot://automations/active", {
  title: "Active Automations",
  description: "Your currently active automations (price watches, alerts, etc.)",
}, async () => {
  const { data } = await supabase
    .from("automations")
    .select("id, type, status, config, last_checked_at, screenshots(title)")
    .eq("status", "active")
    .order("created_at", { ascending: false });

  return {
    contents: [{
      uri: "reshot://automations/active",
      text: JSON.stringify(data || [], null, 2),
      mimeType: "application/json",
    }],
  };
});

server.registerResource("triggered-alerts", "reshot://automations/triggered", {
  title: "Triggered Alerts",
  description: "Automations that have recently triggered (price drops, restocks, etc.)",
}, async () => {
  const { data } = await supabase
    .from("automations")
    .select("id, type, status, trigger_data, triggered_at, screenshots(title)")
    .eq("status", "triggered")
    .order("triggered_at", { ascending: false })
    .limit(20);

  return {
    contents: [{
      uri: "reshot://automations/triggered",
      text: JSON.stringify(data || [], null, 2),
      mimeType: "application/json",
    }],
  };
});
```

**Step 2: Test resources in MCP Inspector**

Resources should appear in the "Resources" tab. Click each to verify data loads.

**Step 3: Commit**

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: add MCP resources for screenshots, automations, and alerts"
```

---

### Task 8: Add Price Chart MCP App Widget

**Files:**
- Modify: `supabase/functions/mcp-server/index.ts`

**Context:**
- MCP Apps use `ui://` resources that return HTML/JS rendered in sandboxed iframes
- The `get_price_history` tool needs to declare `_meta.ui.resourceUri`
- Widget receives tool result data and renders an interactive chart
- Use inline SVG/Canvas for the chart (no CDN dependencies)

**Step 1: Create price chart HTML template**

Add a function that generates the self-contained HTML for the price chart:

```typescript
function generatePriceChartHtml(): string {
  return `<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  body {
    font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', system-ui, sans-serif;
    background: var(--bg, #fff);
    color: var(--fg, #1a1a1a);
    padding: 16px;
  }
  @media (prefers-color-scheme: dark) {
    body { --bg: #1a1a1a; --fg: #e5e5e5; --grid: #333; --line: #60a5fa; --dot: #93c5fd; }
  }
  @media (prefers-color-scheme: light) {
    body { --bg: #fff; --fg: #1a1a1a; --grid: #e5e5e7; --line: #2563eb; --dot: #3b82f6; }
  }
  .header { margin-bottom: 12px; }
  .title { font-size: 16px; font-weight: 600; }
  .subtitle { font-size: 13px; opacity: 0.7; margin-top: 2px; }
  .stats { display: flex; gap: 16px; margin-bottom: 16px; }
  .stat { text-align: center; }
  .stat-value { font-size: 20px; font-weight: 700; }
  .stat-label { font-size: 11px; opacity: 0.6; text-transform: uppercase; }
  .trend-up { color: #ef4444; }
  .trend-down { color: #22c55e; }
  .trend-stable { color: #a3a3a3; }
  canvas { width: 100%; height: 200px; }
  .tooltip {
    position: absolute; background: var(--fg); color: var(--bg);
    padding: 4px 8px; border-radius: 6px; font-size: 12px;
    pointer-events: none; display: none;
  }
</style>
</head>
<body>
<div class="header">
  <div class="title" id="productName">Loading...</div>
  <div class="subtitle" id="period"></div>
</div>
<div class="stats">
  <div class="stat"><div class="stat-value" id="currentPrice">—</div><div class="stat-label">Current</div></div>
  <div class="stat"><div class="stat-value" id="minPrice">—</div><div class="stat-label">Min</div></div>
  <div class="stat"><div class="stat-value" id="maxPrice">—</div><div class="stat-label">Max</div></div>
  <div class="stat"><div class="stat-value" id="trendIndicator">—</div><div class="stat-label">Trend</div></div>
</div>
<div style="position:relative;">
  <canvas id="chart"></canvas>
  <div class="tooltip" id="tooltip"></div>
</div>
<script type="module">
import { App } from "https://esm.sh/@modelcontextprotocol/ext-apps@latest";

const app = new App();
await app.connect();

app.ontoolresult = (result) => {
  try {
    const data = typeof result.data === "string" ? JSON.parse(result.data) : result.data;
    renderChart(data);
  } catch (e) {
    document.getElementById("productName").textContent = "Error loading data";
  }
};

function renderChart(data) {
  document.getElementById("productName").textContent = data.product || "Product";
  document.getElementById("period").textContent = data.period_days + " day history • " + data.total_checks + " checks";
  document.getElementById("currentPrice").textContent = data.current_price != null ? "$" + data.current_price : "—";
  document.getElementById("minPrice").textContent = data.min_price != null ? "$" + data.min_price : "—";
  document.getElementById("maxPrice").textContent = data.max_price != null ? "$" + data.max_price : "—";

  const trendEl = document.getElementById("trendIndicator");
  if (data.trend === "up") { trendEl.textContent = "↑ Up"; trendEl.className = "stat-value trend-up"; }
  else if (data.trend === "down") { trendEl.textContent = "↓ Down"; trendEl.className = "stat-value trend-down"; }
  else { trendEl.textContent = "→ Stable"; trendEl.className = "stat-value trend-stable"; }

  const history = data.price_history || [];
  if (!history.length) return;

  const canvas = document.getElementById("chart");
  const ctx = canvas.getContext("2d");
  const dpr = window.devicePixelRatio || 1;
  canvas.width = canvas.offsetWidth * dpr;
  canvas.height = canvas.offsetHeight * dpr;
  ctx.scale(dpr, dpr);

  const w = canvas.offsetWidth, h = canvas.offsetHeight;
  const pad = { top: 10, right: 10, bottom: 30, left: 50 };
  const prices = history.map(p => p.price);
  const minP = Math.min(...prices), maxP = Math.max(...prices);
  const range = maxP - minP || 1;

  const style = getComputedStyle(document.body);
  const lineColor = style.getPropertyValue("--line").trim() || "#2563eb";
  const gridColor = style.getPropertyValue("--grid").trim() || "#e5e5e7";
  const dotColor = style.getPropertyValue("--dot").trim() || "#3b82f6";

  // Grid
  ctx.strokeStyle = gridColor; ctx.lineWidth = 0.5;
  for (let i = 0; i <= 4; i++) {
    const y = pad.top + (h - pad.top - pad.bottom) * (i / 4);
    ctx.beginPath(); ctx.moveTo(pad.left, y); ctx.lineTo(w - pad.right, y); ctx.stroke();
    ctx.fillStyle = style.getPropertyValue("--fg").trim(); ctx.font = "10px system-ui";
    ctx.fillText("$" + (maxP - range * i / 4).toFixed(0), 2, y + 3);
  }

  // Line
  ctx.strokeStyle = lineColor; ctx.lineWidth = 2; ctx.lineJoin = "round";
  ctx.beginPath();
  history.forEach((p, i) => {
    const x = pad.left + (w - pad.left - pad.right) * (i / (history.length - 1 || 1));
    const y = pad.top + (h - pad.top - pad.bottom) * (1 - (p.price - minP) / range);
    i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y);
  });
  ctx.stroke();

  // Dots
  history.forEach((p, i) => {
    const x = pad.left + (w - pad.left - pad.right) * (i / (history.length - 1 || 1));
    const y = pad.top + (h - pad.top - pad.bottom) * (1 - (p.price - minP) / range);
    ctx.fillStyle = p.triggered ? "#ef4444" : dotColor;
    ctx.beginPath(); ctx.arc(x, y, p.triggered ? 5 : 3, 0, Math.PI * 2); ctx.fill();
  });

  // Date labels
  ctx.fillStyle = style.getPropertyValue("--fg").trim(); ctx.font = "10px system-ui";
  [0, Math.floor(history.length / 2), history.length - 1].forEach(i => {
    if (i >= history.length) return;
    const x = pad.left + (w - pad.left - pad.right) * (i / (history.length - 1 || 1));
    const d = new Date(history[i].date);
    ctx.fillText(d.toLocaleDateString("en-US", { month: "short", day: "numeric" }), x - 15, h - 5);
  });
}
</script>
</body>
</html>`;
}
```

**Step 2: Register UI resource and update get_price_history tool**

Register the `ui://` resource:

```typescript
server.registerResource("price-chart-widget", "ui://reshot/price-chart", {
  title: "Price Chart Widget",
  description: "Interactive price history chart",
}, async () => ({
  contents: [{
    uri: "ui://reshot/price-chart",
    text: generatePriceChartHtml(),
    mimeType: "text/html",
  }],
}));
```

Update `get_price_history` tool return to include widget metadata. Modify the return statement to add `_meta`:

```typescript
return {
  content: [{ type: "text", text: JSON.stringify(summary, null, 2) }],
  _meta: {
    ui: { resourceUri: "ui://reshot/price-chart" },
  },
};
```

**Step 3: Test widget**

The MCP App widget can be tested by:
1. Connecting to Claude Desktop (which supports MCP Apps)
2. Calling `get_price_history` — should render the chart inline

For local testing, the `ui://` resource can be fetched and opened in a browser to verify the HTML renders correctly.

**Step 4: Commit**

```bash
git add supabase/functions/mcp-server/
git commit -m "feat: add interactive price chart MCP App widget"
```

---

### Task 9: Deploy to Supabase + End-to-End Test

**Files:**
- No new files

**Step 1: Deploy the Edge Function**

```bash
supabase functions deploy --no-verify-jwt mcp-server
```

Note the production URL: `https://<ref>.supabase.co/functions/v1/mcp-server/mcp`

**Step 2: Get a user access token**

From the iOS app or via Supabase Dashboard:
- Go to Authentication > Users
- Copy a user's ID
- Use the Supabase API to generate a token, or log in via the app and copy the token from settings

**Step 3: Add MCP server to Claude Code**

```bash
claude mcp add reshot -t http https://<ref>.supabase.co/functions/v1/mcp-server/mcp \
  --header "Authorization: Bearer <token>"
```

**Step 4: Test each tool in Claude Code**

Test conversation:
1. "What screenshots do I have?" → should call `search_screenshots`
2. "Show me my travel screenshots" → should call `search_screenshots` with category filter
3. "What automations are running?" → should call `list_automations`
4. "Any price changes on [product]?" → should call `search_screenshots` → `get_price_history`
5. "Create a price alert for [screenshot]" → should call `create_automation`
6. "Show me my collections" → should call `list_collections`

**Step 5: Test in Claude Desktop (if available)**

Add to `~/.config/claude/claude_desktop_config.json`:
```json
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
```

Verify the price chart widget renders inline when calling `get_price_history`.

**Step 6: Commit any fixes**

```bash
git add -A
git commit -m "fix: address issues found during end-to-end testing"
```

---

## Task Dependency Graph

```
Task 1 (Scaffold)
  └→ Task 2 (Auth)
       └→ Task 3 (Screenshot tools)
       └→ Task 4 (Collection tools)
       └→ Task 5 (Automation tools)
       └→ Task 6 (Write tools)
       └→ Task 7 (Resources)
       └→ Task 8 (Widget)
            └→ Task 9 (Deploy + E2E test)
```

Tasks 3-8 all depend on Task 2 (auth) but are independent of each other and can be worked on in any order. Task 9 depends on all others.
