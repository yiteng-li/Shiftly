create extension if not exists "pgcrypto";

create type user_role as enum ('employer', 'employee');
create type shift_status as enum ('scheduled', 'open', 'swap_pending', 'cancelled', 'completed');
create type availability_type as enum ('available', 'unavailable');
create type swap_request_status as enum ('pending', 'accepted', 'employer_approved', 'denied', 'cancelled');
create type notification_type as enum (
    'shift_assigned',
    'shift_unassigned',
    'shift_cancelled',
    'shift_completed',
    'swap_requested',
    'swap_accepted',
    'swap_approved',
    'swap_denied',
    'swap_cancelled',
    'swap_needs_approval'
);

create table organizations (
    id uuid primary key default gen_random_uuid(),
    name text not null,
    allowed_email_domain text,
    auto_approve_swaps boolean not null default false,
    timezone text not null default 'UTC',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index idx_organizations_domain on organizations (allowed_email_domain) where allowed_email_domain is not null;
