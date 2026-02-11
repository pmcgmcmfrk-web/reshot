import { createClient } from "npm:@supabase/supabase-js@2";
import Anthropic from "npm:@anthropic-ai/sdk";

const ANTHROPIC_API_KEY = Deno.env.get("ANTHROPIC_API_KEY")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

interface AskRequest {
  message: string;
  conversation_history?: Array<{ role: string; content: string }>;
}

Deno.serve(async (req) => {
  // Handle CORS preflight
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

  const { message, conversation_history }: AskRequest = await req.json();

  // Fetch user's recent screenshots for context
  const { data: screenshots } = await supabase
    .from("screenshots")
    .select(
      "id, title, category, summary, extracted_data, image_path, created_at"
    )
    .eq("user_id", user.id)
    .eq("status", "done")
    .order("created_at", { ascending: false })
    .limit(20);

  // Build screenshot context
  const screenshotContext = (screenshots || [])
    .map(
      (s: any, i: number) =>
        `[Screenshot ${i + 1}] ID: ${s.id} | ${s.category} | "${s.title}" | ${s.summary} | Data: ${JSON.stringify(s.extracted_data)} | Saved: ${s.created_at}`
    )
    .join("\n");

  const anthropic = new Anthropic({ apiKey: ANTHROPIC_API_KEY });

  const systemPrompt = `You are Reshot's AI assistant. You help users find, understand, and act on their saved screenshots.

You have access to the user's screenshot library. When answering:
- Reference specific screenshots by their title
- Suggest actionable next steps (track price, set reminder, etc.)
- If asked to summarize or compare, synthesize across multiple screenshots
- Be concise and helpful
- Format responses with markdown for readability

User's screenshots:
${screenshotContext || "No screenshots saved yet."}`;

  const messages: Array<{ role: "user" | "assistant"; content: string }> = [
    ...(conversation_history || []).map((m: any) => ({
      role: m.role as "user" | "assistant",
      content: m.content,
    })),
    { role: "user" as const, content: message },
  ];

  try {
    const response = await anthropic.messages.create({
      model: "claude-opus-4-6-20260205",
      max_tokens: 1024,
      system: systemPrompt,
      messages,
    });

    const assistantMessage =
      response.content[0].type === "text" ? response.content[0].text : "";

    return new Response(JSON.stringify({ message: assistantMessage }), {
      headers: {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
      },
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: String(error) }), {
      status: 500,
      headers: {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
      },
    });
  }
});
