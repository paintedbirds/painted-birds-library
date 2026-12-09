-- Copyright 2026 Painted Birds
-- SPDX-License-Identifier: Apache-2.0
-- Example first migration for a Painted Birds MVP.
-- Replace `items` with the tables from the plan. Three at most.
-- Every table is born with RLS and policies in this same migration.
-- Apply locally with `supabase db reset` before any `supabase db push`.

create table public.items (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade default auth.uid(),
  title text not null check (char_length(title) between 1 and 200),
  price_cents integer check (price_cents >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index items_owner_id_idx on public.items (owner_id);

alter table public.items enable row level security;

create policy "items_select_own" on public.items
  for select to authenticated
  using ((select auth.uid()) = owner_id);

create policy "items_insert_own" on public.items
  for insert to authenticated
  with check ((select auth.uid()) = owner_id);

create policy "items_update_own" on public.items
  for update to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

create policy "items_delete_own" on public.items
  for delete to authenticated
  using ((select auth.uid()) = owner_id);

-- For a public read-only table, such as a catalog:
-- create policy "catalog_public_read" on public.catalog
--   for select to anon, authenticated using (true);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger items_set_updated_at
  before update on public.items
  for each row execute function public.set_updated_at();
