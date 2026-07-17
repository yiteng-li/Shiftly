create table profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    organization_id uuid references organizations(id) on delete set null,
    role user_role not null default 'employee',
    full_name text not null,
    email text not null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index idx_profiles_organization on profiles (organization_id);
create index idx_profiles_email on profiles (email);

-- Auto-create profile on signup
create or replace function handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
    domain text;
    org_id uuid;
begin
    domain := split_part(new.email, '@', 2);
    select id into org_id from organizations where allowed_email_domain = domain limit 1;

    insert into public.profiles (id, organization_id, role, full_name, email)
    values (
        new.id,
        org_id,
        case when org_id is null then 'employer' else 'employee' end,
        coalesce(new.raw_user_meta_data ->> 'full_name', split_part(new.email, '@', 1)),
        new.email
    );
    return new;
end;
$$;

create trigger on_auth_user_created
    after insert on auth.users
    for each row
    execute function handle_new_user();
