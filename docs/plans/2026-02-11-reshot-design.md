# Reshot - Design Document

**Date:** 2026-02-11
**Status:** Draft
**Team Size:** 2
**Hackathon Problem Statement:** #1 — Build a Tool That Should Exist

---

## 1. Vision

Reshot is a mobile app that automates the intent behind screenshots. People take screenshots constantly — products they want, flights they need to remember, articles they'll "read later" — but 76% of screenshots are never acted on. They pile up, get lost, and the intent behind them dies.

Reshot watches for new screenshots, uses AI to understand what each one is about, and proactively suggests and executes the actions the user originally intended — price tracking, calendar events, article summaries, contact forwarding, and more.

**Tagline:** Your screenshots, finally finished.

### What makes this different

| Competitor | What they do | What they miss |
|---|---|---|
| Google Pixel Screenshots | Search & organize, suggested actions | Pixel 9 only, no ongoing automations, no cross-screenshot intelligence |
| Apple Visual Intelligence (iOS 26) | Visual search, calendar from flyers | iPhone 15 Pro+ only, single-shot actions, no monitoring |
| **Reshot** | **Understand intent → create persistent automations → synthesize across screenshots** | — |

---

## 2. Hackathon Strategy

### Judging Criteria Alignment

| Criterion | Weight | Our Strategy |
|---|---|---|
| **Demo** | **30%** | 3 scripted flows under 2.5 min total. Dark polished UI, live processing, magic moments. |
| **Impact** | **25%** | Universal problem — everyone has hundreds of forgotten screenshots. Cross-platform (not device-locked). |
| **Opus 4.6 Use** | **25%** | Vision + structured extraction + semantic search + multi-image synthesis + agentic chat. Stacks 5+ capabilities in one flow. |
| **Depth & Execution** | **20%** | Full pipeline: background monitoring → AI analysis → persistent automations → conversational agent. Not a wrapper. |

---

## 3. Core Screens & Navigation

### Tab Bar (4 tabs)

#### Tab 1: Feed (Home)

The chronological stream of processed screenshots. The primary surface users interact with.

**Top Bar:**
- Left: App logo (monochrome glyph) + "Reshot" wordmark
- Right: Settings gear icon

**Filter Chips (horizontal scroll):**
- `All` | `Products` | `Articles` | `Travel` | `Recipes` | `Social` | `Other`
- Active chip: `accent-gradient` fill, white text
- Inactive: `bg-surface`, `text-secondary`

**Screenshot Card:**

```
+-----------------------------------+
|  +-------------------------------+|
|  |                               ||
|  |    Screenshot Thumbnail       ||
|  |         (3:2 ratio)           ||
|  |                               ||
|  +-------------------------------+|
|                                   |
|  [Product]  .  2 min ago          |  <- category badge + timestamp
|  Nike Air Max 90                  |  <- AI-generated title (bold)
|  Nike.com . $129.99               |  <- extracted detail (secondary)
|                                   |
|  +------------+  +---------------+|
|  | Track Price |  | Open URL      ||  <- contextual quick actions
|  +------------+  +---------------+|
+-----------------------------------+
```

- Frosted glass card on `bg-surface`
- Thumbnail: 12px top corners, flat bottom corners
- Quick actions: pill buttons, `bg-surface-hover`

**Processing State:**
- Card appears at top with thumbnail visible but dimmed
- Shimmer gradient (`accent-gradient`) pulses on placeholder
- "Analyzing..." text in `text-secondary`
- Details animate in with fade+slide after 2-3 seconds

**Empty State:**
- Centered minimal line art illustration
- "Take a screenshot anywhere — we'll handle the rest"

#### Tab 2: Collections

Auto-generated smart folders with cross-screenshot intelligence.

**Top Bar:**
- Left: "Collections" title (bold 28pt)
- Right: `+` button for manual collection

**Smart Collections Grid (2 columns):**

Each card shows stacked preview of last 3 screenshots (fanned deck effect):
- `bg-surface` with category accent color as 3px left border
- Item count in `text-secondary`
- Tap opens filtered list view

**AI Insight Banner (contextual, appears at top):**

```
+-----------------------------------+
| You saved 4 articles about        |
| "TypeScript" this week.           |
| [View Summary]                    |
+-----------------------------------+
```

- Frosted glass with faint `accent-gradient` border glow
- "View Summary" generates Claude digest of related articles
- Dismissable, reappears on new patterns

