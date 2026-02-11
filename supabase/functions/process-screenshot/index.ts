import { createClient } from "npm:@supabase/supabase-js@2";

const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

interface ProcessRequest {
  image_path: string;
  source_app: string | null;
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

  // Get the authenticated user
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

  const { image_path, source_app }: ProcessRequest = await req.json();

  // Insert pending screenshot record
  const { data: screenshot, error: insertError } = await supabase
    .from("screenshots")
    .insert({
      user_id: user.id,
      image_path,
      source_app,
      status: "processing",
      captured_at: new Date().toISOString(),
    })
    .select()
    .single();

  if (insertError) {
    return new Response(JSON.stringify({ error: insertError.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  try {
    // Download image from Storage
    const { data: imageData, error: downloadError } = await supabase.storage
      .from("screenshots")
      .download(image_path);

    if (downloadError) throw downloadError;

    // Convert to base64
    const arrayBuffer = await imageData.arrayBuffer();
    const uint8Array = new Uint8Array(arrayBuffer);
    let binary = "";
    const chunkSize = 8192;
    for (let i = 0; i < uint8Array.length; i += chunkSize) {
      const chunk = uint8Array.subarray(i, i + chunkSize);
      binary += String.fromCharCode(...chunk);
    }
    const base64Image = btoa(binary);

    // Call Gemini 2.5 Flash
    const geminiResponse = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${GEMINI_API_KEY}`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          contents: [
            {
              parts: [
                {
                  inlineData: {
                    mimeType: "image/jpeg",
                    data: base64Image,
                  },
                },
                {
                  text: `You are Reshot's screenshot analysis engine. Analyze this screenshot and return ONLY valid JSON (no markdown, no code fences).

Determine the category from: product, article, flight, hotel, event, recipe, receipt, coupon, contact, social, conversation, code, map, other.

Return this exact JSON structure:
{
  "category": "string",
  "confidence": 0.0-1.0,
  "title": "concise descriptive title",
  "summary": "1-2 sentence description",
  "extracted_data": {
    // For product: price, retailer, product_name, color, size, url
    // For flight: airline, flight_number, date, time, passenger, seat, booking_ref, departure, arrival
    // For article: title, author, publication, topic_tags, estimated_reading_time
    // For recipe: dish_name, cuisine, prep_time, servings, ingredients, steps_summary
    // For event: event_name, date, time, venue, address, price, organizer
    // For receipt: store, items, total, date
    // For other categories: relevant key-value pairs
  },
  "source_url": "if visible in screenshot, else null",
  "suggested_actions": [
    {
      "type": "price_watch|reminder|share|open_url|add_calendar|shopping_list",
      "label": "human-readable button label",
      "config": {}
    }
  ],
  "contact_matches": [
    {"name": "full name if detected", "context": "passenger|recipient|sender|mentioned"}
  ]
}`,
                },
              ],
            },
          ],
          generationConfig: {
            temperature: 0.1,
            maxOutputTokens: 1024,
            responseMimeType: "application/json",
          },
        }),
      }
    );

    if (!geminiResponse.ok) {
      const errBody = await geminiResponse.text();
      throw new Error(`Gemini API error ${geminiResponse.status}: ${errBody}`);
    }

    const geminiResult = await geminiResponse.json();
    const responseText =
      geminiResult.candidates?.[0]?.content?.parts?.[0]?.text || "{}";

    // Parse the JSON response (strip markdown fences if present just in case)
    const cleanJson = responseText
      .replace(/```json\n?/g, "")
      .replace(/```\n?/g, "")
      .trim();
    const analysis = JSON.parse(cleanJson);

    // Update screenshot with analysis results
    const { data: updated, error: updateError } = await supabase
      .from("screenshots")
      .update({
        status: "done",
        processed_at: new Date().toISOString(),
        category: analysis.category,
        title: analysis.title,
        summary: analysis.summary,
        extracted_data: analysis.extracted_data || {},
        source_url: analysis.source_url,
      })
      .eq("id", screenshot.id)
      .select()
      .single();

    if (updateError) throw updateError;

    // Auto-assign to smart collection
    const { data: existingCollection } = await supabase
      .from("collections")
      .select("id")
      .eq("user_id", user.id)
      .eq("type", "smart")
      .eq("category", analysis.category)
      .single();

    let collectionId: string;
    if (existingCollection) {
      collectionId = existingCollection.id;
    } else {
      const categoryNames: Record<string, string> = {
        product: "Products",
        article: "Articles",
        flight: "Travel",
        hotel: "Travel",
        travel: "Travel",
        recipe: "Recipes",
        event: "Events",
        receipt: "Finance",
        coupon: "Finance",
        social: "Social",
        conversation: "Conversations",
        code: "Code",
        contact: "Contacts",
        map: "Maps",
      };
      const categoryIcons: Record<string, string> = {
        product: "bag",
        article: "doc.text",
        flight: "airplane",
        hotel: "bed.double",
        travel: "airplane",
        recipe: "fork.knife",
        event: "calendar",
        receipt: "receipt",
        coupon: "tag",
        social: "person.2",
        conversation: "bubble.left.and.bubble.right",
        code: "chevron.left.forwardslash.chevron.right",
        contact: "person.crop.circle",
        map: "map",
      };
      const { data: newCollection } = await supabase
        .from("collections")
        .insert({
          user_id: user.id,
          name: categoryNames[analysis.category] || "Other",
          type: "smart",
          category: analysis.category,
          icon: categoryIcons[analysis.category] || "square.grid.2x2",
        })
        .select()
        .single();
      collectionId = newCollection!.id;
    }

    await supabase.from("collection_items").insert({
      collection_id: collectionId,
      screenshot_id: screenshot.id,
    });

    return new Response(
      JSON.stringify({
        screenshot: updated,
        analysis,
      }),
      {
        headers: {
          "Content-Type": "application/json",
          "Access-Control-Allow-Origin": "*",
        },
      }
    );
  } catch (error) {
    // Mark as failed
    await supabase
      .from("screenshots")
      .update({ status: "failed" })
      .eq("id", screenshot.id);

    return new Response(JSON.stringify({ error: String(error) }), {
      status: 500,
      headers: {
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
      },
    });
  }
});
