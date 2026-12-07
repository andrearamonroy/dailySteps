-- The Daily Steps: reader gossip tips (with up to 3 photos)
--
-- Run this ONCE in Supabase: Dashboard → SQL Editor → New query → paste → Run.
-- It uses public.is_editor() from setup.sql, so run setup.sql first (you already did).
--
-- What readers (the app, anon key) can do: send a tip. Nothing else: they can't read any tips.
-- What you (signed in to the Newsroom) can do: read, use, dismiss and delete tips.

-- 1. The inbox
create table if not exists public.tips (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  body        text not null check (char_length(body) between 3 and 400),
  signed_name text check (signed_name is null or char_length(signed_name) <= 40),
  photo_paths text[] not null default '{}' check (coalesce(array_length(photo_paths, 1), 0) <= 3),
  device_id   text not null check (char_length(device_id) <= 64),
  status      text not null default 'new' check (status in ('new', 'used', 'dismissed'))
);

alter table public.tips enable row level security;
grant insert on public.tips to anon, authenticated;
grant select, update, delete on public.tips to authenticated;

drop policy if exists "Readers send tips" on public.tips;
create policy "Readers send tips"
  on public.tips for insert to anon, authenticated
  with check (status = 'new');

drop policy if exists "Editor reads tips" on public.tips;
create policy "Editor reads tips"
  on public.tips for select to authenticated using (public.is_editor());

drop policy if exists "Editor updates tips" on public.tips;
create policy "Editor updates tips"
  on public.tips for update to authenticated using (public.is_editor()) with check (public.is_editor());

drop policy if exists "Editor deletes tips" on public.tips;
create policy "Editor deletes tips"
  on public.tips for delete to authenticated using (public.is_editor());

-- 2. Spam guard: at most 5 tips per phone per day
create or replace function public.tips_guard()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (select count(*) from public.tips
      where device_id = new.device_id and created_at > now() - interval '1 day') >= 5 then
    raise exception 'too many tips today' using errcode = 'P0001';
  end if;
  new.created_at := now();
  new.status := 'new';
  return new;
end $$;

drop trigger if exists tips_guard on public.tips;
create trigger tips_guard before insert on public.tips
  for each row execute function public.tips_guard();

-- 3. Tip photos: a PRIVATE bucket. Readers can upload (5 MB max, JPEG/PNG only), only you can view.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('tip-photos', 'tip-photos', false, 5242880, array['image/jpeg', 'image/png'])
on conflict (id) do update
  set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Readers upload tip photos" on storage.objects;
create policy "Readers upload tip photos"
  on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'tip-photos' and (storage.foldername(name))[1] = 'tips');

drop policy if exists "Editor views tip photos" on storage.objects;
create policy "Editor views tip photos"
  on storage.objects for select to authenticated
  using (bucket_id = 'tip-photos' and public.is_editor());

drop policy if exists "Editor removes tip photos" on storage.objects;
create policy "Editor removes tip photos"
  on storage.objects for delete to authenticated
  using (bucket_id = 'tip-photos' and public.is_editor());
