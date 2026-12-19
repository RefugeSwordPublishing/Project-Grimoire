-- Project Grimoire — Commit Grimoire Choice swap (Migration 076)
-- Spec: docs/starter-chain-and-unlock-gate-spec.md v1.3, section 12.1.
-- Step 6 of the starter chain commits the player's Grimoire pick as an actual
-- SWAP, not a second grant: the owned count stays at one so Total Combat Level
-- stays at 1 coming out of the funnel (owning two would inflate TCL to 2).
-- Run AFTER 073_player_unlocks.sql (reads players.unlocks).
--
-- Two arguments: the chosen Grimoire's stable id and its path. Path is passed in
-- because player_grimoire_levels.path is NOT NULL (migration 009) and there is no
-- grimoire catalog table in the DB to look it up from.

create or replace function public.commit_grimoire_choice(p_grimoire_id text, p_path text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_player uuid := auth.uid();
  v_owned  integer;
  v_level  integer;
begin
  if not exists (
    select 1 from public.players
     where id = v_player and unlocks @> array['feature_grimoire_choice']
  ) then
    raise exception 'commit_grimoire_choice: choice not unlocked';
  end if;

  select count(*) into v_owned
    from public.player_grimoires where player_id = v_player;

  if v_owned <> 1 then
    raise exception 'commit_grimoire_choice: expected exactly 1 owned Grimoire, found %', v_owned;
  end if;

  -- Carry the funnel's earned level across to the chosen book.
  -- The column is combat_level (migration 009), not level.
  select combat_level into v_level
    from public.player_grimoire_levels where player_id = v_player;

  if exists (
    select 1 from public.player_grimoires
     where player_id = v_player and grimoire_id = p_grimoire_id
  ) then
    return;  -- player re-picked Sharpshot; nothing to exchange
  end if;

  delete from public.player_grimoire_levels where player_id = v_player;
  delete from public.player_grimoires      where player_id = v_player;

  insert into public.player_grimoires (player_id, grimoire_id)
  values (v_player, p_grimoire_id);

  -- path is required; peak_level (migration 067) carries with combat_level so
  -- ascension's peak tracking stays consistent with the carried progress.
  insert into public.player_grimoire_levels (player_id, grimoire_id, path, combat_level, peak_level)
  values (v_player, p_grimoire_id, p_path, coalesce(v_level, 1), coalesce(v_level, 1));

  -- Repoint the equipped Grimoire; otherwise it still names the deleted Sharpshot.
  update public.players
     set grimoire_equipped = p_grimoire_id
   where id = v_player;
end;
$$;

revoke all on function public.commit_grimoire_choice(text, text) from public;
grant execute on function public.commit_grimoire_choice(text, text) to authenticated;
