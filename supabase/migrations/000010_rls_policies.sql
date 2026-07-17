-- Enable RLS on all tables
alter table organizations enable row level security;
alter table profiles enable row level security;
alter table locations enable row level security;
alter table employee_locations enable row level security;
alter table shifts enable row level security;
alter table availability enable row level security;
alter table swap_requests enable row level security;
alter table devices enable row level security;
alter table notifications enable row level security;

-- Helper function: get current user's org
create or replace function current_user_org()
returns uuid
language sql
stable
as $$
    select organization_id from public.profiles where id = auth.uid();
$$;

-- Helper function: check if current user is employer in their org
create or replace function current_user_is_employer()
returns boolean
language sql
stable
as $$
    select role = 'employer' from public.profiles where id = auth.uid();
$$;

-- Helper function: check if two profiles share an org
create or replace function same_org(user_id uuid)
returns boolean
language sql
stable
as $$
    select organization_id = current_user_org() from public.profiles where id = user_id;
$$;

-- =============================================================================
-- ORGANIZATIONS
-- =============================================================================
create policy "Members can read their own org"
    on organizations for select
    using (id = current_user_org());

create policy "Employers can update their own org"
    on organizations for update
    using (id = current_user_org())
    with check (id = current_user_org() and current_user_is_employer());

-- Anyone can insert a new org (creates their own workplace)
create policy "Anyone can create an organization"
    on organizations for insert
    with check (true);

-- =============================================================================
-- PROFILES
-- =============================================================================
create policy "Users can read own profile"
    on profiles for select
    using (id = auth.uid());

create policy "Employers can read all profiles in their org"
    on profiles for select
    using (
        current_user_is_employer()
        and organization_id = current_user_org()
    );

-- Employees can see basic info (name, role) of coworkers in their org for swap flows
create policy "Employees can read coworker basic info"
    on profiles for select
    using (
        role = 'employee'
        and organization_id = current_user_org()
    );

create policy "Users can update own profile"
    on profiles for update
    using (id = auth.uid())
    with check (id = auth.uid());

create policy "Employers can update profiles in their org"
    on profiles for update
    using (
        current_user_is_employer()
        and organization_id = current_user_org()
    )
    with check (
        current_user_is_employer()
        and organization_id = current_user_org()
    );

-- =============================================================================
-- LOCATIONS
-- =============================================================================
create policy "Members can read locations in their org"
    on locations for select
    using (organization_id = current_user_org());

create policy "Employers can manage locations"
    on locations for insert
    with check (organization_id = current_user_org() and current_user_is_employer());

create policy "Employers can update locations"
    on locations for update
    using (organization_id = current_user_org() and current_user_is_employer())
    with check (organization_id = current_user_org() and current_user_is_employer());

create policy "Employers can delete locations"
    on locations for delete
    using (organization_id = current_user_org() and current_user_is_employer());

-- =============================================================================
-- EMPLOYEE_LOCATIONS
-- =============================================================================
create policy "Employees can read own location assignments"
    on employee_locations for select
    using (employee_id = auth.uid());

create policy "Employers can read all location assignments"
    on employee_locations for select
    using (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = employee_locations.employee_id
            and p.organization_id = current_user_org()
        )
    );

create policy "Employers can manage location assignments"
    on employee_locations for insert
    with check (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = employee_locations.employee_id
            and p.organization_id = current_user_org()
        )
    );

create policy "Employers can delete location assignments"
    on employee_locations for delete
    using (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = employee_locations.employee_id
            and p.organization_id = current_user_org()
        )
    );

-- =============================================================================
-- SHIFTS
-- =============================================================================
-- Employees can read shifts assigned to them, or open shifts in their org
create policy "Employees can read relevant shifts"
    on shifts for select
    using (
        not current_user_is_employer()
        and organization_id = current_user_org()
        and (assigned_to = auth.uid() or status = 'open')
    );

-- Employers can read all shifts in their org
create policy "Employers can read all shifts"
    on shifts for select
    using (
        current_user_is_employer()
        and organization_id = current_user_org()
    );

-- Employers can create shifts
create policy "Employers can create shifts"
    on shifts for insert
    with check (
        current_user_is_employer()
        and organization_id = current_user_org()
    );

-- Employers can update shifts
create policy "Employers can update shifts"
    on shifts for update
    using (
        current_user_is_employer()
        and organization_id = current_user_org()
    )
    with check (
        current_user_is_employer()
        and organization_id = current_user_org()
    );

-- Employees cannot directly update shifts (enforced: no insert/update policies for employees)
-- They must go through swap_requests.

-- =============================================================================
-- AVAILABILITY
-- =============================================================================
-- Employees can see their own availability including notes
create policy "Employees read own availability"
    on availability for select
    using (employee_id = auth.uid());

-- Employers can see all availability in their org, including notes
create policy "Employers read all availability"
    on availability for select
    using (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = availability.employee_id
            and p.organization_id = current_user_org()
        )
    );

