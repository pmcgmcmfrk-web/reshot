import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import { Hono } from "hono";
import { createClient } from "@supabase/supabase-js";
import { z } from "zod";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const app = new Hono().basePath("/mcp-server");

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

function createMcpServer(supabase: ReturnType<typeof createClient>, user: { id: string }) {
  const server = new McpServer({
    name: "reshot",
    version: "0.1.0",
  });

  // Test tool that proves auth works
  server.registerTool("whoami", {
    title: "Who Am I",
    description: "Returns the authenticated user's ID and confirms the MCP server connection is working.",
    inputSchema: {},
  }, async () => ({
    content: [{ type: "text", text: `Authenticated as user: ${user.id}` }],
  }));

  // Tool 1: search_screenshots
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

  // Tool 2: get_screenshot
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

  // Tool 3: list_collections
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

  // Tool 4: get_collection_items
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

  // Tool 10: create_collection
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

  // Tool 11: add_to_collection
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

  return server;
}

app.all("/mcp", async (c) => {
  let supabase, user;
  try {
    ({ supabase, user } = await getAuthenticatedClient(c.req.raw));
  } catch (err) {
    return c.json({ error: (err as Error).message }, 401);
  }

  const mcpServer = createMcpServer(supabase, user);
  const transport = new WebStandardStreamableHTTPServerTransport();
  await mcpServer.connect(transport);
  return transport.handleRequest(c.req.raw);
});

app.get("/health", (c) => c.json({ status: "ok", server: "reshot-mcp" }));

Deno.serve(app.fetch);
