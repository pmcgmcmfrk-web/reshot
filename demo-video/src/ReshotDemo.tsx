import React from "react";
import { AbsoluteFill, Audio, Sequence, staticFile } from "remotion";
import { Intro } from "./components/Intro";
import { SectionTitle } from "./components/SectionTitle";
import { PhoneFrame } from "./components/PhoneFrame";
import { SpeedRampVideo } from "./components/SpeedRampVideo";
import { TextOverlay } from "./components/TextOverlay";
import { Closing } from "./components/Closing";

/*
 * ═══════════════════════════════════════════════════════════════
 *  RESHOT DEMO — 3 MINUTE VIDEO
 *  1080x1920 portrait, 30fps, total ~5400 frames
 *
 *  HOW TO USE:
 *  1. Record your simulator clips as .mp4 files
 *  2. Drop them in public/clips/
 *  3. Adjust frame durations in T{} to match your clip lengths
 *  4. Run: npm run studio
 * ═══════════════════════════════════════════════════════════════
 *
 *  CLIPS TO RECORD (drop in public/clips/):
 *
 *    01-product-journey.mp4
 *      Safari → screenshot product → Reshot → card appears →
 *      tap card → detail sheet → "Track Price Drop" →
 *      switch to Ask → "How much is the Paco Rabanne?" → price response
 *
 *    02-article-capture.mp4
 *      Screenshot article → Reshot → auto-categorized + summarized
 *
 *    03-flight-journey.mp4
 *      Screenshot boarding pass → Reshot → tap card →
 *      contact match card → "Add to Calendar" → success toast →
 *      "Send via Messages/WhatsApp" → compose opens
 *
 *    04-recipe-scale.mp4
 *      Tap recipe card → "Scale Servings" → agent asks →
 *      type "8" → scaled ingredients result
 *
 *    05-ask-mode.mp4
 *      Ask tab → 2-3 cross-screenshot questions →
 *      "What flights do I have?" / "What did I save this week?" etc.
 *
 *    06-automations.mp4
 *      Automations tab → active price watch + flight tracker
 *
 *    07-claude-desktop.mp4  (optional)
 *      Desktop recording: Claude Desktop queries Reshot via MCP
 *
 *  TIMING FORMULA: seconds × 30 = frames
 */

// ─── GLOBAL SPEED ──────────────────────────────────────────
// Change this to adjust the overall pace of the entire video.
// 1 = original speed, 2 = double speed, 1.5 = 50% faster, etc.
const SPEED = 2;

// ─── TIMING CONFIG ──────────────────────────────────────────
//
// clip-1.mov speed ramp (rates already include SPEED multiplier):
//   0–16s   capture  (2×)  → 240 frames
//   16–42s  AI wait  (16×) → 49 frames
//   42–114s details  (2×)  → 1080 frames
//   TOTAL effective: ~1369 frames (~46s)
const PRODUCT_SEGMENTS = [
  { videoStart: 0, videoEnd: 16, playbackRate: 1 * SPEED },
  { videoStart: 16, videoEnd: 42, playbackRate: 8 * SPEED },
  { videoStart: 42, videoEnd: 114, playbackRate: 1 * SPEED },
];

const T = {
  // Act 1: Intro (trimmed — skips early phases, keeps logo reveal)
  intro: Math.round(200 / (SPEED / 2)), // ~200f at 2× → keeps logo visible
  breather: 45, // ~1.5s pause between intro and capture — lets VO breathe

  // Act 2: Capture + First Actions (product is the hero)
  captureTitle: Math.round(45 / (SPEED / 2)),
  productJourney: Math.round(2738 / SPEED),   // speed-ramped clip
  articleCapture: Math.round(240 / SPEED),
  flightJourney: Math.round(600 / SPEED),

  // Act 3: AI Actions
  actionTitle: Math.round(45 / (SPEED / 2)),
  recipeScale: Math.round(360 / SPEED),

  // Act 4: Intelligence
  askTitle: Math.round(45 / (SPEED / 2)),
  askMode: Math.round(450 / SPEED),

  // Act 5: Everywhere
  everywhereTitle: Math.round(45 / (SPEED / 2)),
  automations: Math.round(210 / SPEED),
  claudeDesktop: Math.round(360 / SPEED),

  // Closing
  closing: Math.round(150 / (SPEED / 2)),
};

