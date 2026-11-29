-- MacroPrep Phase 2 Supabase (PostgreSQL) Schema
-- Run this in your Supabase SQL Editor to enable live Cloud Sync with the Flutter app.

create table if not exists public.macroprep_snapshots (
  id text primary key,
  updated_at timestamptz not null default now(),
  payload jsonb not null
);

create table if not exists public.analytics_events (
  id text primary key,
  event_type text not null,
  occurred_at timestamptz not null default now(),
  summary text not null,
  request_id text,
  kitchen_id text,
  amount numeric(10, 2),
  metadata jsonb not null default '{}'::jsonb
);

create index if not exists idx_analytics_events_occurred_at
  on public.analytics_events (occurred_at desc);

-- Enable Row Level Security (customize policies for production Auth roles)
alter table public.macroprep_snapshots enable row level security;
alter table public.analytics_events enable row level security;

create policy "Allow authenticated snapshot sync"
  on public.macroprep_snapshots
  for all
  using (true)
  with check (true);

create policy "Allow authenticated event logging"
  on public.analytics_events
  for all
  using (true)
  with check (true);
