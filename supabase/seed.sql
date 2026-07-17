-- Seed data for local development
-- Requires: auth.users to be populated first via Supabase Auth UI or API

insert into organizations (id, name, allowed_email_domain, timezone)
values
    ('00000000-0000-0000-0000-000000000001', 'Acme Coffee Roasters', 'acmecoffee.com', 'America/New_York');

insert into locations (id, organization_id, name, address)
values
    ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'Downtown Cafe', '123 Main St, Portland, OR'),
    ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'Airport Kiosk', '456 Airport Blvd, Portland, OR');

-- Profiles are auto-created via handle_new_user trigger on auth.users insert
-- After creating test auth users, insert shift data:

-- Sample shifts (will need real profile UUIDs from auth.users)
-- insert into shifts (organization_id, location_id, title, date, start_time, end_time, assigned_to, status, created_by)
-- values
--     ('00000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'Barista', '2026-07-20', '08:00', '14:00', <employee_uuid>, 'scheduled', <employer_uuid>),
--     ('00000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'Barista', '2026-07-20', '14:00', '20:00', null, 'open', <employer_uuid>),
--     ('00000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000002', 'Cashier', '2026-07-21', '06:00', '12:00', <employee2_uuid>, 'scheduled', <employer_uuid>);
