# Reshot Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build an iOS app that auto-detects screenshots, analyzes them with AI, and creates persistent automations from the user's intent.

**Architecture:** iOS native (Swift/SwiftUI) frontend communicating with Supabase backend (Postgres, Storage, Edge Functions). Gemini 2.5 Flash for real-time screenshot classification via Edge Functions. Claude Opus 4.6 for the conversational Ask tab via a separate Edge Function. Supabase Realtime for live UI updates.

**Tech Stack:** Swift 5.9+, SwiftUI, PhotoKit, Supabase Swift SDK, Supabase Edge Functions (Deno/TypeScript), Gemini API, Anthropic API, pgvector.

**Design Doc:** `docs/plans/2026-02-11-reshot-design.md`

---

## Task 1: Xcode Project Setup

**Files:**
- Create: `Reshot/Reshot.xcodeproj` (via Xcode)
- Create: `Reshot/Reshot/ReshotApp.swift`
- Create: `Reshot/Reshot/ContentView.swift`
- Create: `Reshot/Reshot/Info.plist`

**Step 1: Create Xcode project**

```bash
cd <project-root>
mkdir -p Reshot
```

Open Xcode -> File -> New -> Project -> iOS App
- Product Name: `Reshot`
- Interface: SwiftUI
- Language: Swift
- Bundle Identifier: `com.reshot.app`
- Save to: `<project-root>/Reshot`

**Step 2: Add Swift Package dependencies**

In Xcode: File -> Add Package Dependencies:

- Supabase Swift: `https://github.com/supabase/supabase-swift` (latest)
  - Add products: `Supabase` (includes Auth, Realtime, Storage, Functions, PostgREST)

**Step 3: Add required Info.plist keys**

Add to Info.plist:
```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>Reshot needs access to your photo library to detect and analyze new screenshots.</string>
<key>NSPhotoLibraryAddUsageDescription</key>
<string>Reshot needs access to save processed screenshots.</string>
```

**Step 4: Verify it builds**

Run: Cmd+B in Xcode
Expected: Build Succeeded

**Step 5: Commit**

```bash
cd <project-root>
git add Reshot/
git commit -m "feat: initialize Xcode project with Supabase dependency"
```

---

## Task 2: Theme & Design System

**Files:**
- Create: `Reshot/Reshot/Theme/AppColors.swift`
- Create: `Reshot/Reshot/Theme/AppTypography.swift`
- Create: `Reshot/Reshot/Theme/AppSpacing.swift`

**Step 1: Create color tokens**

```swift
// Reshot/Reshot/Theme/AppColors.swift
import SwiftUI

enum AppColors {
    // Backgrounds
    static let bgPrimary = Color(hex: "0D0D12")
    static let bgSurface = Color(hex: "1A1A24")
    static let bgSurfaceHover = Color(hex: "242435")

    // Accents
    static let accentPrimary = Color(hex: "7C5CFC")
    static let accentSecondary = Color(hex: "3B82F6")
    static let accentGradient = LinearGradient(
        colors: [Color(hex: "7C5CFC"), Color(hex: "3B82F6")],
        startPoint: .leading,
        endPoint: .trailing
    )

    // Text
    static let textPrimary = Color(hex: "F0F0F5")
    static let textSecondary = Color(hex: "8888A0")
    static let textDisabled = Color(hex: "4A4A5C")

    // Status
    static let success = Color(hex: "34D399")
    static let warning = Color(hex: "FBBF24")
    static let danger = Color(hex: "F87171")

    // Category badge tints
    static func categoryColor(_ category: String) -> Color {
        switch category.lowercased() {
        case "product": return Color(hex: "7C5CFC")
        case "article": return Color(hex: "3B82F6")
        case "travel", "flight", "hotel": return Color(hex: "14B8A6")
        case "recipe": return Color(hex: "F59E0B")
        case "social": return Color(hex: "EC4899")
        case "event": return Color(hex: "F97316")
        case "finance", "receipt": return Color(hex: "34D399")
        default: return Color(hex: "6B7280")
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
```

**Step 2: Create typography scale**

```swift
// Reshot/Reshot/Theme/AppTypography.swift
import SwiftUI

enum AppTypography {
    static let screenTitle = Font.system(size: 28, weight: .bold)
    static let cardTitle = Font.system(size: 17, weight: .semibold)
    static let body = Font.system(size: 15, weight: .regular)
    static let caption = Font.system(size: 13, weight: .regular)
    static let badge = Font.system(size: 12, weight: .medium)
    static let button = Font.system(size: 15, weight: .semibold)
}
```

**Step 3: Create spacing constants**

```swift
// Reshot/Reshot/Theme/AppSpacing.swift
import Foundation

enum AppSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32

    static let cardPadding: CGFloat = 16
    static let cardGap: CGFloat = 12
    static let cornerRadius: CGFloat = 16
    static let smallCornerRadius: CGFloat = 8
    static let badgeCornerRadius: CGFloat = 6
}
```

**Step 4: Verify it builds**

Run: Cmd+B
Expected: Build Succeeded

**Step 5: Commit**

```bash
git add Reshot/
git commit -m "feat: add design system — colors, typography, spacing tokens"
```

---

## Task 3: Reusable UI Components

**Files:**
- Create: `Reshot/Reshot/Components/GlassCard.swift`
- Create: `Reshot/Reshot/Components/ShimmerView.swift`
- Create: `Reshot/Reshot/Components/CategoryBadge.swift`
- Create: `Reshot/Reshot/Components/ThinkingOrb.swift`

**Step 1: Frosted glass card modifier**

```swift
// Reshot/Reshot/Components/GlassCard.swift
import SwiftUI

struct GlassCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .background(
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                    .fill(AppColors.bgSurface.opacity(0.6))
                    .background(
                        RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                            .fill(.ultraThinMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                            .stroke(Color.white.opacity(0.06), lineWidth: 1)
                    )
            )
    }
}
```

**Step 2: Shimmer loading animation**

```swift
// Reshot/Reshot/Components/ShimmerView.swift
import SwiftUI

struct ShimmerView: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        LinearGradient(
            colors: [
                AppColors.bgSurface,
                AppColors.accentPrimary.opacity(0.3),
                AppColors.accentSecondary.opacity(0.3),
                AppColors.bgSurface
            ],
            startPoint: .init(x: phase - 1, y: 0.5),
            endPoint: .init(x: phase, y: 0.5)
        )
        .onAppear {
            withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                phase = 2
            }
        }
    }
}
```