**Collection Drill-Down:**
- Back chevron + title
- Same card format as Feed, filtered
- Floating "Summarize All" pill button (`accent-gradient`) at bottom center

#### Tab 3: Automations

The intent engine. Where passive screenshots become active agents.

**Top Bar:**
- Left: "Automations" title (bold 28pt)
- Right: `Active` | `History` segment control

**Automation Card:**

```
+-----------------------------------+
|  +------+                         |
|  | Thumb|  Nike Air Max 90        |  <- 48x48 thumb + title
|  +------+  Nike.com               |
|                                   |
|  Price Drop Watch                 |  <- automation type (accent)
|  Current: $129.99                 |
|  Target: Any drop                 |
|  * Active . Checking daily        |  <- green dot = active
|                                   |
|  +----------+  +-----------------+|
|  | Edit      |  | Pause           ||
|  +----------+  +-----------------+|
+-----------------------------------+
```

**Automation Types:**

| Type | Trigger Source | Actions |
|---|---|---|
| Price Drop Watch | Product screenshot | Periodic check, notify on drop |
| Back in Stock | Product (sold out) | Monitor availability, notify |
| Reminder | Flight, event, appointment | Calendar event, push notification |
| Forward to Contact | Ticket for someone else | Suggest WhatsApp/iMessage share |
| Article Digest | 3+ articles on same topic | Weekly summary notification |
| Expiry Alert | Coupon, offer, deal | Notify before expiration |

**History Tab:**
- Timeline of triggered/completed automations
- Green accent for successful triggers, `text-disabled` for expired

**Key Design Decision:** Users don't create automations manually. Quick action buttons on the Feed/Detail views create them with one tap. This tab is for *managing*, not *creating*.

#### Tab 4: Ask (Chat)

The Opus 4.6 showcase. Conversational interface over the screenshot library.

**Chat Interface:**
- User messages: right-aligned, `bg-surface-hover`, rounded
- AI responses: left-aligned, `bg-surface`, `accent-primary` left border
- **Inline screenshot cards** embedded in responses (thumbnail + title + date, tappable)
- **Inline action buttons** in responses ("Track this price?", "Add to calendar?")

**Suggestion Chips (shown when input is empty):**
- 4 contextual suggestions based on recent activity
- e.g. "What did I save today?", "Any deals expiring?", "Summarize this week", "Products under $50"
- Rotate daily, generated by Claude

**Thinking State:**
- Animated gradient orb pulsing (`accent-gradient`)
- No boring "typing..." dots

**What makes this the Opus 4.6 showcase:**
- Multimodal reasoning across dozens of images
- Temporal awareness ("last week", "this month")
- Cross-screenshot synthesis ("themes across your articles")
- Action-oriented responses (not just answers, but next steps)

### Screenshot Detail View (Modal)

Bottom sheet sliding to ~95% height. Swipe down to dismiss.

**Layout:**
1. Full screenshot (pinch to zoom)
2. AI Analysis section: category badge, source, title, subtitle
3. Extracted Data: key-value pairs in a bordered box
4. Suggested Actions: full-width tappable rows with chevrons
5. Collection assignment
6. Metadata footer: timestamp, source app

**Adapts per category:**

| Category | Extracted Data | Actions |
|---|---|---|
| Product | price, retailer, color, size, URL | Track Price, Back in Stock, Open URL, Share |
| Flight | airline, flight #, date, time, passenger, seat, booking ref | Calendar, Reminder, Forward to Contact, Check Status |
| Article | title, author, publication, topic tags, reading time | Summary, Key Points, Related Articles, Open Original |
| Recipe | dish, cuisine, prep time, servings, ingredients, steps | Shopping List, Save, Scale Servings, Share |
| Event | name, date, time, venue, address, price | Calendar, Directions, Buy Tickets, Share |

**Contact-Aware Intelligence:**

When a name matches someone in the user's contacts:

```
+-----------------------------------+
| Passenger: Sarah Mitchell         |
|   -> Found in your contacts       |
|                                   |
| [Send to Sarah via WhatsApp]      |
+-----------------------------------+
```

---

## 4. Complete Automation Map

### Shopping & Products

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| Product page | Name, price, retailer, URL | Track price drop, back-in-stock, open in browser |
| Product in Instagram/TikTok | Visual match, brand | Find online, compare prices |
| Sold-out item | "Out of stock" text | Back-in-stock monitor |
| Coupon / promo code | Code string, expiry | Save to clipboard, expiry reminder |
| Wishlist / cart | Multiple items | Track all, total price alert |

