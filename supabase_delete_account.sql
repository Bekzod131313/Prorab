-- Full account deletion (required by App Store guideline 5.1.1(v) and Google Play).
-- Run once in the Supabase SQL Editor of project djreovvpojsiccndlgzu.
--
-- The app deletes the user's data first (ProfileRepository.deleteAccount),
-- then calls this function to remove the login itself from auth.users.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not authenticated';
  end if;

  -- Unlink rows in other users' data that point at this user
  -- (these foreign keys have no ON DELETE action, so they'd block the delete).
  update public.ishchilar set user_id_linked = null where user_id_linked = uid;
  update public.ob_members set added_by = null where added_by = uid;

  -- Safety net in case the app could not delete the profile row.
  delete from public.profiles where id = uid;

  -- Removes the login. Sessions, identities and refresh tokens cascade.
  delete from auth.users where id = uid;
end;
$$;

-- Only signed-in users may call it, and it only ever deletes the caller.
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- ---------------------------------------------------------------------------
-- Optional check: tables in "public" that point at auth.users WITHOUT
-- ON DELETE CASCADE / SET NULL. Any row listed here would make the delete
-- fail for a user who still has rows in that table. Run it once; if it
-- returns rows, tell Claude which tables, so they can be handled.
--
-- select c.conrelid::regclass as table_name, c.conname, c.confdeltype
-- from pg_constraint c
-- where c.contype = 'f'
--   and c.confrelid = 'auth.users'::regclass
--   and c.confdeltype not in ('c', 'n');
