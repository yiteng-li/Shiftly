# Shiftly

Staff scheduling for iOS — replaces manual spreadsheets with real-time shift management, swap workflows, and push notifications.

---

## Table of Contents

- [Project Overview](#project-overview)
- [Quick Start](#quick-start)
- [Architecture Overview](#architecture-overview)
- [Implementation Deep Dive](#implementation-deep-dive)
- [Code Structure Guide](#code-structure-guide)
- [Glossary](#glossary)
- [FAQ / Troubleshooting](#faq--troubleshooting)

---

## Project Overview

### What problem does it solve?

Small businesses manage shift scheduling with spreadsheets. When an employee can't work a shift, the process of finding a replacement, notifying everyone, and updating the schedule is manual and error-prone. Shifts get double-booked, notifications are missed, and managers waste time tracking changes.

Shiftly replaces this with a mobile app where:
- **Employees** see their schedule, set availability, and request swaps with coworkers
- **Employers** build the weekly schedule, approve or deny swaps, and see everything in real time
- All changes are visible instantly — no more outdated spreadsheets floating around

### How does it work in one paragraph?

The app has two faces: one for employees and one for employers. When you open Shiftly, it checks if you're logged in. If not, you see a sign-in screen. Once authenticated, the app looks at your **role** (employee or employer) and shows you the appropriate set of screens. All data — shifts, availability, swap requests, notifications — is stored in a cloud database (Supabase). Every action, from creating a shift to requesting a swap, goes through a middle layer (ViewModel) that talks to the database and updates the screen automatically.

### Who uses each part?

| Persona | What they can do |
|---|---|
| **Employee** | View their shifts, set recurring or one-off availability, request swaps, accept swap offers |
| **Employer** | Create and manage shifts for the whole team, approve/deny swap requests, view employee availability |

---

## Quick Start

### Prerequisites

Before starting, you need:

- **macOS** with **Xcode 16+** installed
- A **Supabase account** (free tier works) at [supabase.com](https://supabase.com)
- (Optional) **Homebrew** to install the Supabase CLI

### Step 1: Set up the Xcode project

The source code is in the `Shiftly/` folder. There is no `.xcodeproj` committed to the repo, so you need to create one:

1. Open Xcode → **File → New → Project** → **iOS App** → name it `ShiftlyApp`, SwiftUI lifecycle, save it inside the cloned repo folder
2. Add the Supabase Swift package: **File → Add Package Dependencies...** → paste `https://github.com/supabase/supabase-swift` → select the **Supabase** product
3. Add the source files: In Xcode, right-click the `ShiftlyApp` group → **Add Files to "ShiftlyApp"...** → navigate to the repo's `Shiftly/` folder → select `ShiftlyApp.swift` and the `Models/`, `Services/`, `Utilities/`, `ViewModels/`, `Views/`, `Resources/` folders → **uncheck** "Copy items if needed" → **Add**
4. Delete the auto-generated `ShiftlyAppApp.swift` and `ContentView.swift` if they exist

### Step 2: Create a Supabase project

The app needs a cloud backend to work. Create one at [supabase.com](https://supabase.com):

1. Click **New Project**, give it a name, set a database password, choose a region
2. Wait for the database to provision (1-2 minutes)

### Step 3: Apply the database schema

The SQL migrations in `supabase/migrations/` define all the tables, security rules, and helper functions. Apply them:

```bash
# Install the Supabase CLI if you haven't already
brew install supabase/tap/supabase

# Link to your project (find the ref in your Supabase project URL: https://[ref].supabase.co)
supabase link --project-ref YOUR_PROJECT_REF

# Apply all migrations
supabase db push
```

### Step 4: Set credentials in Xcode

The app reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from environment variables. Find these in your Supabase project dashboard under **Settings → API**.

In Xcode:
1. **Product → Scheme → Edit Scheme**
2. Select **Run** on the left → **Arguments** tab
3. Under **Environment Variables**, add:
   - `SUPABASE_URL` — your project URL (e.g., `https://abc123.supabase.co`)
   - `SUPABASE_ANON_KEY` — your anon/public key

### Step 5: Build and run

Select an iOS simulator (e.g., iPhone 16) from the toolbar, then click **Play** (▶) or press **Cmd+R**.

The app will launch to a sign-in screen. You'll need to create users in the Supabase Auth dashboard to log in.

---

## Architecture Overview

### The big picture

Shiftly uses a standard **MVVM** (Model-View-ViewModel) pattern, which separates the app into three layers:

```
┌──────────────────────────────────────────────────────────────────┐
│  VIEW LAYER (SwiftUI screens)                                    │
│  - Renders UI, sends user actions to ViewModel                   │
│  - Never talks to the database directly                          │
└──────────────────────────┬───────────────────────────────────────┘
                           │ calls methods
                           ▼
┌──────────────────────────────────────────────────────────────────┐
│  VIEWMODEL LAYER (ObservableObject classes)                      │
│  - Holds UI state (loading, error, data lists)                   │
│  - Calls services, updates published properties                  │
│  - Runs on the main thread (@MainActor)                          │
└──────────────────────────┬───────────────────────────────────────┘
                           │ calls methods
                           ▼
┌──────────────────────────────────────────────────────────────────┐
│  SERVICE LAYER (Actor singletons)                                │
│  - Wraps Supabase SDK calls (auth, database queries)             │
│  - Thread-safe (actors)                                          │
└──────────────────────────┬───────────────────────────────────────┘
                           │ network
                           ▼
┌──────────────────────────────────────────────────────────────────┐
│  SUPABASE CLOUD                                                  │
│  - PostgreSQL database                                           │
│  - Authentication                                                │
│  - Row-Level Security (RLS)                                      │
│  - Edge Functions for push notifications                         │
└──────────────────────────────────────────────────────────────────┘
```

### How data flows through the app

Here is the journey of a single user action, step by step:

```
1. User taps "Sign In" button in AuthView
2. AuthView calls await authViewModel.signIn(email: ..., password: ...)
3. AuthViewModel sets isLoading = true, calls authService.signIn(...)
4. AuthService gets the shared SupabaseClient
5. AuthService calls client.auth.signIn(email: ..., password: ...)
6. Supabase validates credentials, returns user session
7. AuthService fetches the Profile from the "profiles" table
8. AuthService returns the Profile to AuthViewModel
9. AuthViewModel sets profile = profile, isAuthenticated = true
10. AuthViewModel sets isLoading = false
11. SwiftUI detects @Published properties changed, re-renders
12. ShiftlyApp.swift switches from AuthView to EmployeeTabView or EmployerTabView
```

### Two apps in one

The most important design decision: **Shiftly is really two apps sharing the same codebase**. Which one you see depends on your `profile.role`:

```
ShiftlyApp.swift
├── AuthView()                    ← if not authenticated
│   └── Sign in / Sign up form
│
├── EmployeeTabView()             ← if role == "employee"
│   ├── My Shifts (calendar)
│   ├── Availability (clock badge)
│   ├── Swaps (arrows)
│   └── Profile (person)
│
└── EmployerTabView()             ← if role == "employer"
    ├── Schedule (table cells)
    ├── New Shift (plus)
    ├── Approvals (question badge)
    └── Profile (person)
        └── Create Organization
```

### The swap workflow (the most important feature)

The swap system is the core of Shiftly. Here is how a shift change flows through the system:

```
Employee A wants to give up a shift:

┌────────────┐     ┌────────────┐     ┌────────────┐
│ Employee A │     │ Employee B │     │  Employer  │
└─────┬──────┘     └─────┬──────┘     └─────┬──────┘
      │                  │                   │
      │ 1. Request swap  │                   │
      │──────────────────│──────────────────>│
      │                  │  Shift set to      │
      │                  │  "swap_pending"    │
      │                  │                   │
      │                  │ 2. Accept swap    │
      │                  │──────────────────>│
      │                  │  Status: accepted │
      │                  │                   │
      │                  │ 3. Approve swap  │
      │                  │  (if auto-approve │
      │                  │   is OFF)         │
      │                  │──────────────────>│
      │                  │  Shift reassigned │
      │                  │  to Employee B    │
```

Key detail: steps 1, 2, and 3 each run inside a **Postgres RPC function** (a stored procedure in the database). This ensures that creating a swap request AND updating the shift status happen atomically — if one fails, both fail. No inconsistent data.

---

## Implementation Deep Dive

### Models (`Models/` — 8 files)

Models are Swift structs that mirror the database tables. Each one:
- Conforms to `Codable` (can be converted to/from JSON) and `Identifiable` (works with SwiftUI lists)
- Uses `CodingKeys` to map Swift's `camelCase` naming to the database's `snake_case` (e.g., `employeeId` → `employee_id`)
- Stores dates as ISO8601 strings (not `Date` objects) for consistent serialization

The eight models are: `Profile`, `Shift`, `SwapRequest`, `Availability`, `Organization`, `Location`, `NotificationItem`, `Device`.

### Services (`Services/` — 7 files)

Services are the only part of the app that talks to Supabase. They follow a strict pattern:

```swift
actor SomeService {
    static let shared = SomeService()

    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }

    private init() {}
}
```

**Why actors?** Swift `actor` types ensure thread safety. Multiple parts of the app can call service methods at the same time without corrupting data.

**Why the computed `client` property?** The Supabase client needs to be created asynchronously. By fetching it lazily each time through `await SupabaseClient.shared`, services don't need complex initialization.

The seven services and what they handle:

| Service | What it does |
|---|---|
| **SupabaseClient** | Creates and shares the Supabase client (singleton) |
| **AuthService** | Sign in, sign up, sign out, session management |
| **ShiftService** | Create, read, update, delete shifts |
| **SwapService** | The swap workflow (uses Postgres RPC for complex operations) |
| **AvailabilityService** | Employee availability (recurring and one-off) |
| **NotificationService** | Push notification registration, device tokens, notification history |
| **LocationService** | Location reference data (for multi-site organizations) |

### ViewModels (`ViewModels/` — 5 files)

ViewModels sit between the Views and Services. They hold the UI state and call service methods:

```swift
@MainActor
class SomeViewModel: ObservableObject {
    @Published var data: [SomeModel] = []
    @Published var isLoading = false
    @Published var error: String?

    private let service = SomeService.shared

    func doSomething() async {
        isLoading = true
        error = nil
        defer { isLoading = false }   // ← Always resets, even on errors

        do {
            data = try await service.someQuery()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
```

Key patterns:
- **`@MainActor`** — ensures UI updates happen on the main thread
- **`@Published`** — SwiftUI watches these properties and re-renders when they change
- **`defer { isLoading = false }`** — guarantees the loading spinner turns off even if an error occurs

### Views (`Views/` — 14 files)

Every screen is a SwiftUI view. The views never call Supabase directly — they only call ViewModels. The file count per role:

| Folder | Files | What's there |
|---|---|---|
| `Auth/` | 1 | Sign in / Sign up form |
| `Common/` | 3 | Reusable shift row, loading spinner, error display |
| `Employee/` | 5 | My Shifts, Availability, Availability Editor, Swap List |
| `Employer/` | 5 | Weekly Grid, Shift Builder, Swap Approval, Employee Availability |

### Constants — how Supabase credentials are loaded

The app needs two pieces of information to connect to Supabase: the project URL and an anon (public) key. These are loaded by priority:

1. **Environment variables** (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) — for development (set in Xcode scheme)
2. **Info.plist entries** — for production builds

If neither is set, the values are empty strings, and the app will fail to connect.

### Utilities — helpers that don't fit elsewhere

| File | What it provides |
|---|---|
| `DateHelpers.swift` | Week start/end calculation, shift time formatting |
| `Errors.swift` | A single `AppError` enum used by all services |
| `Constants.swift` | Supabase credentials (URL + anon key) |

---

## Code Structure Guide

```
Shiftly/
├── ShiftlyApp.swift          ← App entry point (@main). Routes between Auth/Employee/Employer
│
├── Models/                   ← Data structs matching database tables
│   ├── Profile.swift
│   ├── Shift.swift
│   ├── SwapRequest.swift
│   ├── Availability.swift
│   ├── Organization.swift
│   ├── Location.swift
│   ├── NotificationItem.swift
│   └── Device.swift
│
├── Services/                 ← Database communication layer
│   ├── SupabaseClient.swift       ← Client singleton
│   ├── AuthService.swift          ← Authentication
│   ├── ShiftService.swift         ← Shift CRUD
│   ├── SwapService.swift          ← Swap workflow (uses Postgres RPC)
│   ├── AvailabilityService.swift  ← Availability CRUD
│   ├── NotificationService.swift  ← Push tokens & in-app notifications
│   └── LocationService.swift      ← Location CRUD
│
├── ViewModels/               ← State management
│   ├── AuthViewModel.swift             ← Global auth state (shared app-wide)
│   ├── ShiftViewModel.swift            ← Shift display + management
│   ├── SwapViewModel.swift             ← Swap lifecycle
│   ├── AvailabilityViewModel.swift     ← Availability management
│   └── EmployerDashboardViewModel.swift ← Employer hub state
│
├── Views/                    ← SwiftUI screens
│   ├── Auth/
│   │   └── AuthView.swift
│   ├── Common/
│   │   ├── ShiftRow.swift
│   │   ├── LoadingView.swift
│   │   └── ErrorView.swift
│   ├── Employee/
│   │   ├── EmployeeTabView.swift
│   │   ├── MyShiftsView.swift
│   │   ├── AvailabilityView.swift
│   │   ├── AvailabilityEditorView.swift
│   │   └── SwapListView.swift
│   └── Employer/
│       ├── EmployerTabView.swift
│       ├── WeeklyGridView.swift
│       ├── ShiftBuilderView.swift
│       ├── SwapApprovalView.swift
│       └── EmployeeAvailabilityView.swift
│
└── Utilities/
    ├── Constants.swift       ← Supabase URL + anon key
    ├── Errors.swift          ← AppError enum
    └── DateHelpers.swift     ← Week/date calculations
```

### The Supabase backend (outside the app)

```
supabase/
├── migrations/               ← SQL files (numbered 000001-000012) that define the database schema
│   ├── 000001_create_organizations.sql
│   ├── 000002_create_profiles.sql
│   ├── ...
│   └── 000012_functions.sql      ← Postgres functions (RPCs) for atomic swap operations
├── seed.sql                  ← Sample data for testing
└── functions/                ← Edge Functions for push notifications (TypeScript)
    ├── _shared/              ← Shared helpers (Supabase client, APNs, notification logging)
    ├── on-shift-change/      ← Fires when a shift is created or updated
    ├── on-swap-request/      ← Fires when a swap is requested
    └── on-swap-response/     ← Fires when a swap is accepted/approved/denied/cancelled
```

---

## Glossary

### Supabase
**Simple definition:** A cloud platform that replaces a traditional backend server. It provides a PostgreSQL database, user authentication, and file storage out of the box.

**In this project:** Supabase is the entire backend. There is no separate server or API to maintain. The iOS app talks directly to Supabase using their Swift SDK. All data (shifts, users, swap requests) lives in Supabase's PostgreSQL database.

### MVVM (Model-View-ViewModel)
**Simple definition:** A way to organize code into three layers: data (Model), screen logic (ViewModel), and UI (View).

**In this project:** Models are Swift structs (`Shift`, `Profile`, etc.), Views are SwiftUI screens, and ViewModels are `@MainActor` classes that connect the two. The ViewModel holds the state the screen needs and calls services to fetch or save data.

### Actor (Swift)
**Simple definition:** A Swift language feature that protects shared data from being accessed by multiple threads at the same time.

**In this project:** All 7 services are actors. This means you can safely call `shiftService.fetchShifts()` and `shiftService.createShift()` at the same time without data corruption.

### Postgres RPC (Remote Procedure Call)
**Simple definition:** A function stored in the PostgreSQL database that can be called remotely, like an API endpoint. It runs inside the database itself.

**In this project:** The swap workflow uses three RPCs: `request_swap`, `accept_swap`, `approve_swap`. Each RPC updates multiple database tables atomically — either all changes succeed, or none do. This prevents creating a swap request without updating the shift's status, which could lead to double-bookings.

### Row-Level Security (RLS)
**Simple definition:** A database feature where each row knows who can see or edit it. Like setting permissions on individual files instead of whole folders.

**In this project:** RLS policies ensure an employee can only see their own shifts and availability, while an employer can see everything in their organization. These rules are defined in SQL migration `000010_rls_policies.sql` and enforced by Supabase.

### SwiftData
**Simple definition:** Apple's framework for storing data on the device (like a local database). Replaces Core Data with a simpler, Swift-native API.

**In this project:** Used for offline caching. The current week's schedule is stored locally so the app works without internet. When connectivity returns, it syncs with Supabase.

### APNs (Apple Push Notification service)
**Simple definition:** Apple's system for sending notifications to iOS devices. When a notification is sent, it appears as a banner, sound, or badge on the user's phone.

**In this project:** When a shift changes or a swap is requested, a Supabase Edge Function sends an APNs notification to the relevant employees. This requires an Apple Developer account and push notification certificate.

### Edge Function
**Simple definition:** Serverless code that runs in response to events. Like a tiny server that only exists when needed.

**In this project:** Three Edge Functions (`on-shift-change`, `on-swap-request`, `on-swap-response`) watch the database for changes and send push notifications when something happens. They are written in TypeScript and run on Supabase's infrastructure.

### `@Published`
**Simple definition:** A Swift property wrapper that tells SwiftUI to refresh the screen when the property changes.

**In this project:** Every ViewModel marks its data properties with `@Published`. When a service returns new data, the ViewModel updates the published property, and SwiftUI automatically re-renders the relevant parts of the screen.

### `Codable`
**Simple definition:** A Swift protocol that allows a type to be converted to and from JSON (or other data formats).

**In this project:** All 8 model types conform to `Codable`. This lets them be sent to Supabase as JSON and received back as Swift objects. The `CodingKeys` enum handles the conversion between Swift's `camelCase` (e.g., `employeeId`) and the database's `snake_case` (e.g., `employee_id`).

---

## FAQ / Troubleshooting

### "The app builds but shows 'server with the specified hostname could not be found'"

You haven't set the Supabase credentials. The app is trying to connect to an empty URL. Set `SUPABASE_URL` and `SUPABASE_ANON_KEY` as environment variables in your Xcode scheme (see [Quick Start Step 4](#step-4-set-credentials-in-xcode)).

### "I created a user in Supabase Auth but can't log in"

The profile might not have been created. The migrations include a database trigger `handle_new_user` that should auto-create a profile row when a user signs up. Check your `profiles` table in the Supabase dashboard. If it's empty, the trigger may not have run — try running the migration `000012_functions.sql` again.

### "Why do I need a physical device to test push notifications?"

Apple's push notification service requires a real device. The iOS simulator cannot receive push notifications. For testing UI features (creating shifts, requesting swaps), the simulator works fine.

### "How do employers and employees get linked to the same organization?"

Through email domain matching. When an employer creates an organization, they set an `allowed_email_domain` (e.g., `acme.com`). Any user signing up with an email at that domain is automatically associated with that organization.

### "What happens if I create a shift but don't assign anyone?"

The shift is created with `status = "scheduled"` but `assignedTo = nil`. Employees can see it as an "open" shift and employees can request it.

### "The app crashed — where should I look?"

- Check that `SUPABASE_URL` and `SUPABASE_ANON_KEY` are set
- Check the Xcode console for error messages
- ViewModels log errors from services — if you see "permission denied", it's likely an RLS policy issue
- For SwiftUI crashes, look for force-unwraps (`!`) in the code

### "I want to contribute — where do I start?"

Read `docs/architecture.md` for a deep dive into the codebase. The known issues section lists bugs that need fixing:

1. The employee picker in `ShiftBuilderView` is empty (needs `employees` array to be populated)
2. `AuthViewModel.createOrganization()` tries to re-authenticate with an empty password
3. The conflict check in `ShiftBuilderView` is a placeholder that always returns false
4. "Choose a coworker" swap option is a TODO placeholder

---

## Edge Functions & Push Notifications

Three Supabase Edge Functions handle push notifications. Each is triggered by a Database Webhook in Supabase:

| Function | Trigger | When it fires |
|---|---|---|
| `on-shift-change` | `shifts` INSERT or UPDATE | A shift is assigned, unassigned, cancelled, or completed |
| `on-swap-request` | `swap_requests` INSERT | A new swap request is created |
| `on-swap-response` | `swap_requests` UPDATE | A swap is accepted, approved, denied, or cancelled |

Deploy them with the Supabase CLI:

```bash
supabase functions deploy on-shift-change
supabase functions deploy on-swap-request
supabase functions deploy on-swap-response
```

---

## Key Design Decisions

### Why Supabase instead of a custom backend?

No server code to write or maintain. Supabase provides auth, database, and realtime subscriptions out of the box. The RLS policies in the database replace manual permission checks.

### Why MVVM instead of MVC or TCA?

MVVM is the standard pattern Apple recommends for SwiftUI. It keeps views simple (pure UI) and testable (ViewModels can be unit-tested without the UI).

### Why actors for services?

Swift actors prevent data races when multiple parts of the app use the database simultaneously. Without actors, two ViewModels accessing the same service could corrupt shared state.

### Why Postgres RPC for the swap workflow?

The swap workflow updates multiple tables (swap_requests + shifts) in a single operation. Using RPC ensures these updates are **atomic** — if the shift update fails, the swap request creation is rolled back. This prevents orphaned swap requests and double-booked shifts.

---

## Known Issues

1. **Employee picker is empty** — `EmployerDashboardViewModel.employees` is declared but never populated. The shift assignment picker in `ShiftBuilderView` shows nothing.
2. **Org creation breaks auth** — `AuthViewModel.createOrganization()` tries to refresh the profile by signing in with an empty password, which fails.
3. **Incorrect date grouping on parse failure** — `buildWeeklyIndex()` defaults to `Date()` if a shift's date string can't be parsed.
4. **Time format assumption** — `formatShiftTime()` expects `HH:mm` format and will break on full ISO8601 strings.
5. **Placeholder conflict warning** — The availability conflict check in `ShiftBuilderView` always returns false.
6. **Coworker picker is a TODO** — The "Choose a coworker" button in the swap sheet does nothing.

---

*For a deeper dive, see [docs/architecture.md](docs/architecture.md).*