// ─── VOICEOVER MAPPING ─────────────────────────────────────
// Each clip maps to a section start. We track frame offsets
// after building the visual timeline, then layer audio on top.
const VO = {
  intro: "audio/01-intro.mp3",
  capture: "audio/02-capture.mp3",
  actions: "audio/03-actions.mp3",
  ask: "audio/04-ask.mp3",
  flight: "audio/05-flight.mp3",
  intelligence: "audio/06-intelligence.mp3",
  automations: "audio/07-automations.mp3",
  closing: "audio/08-closing.mp3",
};

export const ReshotDemo: React.FC = () => {
  let f = 0; // running frame counter
  const markers: Record<string, number> = {}; // track section start frames

  const seq = (name: string, duration: number, children: React.ReactNode) => {
    const start = f;
    markers[name] = start;
    f += duration;
    return (
      <Sequence key={name} from={start} durationInFrames={duration} name={name}>
        {children}
      </Sequence>
    );
  };

  return (
    <AbsoluteFill style={{ background: "#0A0A0A" }}>

      {/* ═══ ACT 1: INTRO ═══════════════════════════════════════ */}
      {seq("Intro", T.intro, <Intro />)}

      {/* Breathing room — dark pause after "This is Reshot" */}
      {seq("Breather", T.breather, <AbsoluteFill style={{ background: "#0A0A0A" }} />)}

      {/* ═══ ACT 2: CAPTURE — Full Lifecycle Demos ══════════════ */}
      {seq(
        "Capture Title",
        T.captureTitle,
        <SectionTitle title="Capture" subtitle="AI sees what you see" />
      )}

      {/* PRODUCT JOURNEY — hero clip with speed ramp
          Segment frames scale with SPEED. At 2×:
            capture: 240f, AI wait: 49f, details+ask: 1080f */}
      {(() => {
        // Calculate actual segment frame counts at current SPEED
        const seg1 = Math.round((16 * 30) / (1 * SPEED));   // capture
        const seg2 = Math.round((26 * 30) / (8 * SPEED));   // AI analysis
        const seg3 = Math.round((72 * 30) / (1 * SPEED));   // details + ask
        const detailEnd = seg1 + seg2 + Math.round(seg3 * 0.45); // ~45% into details
        return seq(
          "Product Journey",
          T.productJourney,
          <>
            <PhoneFrame>
              <SpeedRampVideo
                src="clips/clip-1.mov"
                segments={PRODUCT_SEGMENTS}
                style={{ width: "100%", height: "100%", objectFit: "cover" }}
              />
            </PhoneFrame>
            {/* Phase 1: Screenshot capture */}
            <Sequence from={0} durationInFrames={seg1}>
              <TextOverlay
                text="Screenshot a product → AI extracts everything"
                durationInFrames={seg1}
              />
            </Sequence>
            {/* Phase 2: AI analysis — sped up */}
            <Sequence from={seg1} durationInFrames={seg2}>
              <TextOverlay
                text="⚡ AI analyzing…"
                fontSize={28}
                durationInFrames={seg2}
              />
            </Sequence>
            {/* Phase 3: Product details + automation setup */}
            <Sequence from={seg1 + seg2} durationInFrames={detailEnd - seg1 - seg2}>
              <TextOverlay
                text="Set a price alert with one tap"
                durationInFrames={detailEnd - seg1 - seg2}
              />
            </Sequence>
            {/* Phase 4: Ask mode — price chart */}
            <Sequence from={detailEnd} durationInFrames={T.productJourney - detailEnd}>
              <TextOverlay
                text="Ask Claude — live charts via Google A2UI"
                durationInFrames={T.productJourney - detailEnd}
              />
            </Sequence>
          </>
        );
      })()}

      {/* ARTICLE — quick capture demo */}
      {seq(
        "Article Capture",
        T.articleCapture,
        <>
          <PhoneFrame clipSrc="clips/02-article-capture.mp4" playbackRate={SPEED} />
          <TextOverlay
            text="Articles get auto-summarized with key points"
            durationInFrames={T.articleCapture}
          />
        </>
      )}

      {/* FLIGHT JOURNEY — capture → contact → calendar → share */}
      {seq(
        "Flight Journey",
        T.flightJourney,
        <>
          <PhoneFrame clipSrc="clips/03-flight-journey.mp4" playbackRate={SPEED} />
          <Sequence from={0} durationInFrames={Math.round(240 / SPEED)}>
            <TextOverlay
              text="Boarding pass decoded — flight, gate, seat, passenger"
              durationInFrames={Math.round(240 / SPEED)}
            />
          </Sequence>
          <Sequence from={Math.round(240 / SPEED)} durationInFrames={Math.round(180 / SPEED)}>
            <TextOverlay
              text="Found in your contacts — with real photo"
              durationInFrames={Math.round(180 / SPEED)}
            />
          </Sequence>
          <Sequence from={Math.round(420 / SPEED)} durationInFrames={T.flightJourney - Math.round(420 / SPEED)}>
            <TextOverlay
              text="Real calendar events · Real sharing · No fake buttons"
              durationInFrames={T.flightJourney - Math.round(420 / SPEED)}
            />
          </Sequence>
        </>
      )}

      {/* ═══ ACT 3: AI ACTIONS ══════════════════════════════════ */}
      {seq(
        "Action Title",
        T.actionTitle,
        <SectionTitle title="Action" subtitle="Screenshots that do things" />
      )}

      {/* RECIPE — interactive agent demo */}
      {seq(
        "Recipe Scale",
        T.recipeScale,
        <>
          <PhoneFrame clipSrc="clips/04-recipe-scale.mp4" playbackRate={SPEED} />
          <TextOverlay
            text="AI agent asks what you need — then delivers"
            durationInFrames={T.recipeScale}
          />
        </>
      )}

      {/* ═══ ACT 4: INTELLIGENCE ════════════════════════════════ */}
      {seq(
        "Ask Title",
        T.askTitle,
        <SectionTitle
          title="Intelligence"
          subtitle="Chat with your screenshots"
        />
      )}

      {/* ASK MODE — cross-screenshot questions */}
      {seq(
        "Ask Mode",
        T.askMode,
        <>
          <PhoneFrame clipSrc="clips/05-ask-mode.mp4" playbackRate={SPEED} />
          <TextOverlay
            text="Ask anything — Claude searches across all your screenshots"
            position="top"
            durationInFrames={T.askMode}
          />
        </>
      )}

      {/* ═══ ACT 5: EVERYWHERE ══════════════════════════════════ */}
      {seq(
        "Everywhere Title",
        T.everywhereTitle,
        <SectionTitle
          title="Everywhere"
          subtitle="Your screenshots, anywhere"
        />
      )}

      {/* AUTOMATIONS TAB */}
      {seq(
        "Automations",
        T.automations,
        <>
          <PhoneFrame clipSrc="clips/06-automations.mp4" playbackRate={SPEED} />
          <TextOverlay
            text="Background automations — Claude checks the web for you"
            durationInFrames={T.automations}
          />
        </>
      )}

      {/* CLAUDE DESKTOP MCP */}
      {seq(
        "Claude Desktop",
        T.claudeDesktop,
        <>
          <PhoneFrame clipSrc="clips/07-claude-desktop.mp4" playbackRate={SPEED} />
          <TextOverlay
            text="Connect to Claude Desktop via MCP — screenshots everywhere"
            durationInFrames={T.claudeDesktop}
          />
        </>
      )}

      {/* ═══ CLOSING ════════════════════════════════════════════ */}
      {seq("Closing", T.closing, <Closing />)}

      {/* ═══ VOICEOVER AUDIO LAYER ═════════════════════════════ */}
      {/* Each clip is capped so it stops when the next one starts */}
      {(() => {
        const afterSpeedRamp = (markers["Product Journey"] ?? 0) +
          Math.round((16 * 30) / SPEED + (26 * 30) / (8 * SPEED));
        const askPart = afterSpeedRamp +
          Math.round((72 * 30 * 0.45) / SPEED);

        const voTracks = [
          { from: markers["Intro"] ?? 0, src: VO.intro, name: "Intro" },
          { from: markers["Capture Title"] ?? 0, src: VO.capture, name: "Capture" },
          { from: afterSpeedRamp, src: VO.actions, name: "Actions" },
          { from: askPart, src: VO.ask, name: "Ask" },
          { from: markers["Flight Journey"] ?? 0, src: VO.flight, name: "Flight" },
          { from: markers["Ask Mode"] ?? 0, src: VO.intelligence, name: "Intelligence" },
          { from: markers["Automations"] ?? 0, src: VO.automations, name: "Automations" },
          { from: markers["Closing"] ?? 0, src: VO.closing, name: "Closing" },
        ];

        return voTracks.map((track, i) => {
          const nextStart = i < voTracks.length - 1
            ? voTracks[i + 1].from
            : track.from + 300; // last clip gets 10s
          const dur = Math.max(nextStart - track.from, 30);
          return (
            <Sequence
              key={`vo-${track.name}`}
              from={track.from}
              durationInFrames={dur}
              name={`VO: ${track.name}`}
            >
              <Audio src={staticFile(track.src)} volume={1} />
            </Sequence>
          );
        });
      })()}
    </AbsoluteFill>
  );
};
