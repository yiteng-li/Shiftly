create table locations (
    id uuid primary key default gen_random_uuid(),
    organization_id uuid not null references organizations(id) on delete cascade,
    name text not null,
    address text,
    created_at timestamptz not null default now()
);

create index idx_locations_organization on locations (organization_id);

create table employee_locations (
    employee_id uuid not null references profiles(id) on delete cascade,
    location_id uuid not null references locations(id) on delete cascade,
    primary key (employee_id, location_id)
);

create index idx_employee_locations_employee on employee_locations (employee_id);
create index idx_employee_locations_location on employee_locations (location_id);