**Step 3: Category badge pill**

```swift
// Reshot/Reshot/Components/CategoryBadge.swift
import SwiftUI

struct CategoryBadge: View {
    let category: String

    var body: some View {
        Text(category.capitalized)
            .font(AppTypography.badge)
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(AppColors.categoryColor(category).opacity(0.3))
            )
            .overlay(
                Capsule()
                    .stroke(AppColors.categoryColor(category).opacity(0.5), lineWidth: 1)
            )
    }
}
```

**Step 4: AI thinking orb**

```swift
// Reshot/Reshot/Components/ThinkingOrb.swift
import SwiftUI

struct ThinkingOrb: View {
    @State private var scale: CGFloat = 0.8
    @State private var opacity: Double = 0.5

    var body: some View {
        Circle()
            .fill(AppColors.accentGradient)
            .frame(width: 40, height: 40)
            .scaleEffect(scale)
            .opacity(opacity)
            .blur(radius: 8)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    scale = 1.2
                    opacity = 1.0
                }
            }
    }
}
```

**Step 5: Verify it builds**

Run: Cmd+B
Expected: Build Succeeded

**Step 6: Commit**

```bash
git add Reshot/
git commit -m "feat: add reusable components — GlassCard, ShimmerView, CategoryBadge, ThinkingOrb"
```

---

## Task 4: Data Models

**Files:**
- Create: `Reshot/Reshot/Models/Screenshot.swift`
- Create: `Reshot/Reshot/Models/Automation.swift`
- Create: `Reshot/Reshot/Models/Collection.swift`
- Create: `Reshot/Reshot/Models/ChatMessage.swift`

**Step 1: Screenshot model**

```swift
// Reshot/Reshot/Models/Screenshot.swift
import Foundation

struct Screenshot: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    let imagePath: String
    let sourceApp: String?
    let capturedAt: Date?
    let processedAt: Date?
    let status: String
    let category: String?
    let title: String?
    let summary: String?
    let extractedData: [String: AnyCodable]?
    let sourceUrl: String?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case imagePath = "image_path"
        case sourceApp = "source_app"
        case capturedAt = "captured_at"
        case processedAt = "processed_at"
        case status, category, title, summary
        case extractedData = "extracted_data"
        case sourceUrl = "source_url"
        case createdAt = "created_at"
    }
}

// Flexible JSON value wrapper for extracted_data
enum AnyCodable: Codable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case array([AnyCodable])
    case dictionary([String: AnyCodable])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let v = try? container.decode(String.self) { self = .string(v) }
        else if let v = try? container.decode(Int.self) { self = .int(v) }
        else if let v = try? container.decode(Double.self) { self = .double(v) }
        else if let v = try? container.decode(Bool.self) { self = .bool(v) }
        else if let v = try? container.decode([AnyCodable].self) { self = .array(v) }
        else if let v = try? container.decode([String: AnyCodable].self) { self = .dictionary(v) }
        else { self = .null }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let v): try container.encode(v)
        case .int(let v): try container.encode(v)
        case .double(let v): try container.encode(v)
        case .bool(let v): try container.encode(v)
        case .array(let v): try container.encode(v)
        case .dictionary(let v): try container.encode(v)
        case .null: try container.encodeNil()
        }
    }

    var stringValue: String? {
        if case .string(let v) = self { return v }
        return nil
    }

    var doubleValue: Double? {
        if case .double(let v) = self { return v }
        if case .int(let v) = self { return Double(v) }
        return nil
    }
}
```

**Step 2: Automation model**

```swift
// Reshot/Reshot/Models/Automation.swift
import Foundation

struct Automation: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    let screenshotId: UUID
    let type: String
    var status: String
    let config: [String: AnyCodable]?
    let lastCheckedAt: Date?
    let triggeredAt: Date?
    let triggerData: [String: AnyCodable]?
    let expiresAt: Date?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case screenshotId = "screenshot_id"
        case type, status, config
        case lastCheckedAt = "last_checked_at"
        case triggeredAt = "triggered_at"
        case triggerData = "trigger_data"
        case expiresAt = "expires_at"
        case createdAt = "created_at"
    }
}
```

**Step 3: Collection model**

```swift
// Reshot/Reshot/Models/Collection.swift
import Foundation

struct ScreenshotCollection: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    let name: String
    let type: String
    let category: String?
    let icon: String?
    let createdAt: Date
    var itemCount: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case name, type, category, icon
        case createdAt = "created_at"
        case itemCount = "item_count"
    }
}
```

**Step 4: Chat message model**

```swift
// Reshot/Reshot/Models/ChatMessage.swift
import Foundation

struct ChatMessage: Codable, Identifiable {
    let id: UUID
    let conversationId: UUID
    let role: String
    let content: String
    let referencedScreenshots: [UUID]?
    let actions: [ChatAction]?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case conversationId = "conversation_id"
        case role, content
        case referencedScreenshots = "referenced_screenshots"
        case actions
        case createdAt = "created_at"
    }
}

struct ChatAction: Codable {
    let type: String
    let label: String
    let screenshotId: UUID?

    enum CodingKeys: String, CodingKey {
        case type, label
        case screenshotId = "screenshot_id"
    }
}
```

**Step 5: Verify it builds**

Run: Cmd+B
Expected: Build Succeeded

**Step 6: Commit**

```bash
git add Reshot/
git commit -m "feat: add data models — Screenshot, Automation, Collection, ChatMessage"
```

---

## Task 5: Supabase Project Setup

**Files:**
- Create: `supabase/migrations/001_initial_schema.sql`
- Create: `supabase/config.toml` (via supabase init)

**Step 1: Initialize Supabase locally**

```bash
cd <project-root>
npx supabase init
```

Expected: `supabase/config.toml` created

**Step 2: Create initial migration**

