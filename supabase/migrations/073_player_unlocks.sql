-- Project Grimoire — Progressive Unlock Gate (Migration 073)
-- Spec: docs/starter-chain-and-unlock-gate-spec.md v1.3, sections 1.1 and 1.2.
-- One flat text[] of granted unlock keys on players (talent_* and feature_*),
-- append-only, read as a set on session load. Follows the proven
-- players.merchant_purchases text[] pattern (migration 031).
-- Run AFTER 002_auth_schema.sql.

-- ── Column ──────────────────────────────────────────────────────────────────
alter table public.players
  add column if not exists unlocks text[] not null default '{}'::text[];

-- GIN covers the only query shape that matters: unlocks @> array['x'].
create index if not exists players_unlocks_gin
  on public.players using gin (unlocks);

-- ── Grant RPC ───────────────────────────────────────────────────────────────
-- players.id IS auth.users(id) (migration 002); there is no user_id column.
-- Idempotent by construction; returns the full post-grant array so the client
-- reconciles its local set in one round trip. Clients never write players.unlocks
-- directly; RLS keeps the column read-only to the anon/authenticated client.
create or replace function public.grant_unlock(p_key text)
returns text[]
language plpgsql
security definer
set search_path = public
as $$
declare
  v_unlocks text[];
begin
  if p_key is null or length(trim(p_key)) = 0 then
    raise exception 'grant_unlock: key required';
  end if;

  update public.players
     set unlocks = case
           when unlocks @> array[p_key] then unlocks
           else unlocks || p_key
         end
   where id = auth.uid()
  returning unlocks into v_unlocks;

  if v_unlocks is null then
    raise exception 'grant_unlock: no player row for caller';
  end if;

  return v_unlocks;
end;
$$;

revoke all on function public.grant_unlock(text) from public;
grant execute on function public.grant_unlock(text) to authenticated;
