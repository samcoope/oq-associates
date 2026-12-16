-- Lets the daily GitHub job query the database so that Supabase does not pause it.
-- Paste into the Supabase SQL Editor and press Run. It is safe to run again.
-- It only ever answers "true": no profile details can be read through it.
create or replace function public.keep_awake()
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  perform 1 from public.profiles limit 1;
  return true;
end;
$$;

revoke execute on function public.keep_awake() from public;
grant execute on function public.keep_awake() to anon;

notify pgrst, 'reload schema';
