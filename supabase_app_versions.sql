-- Forced and soft app updates (see APP_UPDATES.md).
-- Run once in the Production Supabase SQL Editor (project djreovvpojsiccndlgzu).
--
-- Replaces the old single-row app_versions table (appstore_* / playmarket_*
-- columns). Only unreleased builds ever read it, so it's safe to drop.

drop table if exists public.app_versions;

create table public.app_versions (
  platform       text primary key check (platform in ('ios', 'android')),
  latest_version text not null,
  min_version    text not null default '0.0.0',
  store_url      text not null,
  updated_at     timestamptz not null default now()
);

alter table public.app_versions enable row level security;

-- Read before login; no client write policy (rows change only at release time).
create policy "app_versions readable by everyone"
  on public.app_versions for select
  to anon, authenticated
  using (true);

-- First release: nobody is asked to update.
-- iOS store_url gets the real App Store link once the app has an App Store ID.
insert into public.app_versions (platform, latest_version, min_version, store_url) values
  ('android', '1.0.0', '0.0.0', 'https://play.google.com/store/apps/details?id=com.uzoratech.risq'),
  ('ios',     '1.0.0', '0.0.0', 'https://apps.apple.com/app/risq');

-- Usage tracking: which version each user runs.
alter table public.profiles
  add column if not exists app_version    text,
  add column if not exists app_platform   text,
  add column if not exists last_opened_at timestamptz;

create or replace function public.report_app_usage(p_version text, p_platform text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    return;
  end if;
  update public.profiles
     set app_version    = p_version,
         app_platform   = p_platform,
         last_opened_at = now()
   where id = auth.uid();
end;
$$;

revoke all on function public.report_app_usage(text, text) from public, anon;
grant execute on function public.report_app_usage(text, text) to authenticated;
