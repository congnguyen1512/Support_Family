-- Cam xuc hang ngay (moi nguoi mot dong mot ngay) va cai dat dong bo theo tai khoan.
create table if not exists mood_entries (
  member_uid uuid not null references auth.users(id) on delete cascade,
  mood_date date not null,
  mood smallint not null check (mood between 1 and 5),
  note text,
  updated_at timestamptz not null default now(),
  primary key (member_uid, mood_date)
);

create table if not exists user_preferences (
  user_uid uuid primary key references auth.users(id) on delete cascade,
  prefs jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- Chi may chu (service role) doc va ghi; khong mo cho client.
alter table mood_entries enable row level security;
alter table user_preferences enable row level security;
