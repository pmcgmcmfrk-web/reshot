/**
 * Generate voiceover audio using ElevenLabs API.
 *
 * Usage: node scripts/generate-voiceover.mjs
 *
 * Generates individual audio clips per section → public/audio/
 * Then Remotion composites them with <Audio> at the right offsets.
 */

import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const OUT_DIR = path.join(__dirname, "..", "public", "audio");

const API_KEY = process.env.ELEVENLABS_API_KEY;
if (!API_KEY) {
  console.error("Missing ELEVENLABS_API_KEY environment variable");
  process.exit(1);
}
// "Adam" — calm, confident male voice. Change voice_id for different voice.
// See https://api.elevenlabs.io/v1/voices for full list.
const VOICE_ID = "pNInz6obpgDQGcFmaJgB"; // Adam

const SECTIONS = [
  {
    name: "01-intro",
    text: `You screenshot fifty things a week. Products, flights, articles, recipes. They sit in your camera roll — forgotten. Dead data. What if every screenshot came alive? This is Reshot.`,
  },
  {
    name: "02-capture",
    text: `Take a screenshot of any product. Claude instantly extracts the name, price, brand, and every detail — no templates, no rules. Pure AI understanding.`,
  },
  {
    name: "03-actions",
    text: `Now set a price alert with one tap. Reshot creates a live automation that checks the web for price drops — powered by Claude's web search.`,
  },
  {
    name: "04-ask",
    text: `Switch to Ask mode. Ask Claude anything about your screenshots. How has this price been trending? Claude pulls your automation data and renders a live price chart — using Google A2UI for dynamic UIs right in the response.`,
  },
  {
    name: "05-flight",
    text: `Screenshot a boarding pass. Claude decodes every field — flight, gate, seat, passenger. It finds the passenger in your real contacts, adds the flight to your calendar, and lets you share the details via Messages — all with real iOS integrations.`,
  },
  {
    name: "06-intelligence",
    text: `Ask questions across all your screenshots. What flights do I have coming up? What products have I been looking at? Claude connects the dots.`,
  },
  {
    name: "07-automations",
    text: `Background automations run on their own. Price watches, flight trackers — Claude checks the web and notifies you when something changes.`,
  },
  {
    name: "08-closing",
    text: `Reshot. Screenshots, alive. Built entirely with Claude — zero hardcoded logic. Every feature, every extraction, every action — powered by AI.`,
  },
];

async function generateClip(section) {
  const outPath = path.join(OUT_DIR, `${section.name}.mp3`);

  if (fs.existsSync(outPath)) {
    console.log(`  ⏭  ${section.name} already exists, skipping`);
    return;
  }

  console.log(`  🎙  Generating ${section.name}...`);

  const res = await fetch(
    `https://api.elevenlabs.io/v1/text-to-speech/${VOICE_ID}`,
    {
      method: "POST",
      headers: {
        "xi-api-key": API_KEY,
        "Content-Type": "application/json",
        Accept: "audio/mpeg",
      },
      body: JSON.stringify({
        text: section.text,
        model_id: "eleven_multilingual_v2",
        voice_settings: {
          stability: 0.6,
          similarity_boost: 0.75,
          style: 0.2,
          use_speaker_boost: true,
        },
      }),
    }
  );

  if (!res.ok) {
    const err = await res.text();
    console.error(`  ❌ ${section.name} failed: ${res.status} ${err}`);
    return;
  }

  const buffer = Buffer.from(await res.arrayBuffer());
  fs.writeFileSync(outPath, buffer);
  console.log(`  ✅ ${section.name} → ${outPath} (${(buffer.length / 1024).toFixed(0)}KB)`);
}

async function main() {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  console.log("Generating voiceover clips...\n");

  for (const section of SECTIONS) {
    await generateClip(section);
  }

  console.log("\nDone! Audio files are in public/audio/");
  console.log("Now run: npm run studio");
}

main().catch(console.error);