```sql
-- supabase/migrations/001_initial_schema.sql

-- Enable pgvector
create extension if not exists vector;

-- Profiles
create table profiles (
    id uuid primary key references auth.users on delete cascade,
    display_name text,
    created_at timestamptz default now()
);

-- Screenshots
create table screenshots (
    id uuid primary key default gen_random_uuid(),
    user_id uuid references profiles(id) on delete cascade not null,
    image_path text not null,
    source_app text,
    captured_at timestamptz,
    processed_at timestamptz,
    status text not null default 'pending' check (status in ('pending','processing','done','failed')),
    category text,
    title text,
    summary text,
    extracted_data jsonb default '{}',
    source_url text,
    embedding vector(1536),
    created_at timestamptz default now()
);

create index idx_screenshots_user_id on screenshots(user_id);
create index idx_screenshots_status on screenshots(status);
create index idx_screenshots_category on screenshots(category);
create index idx_screenshots_created_at on screenshots(created_at desc);

-- Automations
create table automations (
    id uuid primary key default gen_random_uuid(),
    user_id uuid references profiles(id) on delete cascade not null,
    screenshot_id uuid references screenshots(id) on delete cascade not null,
    type text not null,
    status text not null default 'active' check (status in ('active','paused','triggered','expired')),
    config jsonb default '{}',
    last_checked_at timestamptz,
    triggered_at timestamptz,
    trigger_data jsonb,
    expires_at timestamptz,
    created_at timestamptz default now()
);

create index idx_automations_user_id on automations(user_id);
create index idx_automations_status on automations(status);

-- Collections
create table collections (
    id uuid primary key default gen_random_uuid(),
    user_id uuid references profiles(id) on delete cascade not null,
    name text not null,
    type text not null default 'smart' check (type in ('smart','manual')),
    category text,
    icon text,
    created_at timestamptz default now()
);

-- Collection items
create table collection_items (
    collection_id uuid references collections(id) on delete cascade,
    screenshot_id uuid references screenshots(id) on delete cascade,
    added_at timestamptz default now(),
    primary key (collection_id, screenshot_id)
);

-- Conversations
create table conversations (
    id uuid primary key default gen_random_uuid(),
    user_id uuid references profiles(id) on delete cascade not null,
    created_at timestamptz default now()
);

-- Messages
create table messages (
    id uuid primary key default gen_random_uuid(),
    conversation_id uuid references conversations(id) on delete cascade not null,
    role text not null check (role in ('user','assistant')),
    content text not null,
    referenced_screenshots uuid[],
    actions jsonb,
    created_at timestamptz default now()
);

-- RLS policies
alter table screenshots enable row level security;
alter table automations enable row level security;
alter table collections enable row level security;
alter table collection_items enable row level security;
alter table conversations enable row level security;
alter table messages enable row level security;

create policy "Users see own screenshots"
    on screenshots for select using (auth.uid() = user_id);
create policy "Users insert own screenshots"
    on screenshots for insert with check (auth.uid() = user_id);
create policy "Users update own screenshots"
    on screenshots for update using (auth.uid() = user_id);

create policy "Users see own automations"
    on automations for select using (auth.uid() = user_id);
create policy "Users insert own automations"
    on automations for insert with check (auth.uid() = user_id);
create policy "Users update own automations"
    on automations for update using (auth.uid() = user_id);
create policy "Users delete own automations"
    on automations for delete using (auth.uid() = user_id);

create policy "Users see own collections"
    on collections for select using (auth.uid() = user_id);
create policy "Users insert own collections"
    on collections for insert with check (auth.uid() = user_id);

create policy "Users see own collection items"
    on collection_items for select
    using (exists (
        select 1 from collections where collections.id = collection_id and collections.user_id = auth.uid()
    ));
create policy "Users insert own collection items"
    on collection_items for insert
    with check (exists (
        select 1 from collections where collections.id = collection_id and collections.user_id = auth.uid()
    ));

create policy "Users see own conversations"
    on conversations for select using (auth.uid() = user_id);
create policy "Users insert own conversations"
    on conversations for insert with check (auth.uid() = user_id);

create policy "Users see own messages"
    on messages for select
    using (exists (
        select 1 from conversations where conversations.id = conversation_id and conversations.user_id = auth.uid()
    ));
create policy "Users insert own messages"
    on messages for insert
    with check (exists (
        select 1 from conversations where conversations.id = conversation_id and conversations.user_id = auth.uid()
    ));

-- Enable Realtime on screenshots table
alter publication supabase_realtime add table screenshots;
alter publication supabase_realtime add table automations;

-- Create storage bucket for screenshots
insert into storage.buckets (id, name, public)
values ('screenshots', 'screenshots', false);

create policy "Users upload own screenshots"
    on storage.objects for insert
    with check (bucket_id = 'screenshots' and auth.uid()::text = (storage.foldername(name))[1]);

create policy "Users read own screenshots"
    on storage.objects for select
    using (bucket_id = 'screenshots' and auth.uid()::text = (storage.foldername(name))[1]);
```

**Step 3: Create Supabase project on supabase.com**

1. Go to https://supabase.com/dashboard
2. Create new project: "reshot"
3. Copy Project URL and anon key
4. Note the service role key for Edge Functions

**Step 4: Push migration to remote**

```bash
npx supabase link --project-ref <your-project-ref>
npx supabase db push
```

Expected: Migration applied successfully

**Step 5: Commit**

```bash
git add supabase/
git commit -m "feat: add Supabase schema — screenshots, automations, collections, messages with RLS"
```

---

## Task 6: Supabase Client (iOS)

**Files:**
- Create: `Reshot/Reshot/Core/SupabaseManager.swift`
- Create: `Reshot/Reshot/Core/Config.swift`

**Step 1: Create config**

```swift
// Reshot/Reshot/Core/Config.swift
import Foundation

enum Config {
    static let supabaseURL = URL(string: "https://<your-project>.supabase.co")!
    static let supabaseAnonKey = "<your-anon-key>"
}
```

**Step 2: Create Supabase manager singleton**

```swift
// Reshot/Reshot/Core/SupabaseManager.swift
import Foundation
import Supabase

final class SupabaseManager {
    static let shared = SupabaseManager()

    let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: Config.supabaseURL,
            supabaseKey: Config.supabaseAnonKey
        )
    }
}
```

**Step 3: Verify it builds**

Run: Cmd+B
Expected: Build Succeeded

**Step 4: Commit**

```bash
git add Reshot/
git commit -m "feat: add Supabase client manager"
```

---

## Task 7: Screenshot Monitor (PHPhotoLibrary Observer)

