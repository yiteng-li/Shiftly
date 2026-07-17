create table notifications (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references profiles(id) on delete cascade,
    title text not null,
    body text not null,
    type notification_type not null,
    is_read boolean not null default false,
    created_at timestamptz not null default now()
);

create index idx_notifications_user on notifications (user_id, created_at desc);
create index idx_notifications_unread on notifications (user_id, is_read) where is_read = false;
