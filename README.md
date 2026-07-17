# Shiftly

Staff scheduling for iOS — replaces manual spreadsheets with real-time shift management, atomic swap workflows, and push notifications.

## Tech Stack

- **iOS App:** Swift + SwiftUI (native, no cross-platform runtime)
- **Backend:** Supabase (Postgres, Auth, Realtime, RLS)
- **Push Notifications:** APNs via Supabase Edge Functions (TypeScript/Deno)
- **Local Cache:** SwiftData

## Project Structure

```
Shiftly/
├── docs/
│   ├── architecture.md          # Design decisions and rationale
│   └── implementation.md        # Code-level implementation guide
├── supabase/
│   ├── migrations/              # SQL migration files (sequentially numbered)
│   │   ├── 000001_create_organizations.sql
│   │   ├── 000002_create_profiles.sql
│   │   ├── 000003_create_locations.sql
│   │   ├── 000004_create_shifts.sql
│   │   ├── 000005_create_availability.sql
│   │   ├── 000006_create_swap_requests.sql
│   │   ├── 000007_create_devices.sql
│   │   ├── 000008_create_notifications.sql
│   │   ├── 000009_create_indexes.sql
│   │   ├── 000010_rls_policies.sql
│   │   ├── 000011_seed_demo_data.sql
│   │   └── 000012_functions.sql
│   ├── seed.sql                 # Sample data for development
│   └── functions/               # Supabase Edge Functions
│       ├── _shared/
│       │   ├── supabase.ts      # Shared Supabase client
│       │   ├── apns.ts          # APNs push notification helper
│       │   └── notifications.ts # Notification logging helpers
│       ├── on-shift-change/
│       ├── on-swap-request/
│       └── on-swap-response/
├── Shiftly/                     # iOS app source code
│   ├── ShiftlyApp.swift
│   ├── Models/                  # Swift structs matching DB schema
│   ├── ViewModels/              # ObservableObject ViewModels
│   ├── Views/                   # SwiftUI screens
│   │   ├── Auth/
│   │   ├── Employee/
│   │   ├── Employer/
│   │   └── Common/
│   ├── Services/                # Supabase service wrappers
│   └── Utilities/               # Date helpers, constants, errors
└── README.md
```

## Local Setup

### 1. Supabase Project

1. Create a Supabase project at [supabase.com](https://supabase.com).
2. Run the migrations in order from `supabase/migrations/` using the Supabase SQL Editor or the CLI:

```bash
# Using Supabase CLI (recommended)
supabase link --project-ref <your-project-ref>
supabase db push
```

3. Configure Database Webhooks for Edge Functions:
   - `shifts` table: INSERT, UPDATE → `on-shift-change` function URL
   - `swap_requests` table: INSERT → `on-swap-request` function URL
   - `swap_requests` table: UPDATE → `on-swap-response` function URL

4. Set Edge Function secrets:
   - `APNS_KEY_ID` — APNs key ID (Apple Developer)
   - `APNS_TEAM_ID` — Apple Team ID
   - `APNS_AUTH_KEY` — APNs `.p8` private key contents
   - `APNS_TOPIC` — App bundle ID (e.g. `com.shiftly.app`)
   - `APNS_ENVIRONMENT` — `development` or `production`

### 2. Xcode Project

1. Open Xcode and create a new iOS App project named "ShiftlyApp".
2. Select SwiftUI lifecycle and choose your team.
3. Copy all files from the `Shiftly/` directory into the Xcode project.
4. Add the [supabase-swift](https://github.com/supabase/supabase-swift) dependency via Swift Package Manager:
   - `https://github.com/supabase/supabase-swift` (branch: main)
5. Add `SUPABASE_URL` and `SUPABASE_ANON_KEY` as environment variables via Product → Scheme → Edit Scheme → Arguments.
6. Enable Push Notifications capability in your target.
7. Build and run on a physical device (push notifications require a real device).

### 3. Test Data

After migrations are applied and auth is configured, create test users via the Supabase Auth dashboard. The `handle_new_user` trigger will auto-create profiles. Use `supabase/seed.sql` as a reference for inserting test shift data.

## Database Migrations

All schema changes go in `supabase/migrations/` with sequential naming:

```
000001_create_organizations.sql
000002_create_profiles.sql
...
```

Each migration should be reversible in theory, but pragmatically we use forward-only migrations with `IF NOT EXISTS` guards. To roll back, create a new migration.

## Edge Functions

Three functions handle push notifications via APNs. Each is triggered by a Supabase Database Webhook:

| Function | Trigger | Fires When |
|---|---|---|
| `on-shift-change` | `shifts` INSERT, UPDATE | Shift assigned, unassigned, cancelled, or completed |
| `on-swap-request` | `swap_requests` INSERT | New swap request created |
| `on-swap-response` | `swap_requests` UPDATE | Swap accepted, approved, denied, or cancelled |

Deploy with the Supabase CLI:

```bash
supabase functions deploy on-shift-change
supabase functions deploy on-swap-request
supabase functions deploy on-swap-response
```
