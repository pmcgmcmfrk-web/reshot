# Reshot — Screenshot Intent Automation App

## Project Overview
iOS native app (Swift/SwiftUI) that auto-detects screenshots, analyzes them with AI, and creates persistent automations from user intent. Hackathon project.

## Key Documents
- Design doc V2 (ACTIVE): `docs/plans/2026-02-11-reshot-design-v2.md` — "Clean Intelligence" theme, light+dark auto mode, masonry grid feed
- Design doc V1 (superseded): `docs/plans/2026-02-11-reshot-design.md`
- Implementation plan: `docs/plans/2026-02-11-reshot-implementation.md`

## Tech Stack
- **iOS:** Swift 5.9+, SwiftUI, PhotoKit (PHPhotoLibrary)
- **Backend:** Supabase (Postgres + pgvector, Storage, Edge Functions, Realtime, Auth)
- **AI - Screenshot Analysis:** Gemini 2.5 Flash API (via Edge Functions)
- **AI - Chat/Reasoning:** Claude Opus 4.6 API (via Edge Functions)

## Available Tools — USE THESE
- **Supabase MCP:** Direct access to the Supabase project (migrations, functions, storage, etc.)
- **Context7:** Use `resolve-library-id` + `query-docs` for latest documentation on ANY library (Supabase Swift SDK, SwiftUI, Anthropic SDK, Gemini API, etc.). ALWAYS check Context7 before writing integration code.
- **WebSearch:** Use for finding latest API docs, SDK versions, and best practices. Today is 2026-02-11 — search for 2026 docs.

## Rules
- Use latest Supabase Swift SDK patterns (check Context7 first)
- Use latest Gemini API (check Context7/WebSearch for `generativelanguage.googleapis.com/v1beta`)
- Use latest Anthropic SDK patterns (check Context7 for `@anthropic-ai/sdk`)
- Light + Dark auto mode (follow system) — see design V2 doc for colour tokens
- Use SwiftUI system semantic colors (Color(.systemBackground), etc.) for automatic light/dark support
- All Supabase interactions go through Edge Functions or Swift SDK — never raw SQL from client
- RLS is enabled on all tables — respect it
- Commit frequently with descriptive messages
