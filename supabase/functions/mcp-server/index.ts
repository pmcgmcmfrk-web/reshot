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
