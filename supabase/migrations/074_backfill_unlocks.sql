-- Project Grimoire — Backfill Unlocks for existing accounts (Migration 074)
-- Spec: docs/starter-chain-and-unlock-gate-spec.md v1.3, section 1.3.
-- Grant the full key set to accounts that are demonstrably past onboarding, so
-- players who already opened systems before the gate existed keep access.
-- Run AFTER 073_player_unlocks.sql.
--
-- PREDICATE IS onboarding_complete, NOT combat_level. players.combat_level
-- defaults to 0 and is denormalized (migration 013); the authoritative value is
-- total_combat_level() summed from player_grimoire_levels (009). A combat_level
-- predicate would sweep established players into the fresh bucket.

with all_keys as (
  select array[
    'talent_felling','talent_timber_shaping','talent_foraging','talent_cookery',
    'talent_trapping','talent_tanning','talent_dredging','talent_tailoring',
    'talent_gleaning','talent_delving','talent_smelting','talent_runesmithing',
    'talent_alchemy','talent_slaying','talent_assembly','talent_artificing','talent_inscription',
    'feature_combat','feature_dungeons','feature_grimoire_choice','feature_almanac',
    'feature_bestiary','feature_quest_board','feature_exchange','feature_merchant',
    'feature_guild','feature_expeditions','feature_ascension','feature_chat'
  ]::text[] as k
)
update public.players p
   set unlocks = (
     select array(select distinct unnest(p.unlocks || a.k)) from all_keys a
   )
 where p.onboarding_complete = true;

-- Guild was never gated, so anyone in a guild keeps access regardless of
-- onboarding state. Separate and unconditional on purpose: taking guild access
-- away from a live member would be a silent regression (see spec section 10).
update public.players p
   set unlocks = case
         when p.unlocks @> array['feature_guild'] then p.unlocks
         else p.unlocks || array['feature_guild']
       end
 where exists (
   select 1 from public.guild_members gm where gm.player_id = p.id
 );

-- Exchange already has a dedicated boolean; carry it into the array so the array
-- becomes the single source of truth (spec section 11).
update public.players p
   set unlocks = case
         when p.unlocks @> array['feature_exchange'] then p.unlocks
         else p.unlocks || array['feature_exchange']
       end
 where p.exchange_unlocked = true;
