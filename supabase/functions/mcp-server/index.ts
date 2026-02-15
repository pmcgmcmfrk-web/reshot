import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import { Hono } from "hono";
import { createClient } from "@supabase/supabase-js";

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
