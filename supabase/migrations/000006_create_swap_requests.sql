create table swap_requests (
    id uuid primary key default gen_random_uuid(),
    shift_id uuid not null references shifts(id) on delete cascade,
    requesting_employee_id uuid not null references profiles(id),
    target_employee_id uuid references profiles(id),
    status swap_request_status not null default 'pending',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index idx_swap_requests_shift on swap_requests (shift_id);
create index idx_swap_requests_requesting on swap_requests (requesting_employee_id);
create index idx_swap_requests_target on swap_requests (target_employee_id);
create index idx_swap_requests_status on swap_requests (status);
