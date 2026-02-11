import { createClient } from "npm:@supabase/supabase-js@2";
import { DOMParser } from "https://deno.land/x/deno_dom@v0.1.48/deno-dom-wasm.ts";

const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

interface ProcessRequest {
  image_path: string;
  source_app: string | null;
}

// ── Types for the 3-step pipeline ──────────────────────────────────────────

interface GroundingChunk {
  web?: { uri: string; title: string };
}

interface GroundingMetadata {
  webSearchQueries?: string[];
  groundingChunks?: GroundingChunk[];
  groundingSupports?: {
    segment: { startIndex: number; endIndex: number; text: string };
    groundingChunkIndices: number[];
  }[];
}

interface WebScrapeData {
  url: string;
  og: Record<string, string>;
  jsonLd: Record<string, unknown>[];
}

// ── STEP 2: Fetch URL and extract OpenGraph + JSON-LD ──────────────────────

async function scrapeStructuredData(url: string): Promise<WebScrapeData | null> {
  try {
    const resp = await fetch(url, {
      headers: {
        "User-Agent":
          "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
        Accept: "text/html",
      },
      redirect: "follow",
      signal: AbortSignal.timeout(8000),
    });

    if (!resp.ok) return null;

    const html = await resp.text();
    const doc = new DOMParser().parseFromString(html, "text/html");
    if (!doc) return null;

    // Extract OpenGraph meta tags
    const og: Record<string, string> = {};
    const metaTags = doc.querySelectorAll('meta[property^="og:"], meta[name^="og:"]');
    for (const meta of metaTags) {
      const key =
        (meta as unknown as HTMLMetaElement).getAttribute("property") ||
        (meta as unknown as HTMLMetaElement).getAttribute("name");
      const value = (meta as unknown as HTMLMetaElement).getAttribute("content");
      if (key && value) {
        og[key.replace("og:", "")] = value;
      }
    }

    // Also grab price meta tags (common on e-commerce)
    const priceMetas = doc.querySelectorAll(
      'meta[property="product:price:amount"], meta[property="product:price:currency"], meta[property="og:price:amount"], meta[property="og:price:currency"]'
    );
    for (const meta of priceMetas) {
      const key = (meta as unknown as HTMLMetaElement).getAttribute("property");
      const value = (meta as unknown as HTMLMetaElement).getAttribute("content");
      if (key && value) {
        og[key] = value;
      }
    }

    // Extract JSON-LD structured data
    const jsonLd: Record<string, unknown>[] = [];
    const scripts = doc.querySelectorAll('script[type="application/ld+json"]');
    for (const script of scripts) {
      try {
        const data = JSON.parse(script.textContent || "");
        if (Array.isArray(data)) {
          jsonLd.push(...data);
        } else {
          jsonLd.push(data);
        }
      } catch {
        // skip malformed JSON-LD
      }
    }

    return { url, og, jsonLd };
  } catch {
    return null;
  }
}

// ── STEP 3: Merge all data sources ─────────────────────────────────────────

