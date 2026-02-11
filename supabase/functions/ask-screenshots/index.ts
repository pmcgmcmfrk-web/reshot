import { createClient } from "npm:@supabase/supabase-js@2";
import Anthropic from "npm:@anthropic-ai/sdk";

const ANTHROPIC_API_KEY = Deno.env.get("ANTHROPIC_API_KEY")!;
const BRAVE_SEARCH_API_KEY = Deno.env.get("BRAVE_SEARCH_API_KEY")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const MAX_ITERATIONS = 10;

// ─── Tool Definitions ────────────────────────────────────────

const tools: Anthropic.Tool[] = [
  {
    name: "web_search",
    description:
      "Search the internet using Brave Search. Use this to find current prices, news, reviews, or any information the user might need based on their screenshots.",
    input_schema: {
      type: "object" as const,
      properties: {
        query: {
          type: "string",
          description: "The search query",
        },
      },
      required: ["query"],
    },
  },
  {
    name: "web_fetch",
    description:
      "Fetch and read the text content of a webpage. Use this to get details from a URL found in a screenshot or search result.",
    input_schema: {
      type: "object" as const,
      properties: {
        url: {
          type: "string",
          description: "The URL to fetch",
        },
      },
      required: ["url"],
    },
  },
  {
    name: "query_screenshots",
    description:
      "Search and filter the user's screenshot library. Returns matching screenshots with their AI-analyzed data.",
    input_schema: {
      type: "object" as const,
      properties: {
        category: {
          type: "string",
          description:
            "Filter by category: product, article, flight, hotel, event, recipe, receipt, social, code, other",
        },
        search: {
          type: "string",
          description:
            "Text search across title and summary fields",
        },
        limit: {
          type: "number",
          description: "Maximum results to return (default 10)",
        },
      },
    },
  },
  {
    name: "get_screenshot_detail",
    description:
      "Get full details of a specific screenshot including all extracted data fields.",
    input_schema: {
      type: "object" as const,
      properties: {
        screenshot_id: {
          type: "string",
          description: "The UUID of the screenshot",
        },
      },
      required: ["screenshot_id"],
    },
  },
  {
    name: "create_automation",
    description:
      "Create a new automation for the user. Automations are persistent background tasks that monitor or act on screenshot-related data. Examples: price tracking, reminders, notifications.",
    input_schema: {
      type: "object" as const,
      properties: {
        screenshot_id: {
          type: "string",
          description: "The screenshot this automation relates to",
        },
        type: {
          type: "string",
          description:
            "Automation type: price_watch, reminder, restock, flight_status, or any custom type",
        },
        description: {
          type: "string",
          description:
            "Human-readable description of what this automation does",
        },
        config: {
          type: "object",
          description:
            "Configuration object with automation-specific settings (e.g. target_price, check_interval, urls_to_monitor)",
        },
      },
      required: ["screenshot_id", "type", "description"],
    },
  },
  {
    name: "manage_collection",
    description:
      "Create a new collection or add a screenshot to an existing collection. Collections are folders that organize screenshots by topic, trip, project, etc.",
    input_schema: {
      type: "object" as const,
      properties: {
        action: {
          type: "string",
          enum: ["create", "add_item"],
          description: "Whether to create a new collection or add to existing",
        },
        name: {
          type: "string",
          description: "Collection name (for create action)",
        },
        collection_id: {
          type: "string",
          description: "Existing collection ID (for add_item action)",
        },
        screenshot_id: {
          type: "string",
          description: "Screenshot to add (for add_item action)",
        },
        icon: {
          type: "string",
          description: "SF Symbol icon name for the collection",
        },
      },
      required: ["action"],
    },
  },
];

// ─── Tool Execution ──────────────────────────────────────────

