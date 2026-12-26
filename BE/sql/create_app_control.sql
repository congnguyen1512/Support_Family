-- Quan ly ung dung tren may cua be.
create table if not exists app_control_device (
  member_uid uuid primary key references auth.users(id) on delete cascade,
  device_name text,
  os_version text,
  usage_access boolean not null default false,
  overlay_access boolean not null default false,
  paused boolean not null default false,
  last_seen_at timestamptz
);

create table if not exists app_control_app (
  member_uid uuid not null references auth.users(id) on delete cascade,
  package_name text not null,
  label text not null,
  usage_date date,
  minutes_today int not null default 0,
  installed boolean not null default true,
  blocked boolean not null default false,
  daily_limit_minutes int,
  updated_at timestamptz not null default now(),
  primary key (member_uid, package_name)
);

-- Chi may chu (service role) doc va ghi; khong mo cho client.
alter table app_control_device enable row level security;
alter table app_control_app enable row level security;