### Travel & Transport

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| Flight confirmation | Airline, flight #, date, passenger | Calendar, departure reminder, gate monitor |
| Hotel booking | Hotel, dates, address, conf # | Calendar, directions on check-in, checkout reminder |
| Train/bus ticket | Route, time, seat, QR | Departure reminder, surface before boarding |
| Boarding pass | Gate, seat, boarding time | 1hr reminder, Wallet suggestion |
| Airbnb / rental | Address, check-in instructions | Calendar, share with companions, directions |
| Visa / travel doc | Expiry date, country | Expiry reminder, travel checklist |

### Food & Recipes

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| Recipe from social media | Ingredients, steps | Clean recipe card, shopping list |
| Restaurant recommendation | Name, location | Save to maps, reservation, weekend reminder |
| Food delivery order | Items, total, ETA | Track delivery, reorder suggestion |
| Menu | Dishes, prices | Save favorites, dietary alerts |

### Articles & Knowledge

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| Article / blog post | Title, source, topic | Summarize, key points, group by topic |
| Tweet / social post | Author, content | Save quote, find thread, topic grouping |
| Book recommendation | Title, author | Reading list, find on Kindle, price alert |
| Podcast / video rec | Show, episode | Find on Spotify/YouTube, listen reminder |
| Quote / text snippet | Text content | Quotes collection, attribute source |

### Events & Social

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| Event flyer / invite | Date, time, venue, cost | Calendar, reminder, share with friends |
| Concert / show tickets | Date, venue, barcode | Calendar, surface on event day |
| Birthday mention | Person, date | Annual reminder, gift suggestion |

### Finance & Bills

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| Receipt | Store, items, total, date | Expense tracking, warranty reminder, return deadline |
| Bill / invoice | Amount, due date | Payment reminder, unusual amount flag |
| Crypto / stock price | Ticker, price | Price alert (above/below threshold) |

### Personal & Utility

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| WiFi password | Network, password | Auto-copy, share to contacts |
| Address / directions | Address string | Save to contacts, one-tap navigate |
| QR code | Embedded data | Decode and surface action |
| Contact / business card | Name, phone, email | Create contact |
| Parking spot | Photo, location | Move car reminder, navigate back |
| Medication | Drug, dosage, schedule | Daily medication reminder |

### Conversations

| Screenshot of... | Detected Signals | Automations |
|---|---|---|
| Chat with plans | Date, time, place | Suggest calendar event |
| DM with actionable info | Links, numbers, addresses | Extract items, create to-do |

---

## 5. Key User Flows (Demo Script)

### Flow 1: "The Product" (~45 sec)

1. User browses Nike.com in Safari
2. Takes a standard iOS screenshot
3. Notification slides down: "Reshot detected a product — Nike Air Max 90 . $129.99"
4. User taps notification -> app opens to Feed
5. New card at top with shimmer, then reveals: product identified, price extracted, retailer matched
6. User taps card -> Detail View slides up with full analysis
7. Taps "Track Price Drop"
8. Toast: "Watching Nike Air Max 90 for price drops"
9. **3 taps from screenshot to active automation**

**Wow moment:** Notification appears *before* opening the app.

### Flow 2: "The Flight" (~45 sec)

1. User screenshots a flight confirmation email
2. Opens app -> Feed shows new card: "Flight LH 441 . Lufthansa . London -> Munich . Feb 28"
3. Taps card -> Detail View shows extracted airline, flight #, date, time, passenger, seat, booking ref
4. AI notices passenger "Sarah Mitchell" matches a contact
5. Shows: "This flight is for Sarah Mitchell (in your contacts)"
6. Offers: "Send to Sarah on WhatsApp"
7. Taps -> WhatsApp opens with pre-formatted flight details

**Wow moment:** "How did it know this flight isn't mine?"

### Flow 3: "The Knowledge" (~60 sec)

1. User has ~6 article screenshots saved over the past week (pre-loaded)
2. Collections tab shows AI Insight Banner: "You've saved 6 articles about React Server Components"
3. Taps "View Summary"
4. Rich summary view: source screenshots, 3 key takeaways, points of disagreement between sources
5. Taps "Ask Follow-up" -> Ask tab with context
6. Types: "Should I migrate to RSC now?"
7. Claude responds with reasoned answer citing specific screenshots

