-- Run this once in Supabase Dashboard > SQL Editor.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now()
);

create table if not exists public.budgets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  amount numeric(12,2) not null check (amount > 0),
  period text not null check (period in ('weekly','monthly')),
  start_date date not null default current_date,
  created_at timestamptz not null default now()
);
create unique index if not exists budgets_one_per_user on public.budgets(user_id);

create table if not exists public.transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  type text not null check (type in ('income','expense')),
  category text not null,
  amount numeric(12,2) not null check (amount > 0),
  description text not null default '',
  occurred_on date not null default current_date,
  created_at timestamptz not null default now()
);

create table if not exists public.savings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  type text not null check (type in ('deposit','withdrawal')),
  amount numeric(12,2) not null check (amount > 0),
  comment text not null check (length(trim(comment)) > 0),
  occurred_on date not null default current_date,
  created_at timestamptz not null default now()
);

create table if not exists public.meals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  meal_type text not null check (meal_type in ('breakfast','brunch','lunch','snacks','dinner')),
  food_name text not null,
  description text not null default '',
  calories numeric(8,1) not null default 0 check (calories >= 0),
  meal_time time not null default localtime,
  occurred_on date not null default current_date,
  created_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  title text not null,
  description text not null default '',
  due_at timestamptz,
  status text not null default 'pending' check (status in ('pending','completed','cancelled')),
  postpone_count integer not null default 0 check (postpone_count between 0 and 2),
  created_at timestamptz not null default now()
);

create table if not exists public.workouts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  activity_type text not null,
  duration integer not null check (duration > 0),
  calories_burned numeric(8,1) not null default 0 check (calories_burned >= 0),
  occurred_on date not null default current_date,
  created_at timestamptz not null default now()
);

create table if not exists public.sleep_schedules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade default auth.uid(),
  weekday_bedtime time not null,
  weekday_wake_time time not null,
  weekday_target_hours numeric(4,2) not null check (weekday_target_hours > 0 and weekday_target_hours <= 16),
  weekend_bedtime time not null,
  weekend_wake_time time not null,
  weekend_target_hours numeric(4,2) not null check (weekend_target_hours > 0 and weekend_target_hours <= 16),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.sleep_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  bed_time timestamptz not null,
  wake_up_at timestamptz not null,
  awakenings integer check (awakenings is null or awakenings >= 0),
  rested_rating integer not null check (rested_rating between 1 and 5),
  notes text not null default '',
  created_at timestamptz not null default now(),
  check (wake_up_at > bed_time)
);

-- Existing logs default to night sleep; naps can then be stored separately.
alter table public.sleep_logs
  add column if not exists sleep_type text not null default 'night';
do $$ begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.sleep_logs'::regclass
      and conname = 'sleep_logs_type_check'
  ) then
    alter table public.sleep_logs
      add constraint sleep_logs_type_check check (sleep_type in ('night','nap'));
  end if;
end $$;

-- Migrate older sleep logs to the simpler bedtime-to-wake-up model.
do $$ declare c record; begin
  if to_regclass('public.sleep_logs') is not null then
    for c in
      select conname from pg_constraint
      where conrelid = 'public.sleep_logs'::regclass
        and contype = 'c'
        and pg_get_constraintdef(oid) ilike '%fell_asleep_at%'
    loop
      execute format('alter table public.sleep_logs drop constraint %I', c.conname);
    end loop;
  end if;
end $$;
alter table public.sleep_logs drop column if exists fell_asleep_at;
do $$ begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.sleep_logs'::regclass
      and conname = 'sleep_logs_bed_wake_order'
  ) then
    alter table public.sleep_logs
      add constraint sleep_logs_bed_wake_order check (wake_up_at > bed_time);
  end if;
end $$;

-- Every data table is protected in the database, even if someone bypasses the UI.
do $$ declare t text; begin
  foreach t in array array['profiles','budgets','transactions','savings','meals','tasks','workouts','sleep_schedules','sleep_logs'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists owner_all on public.%I', t);
    execute format('create policy owner_all on public.%I for all to authenticated using (id = auth.uid()) with check (id = auth.uid())', t);
  end loop;
end $$;

-- profiles uses id as its owner key; all other tables use user_id.
drop policy if exists owner_all on public.profiles;
create policy owner_all on public.profiles for all to authenticated using (id = auth.uid()) with check (id = auth.uid());
do $$ declare t text; begin
  foreach t in array array['budgets','transactions','savings','meals','tasks','workouts','sleep_schedules','sleep_logs'] loop
    execute format('drop policy if exists owner_all on public.%I', t);
    execute format('create policy owner_all on public.%I for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
  end loop;
end $$;

-- RLS controls which rows users can access; SQL grants allow the app role
-- to reach these tables in the first place.
grant usage on schema public to authenticated;
grant select, insert, update, delete on table
  public.profiles, public.budgets, public.transactions, public.savings,
  public.meals, public.tasks, public.workouts, public.sleep_schedules,
  public.sleep_logs
to authenticated;

create or replace function public.create_profile_for_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1)))
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.create_profile_for_new_user();
