-- 080_reset_player_function.sql
-- Admin playtest tool: reset a player to a fresh new-player state.
--
-- Full wipe (matches the manual Nishtana wipe run 2026-12-27): deletes the player's
-- rows across every player-scoped progression / economy / social table, then resets
-- the players row to new-player defaults (keeping username + security Q/A).
--
-- Deliberately does NOT touch shared / global content: chat_messages, chat_mentions,
-- bug_reports, nor guild-authored content (guild_announcements, guild_merchant_listings,
-- guild_name_votes, guild_tax_votes). If a player left those behind, they orphan harmlessly.
--
-- SECURITY DEFINER + EXECUTE granted ONLY to service_role, so no game client (anon /
-- authenticated) can call it. Invoke from an admin surface (Management API, an edge
-- function with an admin secret, or the service_role key):
--   select reset_player_by_username('Nishtana');
--   select reset_player('fca8f594-...');
--
-- When new player-scoped tables are added later, extend the delete list in a new migration.

create or replace function public.reset_player(p_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (select 1 from players where id = p_id) then
    raise exception 'reset_player: no player with id %', p_id;
  end if;

  -- economy
  delete from exchange_auctions          where seller_id = p_id;
  delete from exchange_store_listings    where seller_id = p_id;
  delete from exchange_buy_orders        where buyer_id  = p_id;
  delete from exchange_pending_earnings  where player_id = p_id;
  delete from exchange_watchlist         where player_id = p_id;
  delete from pending_transfers          where from_player = p_id or to_player = p_id;

  -- guild participation (ballots / contributions / requests before membership)
  delete from guild_vote_ballots         where player_id = p_id;
  delete from guild_bounty_contributions where player_id = p_id;
  delete from guild_join_requests        where player_id = p_id;
  delete from guild_members              where player_id = p_id;

  -- social / lobby / notifications
  delete from player_friendships         where requester_id = p_id or addressee_id = p_id;
  delete from player_blocks              where blocker_id = p_id or blocked_id = p_id;
  delete from chat_read_state            where player_id = p_id;
  delete from notification_log           where player_id = p_id;
  delete from lobby_member_state         where player_id = p_id;
  update boss_lobby set player_2_id = null where player_2_id = p_id;
  update boss_lobby set player_3_id = null where player_3_id = p_id;
  delete from boss_lobby                 where host_id = p_id;

  -- progression / inventory / state
  delete from player_active_buffs        where player_id = p_id;
  delete from player_bestiary            where player_id = p_id;
  delete from player_currency            where player_id = p_id;
  delete from player_entitlements        where player_id = p_id;
  delete from player_equipment           where player_id = p_id;
  delete from player_expeditions         where player_id = p_id;
  delete from player_grimoire_levels     where player_id = p_id;
  delete from player_grimoires           where player_id = p_id;
  delete from player_inventory           where player_id = p_id;
  delete from player_notice_state        where player_id = p_id;
  delete from player_quests              where player_id = p_id;
  delete from player_settings            where player_id = p_id;
  delete from player_slaying_tasks       where player_id = p_id;
  delete from player_stat_bonuses        where player_id = p_id;
  delete from player_stats               where player_id = p_id;
  delete from player_talents             where player_id = p_id;

  -- reset the players row to new-player defaults (unlocks + merchant_purchases are text[])
  update players set
    onboarding_complete  = false,
    onboarding_step      = 0,
    unlocks              = '{}'::text[],
    merchant_purchases   = '{}'::text[],
    grimoire_equipped    = null,
    grimoire_swapped_at  = null,
    combat_level         = 0,
    exchange_unlocked    = false,
    exchange_first_visit = true,
    badge                = null
  where id = p_id;

  return p_id;
end;
$$;

create or replace function public.reset_player_by_username(p_username text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare v_id uuid;
begin
  select id into v_id from players where lower(username) = lower(p_username);
  if v_id is null then
    raise exception 'reset_player_by_username: no player named %', p_username;
  end if;
  return public.reset_player(v_id);
end;
$$;

-- Lock down: service_role / admin only. No game client may call these.
-- Supabase default privileges grant EXECUTE to anon + authenticated per-role, so revoking
-- from PUBLIC alone is NOT enough; revoke from those roles explicitly.
revoke all on function public.reset_player(uuid)              from public, anon, authenticated;
revoke all on function public.reset_player_by_username(text)  from public, anon, authenticated;
grant execute on function public.reset_player(uuid)             to service_role;
grant execute on function public.reset_player_by_username(text) to service_role;