**Wow moment:** Cross-article synthesis with citations.

### Demo Timing

| # | Flow | Duration | Showcases |
|---|---|---|---|
| 1 | Product | ~45 sec | Vision, extraction, automation |
| 2 | Flight | ~45 sec | Multi-step reasoning, contacts |
| 3 | Knowledge | ~60 sec | Synthesis, reasoning, chat |
| | **Total** | **~2.5 min** | Leaves 30s for intro/outro |

---

## 6. Visual Design System — "Midnight Aurora"

### Color Palette

| Token | Hex | Usage |
|---|---|---|
| `bg-primary` | `#0D0D12` | Main background |
| `bg-surface` | `#1A1A24` | Cards, elevated surfaces |
| `bg-surface-hover` | `#242435` | Interactive pressed states |
| `accent-primary` | `#7C5CFC` | Primary actions, active tab |
| `accent-secondary` | `#3B82F6` | Links, secondary highlights |
| `accent-gradient` | `#7C5CFC -> #3B82F6` | CTAs, shimmer loading |
| `text-primary` | `#F0F0F5` | Headings (87% white) |
| `text-secondary` | `#8888A0` | Subtitles, timestamps (60%) |
| `text-disabled` | `#4A4A5C` | Disabled states (38%) |
| `success` | `#34D399` | Price drops, active automations |
| `warning` | `#FBBF24` | Expiring items, pending |
| `danger` | `#F87171` | Errors, failed automations |

### Category Badge Colors

| Category | Accent Tint |
|---|---|
| Product | Purple |
| Article | Blue |
| Travel | Teal |
| Recipe | Amber |
| Social | Pink |
| Event | Orange |
| Finance | Green |
| Other | Grey |

### Design Language

- **Cards:** Frosted glass — `bg-surface` at 0.6 opacity, 16px blur, 1px border `rgba(255,255,255,0.06)`, 16px border radius
- **Typography:** SF Pro. Bold 28pt titles, Semibold 17pt card titles, Regular 15pt body, Regular 13pt captions. Dynamic Type enabled.
- **Spacing:** 8px base grid. 16px card padding, 12px card gaps.
- **Animations:** Spring slide-up for new cards, shimmer gradient while processing, 0.3s ease for badge fade-in, gradient orb for AI thinking state.

### Reference Apps

| App | What to borrow |
|---|---|
| Pixel Screenshots | Smart filter chips, suggested actions |
| Arc Browser | Frosted glass aesthetic, minimal chrome |
| Things 3 | Card clarity, spacing, handcrafted feel |
| ChatGPT iOS | Chat interface, message bubbles |
| Apple Photos Memories | Smart grouping UX |

---

## 7. Technical Architecture

### System Overview

```
iOS App (Swift/SwiftUI)
  |
  |  PHPhotoLibrary observer detects new screenshots
  |  Uploads image to Supabase Storage
  |  Calls process-screenshot Edge Function
  |  Subscribes to Realtime for updates
  |
  v
Supabase Platform
  |-- Storage (screenshot images)
  |-- Edge Functions (AI processing)
  |-- Postgres + pgvector (data + embeddings)
  |-- Realtime (live UI updates)
  |
  v
Gemini 2.5 Flash (screenshot analysis) + Claude Opus 4.6 (Ask tab reasoning)
```

### Database Schema