**Files:**
- Create: `Reshot/Reshot/Core/ScreenshotMonitor.swift`

**Step 1: Implement screenshot observer**

```swift
// Reshot/Reshot/Core/ScreenshotMonitor.swift
import Photos
import UIKit

@MainActor
final class ScreenshotMonitor: NSObject, ObservableObject {
    @Published var latestScreenshot: UIImage?
    @Published var isProcessing = false

    private var lastProcessedAssetId: String?

    func startMonitoring() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
            guard status == .authorized || status == .limited else { return }
            PHPhotoLibrary.shared().register(self!)
            Task { @MainActor in
                self?.checkForNewScreenshots()
            }
        }
    }

    func stopMonitoring() {
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
    }

    func checkForNewScreenshots() {
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.fetchLimit = 1
        fetchOptions.predicate = NSPredicate(
            format: "mediaType == %d AND (mediaSubtypes & %d) != 0",
            PHAssetMediaType.image.rawValue,
            PHAssetMediaSubtype.photoScreenshot.rawValue
        )

        let results = PHAsset.fetchAssets(with: fetchOptions)
        guard let asset = results.firstObject else { return }

        let assetId = asset.localIdentifier
        guard assetId != lastProcessedAssetId else { return }
        lastProcessedAssetId = assetId

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isSynchronous = false

        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 1080, height: 1920),
            contentMode: .aspectFit,
            options: options
        ) { [weak self] image, _ in
            guard let image else { return }
            Task { @MainActor in
                self?.latestScreenshot = image
                self?.processScreenshot(image: image, asset: asset)
            }
        }
    }

    private func processScreenshot(image: UIImage, asset: PHAsset) {
        isProcessing = true

        Task {
            do {
                guard let imageData = image.jpegData(compressionQuality: 0.8) else { return }

                let userId = try await SupabaseManager.shared.client.auth.session.user.id
                let fileName = "\(userId)/\(UUID().uuidString).jpg"

                // Upload to Supabase Storage
                try await SupabaseManager.shared.client.storage
                    .from("screenshots")
                    .upload(fileName, data: imageData, options: .init(contentType: "image/jpeg"))

                // Call process-screenshot Edge Function
                struct ProcessRequest: Encodable {
                    let imagePath: String
                    let sourceApp: String?

                    enum CodingKeys: String, CodingKey {
                        case imagePath = "image_path"
                        case sourceApp = "source_app"
                    }
                }

                let _: Data = try await SupabaseManager.shared.client.functions
                    .invoke(
                        "process-screenshot",
                        options: .init(body: ProcessRequest(
                            imagePath: fileName,
                            sourceApp: nil
                        ))
                    )

                await MainActor.run {
                    self.isProcessing = false
                }
            } catch {
                print("Error processing screenshot: \(error)")
                await MainActor.run {
                    self.isProcessing = false
                }
            }
        }
    }
}

extension ScreenshotMonitor: PHPhotoLibraryChangeObserver {
    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor in
            self.checkForNewScreenshots()
        }
    }
}
```

**Step 2: Verify it builds**

Run: Cmd+B
Expected: Build Succeeded

**Step 3: Commit**

```bash
git add Reshot/
git commit -m "feat: add ScreenshotMonitor — PHPhotoLibrary observer with Supabase upload"
```

---

## Task 8: process-screenshot Edge Function (Gemini Flash)

**Files:**
- Create: `supabase/functions/process-screenshot/index.ts`

**Step 1: Create Edge Function**

```bash
npx supabase functions new process-screenshot
```

**Step 2: Implement the function**

```typescript
// supabase/functions/process-screenshot/index.ts
import { createClient } from "npm:@supabase/supabase-js@2";

const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

interface ProcessRequest {
  image_path: string;
  source_app: string | null;
}

Deno.serve(async (req) => {
  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  // Get the authenticated user
  const authHeader = req.headers.get("Authorization")!;
  const {
    data: { user },
  } = await supabase.auth.getUser(authHeader.replace("Bearer ", ""));

  if (!user) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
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
    const base64Image = btoa(
      String.fromCharCode(...new Uint8Array(arrayBuffer))
    );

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
          },
        }),
      }
    );

    const geminiResult = await geminiResponse.json();
    const responseText =
      geminiResult.candidates?.[0]?.content?.parts?.[0]?.text || "{}";

    // Parse the JSON response (strip markdown fences if present)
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
        social: "Social",
        conversation: "Conversations",
        code: "Code",
      };
      const { data: newCollection } = await supabase
        .from("collections")
        .insert({
          user_id: user.id,
          name: categoryNames[analysis.category] || "Other",
          type: "smart",
          category: analysis.category,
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
      { headers: { "Content-Type": "application/json" } }
    );
  } catch (error) {
    // Mark as failed
    await supabase
      .from("screenshots")
      .update({ status: "failed" })
      .eq("id", screenshot.id);

    return new Response(JSON.stringify({ error: String(error) }), {
      status: 500,
    });
  }
});
```

**Step 3: Set secrets**

```bash
npx supabase secrets set GEMINI_API_KEY=<your-gemini-key>
```

**Step 4: Deploy**

```bash
npx supabase functions deploy process-screenshot
```

Expected: Function deployed successfully

**Step 5: Commit**

```bash
git add supabase/
git commit -m "feat: add process-screenshot Edge Function with Gemini 2.5 Flash"
```

---

## Task 9: Tab Bar Shell & Feed View

**Files:**
- Modify: `Reshot/Reshot/ContentView.swift`
- Create: `Reshot/Reshot/Features/Feed/FeedView.swift`
- Create: `Reshot/Reshot/Features/Feed/FeedViewModel.swift`
- Create: `Reshot/Reshot/Features/Feed/ScreenshotCard.swift`
- Create: `Reshot/Reshot/Features/Feed/FilterChips.swift`

**Step 1: Create tab bar shell**