async function executeTool(
  name: string,
  input: Record<string, unknown>,
  userId: string,
  supabase: ReturnType<typeof createClient>
): Promise<string> {
  switch (name) {
    case "web_search":
      return await webSearch(input.query as string);
    case "web_fetch":
      return await webFetch(input.url as string);
    case "query_screenshots":
      return await queryScreenshots(input, userId, supabase);
    case "get_screenshot_detail":
      return await getScreenshotDetail(
        input.screenshot_id as string,
        userId,
        supabase
      );
    case "create_automation":
      return await createAutomation(input, userId, supabase);
    case "manage_collection":
      return await manageCollection(input, userId, supabase);
    default:
      return JSON.stringify({ error: `Unknown tool: ${name}` });
  }
}

async function webSearch(query: string): Promise<string> {
  try {
    const response = await fetch(
      `https://api.search.brave.com/res/v1/web/search?q=${encodeURIComponent(query)}&count=5`,
      {
        headers: {
          Accept: "application/json",
          "Accept-Encoding": "gzip",
          "X-Subscription-Token": BRAVE_SEARCH_API_KEY,
        },
      }
    );
    if (!response.ok) {
      return JSON.stringify({
        error: `Search failed: ${response.status}`,
      });
    }
    const data = await response.json();
    const results = (data.web?.results || [])
      .slice(0, 5)
      .map((r: { title: string; url: string; description: string }) => ({
        title: r.title,
        url: r.url,
        snippet: r.description,
      }));
    return JSON.stringify({ results, query });
  } catch (e) {
    return JSON.stringify({ error: String(e) });
  }
}

async function webFetch(url: string): Promise<string> {
  try {
    const response = await fetch(url, {
      headers: { "User-Agent": "Reshot/1.0" },
      redirect: "follow",
    });
    if (!response.ok) {
      return JSON.stringify({ error: `Fetch failed: ${response.status}` });
    }
    const html = await response.text();
    // Simple text extraction: strip tags, collapse whitespace
    const text = html
      .replace(/<script[^>]*>[\s\S]*?<\/script>/gi, "")
      .replace(/<style[^>]*>[\s\S]*?<\/style>/gi, "")
      .replace(/<[^>]+>/g, " ")
      .replace(/\s+/g, " ")
      .trim()
      .slice(0, 3000);
    return JSON.stringify({ url, text_content: text });
  } catch (e) {
    return JSON.stringify({ error: String(e) });
  }
}

async function queryScreenshots(
  input: Record<string, unknown>,
  userId: string,
  supabase: ReturnType<typeof createClient>
): Promise<string> {
  let query = supabase
    .from("screenshots")
    .select(
      "id, title, category, summary, extracted_data, source_url, created_at"
    )
    .eq("user_id", userId)
    .eq("status", "done")
    .order("created_at", { ascending: false })
    .limit((input.limit as number) || 10);

  if (input.category) {
    query = query.eq("category", input.category as string);
  }
  if (input.search) {
    query = query.or(
      `title.ilike.%${input.search}%,summary.ilike.%${input.search}%`
    );
  }

  const { data, error } = await query;
  if (error) return JSON.stringify({ error: error.message });
  return JSON.stringify({ screenshots: data, count: data?.length || 0 });
}

async function getScreenshotDetail(
  screenshotId: string,
  userId: string,
  supabase: ReturnType<typeof createClient>
): Promise<string> {
  const { data, error } = await supabase
    .from("screenshots")
    .select("*")
    .eq("id", screenshotId)
    .eq("user_id", userId)
    .single();

  if (error) return JSON.stringify({ error: error.message });
  return JSON.stringify(data);
}

async function createAutomation(
  input: Record<string, unknown>,
  userId: string,
  supabase: ReturnType<typeof createClient>
): Promise<string> {
  const { data, error } = await supabase
    .from("automations")
    .insert({
      user_id: userId,
      screenshot_id: input.screenshot_id,
      type: input.type,
      status: "active",
      config: {
        description: input.description,
        ...(input.config as Record<string, unknown> || {}),
      },
    })
    .select("id, type, status")
    .single();

  if (error) return JSON.stringify({ error: error.message });
  return JSON.stringify({
    success: true,
    automation: data,
    message: `Automation "${input.description}" created successfully`,
  });
}