```sql
-- User profiles (extends Supabase Auth)
profiles (
  id              uuid PRIMARY KEY REFERENCES auth.users,
  display_name    text,
  created_at      timestamptz DEFAULT now()
)

-- Every processed screenshot
screenshots (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid REFERENCES profiles(id),
  image_path      text NOT NULL,
  source_app      text,
  captured_at     timestamptz,
  processed_at    timestamptz,
  status          text CHECK (status IN ('pending','processing','done','failed')),
  category        text,
  title           text,
  summary         text,
  extracted_data  jsonb DEFAULT '{}',
  source_url      text,
  embedding       vector(1536),
  created_at      timestamptz DEFAULT now()
)

-- Persistent automations
automations (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid REFERENCES profiles(id),
  screenshot_id   uuid REFERENCES screenshots(id),
  type            text NOT NULL,
  status          text CHECK (status IN ('active','paused','triggered','expired')),
  config          jsonb DEFAULT '{}',
  last_checked_at timestamptz,
  triggered_at    timestamptz,
  trigger_data    jsonb,
  expires_at      timestamptz,
  created_at      timestamptz DEFAULT now()
)

-- Smart + manual collections
collections (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid REFERENCES profiles(id),
  name            text NOT NULL,
  type            text CHECK (type IN ('smart','manual')),
  category        text,
  icon            text,
  created_at      timestamptz DEFAULT now()
)

-- Screenshot <-> Collection mapping
collection_items (
  collection_id   uuid REFERENCES collections(id),
  screenshot_id   uuid REFERENCES screenshots(id),
  added_at        timestamptz DEFAULT now(),
  PRIMARY KEY (collection_id, screenshot_id)
)

-- Chat conversations
conversations (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid REFERENCES profiles(id),
  created_at      timestamptz DEFAULT now()
)

-- Chat messages
messages (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid REFERENCES conversations(id),
  role            text CHECK (role IN ('user','assistant')),
  content         text,
  referenced_screenshots uuid[],
  actions         jsonb,
  created_at      timestamptz DEFAULT now()
)
```

### Edge Functions

#### 1. `process-screenshot` (main brain) — Gemini 2.5 Flash

- **Trigger:** iOS uploads image, calls function
- **Input:** image from Storage, user_id, source_app
- **Process:**
  1. Send image to Gemini 2.5 Flash with structured JSON prompt
  2. Generate embedding for semantic search
  3. Insert into screenshots table
  4. Auto-assign to smart collection
  5. Push update via Realtime
- **Output:** Full screenshot record
- **Duration:** ~1-2 seconds (Gemini Flash is near-instant)

#### 2. `run-automations` (background worker)

- **Trigger:** pg_cron, runs hourly
- **Input:** All active automations
- **Process per type:**
  - `price_watch`: fetch URL, compare price
  - `restock`: check availability
  - `reminder`: check approaching dates
- **On trigger:** Update status, send push notification

#### 3. `ask-screenshots` (chat engine) — Claude Opus 4.6

- **Trigger:** User sends message in Ask tab
- **Process:**
  1. Embed user message
  2. Vector search (pgvector) for top 10 relevant screenshots
  3. Build Claude Opus 4.6 prompt with conversation history + matched screenshot images + extracted_data
  4. Stream response back to iOS app
- **Output:** Assistant message with screenshot references and inline actions
- **Why Opus:** Multi-image reasoning, cross-screenshot synthesis, nuanced answers with citations

### AI Prompt (core intelligence)

```
System: You are Reshot's analysis engine. Analyze the
screenshot and return structured JSON.

Determine the category from: product, article, flight,
hotel, event, recipe, receipt, coupon, contact, social,
conversation, code, map, other.

Return:
{
  "category": "...",
  "confidence": 0.0-1.0,
  "title": "concise descriptive title",
  "summary": "1-2 sentence description",
  "extracted_data": { /* category-specific fields */ },
  "source_url": "if visible, else null",
  "suggested_actions": [
    {
      "type": "price_watch|reminder|share|...",
      "label": "human-readable label",
      "config": { /* pre-filled automation config */ }
    }
  ],
  "contact_matches": [
    {"name": "...", "context": "passenger|recipient|..."}
  ]
}
```

### iOS App Structure

```
ReshotApp/
+-- App/
|   +-- ReshotApp.swift              -- entry point, Supabase init
|   +-- AppDelegate.swift            -- push notifications, background tasks
|
+-- Core/
|   +-- SupabaseClient.swift         -- singleton, auth + realtime
|   +-- ScreenshotMonitor.swift      -- PHPhotoLibrary observer
|   +-- NotificationManager.swift    -- local + push notifications
|
+-- Models/
|   +-- Screenshot.swift
|   +-- Automation.swift
|   +-- Collection.swift
|   +-- Message.swift
|
+-- Features/
|   +-- Feed/
|   |   +-- FeedView.swift
|   |   +-- FeedViewModel.swift      -- Realtime subscription
|   |   +-- ScreenshotCard.swift
|   |
|   +-- Collections/
|   |   +-- CollectionsView.swift
|   |   +-- CollectionDetail.swift
|   |   +-- InsightBanner.swift
|   |
|   +-- Automations/
|   |   +-- AutomationsView.swift
|   |   +-- AutomationCard.swift
|   |
|   +-- Ask/
|   |   +-- AskView.swift
|   |   +-- AskViewModel.swift       -- streaming responses
|   |   +-- MessageBubble.swift
|   |   +-- SuggestionChips.swift
|   |
|   +-- Detail/
|       +-- DetailSheet.swift        -- bottom sheet modal
|       +-- ActionRow.swift
|
+-- Components/
|   +-- GlassCard.swift              -- frosted glass modifier
|   +-- ShimmerView.swift            -- loading animation
|   +-- CategoryBadge.swift
|   +-- ThinkingOrb.swift            -- AI processing animation
|
+-- Theme/
    +-- Colors.swift                 -- design tokens
    +-- Typography.swift             -- SF Pro scale
    +-- Spacing.swift                -- 8px grid
```