function mergeAnalysis(
  visionAnalysis: Record<string, unknown>,
  groundingMeta: GroundingMetadata | null,
  scrapeData: WebScrapeData | null
): Record<string, unknown> {
  const merged = { ...visionAnalysis };
  const extractedData = { ...(visionAnalysis.extracted_data as Record<string, unknown> || {}) };

  // Enrich from grounding metadata
  if (groundingMeta) {
    // Add grounding sources
    if (groundingMeta.groundingChunks?.length) {
      (merged as Record<string, unknown>).grounding_sources = groundingMeta.groundingChunks
        .filter((c) => c.web)
        .map((c) => ({ url: c.web!.uri, title: c.web!.title }));
    }
    if (groundingMeta.webSearchQueries?.length) {
      (merged as Record<string, unknown>).search_queries = groundingMeta.webSearchQueries;
    }
  }

  // Enrich from web scrape
  if (scrapeData) {
    // If vision didn't find a source_url, use the scraped one
    if (!merged.source_url && scrapeData.url) {
      merged.source_url = scrapeData.url;
    }

    // OpenGraph enrichment
    if (scrapeData.og.title && !extractedData.product_name) {
      extractedData.product_name = scrapeData.og.title;
    }
    if (scrapeData.og.description && !merged.summary) {
      merged.summary = scrapeData.og.description;
    }
    if (scrapeData.og.image) {
      extractedData.og_image = scrapeData.og.image;
    }
    if (scrapeData.og["price:amount"] || scrapeData.og["og:price:amount"] || scrapeData.og["product:price:amount"]) {
      const price =
        scrapeData.og["price:amount"] ||
        scrapeData.og["og:price:amount"] ||
        scrapeData.og["product:price:amount"];
      const currency =
        scrapeData.og["price:currency"] ||
        scrapeData.og["og:price:currency"] ||
        scrapeData.og["product:price:currency"] ||
        "USD";
      extractedData.live_price = price;
      extractedData.live_currency = currency;
    }

    // JSON-LD enrichment — extract Product, Event, Recipe, Article schemas
    for (const ld of scrapeData.jsonLd) {
      const type = (ld["@type"] as string || "").toLowerCase();

      if (type === "product") {
        if (ld.name) extractedData.product_name = extractedData.product_name || ld.name;
        if (ld.brand) extractedData.brand = ld.brand;
        if (ld.sku) extractedData.sku = ld.sku;
        const offers = ld.offers as Record<string, unknown> | undefined;
        if (offers?.price) {
          extractedData.live_price = String(offers.price);
          extractedData.live_currency = String(offers.priceCurrency || "USD");
          extractedData.availability = offers.availability as string;
        }
        if (ld.aggregateRating) {
          extractedData.rating = ld.aggregateRating;
        }
      }

      if (type === "event") {
        if (ld.name) extractedData.event_name = extractedData.event_name || ld.name;
        if (ld.startDate) extractedData.date = extractedData.date || ld.startDate;
        if (ld.location) extractedData.venue = ld.location;
      }

      if (type === "recipe") {
        if (ld.name) extractedData.dish_name = extractedData.dish_name || ld.name;
        if (ld.prepTime) extractedData.prep_time = extractedData.prep_time || ld.prepTime;
        if (ld.recipeYield) extractedData.servings = extractedData.servings || ld.recipeYield;
      }

      if (type === "article" || type === "newsarticle") {
        if (ld.headline) extractedData.title = extractedData.title || ld.headline;
        if (ld.author) extractedData.author = extractedData.author || ld.author;
        if (ld.datePublished) extractedData.published_date = ld.datePublished;
      }
    }
  }

  merged.extracted_data = extractedData;
  return merged;
}

