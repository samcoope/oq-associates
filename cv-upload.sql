-- Private CV storage for the OQ associate directory.
-- Run this after privacy-fixes.sql. Paste into the Supabase SQL Editor and press Run. Safe to run again.

-- A private folder for CVs: PDF or Word, up to 10 MB each, stored with the database in Ireland.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('cvs', 'cvs', false, 10485760, array[
  'application/pdf',
  'application/msword',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document'])
on conflict (id) do update set public = false,
  file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

-- Each CV sits in a folder named after the profile it belongs to.
-- True when the signed-in person is a director, or the profile is their own.
create or replace function public.can_use_cv(object_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_team() or exists (
    select 1 from public.profiles p
    where p.id::text = split_part(object_name, '/', 1)
      and p.email = lower(auth.jwt() ->> 'email')
  );
$$;
revoke execute on function public.can_use_cv(text) from public, anon;
grant execute on function public.can_use_cv(text) to authenticated;

drop policy if exists "read own cv or team" on storage.objects;
create policy "read own cv or team" on storage.objects
  for select to authenticated using (bucket_id = 'cvs' and public.can_use_cv(name));
drop policy if exists "add own cv or team" on storage.objects;
create policy "add own cv or team" on storage.objects
  for insert to authenticated with check (bucket_id = 'cvs' and public.can_use_cv(name));
drop policy if exists "delete own cv or team" on storage.objects;
create policy "delete own cv or team" on storage.objects
  for delete to authenticated using (bucket_id = 'cvs' and public.can_use_cv(name));

-- CVs left behind when old profiles are deleted overnight. Files can only be deleted through
-- Supabase's storage service, so the directory clears these when a director opens Team view.
create or replace function public.leftover_cvs()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select o.name from storage.objects o
  where public.is_team() and o.bucket_id = 'cvs'
    and not exists (select 1 from public.profiles p where p.id::text = split_part(o.name, '/', 1));
$$;
revoke execute on function public.leftover_cvs() from public, anon;
grant execute on function public.leftover_cvs() to authenticated;

notify pgrst, 'reload schema';
