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

-- Every data table is protected in the database, even if someone bypasses the UI.
do $$ declare t text; begin
  foreach t in array array['profiles','budgets','transactions','savings','meals','tasks','workouts'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists owner_all on public.%I', t);
    execute format('create policy owner_all on public.%I for all to authenticated using (id = auth.uid()) with check (id = auth.uid())', t);
  end loop;
end $$;

-- profiles uses id as its owner key; all other tables use user_id.
drop policy if exists owner_all on public.profiles;
create policy owner_all on public.profiles for all to authenticated using (id = auth.uid()) with check (id = auth.uid());
do $$ declare t text; begin
  foreach t in array array['budgets','transactions','savings','meals','tasks','workouts'] loop
    execute format('drop policy if exists owner_all on public.%I', t);
    execute format('create policy owner_all on public.%I for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
  end loop;
end $$;

-- RLS controls which rows users can access; SQL grants allow the app role
-- to reach these tables in the first place.
grant usage on schema public to authenticated;
grant select, insert, update, delete on table
  public.profiles, public.budgets, public.transactions, public.savings,
  public.meals, public.tasks, public.workouts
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