async function manageCollection(
  input: Record<string, unknown>,
  userId: string,
  supabase: ReturnType<typeof createClient>
): Promise<string> {
  if (input.action === "create") {
    const { data, error } = await supabase
      .from("collections")
      .insert({
        user_id: userId,
        name: input.name,
        type: "manual",
        icon: input.icon || "folder",
      })
      .select("id, name")
      .single();

    if (error) return JSON.stringify({ error: error.message });
    return JSON.stringify({ success: true, collection: data });
  } else if (input.action === "add_item") {
    const { error } = await supabase.from("collection_items").insert({
      collection_id: input.collection_id,
      screenshot_id: input.screenshot_id,
    });
    if (error) return JSON.stringify({ error: error.message });
    return JSON.stringify({ success: true, message: "Item added to collection" });
  }
  return JSON.stringify({ error: "Invalid action" });
}

// ─── SSE Helpers ─────────────────────────────────────────────

function sseEvent(
  writer: WritableStreamDefaultWriter<Uint8Array>,
  type: string,
  data: Record<string, unknown>
): Promise<void> {
  const encoder = new TextEncoder();
  const payload = JSON.stringify({ type, ...data });
  return writer.write(encoder.encode(`data: ${payload}\n\n`));
}

// ─── System Prompt ───────────────────────────────────────────

function buildSystemPrompt(screenshotContext: string): string {
  return `You are Reshot's AI agent. You help users find, understand, and take action on their saved screenshots.

You have access to powerful tools:
- **web_search**: Search the internet for current prices, information, reviews
- **web_fetch**: Read the full content of any webpage
- **query_screenshots**: Search the user's screenshot library
- **get_screenshot_detail**: Get full details of a specific screenshot
- **create_automation**: Set up persistent automations (price tracking, reminders, etc.)
- **manage_collection**: Organize screenshots into collections

When a user asks something:
1. Think about what tools you need to fulfill their request
2. Use tools proactively — don't just describe what you could do, actually DO it
3. If finding a product price, SEARCH the web and report real results
4. If creating an automation, actually CREATE it in the database
5. Be concise but thorough in your final response
6. Always explain what you did and what the user can expect

You are an agent that ACTS, not just a chatbot that talks.

User's recent screenshots for context:
${screenshotContext || "No screenshots saved yet."}`;
}

