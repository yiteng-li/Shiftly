create table shifts (
    id uuid primary key default gen_random_uuid(),
    organization_id uuid not null references organizations(id) on delete cascade,
    location_id uuid references locations(id) on delete set null,
    title text not null,
    date date not null,
    start_time time not null,
    end_time time not null,
    assigned_to uuid references profiles(id) on delete set null,
    status shift_status not null default 'scheduled',
    created_by uuid not null references profiles(id),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint valid_time_range check (end_time > start_time)
);

create index idx_shifts_organization on shifts (organization_id);
create index idx_shifts_date on shifts (date);
create index idx_shifts_assigned_to on shifts (assigned_to);
create index idx_shifts_status on shifts (status);
create index idx_shifts_organization_date on shifts (organization_id, date);
