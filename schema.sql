-- TripSplit PostgreSQL Schema for Supabase
-- Run this script in your Supabase SQL Editor to enable multi-user persistence & Realtime sync.

create extension if not exists "pgcrypto";

-- 1. TRIPS
create table if not exists public.trips (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  origin text not null,
  destination text not null,
  start_date timestamptz not null,
  end_date timestamptz not null,
  base_currency text not null default 'INR',
  join_code text not null unique,
  status text not null default 'active' check (status in ('active', 'closed')),
  version integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. TRIP MEMBERS
create table if not exists public.trip_members (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips(id) on delete cascade,
  name text not null,
  role text not null default 'member' check (role in ('admin', 'member')),
  joined_at timestamptz not null default now(),
  left_at timestamptz null,
  is_active boolean not null default true,
  avatar_color text not null default '#C84B31',
  created_at timestamptz not null default now()
);

create index if not exists idx_trip_members_trip_id on public.trip_members(trip_id);

-- 3. ROUTE STOPS (Ordered multi-stop route + travel mode from previous stop)
create table if not exists public.route_stops (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips(id) on delete cascade,
  order_index integer not null,
  name text not null,
  stop_type text not null default 'stop' check (stop_type in ('origin', 'stop', 'destination')),
  travel_mode_from_prev text null check (
    travel_mode_from_prev is null or
    travel_mode_from_prev in ('car', 'bus', 'train', 'flight', 'bike', 'walking')
  ),
  arrival_at timestamptz null,
  departure_at timestamptz null,
  duration_hours integer null,
  notes text not null default '',
  latitude double precision null,
  longitude double precision null,
  updated_at timestamptz not null default now()
);

create index if not exists idx_route_stops_trip_order on public.route_stops(trip_id, order_index);

-- 4. EXPENSES (Amounts stored in integer minor units, e.g. paise/cents)
create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips(id) on delete cascade,
  title text not null,
  amount_minor bigint not null check (amount_minor > 0),
  category text not null check (category in ('stay', 'food', 'transport', 'activities', 'shopping', 'other')),
  expense_date timestamptz not null,
  paid_by_member_id uuid not null references public.trip_members(id) on delete restrict,
  split_type text not null check (split_type in ('equal', 'exact')),
  is_fixed_cost boolean not null default false,
  notes text not null default '',
  created_by_member_id uuid null references public.trip_members(id) on delete set null,
  updated_at timestamptz not null default now()
);

create index if not exists idx_expenses_trip_date on public.expenses(trip_id, expense_date);

-- 5. EXPENSE SPLITS (Atomic per-member shares, always summing to expenses.amount_minor)
create table if not exists public.expense_splits (
  id uuid primary key default gen_random_uuid(),
  expense_id uuid not null references public.expenses(id) on delete cascade,
  trip_id uuid not null references public.trips(id) on delete cascade,
  member_id uuid not null references public.trip_members(id) on delete cascade,
  share_minor bigint not null check (share_minor >= 0),
  is_admin_override boolean not null default false,
  unique (expense_id, member_id)
);

create index if not exists idx_expense_splits_expense on public.expense_splits(expense_id);
create index if not exists idx_expense_splits_trip on public.expense_splits(trip_id);

-- 6. ROW LEVEL SECURITY (Open collaborative access by join_code / trip_id for link-based sharing)
alter table public.trips enable row level security;
alter table public.trip_members enable row level security;
alter table public.route_stops enable row level security;
alter table public.expenses enable row level security;
alter table public.expense_splits enable row level security;

-- Policies allowing collaborative access via anon key (link/join-code shared trips)
create policy "trips_all" on public.trips for all using (true) with check (true);
create policy "trip_members_all" on public.trip_members for all using (true) with check (true);
create policy "route_stops_all" on public.route_stops for all using (true) with check (true);
create policy "expenses_all" on public.expenses for all using (true) with check (true);
create policy "expense_splits_all" on public.expense_splits for all using (true) with check (true);

-- 7. REALTIME PUBLICATION
alter publication supabase_realtime add table public.trips;
alter publication supabase_realtime add table public.trip_members;
alter publication supabase_realtime add table public.route_stops;
alter publication supabase_realtime add table public.expenses;
alter publication supabase_realtime add table public.expense_splits;

-- 8. ATOMIC TRIP TOUCH TRIGGER (updates trip version & updated_at on child edits)
create or replace function public.bump_trip_version()
returns trigger language plpgsql as $$
begin
  update public.trips
  set version = version + 1,
      updated_at = now()
  where id = coalesce(new.trip_id, old.trip_id);
  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_bump_trip_members on public.trip_members;
create trigger trg_bump_trip_members after insert or update or delete on public.trip_members
  for each row execute function public.bump_trip_version();

drop trigger if exists trg_bump_route_stops on public.route_stops;
create trigger trg_bump_route_stops after insert or update or delete on public.route_stops
  for each row execute function public.bump_trip_version();

drop trigger if exists trg_bump_expenses on public.expenses;
create trigger trg_bump_expenses after insert or update or delete on public.expenses
  for each row execute function public.bump_trip_version();
