-- Privacy fixes for the OQ associate directory.
-- Paste into the Supabase SQL Editor and press Run. It is safe to run again.

-- 1. Deleting a profile also deletes the sign-in email behind it.
--    Associates can delete only their own profile. Directors can delete any.
--    Directors' own sign-ins are kept, so that nobody is locked out of the directory.
create or replace function public.delete_profile(profile_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  target text;
begin
  select p.email into target from public.profiles p
  where p.id = profile_id
    and (public.is_team() or p.email = lower(auth.jwt() ->> 'email'));
  if target is null then
    raise exception 'Profile not found';
  end if;
  delete from public.profiles p where p.id = profile_id;
  delete from auth.users u
  where lower(u.email) = target
    and not exists (select 1 from public.team t where t.email = target);
end;
$$;
revoke execute on function public.delete_profile(uuid) from public, anon;
grant execute on function public.delete_profile(uuid) to authenticated;

-- 2. Old records are deleted automatically, as the privacy notice promises:
--    profiles not updated for three years, invitations not taken up within 12 months,
--    and sign-ins unused for 12 months that have no profile.
create or replace function public.delete_old_records()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.profiles p
  where (p.updated_at is not null and p.updated_at < now() - interval '3 years')
     or (p.updated_at is null and p.created_at < now() - interval '12 months');
  delete from auth.users u
  where coalesce(u.last_sign_in_at, u.created_at) < now() - interval '12 months'
    and not exists (select 1 from public.profiles p where p.email = lower(u.email))
    and not exists (select 1 from public.team t where t.email = lower(u.email));
end;
$$;
revoke execute on function public.delete_old_records() from public, anon, authenticated;

-- 3. Run the clean-up every night at 02:30 UTC.
create extension if not exists pg_cron;
select cron.schedule('delete-old-records', '30 2 * * *', 'select public.delete_old_records()');

notify pgrst, 'reload schema';