```swift
// Reshot/Reshot/ContentView.swift
import SwiftUI

struct ContentView: View {
    @StateObject private var screenshotMonitor = ScreenshotMonitor()

    var body: some View {
        TabView {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "rectangle.stack")
                }

            CollectionsPlaceholder()
                .tabItem {
                    Label("Collections", systemImage: "folder")
                }

            AutomationsPlaceholder()
                .tabItem {
                    Label("Automations", systemImage: "bolt")
                }

            AskPlaceholder()
                .tabItem {
                    Label("Ask", systemImage: "bubble.left")
                }
        }
        .preferredColorScheme(.dark)
        .tint(AppColors.accentPrimary)
        .onAppear {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(AppColors.bgPrimary)
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
        .environmentObject(screenshotMonitor)
    }
}

// Temporary placeholders
struct CollectionsPlaceholder: View {
    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()
            Text("Collections").foregroundColor(AppColors.textSecondary)
        }
    }
}

struct AutomationsPlaceholder: View {
    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()
            Text("Automations").foregroundColor(AppColors.textSecondary)
        }
    }
}

struct AskPlaceholder: View {
    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()
            Text("Ask").foregroundColor(AppColors.textSecondary)
        }
    }
}
```

**Step 2: Create FeedViewModel**

```swift
// Reshot/Reshot/Features/Feed/FeedViewModel.swift
import Foundation
import Supabase

@MainActor
final class FeedViewModel: ObservableObject {
    @Published var screenshots: [Screenshot] = []
    @Published var selectedCategory: String? = nil
    @Published var isLoading = false

    private var realtimeChannel: RealtimeChannelV2?

    func loadScreenshots() async {
        isLoading = true
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id

            var query = SupabaseManager.shared.client
                .from("screenshots")
                .select()
                .eq("user_id", value: userId)
                .order("created_at", ascending: false)

            if let category = selectedCategory {
                query = query.eq("category", value: category)
            }

            screenshots = try await query.execute().value
        } catch {
            print("Error loading screenshots: \(error)")
        }
        isLoading = false
    }

    func subscribeToRealtime() async {
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id

            realtimeChannel = SupabaseManager.shared.client.realtimeV2.channel("screenshots")

            let changes = realtimeChannel!.postgresChange(
                AnyAction.self,
                table: "screenshots",
                filter: .eq("user_id", value: userId.uuidString)
            )

            await realtimeChannel!.subscribe()

            for await change in changes {
                switch change {
                case .insert(let action):
                    if let new: Screenshot = try? action.decodeRecord() {
                        self.screenshots.insert(new, at: 0)
                    }
                case .update(let action):
                    if let updated: Screenshot = try? action.decodeRecord() {
                        if let idx = self.screenshots.firstIndex(where: { $0.id == updated.id }) {
                            self.screenshots[idx] = updated
                        }
                    }
                default:
                    break
                }
            }
        } catch {
            print("Realtime error: \(error)")
        }
    }

    func unsubscribe() {
        Task {
            await realtimeChannel?.unsubscribe()
        }
    }
}
```

**Step 3: Create FilterChips**

```swift
// Reshot/Reshot/Features/Feed/FilterChips.swift
import SwiftUI

struct FilterChips: View {
    @Binding var selected: String?

    private let categories = ["All", "Products", "Articles", "Travel", "Recipes", "Social", "Other"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                ForEach(categories, id: \.self) { category in
                    let isSelected = (category == "All" && selected == nil) || selected == category.lowercased()

                    Button {
                        selected = category == "All" ? nil : category.lowercased()
                    } label: {
                        Text(category)
                            .font(AppTypography.badge)
                            .foregroundColor(isSelected ? .white : AppColors.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(
                                    isSelected ? AnyShapeStyle(AppColors.accentGradient) : AnyShapeStyle(AppColors.bgSurface)
                                )
                            )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.lg)
        }
    }
}
```

**Step 4: Create ScreenshotCard**

```swift
// Reshot/Reshot/Features/Feed/ScreenshotCard.swift
import SwiftUI

struct ScreenshotCard: View {
    let screenshot: Screenshot
    var onTap: () -> Void = {}

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                // Thumbnail
                if let url = screenshotImageURL {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable()
                                .aspectRatio(3/2, contentMode: .fill)
                                .clipped()
                        case .failure:
                            placeholder
                        default:
                            placeholder
                        }
                    }
                    .clipShape(
                        UnevenRoundedRectangle(
                            topLeadingRadius: AppSpacing.smallCornerRadius,
                            bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0,
                            topTrailingRadius: AppSpacing.smallCornerRadius
                        )
                    )
                } else {
                    placeholder
                }

                // Content
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    // Category + timestamp
                    HStack {
                        if let category = screenshot.category {
                            CategoryBadge(category: category)
                        }
                        Spacer()
                        Text(timeAgo(screenshot.createdAt))
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                    }

                    // Title
                    if screenshot.status == "processing" {
                        ShimmerView()
                            .frame(height: 20)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    } else {
                        Text(screenshot.title ?? "Analyzing...")
                            .font(AppTypography.cardTitle)
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(1)
                    }

                    // Subtitle
                    if let data = screenshot.extractedData {
                        let subtitle = extractSubtitle(data: data, category: screenshot.category)
                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(AppTypography.body)
                                .foregroundColor(AppColors.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(AppSpacing.cardPadding)
            }
        }
        .buttonStyle(.plain)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.bgSurface.opacity(0.6))
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }

    private var screenshotImageURL: URL? {
        let path = screenshot.imagePath
        let baseURL = Config.supabaseURL
            .appendingPathComponent("storage/v1/object/public/screenshots")
            .appendingPathComponent(path)
        return baseURL
    }

    private var placeholder: some View {
        Rectangle()
            .fill(AppColors.bgSurfaceHover)
            .aspectRatio(3/2, contentMode: .fill)
    }

    private func extractSubtitle(data: [String: AnyCodable]?, category: String?) -> String {
        guard let data else { return "" }
        switch category {
        case "product":
            let retailer = data["retailer"]?.stringValue ?? ""
            let price = data["price"]?.doubleValue.map { String(format: "$%.2f", $0) } ?? ""
            return [retailer, price].filter { !$0.isEmpty }.joined(separator: " . ")
        case "flight":
            let airline = data["airline"]?.stringValue ?? ""
            let route = [data["departure"]?.stringValue, data["arrival"]?.stringValue]
                .compactMap { $0 }.joined(separator: " -> ")
            return [airline, route].filter { !$0.isEmpty }.joined(separator: " . ")
        case "article":
            return data["publication"]?.stringValue ?? data["author"]?.stringValue ?? ""
        default:
            return data["summary"]?.stringValue ?? ""
        }
    }

    private func timeAgo(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
```