// ── Main handler ───────────────────────────────────────────────────────────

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

    // ── STEP 1: Vision + Grounded Search ──────────────────────────────────
    // Send the screenshot to Gemini WITH google_search tool enabled.
    // Gemini sees the image, identifies what it is, then autonomously searches
    // the web for current prices, availability, flight status, etc.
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
                  text: `You are Reshot's screenshot analysis engine with web search capabilities.

STEP 1: Analyze the screenshot visually — identify what it shows.
STEP 2: If relevant, USE YOUR GOOGLE SEARCH TOOL to find:
  - Current prices / availability (for products)
  - Real-time flight status (for flights/boarding passes)
  - Full article text or summary (for articles/news)
  - Event details, tickets, venue info (for events)
  - Restaurant reviews, hours, menu (for food/restaurants)
  - Recipe details (for recipes)
  - Any other real-time info that enriches what's in the screenshot

STEP 3: Combine your visual analysis with search results into this JSON structure.

Determine the category from: product, article, flight, hotel, event, recipe, receipt, coupon, contact, social, conversation, code, map, other.

Return ONLY valid JSON (no markdown fences, no extra text before/after):
{
  "category": "string",
  "confidence": 0.0-1.0,
  "title": "concise descriptive title",
  "summary": "1-2 sentence description enriched with search results if available",
  "extracted_data": {
    // For product: price, retailer, product_name, color, size, url, current_price (from search), availability, reviews_summary, rating
    // For flight: airline, flight_number, date, time, passenger, seat, booking_ref, departure, arrival, flight_status (from search), gate, delay_info
    // For article: title, author, publication, topic_tags, estimated_reading_time, full_summary (from search), published_date
    // For recipe: dish_name, cuisine, prep_time, servings, ingredients, steps_summary, rating (from search), source_url
    // For event: event_name, date, time, venue, address, price, organizer, tickets_available (from search)
    // For receipt: store, items, total, date, store_address
    // For other categories: relevant key-value pairs
  },
  "source_url": "URL found from search or visible in screenshot, else null",
  "suggested_actions": [
    {
      "type": "price_watch|reminder|share|open_url|add_calendar|shopping_list|track_flight|save_recipe",
      "label": "human-readable button label",
      "config": {}
    }
  ],
  "contact_matches": [
    {"name": "full name if detected", "context": "passenger|recipient|sender|mentioned"}
  ],
  "search_enriched": true/false
}`,
                },
              ],
            },
          ],
          tools: [{ google_search: {} }],
          generationConfig: {
            temperature: 0.1,
            maxOutputTokens: 2048,
          },
        }),
      }
    );

    if (!geminiResponse.ok) {
      const errBody = await geminiResponse.text();
      throw new Error(`Gemini API error ${geminiResponse.status}: ${errBody}`);
    }

    const geminiResult = await geminiResponse.json();
    const candidate = geminiResult.candidates?.[0];

    // Extract text from response parts (may be split across multiple parts
    // when grounding is used — Gemini can interleave text and tool-use parts)
    let responseText = "";
    for (const part of candidate?.content?.parts || []) {
      if (part.text) responseText += part.text;
    }

    // Extract grounding metadata
    const groundingMeta: GroundingMetadata | null =
      candidate?.groundingMetadata || null;

    // Parse the JSON from Gemini's text response
    const cleanJson = responseText
      .replace(/```json\n?/g, "")
      .replace(/```\n?/g, "")
      .trim();

    // Find the JSON object in the response (Gemini may add text around it)
    const jsonMatch = cleanJson.match(/\{[\s\S]*\}/);
    if (!jsonMatch) {
      throw new Error("No JSON found in Gemini response");
    }
    const visionAnalysis = JSON.parse(jsonMatch[0]);

    // ── STEP 2: Fetch URL for OpenGraph + JSON-LD ─────────────────────────
    // If we got a URL from vision analysis or from grounding, fetch it
    // to extract structured data that might be richer than what vision saw.
    let bestUrl: string | null = visionAnalysis.source_url || null;

    // Check grounding chunks for URLs if vision didn't find one
    if (!bestUrl && groundingMeta?.groundingChunks?.length) {
      for (const chunk of groundingMeta.groundingChunks) {
        if (chunk.web?.uri && !chunk.web.uri.includes("vertexaisearch.cloud.google.com")) {
          bestUrl = chunk.web.uri;
          break;
        }
      }
    }

    let scrapeData: WebScrapeData | null = null;
    if (bestUrl) {
      scrapeData = await scrapeStructuredData(bestUrl);
    }

    // ── STEP 3: Merge everything ──────────────────────────────────────────
    const analysis = mergeAnalysis(visionAnalysis, groundingMeta, scrapeData);

    // Update screenshot with analysis results
    const { data: updated, error: updateError } = await supabase
      .from("screenshots")
      .update({
        status: "done",
        processed_at: new Date().toISOString(),
        category: analysis.category as string,
        title: analysis.title as string,
        summary: analysis.summary as string,
        extracted_data: analysis.extracted_data || {},
        source_url: analysis.source_url as string | null,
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
      .eq("category", analysis.category as string)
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
          name: categoryNames[analysis.category as string] || "Other",
          type: "smart",
          category: analysis.category as string,
          icon: categoryIcons[analysis.category as string] || "square.grid.2x2",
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
        pipeline: {
          grounding_used: !!groundingMeta?.groundingChunks?.length,
          search_queries: groundingMeta?.webSearchQueries || [],
          sources_found: groundingMeta?.groundingChunks?.length || 0,
          url_scraped: scrapeData?.url || null,
          og_tags_found: scrapeData ? Object.keys(scrapeData.og).length : 0,
          jsonld_schemas_found: scrapeData?.jsonLd?.length || 0,
        },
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
