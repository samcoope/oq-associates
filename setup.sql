-- OQ associate directory: database setup
-- Paste all of this into the Supabase SQL Editor and press Run. It is safe to run again.

-- People who can see and edit every profile (OQ directors). Add or remove emails here.
create table if not exists public.team (
  email text primary key check (email = lower(email))
);

insert into public.team (email) values
  ('sam@oqconsulting.eu'),
  ('samvcoope@gmail.com'),
  ('dorothy.attema@gmail.com')
on conflict do nothing;

-- One row per associate, keyed by the email they sign in with.
create table if not exists public.profiles (
  id uuid primary key default gen_random_uuid(),
  email text not null unique check (email = lower(email)),
  status text not null default 'active' check (status in ('invited', 'active')),
  invited_name text,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz,
  consent_at timestamptz
);

-- True when the signed-in person is on the team list.
create or replace function public.is_team()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.team t
    where t.email = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

-- Access rules: associates see and change only their own profile; the team sees and changes all.
alter table public.team enable row level security;
alter table public.profiles enable row level security;

drop policy if exists "team reads team list" on public.team;
create policy "team reads team list" on public.team
  for select to authenticated using (public.is_team());

drop policy if exists "read own or team" on public.profiles;
create policy "read own or team" on public.profiles
  for select to authenticated
  using (public.is_team() or email = lower(auth.jwt() ->> 'email'));

drop policy if exists "add own or team" on public.profiles;
create policy "add own or team" on public.profiles
  for insert to authenticated
  with check (public.is_team() or email = lower(auth.jwt() ->> 'email'));

drop policy if exists "change own or team" on public.profiles;
create policy "change own or team" on public.profiles
  for update to authenticated
  using (public.is_team() or email = lower(auth.jwt() ->> 'email'))
  with check (public.is_team() or email = lower(auth.jwt() ->> 'email'));

drop policy if exists "delete own or team" on public.profiles;
create policy "delete own or team" on public.profiles
  for delete to authenticated
  using (public.is_team() or email = lower(auth.jwt() ->> 'email'));

-- Nobody who is signed out can read anything.
revoke all on public.team, public.profiles from anon;
grant select on public.team to authenticated;
grant select, insert, update, delete on public.profiles to authenticated;
revoke execute on function public.is_team() from public, anon;
grant execute on function public.is_team() to authenticated;