-- Employees can see coworker availability status (but NOT notes) for swap decisions
-- This is a separate select policy that returns a restricted view
create policy "Employees read coworker availability status"
    on availability for select
    using (
        not current_user_is_employer()
        and employee_id != auth.uid()
        and exists (
            select 1 from profiles p
            where p.id = availability.employee_id
            and p.organization_id = current_user_org()
        )
    );

-- Note: The "employees read coworker" policy above allows employees to see other
-- employees' availability rows, but the application layer must strip the `note`
-- column when the viewer is not the owner. RLS cannot selectively filter columns,
-- so we handle that at the query level (select specific columns excluding `note`).

-- Employees can manage their own availability
create policy "Employees manage own availability"
    on availability for insert
    with check (employee_id = auth.uid());

create policy "Employees update own availability"
    on availability for update
    using (employee_id = auth.uid())
    with check (employee_id = auth.uid());

create policy "Employees delete own availability"
    on availability for delete
    using (employee_id = auth.uid());

-- Employers can manage availability of employees in their org
create policy "Employers manage org availability"
    on availability for insert
    with check (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = availability.employee_id
            and p.organization_id = current_user_org()
        )
    );

create policy "Employers update org availability"
    on availability for update
    using (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = availability.employee_id
            and p.organization_id = current_user_org()
        )
    )
    with check (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = availability.employee_id
            and p.organization_id = current_user_org()
        )
    );

create policy "Employers delete org availability"
    on availability for delete
    using (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = availability.employee_id
            and p.organization_id = current_user_org()
        )
    );

-- =============================================================================
-- SWAP_REQUESTS
-- =============================================================================
-- Employees can see swap requests they are party to
create policy "Employees read own swap requests"
    on swap_requests for select
    using (
        not current_user_is_employer()
        and (
            requesting_employee_id = auth.uid()
            or target_employee_id = auth.uid()
            or target_employee_id is null
        )
    );

-- Employers can see all swap requests for shifts in their org
create policy "Employers read all swap requests"
    on swap_requests for select
    using (
        current_user_is_employer()
        and exists (
            select 1 from shifts s
            where s.id = swap_requests.shift_id
            and s.organization_id = current_user_org()
        )
    );

-- Employees can create swap requests (only for shifts assigned to them)
create policy "Employees create swap requests"
    on swap_requests for insert
    with check (
        not current_user_is_employer()
        and requesting_employee_id = auth.uid()
        and exists (
            select 1 from shifts s
            where s.id = shift_id
            and s.assigned_to = auth.uid()
            and s.status = 'scheduled'
        )
    );

-- Employees can accept a swap (update status to 'accepted')
create policy "Employees accept swap"
    on swap_requests for update
    using (
        not current_user_is_employer()
        and target_employee_id = auth.uid()
        and status = 'pending'
    )
    with check (
        not current_user_is_employer()
        and target_employee_id = auth.uid()
        and status = 'accepted'
    );

-- Original requester can cancel their own request
create policy "Employees cancel own request"
    on swap_requests for update
    using (
        not current_user_is_employer()
        and requesting_employee_id = auth.uid()
        and status in ('pending', 'accepted')
    )
    with check (
        not current_user_is_employer()
        and requesting_employee_id = auth.uid()
        and status = 'cancelled'
    );

-- Employers can approve or deny swap requests
create policy "Employers approve or deny swaps"
    on swap_requests for update
    using (
        current_user_is_employer()
        and exists (
            select 1 from shifts s
            where s.id = swap_requests.shift_id
            and s.organization_id = current_user_org()
        )
        and status in ('pending', 'accepted')
    )
    with check (
        current_user_is_employer()
        and status in ('employer_approved', 'denied')
    );

-- =============================================================================
-- DEVICES
-- =============================================================================
create policy "Users manage own devices"
    on devices for select
    using (user_id = auth.uid());

create policy "Users register own device"
    on devices for insert
    with check (user_id = auth.uid());

create policy "Users update own device"
    on devices for update
    using (user_id = auth.uid())
    with check (user_id = auth.uid());

create policy "Users delete own device"
    on devices for delete
    using (user_id = auth.uid());

-- =============================================================================
-- NOTIFICATIONS
-- =============================================================================
create policy "Users read own notifications"
    on notifications for select
    using (user_id = auth.uid());

create policy "Employers read org notifications"
    on notifications for select
    using (
        current_user_is_employer()
        and exists (
            select 1 from profiles p
            where p.id = notifications.user_id
            and p.organization_id = current_user_org()
        )
    );

-- System (Edge Functions / triggers) inserts notifications — allow service role
create policy "Service role inserts notifications"
    on notifications for insert
    with check (true);

create policy "Users mark own notifications read"
    on notifications for update
    using (user_id = auth.uid())
    with check (user_id = auth.uid() and is_read = true);
