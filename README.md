# Reshot

**Turn screenshots into intelligent automations.** Reshot is an iOS app that watches for new screenshots, analyzes them with AI, extracts structured data, and creates persistent automations — price tracking, flight alerts, calendar events, and more — all from a single screenshot.

<p align="center">
  <img src="docs/screenshots/feed.png" width="160" alt="Feed">
  <img src="docs/screenshots/detail-product.png" width="160" alt="Product Detail">
  <img src="docs/screenshots/automation-detail.png" width="160" alt="Price Tracking">
  <img src="docs/screenshots/ask-chat.png" width="160" alt="Ask Chat">
  <img src="docs/screenshots/detail-article.png" width="160" alt="Article Detail">
</p>

---

## Why Reshot?

Every day you screenshot products, flights, recipes, and articles — then they disappear into your camera roll. Reshot intercepts that moment and turns it into something useful:

- **Screenshot a product** &rarr; Track the price, get notified when it drops
- **Screenshot a boarding pass** &rarr; Add to calendar, send details to your travel companion
- **Screenshot a recipe** &rarr; Generate a shopping list, scale servings
- **Screenshot an article** &rarr; Get a summary, extract key points

The core insight: **a screenshot is an intent signal.** You screenshotted it because you want to do something with it. Reshot figures out what that something is and helps you do it.

## Features

### Screenshot Analysis
Automatically detects new screenshots via PhotoKit, uploads them, and analyzes with Claude's vision capabilities. Extracts structured data (prices, dates, ingredients, flight numbers) and categorizes into: Products, Articles, Flights, Recipes, Events, Receipts, and more.

### Smart Actions
Each screenshot category gets context-aware suggested actions:
- **Products**: Track price drops, notify when back in stock, open retailer
- **Flights**: Add to calendar, set departure reminder, send to contact via Messages/WhatsApp
- **Recipes**: Generate shopping list, scale servings
- **Articles**: Read AI summary, extract key points

### Automations
Persistent background automations that check on your behalf:
- **Price Watch**: Monitors product prices hourly/daily, alerts when target is hit
- **Flight Status**: Tracks gate changes, delays, cancellations
- **Restock Alert**: Watches for out-of-stock items to come back
- **Reminders**: Departure times, return deadlines, event dates

Each automation maintains a check history with charts showing trends over time.

### Ask (AI Chat)
Natural language chat interface powered by Claude. Ask questions about your screenshots:
- *"How has the Paco Rabanne price been looking?"* &rarr; Price chart + analysis
- *"What flights do I have coming up?"* &rarr; Timeline of saved flights
- *"Compare these two products"* &rarr; Side-by-side comparison table

Responses include rich inline UI components: price charts, data cards, checklists, comparison tables, progress gauges, and timelines.

### Collections
Smart auto-grouping by category (all products, all recipes, etc.) plus manual collections. Weekly digest summarizes your saves with AI-powered insights.

