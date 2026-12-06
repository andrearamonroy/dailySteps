-- The Daily Steps: the Editor's Desk (daily comic + gossip)
--
-- Run this ONCE in Supabase: Dashboard → SQL Editor → New query → paste → Run.
-- The editor's email is set below (is_editor). Change it there if you sign in with a different one.
-- It's the only account allowed to write. Everyone else (the app) can only read published days.

-- 1. Who the editor is (one place to change it later)
create or replace function public.is_editor()
returns boolean
language sql
stable
as $$
  select coalesce(auth.jwt() ->> 'email', '') = 'andrearamonroy@gmail.com'
$$;

-- 2. One row per day of the paper
create table if not exists public.daily_editions (
  id               uuid primary key default gen_random_uuid(),
  run_date         date not null unique,      -- the morning it runs
  gossip_headline  text,
  gossip_tagline   text,
  gossip_body      text,
  gossip_image_url text,
  comic_title      text,
  comic_caption    text,
  comic_image_url  text,
  published        boolean not null default false,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

alter table public.daily_editions enable row level security;

-- Let the app and the Newsroom reach the table through the Data API.
-- (Row level security below still decides who can see or change which rows.)
grant select on public.daily_editions to anon;
grant select, insert, update, delete on public.daily_editions to authenticated;

-- 3. Readers (the app, using the anon key): published days only, and never more than
--    a day ahead (so scheduled editions stay secret until their morning, in every time zone).
drop policy if exists "Readers see published editions" on public.daily_editions;
create policy "Readers see published editions"
  on public.daily_editions for select
  to anon, authenticated
  using (published and run_date <= (now() at time zone 'utc')::date + 1);

-- 4. The editor (you, signed in to the Newsroom): everything.
drop policy if exists "Editor reads everything" on public.daily_editions;
create policy "Editor reads everything"
  on public.daily_editions for select to authenticated using (public.is_editor());

drop policy if exists "Editor writes" on public.daily_editions;
create policy "Editor writes"
  on public.daily_editions for insert to authenticated with check (public.is_editor());

drop policy if exists "Editor edits" on public.daily_editions;
create policy "Editor edits"
  on public.daily_editions for update to authenticated using (public.is_editor()) with check (public.is_editor());

drop policy if exists "Editor deletes" on public.daily_editions;
create policy "Editor deletes"
  on public.daily_editions for delete to authenticated using (public.is_editor());

-- Keep updated_at current
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

drop trigger if exists daily_editions_touch on public.daily_editions;
create trigger daily_editions_touch before update on public.daily_editions
  for each row execute function public.touch_updated_at();

-- 5. Pictures: a public bucket (anyone with the link can view), only the editor can upload.
insert into storage.buckets (id, name, public)
values ('edition-images', 'edition-images', true)
on conflict (id) do nothing;

drop policy if exists "Editor uploads images" on storage.objects;
create policy "Editor uploads images"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'edition-images' and public.is_editor());

drop policy if exists "Editor lists images" on storage.objects;
create policy "Editor lists images"
  on storage.objects for select to authenticated
  using (bucket_id = 'edition-images' and public.is_editor());

drop policy if exists "Editor replaces images" on storage.objects;
create policy "Editor replaces images"
  on storage.objects for update to authenticated
  using (bucket_id = 'edition-images' and public.is_editor());

drop policy if exists "Editor removes images" on storage.objects;
create policy "Editor removes images"
  on storage.objects for delete to authenticated
  using (bucket_id = 'edition-images' and public.is_editor());
