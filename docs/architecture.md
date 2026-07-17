# Shiftly — Architecture & Implementation Guide

## Overview

Shiftly replaces a manually-maintained weekly shift spreadsheet with a real-time scheduling system for employers and employees. The core problem: when an employee can't work a shift, notification and reassignment happens manually and regularly breaks down. Shiftly makes shift changes atomic, visible to everyone instantly, and impossible to lose track of.

The app has **38 Swift files** organized in a standard MVVM (Model-View-ViewModel) pattern. It uses SwiftUI for the UI and Supabase for the entire backend (auth, database, realtime, push notifications).

---

## Tech Stack

| Layer | Technology | Rationale |
|---|---|---|
| Frontend | Swift + SwiftUI | Native iOS, compiled performance, declarative UI |
| Backend | Supabase (Postgres + Auth + Realtime + RLS) | Managed Postgres with built-in auth, realtime subscriptions, and row-level security — no separate backend server needed |
| Push Notifications | APNs via Supabase Edge Functions (TypeScript/Deno) | Fires on DB changes via webhooks; minimal attack surface |
| Local Cache | SwiftData | Modern Apple framework, native SwiftUI integration |
| Languages | Swift (app), SQL (schema/RLS), TypeScript (Edge Functions) | Smallest reasonable surface area |

---

## Code Structure — 38 files across 5 layers

```
Shiftly/
├── ShiftlyApp.swift          # @main entry point, role-based routing
├── Models/    (8 files)      # Codable structs matching DB tables
├── ViewModels/ (5 files)     # @MainActor ObservableObject classes
├── Views/     (14 files)     # SwiftUI screens
│   ├── Auth/       (1 file)
│   ├── Common/     (3 files)
│   ├── Employee/   (5 files)
│   └── Employer/   (5 files)
├── Services/  (7 files)      # Actor-based Supabase wrappers
└── Utilities/ (3 files)      # Constants, Errors, DateHelpers
```

---

## App Entry Point — `ShiftlyApp.swift`

The `@main` struct creates a single `AuthViewModel` (`@StateObject`) that lives for the entire app session. The `WindowGroup` conditionally renders based on authentication and role:

```
ShiftlyApp.swift
├── AuthView()               ← if !isAuthenticated
├── EmployeeTabView()        ← if role == .employee
└── EmployerTabView()        ← if role == .employer
```

The `authViewModel` is passed as an `.environmentObject()` to the entire view hierarchy, making it accessible from any screen.

---

## Models (8 files)

All models follow the same pattern:
- `Codable` + `Identifiable` structs
- Snake_case JSON keys mapped via `CodingKeys` enum
- All properties use `let` (immutable)
- All date/time fields are stored as ISO8601 strings (not `Date` objects)
- Enums for status/role fields (`UserRole`, `ShiftStatus`, `SwapRequestStatus`, `AvailabilityType`, `NotificationType`)

### Key Models

| Model | Table | Key fields | Purpose |
|---|---|---|---|
| `Profile` | `profiles` | `id`, `organizationId?`, `role: UserRole`, `fullName`, `email` | Extends Supabase auth.users with role & org membership |
| `Shift` | `shifts` | `title`, `date`, `startTime`, `endTime`, `assignedTo?`, `status: ShiftStatus` | Individual work shift |
| `SwapRequest` | `swap_requests` | `shiftId`, `requestingEmployeeId`, `targetEmployeeId?`, `status: SwapRequestStatus` | Swap lifecycle |
| `Availability` | `availability` | `dayOfWeek?`, `specificDate?`, `isRecurring`, `type`, `note?` | Employee availability |
| `Organization` | `organizations` | `name`, `allowedEmailDomain?`, `autoApproveSwaps`, `timezone` | Workplace entity |
| `Location` | `locations` | `organizationId`, `name`, `address?` | Physical sites (optional) |
| `NotificationItem` | `notifications` | `userId`, `title`, `body`, `type`, `isRead` | Notification audit trail |
| `Device` | `devices` | `userId`, `pushToken`, `platform` | Push notification tokens |

### Important Model Details

