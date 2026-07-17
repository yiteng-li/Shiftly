create table availability (
    id uuid primary key default gen_random_uuid(),
    employee_id uuid not null references profiles(id) on delete cascade,
    day_of_week smallint check (day_of_week between 0 and 6),
    specific_date date,
    is_recurring boolean not null default false,
    start_time time not null,
    end_time time not null,
    type availability_type not null default 'available',
    note text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint valid_time_range check (end_time > start_time),
    constraint recurring_has_dow check (not is_recurring or day_of_week is not null),
    constraint one_off_has_date check (is_recurring or specific_date is not null),
    constraint not_both check (not (day_of_week is not null and specific_date is not null))
);

create index idx_availability_employee on availability (employee_id);
create index idx_availability_recurring on availability (employee_id, day_of_week) where is_recurring = true;
create index idx_availability_one_off on availability (employee_id, specific_date) where is_recurring = false;
