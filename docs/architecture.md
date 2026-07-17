# Shiftly Architecture

## Overview

Shiftly replaces a manually-maintained weekly shift spreadsheet with a real-time scheduling system for employers and employees. The core problem: when an employee can't work a shift, notification and reassignment happens manually and regularly breaks down. Shiftly makes shift changes atomic, visible to everyone instantly, and impossible to lose track of.

## Tech Stack

| Layer | Technology | Rationale |
|---|---|---|
| Frontend | Swift + SwiftUI | Native iOS, compiled performance, declarative UI, standard Apple tooling |
| Backend | Supabase (Postgres + Auth + Realtime + RLS) | Managed Postgres with built-in auth, realtime subscriptions, and row-level security — no separate backend server needed |
| Push Notifications | APNs via Supabase Edge Functions (TypeScript/Deno) | Fires on DB changes via webhooks; minimal attack surface |
| Local Cache | SwiftData | Modern Apple framework, native SwiftUI integration, simpler than Core Data |
| Languages | Swift (app), SQL (schema/RLS), TypeScript (Edge Functions) | Smallest reasonable surface area for a maintainable small-team app |

## Key Design Decisions (per stakeholder input)

### 1. Auto-approve Swaps

- **Default: OFF.** All swaps require employer approval.
- Configurable per-organization via `organizations.auto_approve_swaps` boolean.
- When enabled, a swap transitions from `pending` → `approved` automatically once both employees confirm, skipping the employer approval step.

### 2. Organization Onboarding

- **Primary: email domain matching.** Employees with matching email domains (e.g., `@acme.com`) are auto-associated with the organization.
- **Extensible design:** The `organizations` table has a `allowed_email_domain` column. Future employer-invite flow can bypass domain matching.

### 3. Timezone Strategy

| Context | Storage | Rule |
|---|---|---|
| Past events | UTC | Normalized for queries, comparisons, audit |
| Future events | Org-local time | Stored as the org's local time (with `organizations.timezone` as reference) |
| Shifts | `timestamptz` in DB | Always stored as UTC; the org's `timezone` column drives display conversion |

When a shift is created, the employer's local time input is converted to UTC using the org's configured timezone. Display always converts back to the viewer's preferred timezone (fallback: org timezone).

### 4. Shift Status Lifecycle

Explicit status column on `shifts` — never inferred from `swap_requests`.

```
scheduled → open → swap_pending → cancelled
                                      → completed (terminal)
```

- `scheduled`: Shift is created and optionally assigned to an employee.
- `open`: Shift is unassigned and available for anyone qualified.
- `swap_pending`: A swap request is active on this shift (prevents concurrent swaps).
- `cancelled`: Shift is removed from the schedule.
- `completed`: Shift has passed and was worked.

### 5. Local Cache (SwiftData)

- Current week's schedule is cached for offline tolerance.
- Sync/reconcile on reconnect: pull latest data from Supabase, diff with local cache, apply updates.
- Realtime subscriptions keep the cache fresh when online (no polling).

### 6. Availability Conflict Resolution

One-off unavailability beats recurring availability:

> If a one-off `unavailable` entry exists on a specific date, it overrides any recurring `available` entry for that day-of-week.

This is enforced at the application layer (Shiftly warns on scheduling), not via DB constraint.

### 7. Multi-Location Support

- Optional at org level; locations table has a foreign key to organizations.
- Employees associated with locations via a join table (`employee_locations`).
- Shifts reference a location (nullable for orgs without multiple sites).

### 8. Employee Visibility & Permissions

- Employees can see their own availability notes only.
- Employees can see other employees' availability *status* (available/unavailable) when relevant for swaps, but **not** the private note text.
- Employers see all availability details for their org.
- Employees cannot directly edit shifts; they request swaps.

### 9. Contact Information

Not exposed by default. All coordination happens through in-app notifications and the swap workflow. This prevents employees from needing each other's personal contact details.

### 10. Shift Editing Permissions

- **Employers/Managers:** Full CRUD on shifts, full visibility into all data for their org.
- **Employees:** Read-only on shifts (their own + open shifts). Only write actions are: submit availability, request swaps, accept swaps.

## Swap Workflow (Critical Path)

```
┌──────────┐     ┌──────────┐     ┌──────────┐     ┌──────────┐
│ Employee │     │ Employee │     │ Employer │     │  System  │
│    A     │     │    B     │     │          │     │          │
└────┬─────┘     └────┬─────┘     └────┬─────┘     └────┬─────┘
     │                 │                │                │
     │ Request swap    │                │                │
     │─────────────────│────────────────│───────────────>│
     │                 │                │  Shift → swap_pending
     │                 │                │  Notify B & employer
     │                 │                │<───────────────│
     │                 │ Accept swap    │                │
     │                 │────────────────│───────────────>│
     │                 │                │  status: accepted
     │                 │                │  Notify A & employer
     │                 │                │<───────────────│
     │                 │                │ Review/Approve │
     │                 │                │────────────────>│
     │                 │                │  Shift assigned to B
     │                 │                │  status: scheduled
     │                 │                │  Notify A, B, employer
     │                 │                │<───────────────│
     │  Notified ✓     │  Notified ✓   │  Notified ✓    │
```

If `auto_approve_swaps = true`: steps 2→4 are atomic (B accepting immediately reassigns the shift).

## Data Model

### Tables

| Table | Purpose | Key RLS Rule |
|---|---|---|
| `organizations` | Workplace/business entity | Public read for members |
| `profiles` | Extends Supabase auth.users with role & org membership | Employee: own row only; Employer: all org rows |
| `employee_locations` | Many-to-many employee↔location | Employee: own rows; Employer: all org rows |
| `locations` | Physical sites (optional) | Members of org can read |
| `shifts` | Individual shift instances | Employee: read own + open; Employer: full CRUD for org |
| `availability` | Recurring and one-off blocks | Employee: own rows; Employer: all org rows |
| `swap_requests` | Swap lifecycle tracking | Employee: own requests + open offers; Employer: all org |
| `devices` | APNs push tokens | Employee: own rows |
| `notifications` | Audit trail for all sent notifications | Employee: own; Employer: all org |

## SwiftUI MVVM Structure

```
View (SwiftUI) ──→ ViewModel (ObservableObject) ──→ Service (Supabase client)
                                                       │
                                                    SwiftData
                                                  (local cache)
```

- **Views** are passive — they render state and forward user actions to the ViewModel.
- **ViewModels** hold published state, call Services, manage local cache reads/writes.
- **Services** wrap the Supabase Swift client (auth, database, realtime) and handle raw API calls.

## Error Handling

- Network errors surface as user-readable toast messages (not crash or blank screen).
- Auth errors (expired session, wrong role) redirect to login.
- RLS violations return a generic "permission denied" — never expose policy internals.
- Optimistic UI updates for swap requests: show pending state immediately, reconcile on server response.

## Push Notification Architecture

```
DB Change (via Postgres trigger/ Supabase Webhook)
        │
        ▼
Supabase Edge Function (TypeScript/Deno)
        │
        ├── Query relevant user(s) + device tokens from DB
        ├── Format APNs payload
        └── Send via HTTP/2 to Apple Push Notification service
```

Three Edge Functions:
1. `on-shift-change` — shift assigned, unassigned, cancelled, completed
2. `on-swap-request` — new swap request created
3. `on-swap-response` — swap accepted, approved, denied, cancelled