**Step 5: Create FeedView**

```swift
// Reshot/Reshot/Features/Feed/FeedView.swift
import SwiftUI

struct FeedView: View {
    @StateObject private var viewModel = FeedViewModel()
    @State private var selectedScreenshot: Screenshot?

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar
                HStack {
                    Text("Reshot")
                        .font(AppTypography.screenTitle)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                    Image(systemName: "gearshape")
                        .foregroundColor(AppColors.textSecondary)
                        .font(.system(size: 20))
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.sm)

                // Filter chips
                FilterChips(selected: $viewModel.selectedCategory)
                    .padding(.vertical, AppSpacing.md)
                    .onChange(of: viewModel.selectedCategory) {
                        Task { await viewModel.loadScreenshots() }
                    }

                // Screenshot feed
                if viewModel.screenshots.isEmpty && !viewModel.isLoading {
                    Spacer()
                    VStack(spacing: AppSpacing.lg) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 48))
                            .foregroundColor(AppColors.textDisabled)
                        Text("Take a screenshot anywhere —\nwe'll handle the rest")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: AppSpacing.cardGap) {
                            ForEach(viewModel.screenshots) { screenshot in
                                ScreenshotCard(screenshot: screenshot) {
                                    selectedScreenshot = screenshot
                                }
                                .padding(.horizontal, AppSpacing.lg)
                            }
                        }
                        .padding(.bottom, AppSpacing.xxl)
                    }
                }
            }
        }
        .sheet(item: $selectedScreenshot) { screenshot in
            DetailSheet(screenshot: screenshot)
        }
        .task {
            await viewModel.loadScreenshots()
            await viewModel.subscribeToRealtime()
        }
        .onDisappear {
            viewModel.unsubscribe()
        }
    }
}
```

**Step 6: Verify it builds**

Run: Cmd+B
Expected: Build Succeeded

**Step 7: Commit**

```bash
git add Reshot/
git commit -m "feat: add Feed tab — FeedView, ScreenshotCard, FilterChips, FeedViewModel with Realtime"
```

---

## Task 10: Detail Sheet (Bottom Sheet Modal)

**Files:**
- Create: `Reshot/Reshot/Features/Detail/DetailSheet.swift`
- Create: `Reshot/Reshot/Features/Detail/ActionRow.swift`
- Create: `Reshot/Reshot/Features/Detail/ExtractedDataView.swift`

**Step 1: Create ActionRow**

```swift
// Reshot/Reshot/Features/Detail/ActionRow.swift
import SwiftUI

struct ActionRow: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(icon)
                Text(label)
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14))
                    .foregroundColor(AppColors.textDisabled)
            }
            .padding(AppSpacing.cardPadding)
            .background(
                RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                    .fill(AppColors.bgSurface)
            )
        }
        .buttonStyle(.plain)
    }
}
```

**Step 2: Create ExtractedDataView**

```swift
// Reshot/Reshot/Features/Detail/ExtractedDataView.swift
import SwiftUI

struct ExtractedDataView: View {
    let data: [String: AnyCodable]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(Array(data.keys.sorted()), id: \.self) { key in
                HStack {
                    Text(formatKey(key))
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                        .frame(width: 100, alignment: .leading)
                    Text(formatValue(data[key]))
                        .font(AppTypography.body)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                .fill(AppColors.bgSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }

    private func formatKey(_ key: String) -> String {
        key.replacingOccurrences(of: "_", with: " ").capitalized
    }

    private func formatValue(_ value: AnyCodable?) -> String {
        guard let value else { return "—" }
        switch value {
        case .string(let s): return s
        case .double(let d): return String(format: "%.2f", d)
        case .int(let i): return "\(i)"
        case .bool(let b): return b ? "Yes" : "No"
        default: return "—"
        }
    }
}
```

**Step 3: Create DetailSheet**

```swift
// Reshot/Reshot/Features/Detail/DetailSheet.swift
import SwiftUI

struct DetailSheet: View {
    let screenshot: Screenshot
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    // Drag handle
                    HStack {
                        Spacer()
                        RoundedRectangle(cornerRadius: 3)
                            .fill(AppColors.textDisabled)
                            .frame(width: 40, height: 5)
                        Spacer()
                    }
                    .padding(.top, AppSpacing.sm)

                    // Screenshot image
                    if let url = screenshotImageURL {
                        AsyncImage(url: url) { phase in
                            if let image = phase.image {
                                image.resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.smallCornerRadius))
                            }
                        }
                    }

                    // AI Analysis
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("AI Analysis")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                            .textCase(.uppercase)

                        HStack {
                            if let category = screenshot.category {
                                CategoryBadge(category: category)
                            }
                            if let sourceApp = screenshot.sourceApp {
                                Text(sourceApp)
                                    .font(AppTypography.caption)
                                    .foregroundColor(AppColors.textSecondary)
                            }
                        }

                        Text(screenshot.title ?? "Unknown")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)

                        if let summary = screenshot.summary {
                            Text(summary)
                                .font(AppTypography.body)
                                .foregroundColor(AppColors.textSecondary)
                        }

                        if let data = screenshot.extractedData, !data.isEmpty {
                            ExtractedDataView(data: data)
                        }
                    }

                    // Suggested Actions
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("Suggested Actions")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textSecondary)
                            .textCase(.uppercase)

                        ForEach(suggestedActions, id: \.label) { action in
                            ActionRow(icon: action.icon, label: action.label) {
                                handleAction(action)
                            }
                        }
                    }

                    // Metadata footer
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text("Saved \(screenshot.createdAt.formatted())")
                            .font(AppTypography.caption)
                            .foregroundColor(AppColors.textDisabled)
                        if let source = screenshot.sourceApp {
                            Text("Source: \(source)")
                                .font(AppTypography.caption)
                                .foregroundColor(AppColors.textDisabled)
                        }
                    }
                    .padding(.top, AppSpacing.lg)
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.bottom, AppSpacing.xxl)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }

    private var screenshotImageURL: URL? {
        Config.supabaseURL
            .appendingPathComponent("storage/v1/object/public/screenshots")
            .appendingPathComponent(screenshot.imagePath)
    }

    private struct SuggestedAction {
        let icon: String
        let label: String
        let type: String
    }

    private var suggestedActions: [SuggestedAction] {
        switch screenshot.category {
        case "product":
            return [
                SuggestedAction(icon: "💰", label: "Track Price Drop", type: "price_watch"),
                SuggestedAction(icon: "🔔", label: "Notify Back in Stock", type: "restock"),
                SuggestedAction(icon: "🔗", label: "Open in Safari", type: "open_url"),
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        case "flight", "travel":
            return [
                SuggestedAction(icon: "📅", label: "Add to Calendar", type: "add_calendar"),
                SuggestedAction(icon: "🔔", label: "Set Reminder", type: "reminder"),
                SuggestedAction(icon: "📲", label: "Forward to Contact", type: "share"),
            ]
        case "article":
            return [
                SuggestedAction(icon: "📝", label: "Read Summary", type: "summary"),
                SuggestedAction(icon: "🔗", label: "Open Original", type: "open_url"),
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        case "recipe":
            return [
                SuggestedAction(icon: "🛒", label: "Generate Shopping List", type: "shopping_list"),
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        case "event":
            return [
                SuggestedAction(icon: "📅", label: "Add to Calendar", type: "add_calendar"),
                SuggestedAction(icon: "📍", label: "Get Directions", type: "directions"),
                SuggestedAction(icon: "📤", label: "Share with Friends", type: "share"),
            ]
        default:
            return [
                SuggestedAction(icon: "📤", label: "Share", type: "share"),
            ]
        }
    }

    private func handleAction(_ action: SuggestedAction) {
        switch action.type {
        case "price_watch", "restock":
            createAutomation(type: action.type)
        case "open_url":
            if let urlString = screenshot.sourceUrl, let url = URL(string: urlString) {
                UIApplication.shared.open(url)
            }
        case "share":
            // Share sheet
            break
        default:
            break
        }
    }

    private func createAutomation(type: String) {
        Task {
            do {
                let userId = try await SupabaseManager.shared.client.auth.session.user.id
                try await SupabaseManager.shared.client
                    .from("automations")
                    .insert([
                        "user_id": userId.uuidString,
                        "screenshot_id": screenshot.id.uuidString,
                        "type": type,
                        "status": "active",
                        "config": "{}",
                    ])
                    .execute()
            } catch {
                print("Error creating automation: \(error)")
            }
        }
    }
}
```

