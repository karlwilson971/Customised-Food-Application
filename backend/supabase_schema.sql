-- MacroPrep Phase 1 Kitchen Integration & Real-Time Supabase Schema (UAE / AED)
-- Run this once in your Supabase Dashboard -> SQL Editor to enable live
-- Customer <-> Kitchen multi-device sync, relevance routing, and analytics.

-- 1. Shared real-time marketplace snapshot (used for instant cross-device sync)
create table if not exists public.macroprep_snapshots (
  id text primary key,
  updated_at timestamptz not null default now(),
  payload jsonb not null
);

-- 2. Normalized custom meal requests (ready for Realtime subscriptions,
--    WhatsApp Business webhooks in Phase 2, and POS middleware in Phase 3)
create table if not exists public.meal_requests (
  id text primary key,
  title text not null,
  customer_name text not null,
  delivery_zone text not null default '',
  status text not null default 'pending',
  currency text not null default 'AED',
  meal_count integer not null default 1,
  negotiation_round integer not null default 0,
  awaiting_turn text not null default 'restaurant',
  turn_expires_at timestamptz,
  routed_kitchen_ids text[] not null default '{}',
  accepted_kitchen_id text,
  total_paid_aed numeric(10, 2),
  updated_at timestamptz not null default now(),
  payload jsonb not null default '{}'::jsonb
);

create index if not exists idx_meal_requests_status
  on public.meal_requests (status, updated_at desc);

create index if not exists idx_meal_requests_routed_kitchens
  on public.meal_requests using gin (routed_kitchen_ids);

-- 3. Partner kitchens & live online/paused availability (no ingredient inventory)
create table if not exists public.partner_kitchens (
  id text primary key,
  name text not null,
  neighborhood text not null,
  delivery_zones text[] not null default '{}',
  certifications text[] not null default '{}',
  is_accepting_orders boolean not null default true,
  daily_box_capacity integer not null default 40,
  avg_response_minutes numeric(4, 2) not null default 2.0,
  acceptance_rate numeric(4, 3) not null default 0.90,
  updated_at timestamptz not null default now()
);

-- 4. Domain analytics & AI Ops telemetry stream
create table if not exists public.analytics_events (
  id text primary key,
  event_type text not null,
  occurred_at timestamptz not null default now(),
  summary text not null,
  request_id text,
  kitchen_id text,
  amount numeric(10, 2),
  currency text not null default 'AED',
  metadata jsonb not null default '{}'::jsonb
);

create index if not exists idx_analytics_events_occurred_at
  on public.analytics_events (occurred_at desc);

-- Enable Row Level Security (tighten per-user JWT claims before public launch)
alter table public.macroprep_snapshots enable row level security;
alter table public.meal_requests enable row level security;
alter table public.partner_kitchens enable row level security;
alter table public.analytics_events enable row level security;

drop policy if exists "Allow authenticated snapshot sync" on public.macroprep_snapshots;
create policy "Allow authenticated snapshot sync"
  on public.macroprep_snapshots
  for all
  using (true)
  with check (true);

drop policy if exists "Allow meal_requests sync" on public.meal_requests;
create policy "Allow meal_requests sync"
  on public.meal_requests
  for all
  using (true)
  with check (true);

drop policy if exists "Allow partner_kitchens sync" on public.partner_kitchens;
create policy "Allow partner_kitchens sync"
  on public.partner_kitchens
  for all
  using (true)
  with check (true);

drop policy if exists "Allow authenticated event logging" on public.analytics_events;
create policy "Allow authenticated event logging"
  on public.analytics_events
  for all
  using (true)
  with check (true);

-- Enable Supabase Realtime broadcasts for live Customer <-> Kitchen updates
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'macroprep_snapshots'
  ) then
    alter publication supabase_realtime add table public.macroprep_snapshots;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'meal_requests'
  ) then
    alter publication supabase_realtime add table public.meal_requests;
  end if;
end $$;