### Key Technical Notes

- **Screenshot Detection:** `PHPhotoLibrary.shared().register(self)` with `PHAsset.fetchAssets` filtered to `mediaSubtypes == .screenshot`
- **Background Processing:** iOS Background App Refresh to process screenshots taken while app is closed
- **Realtime Updates:** Supabase Realtime subscription on `screenshots` table powers live card updates
- **Streaming Chat:** `URLSession` streaming for Ask tab — tokens appear as Claude generates them
- **Embeddings:** `vector(1536)` column with pgvector for semantic search in Ask tab
- **JSONB Flexibility:** `extracted_data` column handles all category-specific fields without schema changes

---

## 8. AI Provider Decision (RESOLVED)

**Decision: Gemini 2.5 Flash for screenshot analysis + Claude Opus 4.6 for Ask tab reasoning.**

### Rationale

| Concern | Gemini 2.5 Flash (screenshots) | Claude Opus 4.6 (Ask tab) |
|---|---|---|
| **Role** | Fast classification + structured extraction | Deep reasoning, multi-image synthesis, chat |
| **Why this model** | $0.30/$2.50 per MTok, <1s response, natively multimodal, ~258 tokens per image | #1 intelligence index, best agentic reasoning, best multi-image synthesis |
| **Cost per call** | ~$0.001 per screenshot | ~$0.02 per chat message |
| **Speed** | Near-instant card population | Streaming response in Ask tab |

### Architecture

```
Screenshot taken → Supabase Storage → Edge Function (process-screenshot)
                                           │
                                           ▼
                                    Gemini 2.5 Flash
                                    (category, title, extracted_data,
                                     suggested_actions, contact_matches)
                                           │
                                           ▼
                                    Postgres + Feed card appears

Ask tab message → Edge Function (ask-screenshots)
                        │
                        ▼
                  Vector search (pgvector) → top 10 screenshots
                        │
                        ▼
                  Claude Opus 4.6
                  (conversation + matched screenshots + images)
                        │
                        ▼
                  Streamed response with citations
```

### Hackathon Judging Story

"We use Gemini Flash for real-time screenshot classification — it processes images in under a second so the experience feels instant. But when you talk to your screenshots in the Ask tab, that's Claude Opus 4.6 doing multi-image reasoning, cross-screenshot synthesis, and generating actionable insights. We picked the right model for each job."

This positions Opus where it matters most (25% judging weight) — the Ask tab is the most impressive demo moment.

## 9. Open Decisions

| Decision | Options | Recommendation |
|---|---|---|
| App Name | "Reshot" vs "Intnt" vs other | TBD — pick before demo |
| Push Notifications | APNs direct vs Supabase + OneSignal | APNs direct is simpler for hackathon |
| Price Monitoring | Scrape URLs vs price API | Start with URL scraping in Edge Functions |
| Embedding Model | OpenAI ada-002 vs Voyage vs Supabase built-in | Supabase built-in if available, else OpenAI |

---

## 9. Implementation Priority (Hackathon Scope)

### Must Have (Demo Critical)

1. Screenshot auto-detection + upload pipeline
2. AI analysis with structured extraction (process-screenshot)
3. Feed tab with cards and shimmer loading
4. Detail view with extracted data + actions
5. Price tracking automation (one type, fully working)
6. Push notification on screenshot detection
7. Dark theme with frosted glass cards

### Should Have (Strengthens Demo)

8. Collections tab with smart folders
9. Ask tab with basic chat
10. Flight detection + contact matching
11. Calendar integration for events/flights

### Nice to Have (If Time Permits)

12. Article grouping + summary
13. Full automation history
14. Suggestion chips in Ask tab
15. Onboarding flow