**Step 4: Verify it builds**

Run: Cmd+B
Expected: Build Succeeded

**Step 5: Commit**

```bash
git add Reshot/
git commit -m "feat: add Detail sheet — extracted data, suggested actions, automation creation"
```

---

## Task 11: Automations Tab

**Files:**
- Create: `Reshot/Reshot/Features/Automations/AutomationsView.swift`
- Create: `Reshot/Reshot/Features/Automations/AutomationCard.swift`
- Modify: `Reshot/Reshot/ContentView.swift` — replace placeholder

**Step 1: Create AutomationCard**

```swift
// Reshot/Reshot/Features/Automations/AutomationCard.swift
import SwiftUI

struct AutomationCard: View {
    let automation: Automation
    let screenshotTitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            // Title row
            HStack {
                Text(screenshotTitle ?? "Screenshot")
                    .font(AppTypography.cardTitle)
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(1)
                Spacer()
            }

            // Type + status
            HStack {
                Text(automationTypeLabel)
                    .font(AppTypography.body)
                    .foregroundColor(AppColors.accentPrimary)

                Spacer()

                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(automation.status.capitalized)
                        .font(AppTypography.caption)
                        .foregroundColor(AppColors.textSecondary)
                }
            }
        }
        .padding(AppSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                .fill(AppColors.bgSurface.opacity(0.6))
                .overlay(
                    RoundedRectangle(cornerRadius: AppSpacing.cornerRadius)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
        )
    }

    private var automationTypeLabel: String {
        switch automation.type {
        case "price_watch": return "💰 Price Drop Watch"
        case "restock": return "🔔 Back in Stock"
        case "reminder": return "⏰ Reminder"
        case "share": return "📲 Forward"
        default: return automation.type.capitalized
        }
    }

    private var statusColor: Color {
        switch automation.status {
        case "active": return AppColors.success
        case "triggered": return AppColors.accentPrimary
        case "paused": return AppColors.warning
        case "expired": return AppColors.textDisabled
        default: return AppColors.textDisabled
        }
    }
}
```

**Step 2: Create AutomationsView**

```swift
// Reshot/Reshot/Features/Automations/AutomationsView.swift
import SwiftUI

struct AutomationsView: View {
    @State private var automations: [Automation] = []
    @State private var screenshotTitles: [UUID: String] = [:]
    @State private var filter: String = "active"

    var body: some View {
        ZStack {
            AppColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar
                HStack {
                    Text("Automations")
                        .font(AppTypography.screenTitle)
                        .foregroundColor(AppColors.textPrimary)
                    Spacer()

                    Picker("Filter", selection: $filter) {
                        Text("Active").tag("active")
                        Text("History").tag("history")
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.sm)
                .padding(.bottom, AppSpacing.md)

                if automations.isEmpty {
                    Spacer()
                    VStack(spacing: AppSpacing.lg) {
                        Image(systemName: "bolt.slash")
                            .font(.system(size: 48))
                            .foregroundColor(AppColors.textDisabled)
                        Text("Your screenshots are just screenshots... for now.")
                            .font(AppTypography.body)
                            .foregroundColor(AppColors.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, AppSpacing.xl)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: AppSpacing.cardGap) {
                            ForEach(filteredAutomations) { automation in
                                AutomationCard(
                                    automation: automation,
                                    screenshotTitle: screenshotTitles[automation.screenshotId]
                                )
                                .padding(.horizontal, AppSpacing.lg)
                            }
                        }
                        .padding(.bottom, AppSpacing.xxl)
                    }
                }
            }
        }
        .task { await loadAutomations() }
    }

    private var filteredAutomations: [Automation] {
        if filter == "active" {
            return automations.filter { $0.status == "active" || $0.status == "paused" }
        } else {
            return automations.filter { $0.status == "triggered" || $0.status == "expired" }
        }
    }

    private func loadAutomations() async {
        do {
            let userId = try await SupabaseManager.shared.client.auth.session.user.id
            automations = try await SupabaseManager.shared.client
                .from("automations")
                .select()
                .eq("user_id", value: userId)
                .order("created_at", ascending: false)
                .execute()
                .value
        } catch {
            print("Error loading automations: \(error)")
        }
    }
}
```