**Availability** can be either:
- **Recurring** (weekly): uses `dayOfWeek` (0=Sunday, 1=Monday...6=Saturday, matching Cocoa's `Calendar` convention)
- **One-off** (specific date): uses `specificDate`
- `dayOfWeek` and `specificDate` are mutually exclusive based on `isRecurring`. One-off unavailability overrides recurring availability at the app level.

**Shift status lifecycle** (explicit status column, never inferred from `swap_requests`):
```
scheduled → open → swap_pending → cancelled
                                   → completed (terminal)
```

---

## Services (7 files) — Actor-based Supabase wrappers

Every service follows the same **actor singleton** pattern:

```swift
actor SomeService {
    static let shared = SomeService()
    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }
    private init() {}
}
```

**Why actors:** All service methods are `async` and can be called from `@MainActor` ViewModels safely. The actor ensures thread-safe access to the shared Supabase client.

**Why computed `client` property:** Rather than storing the client directly (which requires `await`), each service lazily resolves `SupabaseClient.shared` on every call. This is lightweight since `SupabaseClientManager` returns a cached reference.

### SupabaseClient.swift — Client singleton

```swift
actor SupabaseClientManager {
    static let shared = SupabaseClientManager()
    private let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: URL(string: Constants.supabaseUrl)!,
            supabaseKey: Constants.supabaseAnonKey
        )
    }

    func getClient() -> SupabaseClient { client }
}

extension SupabaseClient {
    static var shared: SupabaseClient {
        get async { await SupabaseClientManager.shared.getClient() }
    }
}
```

Credentials come from `Constants.swift`, which reads from:
1. Environment variables (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) — for development/testing
2. Info.plist entries — for production builds

### AuthService.swift

| Method | Supabase Operation | Purpose |
|---|---|---|
| `signIn(email:password:)` | `auth.signIn()` → query `profiles` | Authenticate and fetch profile |
| `signUp(email:password:fullName:)` | `auth.signUp(data:)` → query `profiles` | Create account with full_name metadata |
| `signOut()` | `auth.signOut()` | End session |
| `getCurrentSession()` | Check `auth.session` → query `profiles` | Auto-login on app launch |
| `createOrganization(...)` | Insert into `organizations` | Create workplace entity |

**Auth flow:** After sign-up, the app expects a database trigger (in the migrations) to auto-create a row in `profiles` when a user is created in `auth.users`. The profile includes the `role` field which drives the entire navigation routing.

### ShiftService.swift — Shift CRUD

All standard CRUD using Supabase's fluent query builder:
```swift
try await client
    .from("shifts")
    .select()
    .eq("assigned_to", value: employeeId)
    .order("date", ascending: true)
    .execute()
    .value
```

`createShift` builds a `[String: AnyJSON]` dictionary for the insert body. `AnyJSON` is the Supabase SDK's JSON enum type.

### SwapService.swift — Swap Workflow

| Method | Approach | Why |
|---|---|---|
| `requestSwap()` | Postgres RPC (`rpc("request_swap")`) | Atomic: create swap request + update shift status |
| `acceptSwap()` | Postgres RPC (`rpc("accept_swap")`) | Atomic: accept + possibly auto-approve |
| `approveSwap()` | Postgres RPC (`rpc("approve_swap")`) | Atomic: approve + reassign shift |
| `denySwap()` / `cancelSwap()` | Direct table update | Single row update, no atomicity needed |

**Key pattern:** Complex multi-table operations use **Postgres RPC functions** for atomicity. Simple single-row updates use direct table operations.

### AvailabilityService.swift — Availability CRUD

`fetchEmployeeAvailabilityForDateRange` uses a two-query approach: first fetches all employee IDs in the org, then uses `.in("employee_id", values:)`. Notable usage of `async let` for parallel fetching of recurring and one-off availability.

### NotificationService.swift — Push & In-app Notifications

Handles push notification registration via `UNUserNotificationCenter`, device token management, and in-app notification history. Also marks notifications as read.

### LocationService.swift — Location CRUD

Simple service for location reference data (fetch by org, create).

---

## ViewModels (5 files) — State Management

All ViewModels follow the same `@MainActor` pattern:

```swift
@MainActor
class SomeViewModel: ObservableObject {
    @Published var data: [Model] = []
    @Published var isLoading = false
    @Published var error: String?

    private let service = SomeService.shared

    func someAction() async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            data = try await service.someQuery()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
```

**Patterns:**
- `defer { isLoading = false }` guarantees loading state cleanup even on errors
- `async let` for parallel fetches (e.g., `AvailabilityViewModel.loadAvailability` fires two requests simultaneously)

### AuthViewModel.swift — Global Auth State

- `isAuthenticated: Bool` — drives root view switch in `ShiftlyApp.swift`
- `profile: Profile?` — current user
- Created as `@StateObject` in `ShiftlyApp.swift`, injected as `.environmentObject()` — the only globally shared ViewModel

**Known issue:** `createOrganization()` attempts to refresh the profile by re-signing in with an empty password, which will fail. A proper implementation would fetch the updated profile directly using the current session.

### ShiftViewModel.swift — Shift Display & Management

- `shifts: [Shift]` — flat list
- `weeklyShifts: [Date: [Shift]]` — grouped by date for grid display
- `buildWeeklyIndex()` parses each shift's `date` string via `ISO8601DateFormatter` (withFullDate format)

**Known issue:** If date parsing fails, defaults to `Date()` (today), which causes incorrect grouping.

### SwapViewModel.swift — Swap Lifecycle

After accepting a swap, the ViewModel creates a local `SwapRequest` with the `.accepted` status (pessimistic local update — assumes server success). The swap request is inserted at index 0 for immediate UI feedback.

### AvailabilityViewModel.swift — Availability Management

Manages two separate arrays: `recurringAvailability` and `oneOffAvailability`. `loadAvailability` uses `async let` for parallel fetching. `addAvailability` handles both recurring and one-off entries.

### EmployerDashboardViewModel.swift — Employer Hub

- Manages shifts, employees, locations, and pending swaps
- `loadDashboard` uses `async let` for three parallel fetches (shifts, swaps, locations)

**Known issue:** The `employees` array is `@Published` but **never populated**. The employee picker in `ShiftBuilderView` will always be empty.

---

## Views (14 files) — SwiftUI Screens

### Navigation Structure

```
ShiftlyApp.swift
├── AuthView                            ← Not authenticated
│   └── Sign In / Sign Up form
│
├── EmployeeTabView                     ← role == .employee
│   ├── Tab: MyShiftsView (calendar)
│   │   └── Sheet: SwapRequestView
│   ├── Tab: AvailabilityView (clock.badge.checkmark)
│   │   └── Sheet: AvailabilityEditorView
│   ├── Tab: SwapListView (arrow.left.arrow.right)
│   └── Tab: ProfileView (person.circle)
│
└── EmployerTabView                     ← role == .employer
    ├── Tab: WeeklyGridView (tablecells)
    ├── Tab: ShiftBuilderView (plus.circle)
    ├── Tab: SwapApprovalView (checkmark.circle.badge.questionmark)
    └── Tab: EmployerProfileView (person.circle)
        └── NavigationLink: OrganizationSetupView
```

### Employee Views

**MyShiftsView** — Week picker + daily shift list + tap-to-swap-sheet. Uses `LazyVStack` with sections for each day. Empty days show "No shifts".

**AvailabilityView** — Two sections: recurring and one-off. Swipe-to-delete. Contains a `Collection` safe-subscript extension for weekday symbol access.

**AvailabilityEditorView** — Form with type picker (available/unavailable), schedule picker (weekly/one-time), time pickers, and optional note.

**SwapListView** — Shows swap requests with status badges. Action buttons for accepting (if target) or cancelling (if requester).

### Employer Views

**WeeklyGridView** — Similar to MyShiftsView but with day headers row, shift status icons, and today highlight.

**ShiftBuilderView** — Form for creating shifts: title, date, time, location picker, employee picker. Includes a placeholder conflict warning (always hidden).

**SwapApprovalView** — Approval queue with Approve/Deny buttons. Empty state shown when no pending swaps.

**EmployeeAvailabilityView** — Employer views an employee's availability. Weekly + one-off sections.

### Common Views

**ShiftRow** — Reusable shift display: title, time range, employee name, status badge (colored capsule).

**LoadingView** — Centered `ProgressView()`.

**ErrorView** — Warning icon + error message + optional retry button.

---

## Data Flow — Complete Action Flow

```
User taps button in View
  → View calls await viewModel.someMethod()
    → ViewModel sets isLoading = true, error = nil
      → ViewModel calls await service.someMethod()
        → Service gets SupabaseClient via await SupabaseClient.shared
          → Service builds query (.select/.insert/.update/.delete/.rpc)
          → Service decodes response into Codable model
          → Returns model to ViewModel
      → ViewModel updates @Published properties
    → ViewModel sets isLoading = false
  → SwiftUI re-renders with new state
```

### Example: Employee signs in

1. `AuthView` → user taps "Sign In" → calls `await authViewModel.signIn(email:, password:)`
2. `AuthViewModel` sets `isLoading = true`, calls `authService.signIn()`
3. `AuthService` calls `client.auth.signIn()` — Supabase Auth authenticates
4. On success, fetches `Profile` from `profiles` table matching the user's ID
5. ViewModel sets `profile` and `isAuthenticated = true`
6. `ShiftlyApp.swift` detects auth change → switches from `AuthView` to `TabView` based on `profile.role`

### Example: Swap Workflow

1. **Employee A requests swap**: Taps shift in `MyShiftsView` → `SwapRequestView` sheet → "Offer to anyone"
2. `SwapService.requestSwap()` calls Postgres RPC — atomically creates swap request + sets shift to `swap_pending`
3. **Employee B accepts**: Taps "Accept Swap" in `SwapListView`
4. `SwapService.acceptSwap()` calls Postgres RPC — sets swap to `accepted`
5. **Employer approves**: Taps "Approve" in `SwapApprovalView`
6. `SwapService.approveSwap()` calls Postgres RPC — atomically: sets swap to `employer_approved`, reassigns shift, sets shift back to `scheduled`

---

## Key Architecture Decisions

### 1. Auto-approve Swaps

- **Default: OFF.** All swaps require employer approval.
- Configurable per-organization via `organizations.auto_approve_swaps` boolean.
- When enabled, B accepting the swap immediately reassigns the shift, skipping employer approval.

### 2. Organization Onboarding

- **Primary: email domain matching.** Employees with matching email domains are auto-associated with the organization.
- The `organizations` table has `allowed_email_domain` for this purpose.

### 3. Timezone Strategy

| Context | Storage | Rule |
|---|---|---|
| Past events | UTC | Normalized for queries and audit |
| Future events | Org-local time | Converted to UTC on storage, converted back on display |
| Shifts | `timestamptz` in DB | Always UTC; org's timezone drives display conversion |

### 4. Shift Status Lifecycle

Explicit status column — never inferred from `swap_requests`:
```
scheduled → open → swap_pending → cancelled → completed
```

### 5. Error Handling

- All services throw `AppError` (localized enum with auth, network, permission, validation, notFound, unexpected cases)
- ViewModels display `error.localizedDescription`
- Network errors show toast messages; auth errors redirect to login; RLS violations return generic "permission denied"

### 6. Push Notification Architecture

```
DB Change (via Postgres trigger / Supabase Webhook)
    → Supabase Edge Function (TypeScript/Deno)
        → Query user(s) + device tokens from DB
        → Format APNs payload
        → Send via HTTP/2 to Apple Push Notification service
```

Three Edge Functions:
1. `on-shift-change` — shift assigned, unassigned, cancelled, completed
2. `on-swap-request` — new swap request created
3. `on-swap-response` — swap accepted, approved, denied, cancelled

---

## Key Code Patterns

| Pattern | Location | Why |
|---|---|---|
| `@MainActor class` + `ObservableObject` | All ViewModels | SwiftUI requires UI updates on main thread |
| `actor` + singleton | All Services | Thread-safe shared access to Supabase client |
| `defer { isLoading = false }` | All async ViewModel methods | Guarantees cleanup even on errors |
| `async let` for parallel fetches | ViewModel loadData methods | Concurrent network requests |
| `.environmentObject()` | AuthViewModel | Shared auth state across view hierarchy |
| `.task {}` modifier | All data-loading views | Auto-cancels on disappear |
| `Codable` + snake_case `CodingKeys` | All models | Maps Swift camelCase to DB snake_case |
| Postgres RPC functions | SwapService | Atomic multi-table operations |
| `[String: AnyJSON]` dictionary bodies | Insert/update operations | Supabase SDK's JSON type for dynamic payloads |

---

## Known Issues & Room for Improvement

1. **`EmployerDashboardViewModel.employees` never populated** — The employee picker in `ShiftBuilderView` will be empty. Needs a call to fetch profiles by organization.

2. **`AuthViewModel.createOrganization()` tries to re-auth with empty password** — Will fail. Should fetch the updated profile directly instead of re-authenticating.

3. **`buildWeeklyIndex()` defaults to `Date()` on parse failure** — Shifts with unparseable dates get grouped under today. Should use a custom `yyyy-MM-dd` formatter.

4. **`formatShiftTime()` expects `HH:mm` format** — Will produce incorrect results if the backend returns full ISO8601 strings.

5. **`Availability.dayOfWeek` uses 0=Sunday** — Matches Cocoa convention but isn't explicitly documented in the code.

6. **`ShiftBuilderView`'s conflict check is a placeholder** — `employeeConflict` always returns false.

7. **"Choose a coworker" swap option is a TODO** — The button exists but does nothing.
