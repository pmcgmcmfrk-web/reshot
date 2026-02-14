# Automation Detail & Configuration Design

**Date:** 2026-02-14
**Status:** Approved
**Author:** Claude Code

## Problem Statement

Currently, the Reshot app has three critical UX issues with automations:

1. **No interaction:** Tapping automation cards in AutomationsView does nothing
2. **No feedback:** Creating automations from DetailSheet provides no confirmation or configuration options
3. **No duplicate prevention:** Users can accidentally create multiple identical automations
4. **No configurability:** Users cannot edit automation parameters after creation

## Goals

1. Enable users to view and edit automation details
2. Provide immediate feedback when creating automations
3. Allow configuration of automation parameters (frequency, targets, notifications)
4. Prevent duplicate automations (same type + screenshot)
5. Maintain consistent navigation patterns (hybrid: push from list, sheet from modal)

## Non-Goals

- Editing core identifiers (product name, URL, retailer)
- Creating automations from scratch without a screenshot
- Bulk automation management

## Design Decisions

### Configurability Level: Type-Specific Parameters (Option B)

Users can configure:
- **All types:** Check frequency, notification toggle, active/paused status
- **Price Watch:** Target price threshold (any drop, below $X, drop by X%)
- **Restock:** Notification settings
- **Flight Status:** Check frequency

**Rationale:** Provides meaningful control without overwhelming users or allowing them to break automations by editing core identifiers.

### Duplicate Detection: Simple (Option A)

- Check: `automation.type == type && automation.screenshotId == screenshotId && status != "completed"`
- Prevents: Creating two "Price Watch" automations for the same screenshot
- Allows: Multiple automations for same product from different screenshots

**Rationale:** Simple, prevents accidental duplicates, doesn't block legitimate use cases.

### Navigation: Hybrid (Option C)

- **From AutomationsView:** Push to detail screen via NavigationLink
- **From DetailSheet:** Present modal sheet after creation

**Rationale:** Respects existing navigation context - stay modal when in modal, go deeper when browsing list.

### Architecture: Single Detail View + Sheet Wrapper (Approach 1)

**Components:**
- `AutomationDetailView` - Core reusable view
- `AutomationDetailSheet` - Lightweight wrapper for modal presentation
- `AutomationDetailViewModel` - Business logic and Supabase operations

**Rationale:** Single source of truth for detail UI, easy to maintain, minimal wrapper overhead.

## Architecture

### Component Structure

```
AutomationDetailView (reusable core)
├── Header Section
│   ├── Thumbnail
│   ├── Product Name
│   ├── Retailer Badge
│   └── Status Indicator
├── Type Badge
├── Configuration Section (type-specific)
│   ├── PriceWatchConfig (for price_watch)
│   ├── RestockConfig (for restock)
│   └── FlightStatusConfig (for flight_status)
├── Screenshot Preview Card
├── Status Section
│   ├── Last Checked
│   ├── Triggered Info
│   └── Monitoring Status
└── Action Buttons
    ├── Delete (destructive)
    └── Save Changes (primary)

AutomationDetailSheet (modal wrapper)
└── Wraps AutomationDetailView with sheet presentation

AutomationDetailViewModel
├── automation: Automation (published)
├── isLoading: Bool (published)
├── updateAutomation() -> async
├── deleteAutomation() -> async
└── toggleStatus() -> async
```

### Navigation Flow

**From AutomationsView:**
```
AutomationCard tap
  → NavigationLink
  → AutomationDetailView (pushed)
  → Edit configuration
  → Save → Update Supabase
  → Back to list (realtime updates)
```

**From DetailSheet:**
```
"Track Price Drop" tap
  → checkForDuplicate()
  → If duplicate: Show alert → "View Existing" or "Cancel"
  → If no duplicate: createAutomation()
  → Present AutomationDetailSheet (modal)
  → Configure settings
  → Save → Update Supabase
  → Dismiss sheet
```

## Data Flow

### Duplicate Detection

**Implementation:**
- Add method to `AutomationsViewModel`: `checkForDuplicate(type: String, screenshotId: UUID) -> Automation?`
- Returns existing automation if found, nil otherwise
- Check logic: Same type + same screenshotId + status not "completed"

**Alert UI:**
```swift
Alert(
  title: "Automation Already Exists",
  message: "You already have a [Type] automation for this item.",
  primaryButton: .default("View Existing") { /* navigate */ },
  secondaryButton: .cancel()
)
```

### Create Flow

1. User taps action in DetailSheet
2. Call `viewModel.checkForDuplicate(type, screenshotId)`
3. If duplicate found:
   - Show alert
   - "View Existing" → dismiss DetailSheet, navigate to automation detail
   - "Cancel" → stay in DetailSheet
