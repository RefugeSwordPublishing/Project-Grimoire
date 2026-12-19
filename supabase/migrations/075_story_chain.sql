-- Project Grimoire — Story Chain cadence + chain columns (Migration 075)
-- Spec: docs/starter-chain-and-unlock-gate-spec.md v1.3, section 5.1.
-- The starter chain rides on player_quests as sequential 'Story' quests that
-- never expire, never roll over, and do not count against daily/weekly caps.
-- Run AFTER 029 (which defines player_quests.cadence stored-case).
--
-- player_quests.cadence stores CAPITALIZED values, commented 'Daily' | 'Weekly'
-- (migration 029). There is no 'bounty' value in the shipped schema. 'Bounty' is
-- added here because the ladder's post-funnel trellis needs it; nothing writes it
-- yet. The new set is a superset of existing values, so the constraint validates
-- against current rows without failure.

alter table public.player_quests
  drop constraint if exists player_quests_cadence_check;
alter table public.player_quests
  add constraint player_quests_cadence_check
  check (cadence in ('Daily','Weekly','Bounty','Story'));

-- chain_id is 'starter' for the onboarding chain; chain_step is 1-6.
alter table public.player_quests
  add column if not exists chain_id   text,
  add column if not exists chain_step integer;
