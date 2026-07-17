-- Additional indexes for query performance beyond single-column indexes

-- Shifts: covering index for weekly grid view
create index idx_shifts_weekly_view on shifts (organization_id, date, start_time) include (title, assigned_to, status, location_id);

-- Swap requests: find active swaps on a shift
create index idx_swap_requests_active on swap_requests (shift_id, status) where status in ('pending', 'accepted');

-- Availability: check conflicts for a specific employee on a specific date
create index idx_availability_employee_date on availability (employee_id, specific_date) where specific_date is not null;

-- Notifications: employer looking at unread counts across org
create index idx_notifications_org on notifications (user_id, created_at);

-- Profile lookup by email domain (for org auto-join)
create index idx_profiles_email_domain on profiles (split_part(email, '@', 2));
