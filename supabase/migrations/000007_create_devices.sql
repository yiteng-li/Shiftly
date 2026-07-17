create table devices (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references profiles(id) on delete cascade,
    push_token text not null,
    platform text not null default 'ios',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint unique_user_token unique (user_id, push_token)
);

create index idx_devices_user on devices (user_id);
