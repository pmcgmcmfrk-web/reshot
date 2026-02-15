# MCP OAuth via Supabase Design

**Goal:** Add proper OAuth 2.0 authentication to the Reshot MCP server so Claude Desktop users authenticate with the same Google account as the iOS app — no more demo fallback.

**Approach:** Use Supabase's OAuth 2.1 Server as the Authorization Server. Supabase already serves RFC 8414 metadata, handles PKCE, issues JWTs, and manages refresh tokens. We add a thin layer: protected resource metadata + consent page.

## Architecture

```
Claude Desktop → MCP Server (401) → discover Supabase AS → PKCE auth flow
→ user sees consent page → approves → Supabase issues JWT → MCP requests work
```

Supabase handles ALL token operations. We only add:
1. Protected resource metadata endpoint (tells clients where to auth)
2. Consent page (required by Supabase OAuth 2.1 Server)
3. Proper 401 response on unauthenticated MCP requests

## Configuration

- **Supabase OAuth App**: "Claude Desktop" (pre-registered)
  - Client ID: `f190f347-7957-4b75-a20d-9d7990a28122`
  - Public client (PKCE, no client_secret)
  - Redirect URIs: `http://localhost/callback`, `http://127.0.0.1/callback`
- **Supabase OAuth Server Settings**:
  - Site URL: `https://YOUR_PROJECT_REF.supabase.co/functions/v1/mcp-server`
  - Authorization Path: `/oauth/consent`
- **Supabase AS Issuer**: `https://YOUR_PROJECT_REF.supabase.co/auth/v1`
- **AS Metadata**: `https://YOUR_PROJECT_REF.supabase.co/.well-known/oauth-authorization-server/auth/v1`

## New Endpoints

| Route (relative to basePath) | Method | Purpose |
|------------------------------|--------|---------|
| `/oauth/resource-metadata` | GET | RFC 9728 protected resource metadata |
| `/oauth/consent` | GET | Serve consent page HTML |
| `/oauth/consent` | POST | Handle approve/deny → call Supabase |

## Endpoint Details

### GET /oauth/resource-metadata

Returns RFC 9728 Protected Resource Metadata. Claude Desktop fetches this after receiving 401.

```json
{
  "resource": "https://YOUR_PROJECT_REF.supabase.co/functions/v1/mcp-server/mcp",
  "authorization_servers": [
    "https://YOUR_PROJECT_REF.supabase.co/auth/v1"
  ],
  "scopes_supported": ["openid", "email", "profile"],
  "bearer_methods_supported": ["header"],
  "resource_name": "Reshot MCP Server",
  "resource_documentation": "https://github.com/user/reshot"
}
```

### GET /oauth/consent

Supabase redirects the user here during the OAuth flow. Query parameters include client info, scopes, and a consent challenge.

Serves a self-contained HTML page:
- Shows: "Claude Desktop wants to access your Reshot data"
- Lists permissions: screenshots, collections, automations
- Allow / Deny buttons
- Light/dark mode auto-detection
- Branded with Reshot styling

### POST /oauth/consent

When user clicks Allow/Deny, the consent page POSTs the decision. This endpoint calls Supabase's consent API to approve/deny, then Supabase redirects the user back to Claude Desktop with an authorization code.

## Auth Flow Change

### Current (demo fallback):
```
No token → use service role + DEMO_USER_ID
```

### New (OAuth):
```
No token → 401 + WWW-Authenticate header
Valid JWT → user-scoped Supabase client (existing logic)
```

The 401 response:
```http
HTTP/1.1 401 Unauthorized
WWW-Authenticate: Bearer resource_metadata="https://YOUR_PROJECT_REF.supabase.co/functions/v1/mcp-server/oauth/resource-metadata"
Content-Type: application/json

{"jsonrpc":"2.0","error":{"code":-32000,"message":"Unauthorized"},"id":null}
```

## Consent Page Flow

1. Supabase redirects to: `{site_url}/oauth/consent?client_id=...&scope=...&redirect_uri=...&state=...&code_challenge=...`
2. Our Edge Function serves HTML consent page
3. User clicks "Allow"
4. Page submits form to Supabase's consent approval endpoint
5. Supabase generates authorization code and redirects to Claude Desktop's callback
6. Claude Desktop exchanges code + PKCE verifier for JWT at Supabase's token endpoint

## What We DON'T Build

- Token endpoint (Supabase handles it)
- Authorization endpoint (Supabase handles it)
- PKCE validation (Supabase handles it)
- Refresh token management (Supabase handles it)
- JWKS endpoint (Supabase handles it)
- Dynamic Client Registration (pre-registered client)
