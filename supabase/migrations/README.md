# Database Schema

## Entity Relationship Summary

```
organizations (1) ──→ profiles (many)
organizations (1) ──→ locations (many)
organizations (1) ──→ shifts (many)

profiles (1) ──→ availability (many)
profiles (1) ──→ devices (many)
profiles (1) ──→ notifications (many)

profiles (1) ──→ shifts.assigned_to (nullable)
profiles (1) ──→ swap_requests.requesting_employee_id
profiles (1) ──→ swap_requests.target_employee_id (nullable)

shifts (1) ──→ swap_requests (many)
locations (1) ──→ shifts (nullable)

profiles (many) ── employee_locations ── locations (many)
```

## Tables

### `organizations`
The workplace/business entity. Controls auto-approve toggle and timezone.

### `profiles`
Extends Supabase `auth.users`. Contains role (employer/employee) and org membership. Auto-created via trigger on `auth.users` insert. Email domain matching auto-assigns employees to their org on signup.

### `locations`
Optional physical sites. An organization can have zero or more locations. Employees can be associated with locations via `employee_locations`.

### `employee_locations`
Many-to-many join between employees and locations.

### `shifts`
Individual shift instances with explicit status lifecycle: `scheduled → open → swap_pending → cancelled | completed`.

### `availability`
Recurring (day-of-week) or one-off (specific date) time blocks. Type is `available` or `unavailable`. One-off unavailable entries override recurring available entries (enforced at application layer).

### `swap_requests`
Tracks the swap lifecycle: `pending → accepted → employer_approved | denied | cancelled`. The `target_employee_id` is nullable — null means "open to anyone."

### `devices`
APNs push notification tokens per user.

### `notifications`
Audit trail for all sent push notifications, including type, title, body, and read status.

## RLS Policy Summary

| Table | Employee | Employer |
|---|---|---|
| organizations | Read own org | Read + update own org |
| profiles | Read own + coworker basic info | Read + update all org profiles |
| locations | Read org locations | Full CRUD |
| employee_locations | Read own assignments | Full CRUD |
| shifts | Read own + open shifts | Full CRUD (no employee write) |
| availability | Full CRUD own (coworker: status only) | Full CRUD org |
| swap_requests | CRUD own; accept targeted swaps | Read + approve/deny org swaps |
| devices | CRUD own | — |
| notifications | Read own; mark read | Read org; mark read |

## Key Functions

- `handle_new_user()` — Trigger on `auth.users` INSERT; auto-creates profile and assigns org by email domain.
- `request_swap(shift_id, target_employee_id)` — Atomically creates swap request and sets shift to `swap_pending`.
- `accept_swap(swap_id)` — Employee accepts a swap; auto-approves if org has toggle enabled.
- `approve_swap(swap_id)` — Employer approves; reassigns shift to the new employee atomically.