4. If no duplicate:
   - Create automation with default config
   - Store new automation ID
   - Present AutomationDetailSheet with new automation
5. User configures and saves

### Update Flow

1. User navigates to AutomationDetailView
2. View loads automation data from ViewModel
3. User edits configuration fields (local @State)
4. User taps "Save"
5. ViewModel calls `updateAutomation()` → Supabase update
6. Realtime subscription in AutomationsViewModel picks up change
7. List updates automatically

### State Management

- **Source of truth:** AutomationsViewModel.automations array
- **Detail editing:** Local @State copies for form fields
- **Synchronization:** Realtime subscription ensures consistency
- **Optimistic updates:** Update local state immediately, rollback on error

## UI Design

### AutomationDetailView Layout

**Header Section:**
- 80x80 product thumbnail (rounded, with fallback gradient)
- Product name (bold, 22pt)
- Retailer badge (capsule, secondary color)
- Status dot + text (green for active, gray for paused)
- Toggle switch in nav bar (active/paused)

**Configuration Section (Glass Card):**
- Section title: "Configuration"
- Type-specific controls:

  **Price Watch:**
  ```
  Target Price
  ○ Any price drop (default)
  ○ Below $[text field]
  ○ Drop by [text field]%

  Check Frequency
  Picker: Hourly | Every 6h | Daily | Weekly

  Notifications
  Toggle: On/Off
  ```

  **Restock:**
  ```
  Check Frequency
  Picker: Every 6h | Daily | Weekly

  Notifications
  Toggle: On/Off
  ```

  **Flight Status:**
  ```
  Check Frequency
  Picker: Hourly | Every 6h | Daily
  ```

**Screenshot Preview (Glass Card):**
- Tappable thumbnail preview
- "View Original Screenshot" label
- Chevron right indicator

**Status Section (Glass Card):**
- Last checked: "[time] ago"
- Status: "Monitoring [frequency]" or "Triggered [time] ago"
- If triggered: Show trigger data (price drop amount, etc.)

**Action Buttons:**
- Delete button (red, destructive style)
- Save Changes button (primary accent, only enabled if changes made)

### Color Theme

Uses existing app tokens:
- Background: `AppColors.background`
- Cards: `AppColors.cardBackground` with glass effect
- Primary text: `AppColors.textPrimary`
- Secondary text: `AppColors.textSecondary`
- Accent: `AppColors.accentPrimary`
- Destructive: `AppColors.error` or `.red`

## Error Handling

### Duplicate Detection
- **Error:** Duplicate automation exists
- **Handling:** Show alert, offer "View Existing" or "Cancel"
- **UX:** Clear message explaining why duplicate isn't allowed

### Save Failures
- **Error:** Network failure, auth error, validation error
- **Handling:** Show toast or alert with error message
- **UX:** Keep user's edits, allow retry
- **Rollback:** Restore previous state if optimistic update fails

### Delete Failures
- **Error:** Network failure, permission error
- **Handling:** Show alert, don't remove from list
- **UX:** Allow retry

### Missing Data
- **Error:** Automation not found, screenshot not found
- **Handling:** Show placeholder or error state
- **UX:** Graceful degradation with helpful message

## Implementation Notes

### Files to Create
- `Reshot/Reshot/Features/Automations/AutomationDetailView.swift`
- `Reshot/Reshot/Features/Automations/AutomationDetailSheet.swift`
- `Reshot/Reshot/Features/Automations/AutomationDetailViewModel.swift`
- `Reshot/Reshot/Features/Automations/ConfigurationEditors/PriceWatchConfigView.swift`
- `Reshot/Reshot/Features/Automations/ConfigurationEditors/RestockConfigView.swift`
- `Reshot/Reshot/Features/Automations/ConfigurationEditors/FlightStatusConfigView.swift`

### Files to Modify
- `Reshot/Reshot/Features/Automations/AutomationsView.swift` - Add NavigationLink
- `Reshot/Reshot/Features/Automations/AutomationsViewModel.swift` - Add checkForDuplicate()
- `Reshot/Reshot/Features/Detail/DetailSheet.swift` - Add duplicate check and sheet presentation

### Supabase Schema
No schema changes required. Updates use existing `automations` table with `config` JSONB column.

### Testing Considerations
- Test duplicate detection with various scenarios
- Test configuration saves and updates
- Test navigation from both contexts (push and sheet)
- Test realtime sync after updates
- Test error states (network failures, missing data)

## Open Questions

None - design is approved and ready for implementation.

## Success Metrics

- Users can successfully view automation details
- Users can edit automation configuration and see changes reflected
- Duplicate automation attempts are prevented with clear feedback
- Navigation feels natural from both entry points
- No crashes or data loss during edit/save operations