### MCP Server
Exposes your Reshot data via the [Model Context Protocol](https://modelcontextprotocol.io), letting Claude Desktop (or any MCP client) query your screenshots, create automations, and check price history directly from your desktop.

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    iOS App (SwiftUI)                     │
│  ┌──────┐ ┌────────────┐ ┌───────────┐ ┌─────────────┐ │
│  │ Feed │ │ Collections│ │Automations│ │     Ask     │ │
│  └──┬───┘ └─────┬──────┘ └─────┬─────┘ └──────┬──────┘ │
│     │           │              │               │        │
│  PhotoKit    Supabase      Realtime          SSE       │
│  Monitor     Queries       Subscriptions    Streaming   │
└─────┼───────────┼──────────────┼───────────────┼────────┘
      │           │              │               │
      ▼           ▼              ▼               ▼
┌─────────────────────────────────────────────────────────┐
│                   Supabase Backend                       │
│                                                         │
│  ┌──────────────────┐  ┌───────────────────────────┐    │
│  │  Edge Functions   │  │      PostgreSQL + RLS      │    │
│  │                   │  │  ┌───────────┐             │    │
│  │  process-screenshot│  │  │screenshots│             │    │
│  │  ask-screenshots  │  │  │automations│             │    │
│  │  action-agent     │  │  │collections│             │    │
│  │  run-automations  │  │  │aut_checks │             │    │
│  │  mcp-server       │  │  │messages   │             │    │
│  └────────┬──────────┘  │  └───────────┘             │    │
│           │             │  pgvector · pg_cron         │    │
│           ▼             └───────────────────────────┘    │
│  ┌─────────────────┐  ┌────────────────┐                │
│  │   Claude API     │  │  Brave Search  │                │
│  │  (Anthropic SDK) │  │      API       │                │
│  └─────────────────┘  └────────────────┘                │
└─────────────────────────────────────────────────────────┘
```

## Tech Stack

### iOS App
| Technology | Purpose |
|---|---|
| **Swift 5.9+ / SwiftUI** | Native UI framework |
| **PhotoKit** (`PHPhotoLibrary`) | Screenshot detection via change observer + polling |
| **Supabase Swift SDK** | Auth, database queries, storage, realtime subscriptions |
| **EventKit** | Calendar and reminder integration |
| **Contacts Framework** | Match passenger names to device contacts |
| **MessageUI** | Send flight details via iMessage |
| **Swift Charts** | Price history visualization |

### Backend (Supabase)
| Technology | Purpose |
|---|---|
| **Supabase** (Postgres, Auth, Storage, Realtime, Edge Functions) | Full backend platform |
| **Deno** (TypeScript) | Edge function runtime |
| **pgvector** | Semantic search over screenshot embeddings |
| **pg_cron** | Scheduled automation checks (hourly) |
| **Row-Level Security** | Multi-tenant data isolation |

### AI & APIs
| Technology | Purpose |
|---|---|
| **Anthropic Claude API** (`@anthropic-ai/sdk`) | All AI capabilities |
| **Claude Sonnet 4.5** (`claude-sonnet-4-5-20250929`) | Screenshot analysis (vision), automation checks, action execution |
| **Claude Opus 4.6** | Ask chat (agentic reasoning loop) — configurable in edge function |
| **Brave Search API** | Real-time web search for price checks, URL verification |
| **Model Context Protocol** (`@modelcontextprotocol/sdk@1.25.3`) | Desktop integration via MCP server |

### Agent-to-UI (A2UI) Component System
A custom component system that lets Claude generate rich, interactive UI inline within chat responses. The edge function emits typed JSON components via SSE, and the iOS app renders them natively in SwiftUI.

**Supported components:**
| Component | Description |
|---|---|
| `header` | Section header with SF Symbol icon |
| `text` | Styled paragraph (body, caption, bold) |
| `data_card` | Key-value data display |
| `price_chart` | Interactive line chart with target line |
| `comparison_table` | Multi-column product/option comparison |
| `checklist` | Interactive checkbox items (shopping lists) |
| `timeline` | Chronological event display |
| `progress_gauge` | Circular progress indicator |
| `image_carousel` | Swipeable screenshot gallery |
| `link_button` / `action_button` | Tappable actions |
| `tip` | Highlighted contextual advice |
| `number_input` / `text_input` / `select_input` | Two-phase user input collection |

The A2UI system uses a `respond_with_ui` tool that Claude calls to emit components. Components are streamed as SSE events and rendered by `ComponentRendererView.swift` on iOS.

### Infrastructure
| Technology | Purpose |
|---|---|
| **Hono** (`^4.9.7`) | HTTP framework for edge functions |
| **Zod** (`^4.1.13`) | Runtime schema validation |
| **Server-Sent Events (SSE)** | Real-time streaming from edge functions to iOS |

## Project Structure

```
claude-hackathon/
├── Reshot/                          # iOS app
│   └── Reshot/
│       ├── Core/                    # Services (ScreenshotMonitor, Auth, Calendar, Contacts)
│       ├── Models/                  # Data models (Screenshot, Automation, ChatMessage, ActionComponent)
│       ├── Features/
│       │   ├── Feed/                # Masonry grid feed with category filters
│       │   ├── Collections/         # Smart + manual collections, weekly digest
│       │   ├── Automations/         # Automation list, detail view, config editors
│       │   ├── Ask/                 # Chat interface with SSE streaming
│       │   ├── Detail/              # Screenshot detail sheet, hero sections, actions
│       │   ├── Auth/                # Login/signup
│       │   └── Settings/            # User preferences
│       ├── Components/              # Reusable UI (MasonryGrid, StorageImage, ComponentRenderer, Charts)
│       └── Theme/                   # Design tokens (AppColors, AppSpacing, AppTypography)
│
├── supabase/
│   ├── functions/
│   │   ├── process-screenshot/      # Vision analysis → structured data extraction
│   │   ├── ask-screenshots/         # Agentic chat with 9 tools + A2UI components
│   │   ├── action-agent/            # Two-phase action execution (recipe scaling, etc.)
│   │   ├── run-automations/         # Cron: check prices, flights, stock status
│   │   ├── mcp-server/              # Model Context Protocol server (12 tools)
│   │   └── semantic-search/         # pgvector similarity search
│   └── migrations/                  # Database schema + RLS policies
│
└── docs/plans/                      # Design documents and implementation specs
```

## Getting Started

### Prerequisites
- Xcode 15+ with iOS 17 SDK
- [Supabase CLI](https://supabase.com/docs/guides/cli)
- [Deno](https://deno.land/) (for edge function development)
- An [Anthropic API key](https://console.anthropic.com/)
- A [Brave Search API key](https://brave.com/search/api/) (for web search in automations)

### 1. Clone and configure Supabase

```bash
git clone https://github.com/user/reshot.git
cd reshot
```

Create a new Supabase project at [supabase.com](https://supabase.com), then:

```bash
supabase link --project-ref YOUR_PROJECT_REF
supabase db push        # Apply migrations
supabase functions deploy  # Deploy all edge functions
```

### 2. Set environment variables

In your Supabase project dashboard, set these secrets for edge functions:

```
ANTHROPIC_API_KEY=sk-ant-...
BRAVE_SEARCH_API_KEY=BSA...
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_SERVICE_ROLE_KEY=eyJ...
```

### 3. Configure the iOS app

Update `Reshot/Reshot/Core/Config.swift` with your Supabase project URL and anon key:

```swift
enum Config {
    static let supabaseURL = "https://YOUR_PROJECT.supabase.co"
    static let supabaseAnonKey = "YOUR_ANON_KEY"
}
```

### 4. Build and run

Open `Reshot/Reshot.xcodeproj` in Xcode, select a simulator or device, and run.

> **Note:** Screenshot detection requires a physical device with Photos access. The simulator can be used for all other features with demo data.

### 5. Set up automation cron (optional)

To enable hourly automation checks, create a pg_cron job in your Supabase SQL editor:

```sql
SELECT cron.schedule(
    'run-automations-hourly',
    '0 * * * *',
    $$
    SELECT net.http_post(
        'https://YOUR_PROJECT.supabase.co/functions/v1/run-automations',
        '{}',
        'application/json',
        ARRAY[http_header('Authorization', 'Bearer YOUR_SERVICE_ROLE_KEY')]
    );
    $$
);
```

## How It Works

### Screenshot Pipeline
1. **Detection**: `ScreenshotMonitor` observes PhotoKit for new screenshots (+ 5s polling fallback)
2. **Upload**: Image uploaded to Supabase Storage (`screenshots/{user_id}/{uuid}.jpg`)
3. **Analysis**: `process-screenshot` edge function sends the image to Claude Sonnet 4.5 with vision
4. **Extraction**: Claude identifies category, extracts structured data (prices, dates, names), verifies URLs via web search
5. **Storage**: Results saved to `screenshots` table, smart collection auto-created

### Ask Chat Pipeline
1. **Input**: User message sent to `ask-screenshots` edge function via SSE
2. **Agent Loop**: Claude Opus reasons over the query with 9 available tools (max 10 iterations)
3. **Tool Use**: Searches screenshots, fetches web data, queries automations, generates UI components
4. **Streaming**: Text deltas, tool status, and A2UI components streamed in real-time to iOS
5. **Rendering**: `ComponentRendererView` maps JSON components to native SwiftUI views

### Automation Pipeline
1. **Creation**: User taps "Track Price Drop" on a product screenshot
2. **Configuration**: Set target price, check frequency, notification preferences
3. **Execution**: `run-automations` cron function runs hourly
4. **Check**: Claude searches the web for current price, compares to target
5. **Trigger**: If condition met, updates status to "triggered", sends push notification
6. **History**: Each check logged to `automation_checks` for price chart visualization

## Design System

Reshot follows a **"Clean Intelligence"** design philosophy:

- **Image-first cards**: Screenshots occupy 70%+ of card area
- **Glassmorphism**: Frosted glass cards with `.ultraThinMaterial`
- **Auto light/dark**: All colors use `UIColor.system*` semantics — zero manual theming
- **Category colors**: Purple (products), Blue (articles), Cyan (travel), Amber (recipes), Orange (events), Green (finance)
- **Spacing grid**: 8pt base, 12pt card padding, 16pt screen padding
- **Typography**: SF Pro with semantic sizing (34pt titles down to 11pt captions)

## Database Schema

```
screenshots          automations              automation_checks
┌──────────────┐    ┌──────────────────┐     ┌─────────────────┐
│ id           │    │ id               │     │ id              │
│ user_id      │    │ user_id          │     │ automation_id   │
│ image_path   │    │ screenshot_id ───┼──┐  │ result (JSONB)  │
│ status       │    │ type             │  │  │ triggered       │
│ category     │    │ status           │  │  │ checked_at      │
│ title        │    │ config (JSONB)   │  │  └─────────────────┘
│ summary      │    │ last_checked_at  │  │
│ extracted_   │    │ triggered_at     │  │  collections
│   data (JSON)│    │ trigger_data     │  │  ┌─────────────────┐
│ source_url   │    └──────────────────┘  │  │ id              │
│ created_at   │                          │  │ user_id         │
└──────────────┘                          │  │ name            │
       │                                  │  │ type            │
       └──────────────────────────────────┘  │ category        │
                                             └─────────────────┘
```

All tables enforce Row-Level Security: `user_id = auth.uid()`.

## MCP Server

Reshot includes a Model Context Protocol server that exposes 12 tools for desktop AI integration:

```
search_screenshots    list_collections     list_automations
get_screenshot        get_collection_items get_automation_detail
create_automation     update_automation    get_price_history
create_collection     add_to_collection    whoami
```

Configure in Claude Desktop's `claude_desktop_config.json`:

```json
{
  "mcpServers": {
    "reshot": {
      "url": "https://YOUR_PROJECT.supabase.co/functions/v1/mcp-server/mcp",
      "headers": {
        "Authorization": "Bearer YOUR_JWT_TOKEN"
      }
    }
  }
}
```

The MCP server supports OAuth authentication (Google sign-in) for token generation.

## Built With

This project was built during a hackathon exploring what's possible when you combine mobile screenshot capture with modern AI capabilities:

- **[Anthropic Claude API](https://docs.anthropic.com/)** — Vision analysis, agentic chat, automation reasoning
- **[Supabase](https://supabase.com/)** — Postgres, Auth, Storage, Realtime, Edge Functions, pg_cron
- **[Model Context Protocol](https://modelcontextprotocol.io/)** — Desktop AI integration standard
- **[Brave Search API](https://brave.com/search/api/)** — Real-time web search for price/availability checks
- **[SwiftUI](https://developer.apple.com/xcode/swiftui/)** — Native iOS interface
- **[Deno](https://deno.land/)** — Edge function runtime

## License

MIT

## Acknowledgments

Built with [Claude Code](https://claude.ai/claude-code) during the Anthropic hackathon, February 2026.