// ─── Main Handler ────────────────────────────────────────────

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Allow-Headers":
          "authorization, x-client-info, apikey, content-type",
      },
    });
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  // Auth
  const authHeader = req.headers.get("Authorization")!;
  const {
    data: { user },
  } = await supabase.auth.getUser(authHeader.replace("Bearer ", ""));

  if (!user) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
      headers: { "Content-Type": "application/json" },
    });
  }

  const { message, conversation_history } = await req.json();

  // Load screenshot context
  const { data: screenshots } = await supabase
    .from("screenshots")
    .select(
      "id, title, category, summary, extracted_data, source_url, created_at"
    )
    .eq("user_id", user.id)
    .eq("status", "done")
    .order("created_at", { ascending: false })
    .limit(20);

  const screenshotContext = (screenshots || [])
    .map(
      (s: any, i: number) =>
        `[${i + 1}] ID:${s.id} | ${s.category} | "${s.title}" | ${s.summary} | Data:${JSON.stringify(s.extracted_data)} | URL:${s.source_url || "none"}`
    )
    .join("\n");

  // Set up SSE stream
  const { readable, writable } = new TransformStream<Uint8Array>();
  const writer = writable.getWriter();
  const anthropic = new Anthropic({ apiKey: ANTHROPIC_API_KEY });

  // Run agentic loop in background
  (async () => {
    try {
      const messages: Anthropic.MessageParam[] = [
        ...(conversation_history || []).map(
          (m: { role: string; content: string }) => ({
            role: m.role as "user" | "assistant",
            content: m.content,
          })
        ),
        { role: "user" as const, content: message },
      ];

      let iteration = 0;
      const actionsTaken: Array<{
        tool: string;
        input: Record<string, unknown>;
        summary: string;
      }> = [];

      while (iteration < MAX_ITERATIONS) {
        iteration++;

        // Stream thinking event
        await sseEvent(writer, "thinking", {
          content:
            iteration === 1
              ? "Analyzing your request..."
              : "Processing results...",
        });

        const response = await anthropic.messages.create({
          model: "claude-opus-4-6-20260205",
          max_tokens: 2048,
          system: buildSystemPrompt(screenshotContext),
          messages,
          tools,
        });

        // Process response content blocks
        const assistantContent: Anthropic.ContentBlock[] = response.content;
        const toolUseBlocks: Anthropic.ToolUseBlock[] = [];

        for (const block of assistantContent) {
          if (block.type === "text" && block.text) {
            await sseEvent(writer, "text", { content: block.text });
          } else if (block.type === "tool_use") {
            toolUseBlocks.push(block);
          }
        }

        // If no tool calls, we're done
        if (response.stop_reason !== "tool_use" || toolUseBlocks.length === 0) {
          break;
        }

        // Execute each tool call
        const toolResults: Anthropic.ToolResultBlockParam[] = [];

        for (const toolCall of toolUseBlocks) {
          // Stream tool_call event
          await sseEvent(writer, "tool_call", {
            tool: toolCall.name,
            input: toolCall.input,
            description: describeToolCall(
              toolCall.name,
              toolCall.input as Record<string, unknown>
            ),
          });

          // Execute the tool
          const result = await executeTool(
            toolCall.name,
            toolCall.input as Record<string, unknown>,
            user.id,
            supabase
          );

          // Stream tool_result event
          const parsedResult = JSON.parse(result);
          await sseEvent(writer, "tool_result", {
            tool: toolCall.name,
            result: parsedResult,
            summary: summarizeToolResult(toolCall.name, parsedResult),
          });

          toolResults.push({
            type: "tool_result",
            tool_use_id: toolCall.id,
            content: result,
          });

          actionsTaken.push({
            tool: toolCall.name,
            input: toolCall.input as Record<string, unknown>,
            summary: describeToolCall(
              toolCall.name,
              toolCall.input as Record<string, unknown>
            ),
          });
        }

        // Add assistant message and tool results to conversation
        messages.push({ role: "assistant", content: assistantContent });
        messages.push({ role: "user", content: toolResults });
      }

      // Stream done event
      await sseEvent(writer, "done", { actions_taken: actionsTaken });
    } catch (error) {
      await sseEvent(writer, "error", { message: String(error) });
    } finally {
      await writer.close();
    }
  })();

  return new Response(readable, {
    headers: {
      "Content-Type": "text/event-stream",
      "Cache-Control": "no-cache",
      Connection: "keep-alive",
      "Access-Control-Allow-Origin": "*",
    },
  });
});

// ─── Helpers ─────────────────────────────────────────────────

function describeToolCall(
  name: string,
  input: Record<string, unknown>
): string {
  switch (name) {
    case "web_search":
      return `Searching the web for "${input.query}"`;
    case "web_fetch":
      return `Reading content from ${input.url}`;
    case "query_screenshots":
      return input.search
        ? `Searching screenshots for "${input.search}"`
        : input.category
          ? `Looking for ${input.category} screenshots`
          : "Browsing your screenshot library";
    case "get_screenshot_detail":
      return "Getting screenshot details";
    case "create_automation":
      return `Creating automation: ${input.description || input.type}`;
    case "manage_collection":
      return input.action === "create"
        ? `Creating collection "${input.name}"`
        : "Adding to collection";
    default:
      return `Using ${name}`;
  }
}

function summarizeToolResult(
  name: string,
  result: Record<string, unknown>
): string {
  if (result.error) return `Error: ${result.error}`;

  switch (name) {
    case "web_search": {
      const results = result.results as Array<{ title: string }>;
      return `Found ${results?.length || 0} results`;
    }
    case "web_fetch":
      return "Page content loaded";
    case "query_screenshots": {
      const count = result.count as number;
      return `Found ${count} screenshot${count !== 1 ? "s" : ""}`;
    }
    case "get_screenshot_detail":
      return "Screenshot details loaded";
    case "create_automation":
      return "Automation created successfully";
    case "manage_collection":
      return result.message as string || "Collection updated";
    default:
      return "Done";
  }
}