**Step 3: Update ContentView to use AutomationsView**

Replace `AutomationsPlaceholder()` with `AutomationsView()` in ContentView.swift.

**Step 4: Verify it builds + Commit**

```bash
git add Reshot/
git commit -m "feat: add Automations tab — AutomationsView with active/history filter"
```

---

## Task 12: Collections Tab

**Files:**
- Create: `Reshot/Reshot/Features/Collections/CollectionsView.swift`
- Create: `Reshot/Reshot/Features/Collections/CollectionCard.swift`
- Modify: `Reshot/Reshot/ContentView.swift` — replace placeholder

Implementation follows the same pattern as Feed: query collections from Supabase, display in 2-column grid with `LazyVGrid`, show item counts. Include the AI Insight Banner at the top (initially hardcoded for demo, later powered by Claude). Replace `CollectionsPlaceholder()` in ContentView.

**Commit:** `feat: add Collections tab — smart folders grid with item counts`

---

## Task 13: Ask Tab (Claude Opus 4.6 Chat)

**Files:**
- Create: `supabase/functions/ask-screenshots/index.ts`
- Create: `Reshot/Reshot/Features/Ask/AskView.swift`
- Create: `Reshot/Reshot/Features/Ask/AskViewModel.swift`
- Create: `Reshot/Reshot/Features/Ask/MessageBubble.swift`
- Create: `Reshot/Reshot/Features/Ask/SuggestionChips.swift`
- Modify: `Reshot/Reshot/ContentView.swift` — replace placeholder

**Step 1: Create ask-screenshots Edge Function**

```bash
npx supabase functions new ask-screenshots
```

```typescript
// supabase/functions/ask-screenshots/index.ts
import { createClient } from "npm:@supabase/supabase-js@2";
import Anthropic from "npm:@anthropic-ai/sdk";

const ANTHROPIC_API_KEY = Deno.env.get("ANTHROPIC_API_KEY")!;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

Deno.serve(async (req) => {
  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  const authHeader = req.headers.get("Authorization")!;
  const { data: { user } } = await supabase.auth.getUser(
    authHeader.replace("Bearer ", "")
  );
  if (!user) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401 });
  }

  const { message, conversation_history } = await req.json();

  // Fetch user's recent screenshots for context
  const { data: screenshots } = await supabase
    .from("screenshots")
    .select("id, title, category, summary, extracted_data, image_path, created_at")
    .eq("user_id", user.id)
    .eq("status", "done")
    .order("created_at", ascending: false)
    .limit(20);

  // Build screenshot context (text-based for now, images for premium queries)
  const screenshotContext = (screenshots || [])
    .map((s: any, i: number) => `[Screenshot ${i + 1}] ID: ${s.id} | ${s.category} | "${s.title}" | ${s.summary} | Data: ${JSON.stringify(s.extracted_data)} | Saved: ${s.created_at}`)
    .join("\n");

  const anthropic = new Anthropic({ apiKey: ANTHROPIC_API_KEY });

  const systemPrompt = `You are Reshot's AI assistant. You help users find, understand, and act on their saved screenshots.

You have access to the user's screenshot library. When answering:
- Reference specific screenshots by their title
- Suggest actionable next steps (track price, set reminder, etc.)
- If asked to summarize or compare, synthesize across multiple screenshots
- Be concise and helpful

User's screenshots:
${screenshotContext}`;

  const messages = [
    ...(conversation_history || []).map((m: any) => ({
      role: m.role,
      content: m.content,
    })),
    { role: "user" as const, content: message },
  ];

  const response = await anthropic.messages.create({
    model: "claude-opus-4-6-20260205",
    max_tokens: 1024,
    system: systemPrompt,
    messages,
  });

  const assistantMessage = response.content[0].type === "text"
    ? response.content[0].text
    : "";

  return new Response(
    JSON.stringify({ message: assistantMessage }),
    { headers: { "Content-Type": "application/json" } }
  );
});
```

**Step 2: Set Anthropic secret and deploy**

```bash
npx supabase secrets set ANTHROPIC_API_KEY=<your-key>
npx supabase functions deploy ask-screenshots
```

**Step 3: Build iOS Ask tab**

Create AskView.swift with chat interface, MessageBubble, SuggestionChips, and AskViewModel that calls the Edge Function. Follow the ChatGPT iOS-style layout from the design doc.

**Step 4: Commit**

```bash
git add supabase/ Reshot/
git commit -m "feat: add Ask tab — Claude Opus 4.6 chat with screenshot context"
```

---

## Task 14: Auth Flow (Minimal for Hackathon)

**Files:**
- Create: `Reshot/Reshot/Features/Auth/AuthView.swift`
- Modify: `Reshot/Reshot/ReshotApp.swift`

Simple email+password auth using Supabase Auth. Show AuthView if no session, ContentView if authenticated. Auto-create profile on first sign-in. For the hackathon demo, pre-create an account and pre-load screenshots.

**Commit:** `feat: add minimal auth flow with Supabase Auth`

---

## Task 15: Demo Preparation & Polish

**Files:**
- Various UI tweaks across all views

**Step 1:** Pre-load 10+ diverse screenshots (products, flights, articles, recipes) into the demo account

**Step 2:** Add spring animations to ScreenshotCard appearance

**Step 3:** Add haptic feedback on action button taps

**Step 4:** Test the 3 demo flows end-to-end:
- Product -> price tracking
- Flight -> contact detection
- Articles -> Ask tab synthesis

**Step 5:** Record backup demo video

**Commit:** `feat: demo polish — animations, haptics, pre-loaded data`

---

## Parallelization Guide (2 Team Members)

**Person A (iOS):** Tasks 1, 2, 3, 4, 9, 10, 11, 12, 13 (iOS parts), 14, 15
**Person B (Backend):** Tasks 5, 7, 8, 13 (Edge Function), 15 (data loading)

**Integration points:**
- After Task 5 + Task 6: iOS can talk to Supabase
- After Task 7 + Task 8: Screenshots flow end-to-end
- After Task 9 + Task 10: Full Feed + Detail working
- After Task 13: Ask tab working
