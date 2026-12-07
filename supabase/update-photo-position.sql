-- The Daily Steps: where the gossip photo sits on the phone.
--
-- Run this ONCE in Supabase: Dashboard → SQL Editor → New query → paste → Run.
-- It adds two numbers to each edition: 0 = left/top, 0.5 = center, 1 = right/bottom.
-- The Newsroom sets them when you drag the photo in its phone preview.

alter table public.daily_editions
  add column if not exists gossip_image_pos_x real not null default 0.5
    check (gossip_image_pos_x between 0 and 1),
  add column if not exists gossip_image_pos_y real not null default 0.5
    check (gossip_image_pos_y between 0 and 1);

-- Make the API see the new columns right away.
notify pgrst, 'reload schema';
