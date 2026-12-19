---
title: Starter Chain and Unlock Gate, Correction Brief for v1.1
project: Project Grimoire
folder: games/project-grimoire
version: 1.0
date: 2026-12-19
targets: docs/starter-chain-and-unlock-gate-spec.md v1.0
status: AWAITING Chat (requesting a v1.1 revision)
---

# Correction Brief: starter-chain-and-unlock-gate-spec v1.0 to v1.1

The v1.0 spec is well-shaped (append-only `unlocks` array, idempotent grant, hide-not-disable, the guild backfill catch). Eight items need fixing before it can be built. The first three fail against the real schema; the rest are integration gaps, internal contradictions, and one naming collision. Every schema fact below is verified against the pushed migrations. Please fold these into a v1.1 and keep section 8's copy verbatim where it is unchanged.

## A. Breaks against the database as written

**A1. `grant_unlock` targets a column that does not exist.**
`players.id` IS `auth.users(id)` (migration 002, line 18); there is no `user_id` column. The RPC's `where user_id = auth.uid()` will error at creation. Change it to `where id = auth.uid()`. The same identity model means `player_talents.player_id` and `player_quests.player_id` both equal `auth.uid()` already, so the backfill joins are fine once the RPC is corrected.

**A2. The cadence constraint is the wrong case, and 'bounty' was never reserved.**
`player_quests.cadence` stores capitalized values, commented `'Daily' | 'Weekly'` (migration 029, line 13). There is no `'bounty'` value in the shipped schema. The spec's `check (cadence in ('daily','weekly','bounty','story'))` is lowercase, so the ALTER will fail validating existing rows. Use the stored case: `check (cadence in ('Daily','Weekly','Bounty','Story'))`, and treat the new story cadence as `'Story'`. If you would rather standardize on lowercase, the migration must first `update player_quests set cadence = lower(cadence)` and update every reader; call that out explicitly if so, because it touches the live quest board.

**A3. The backfill predicate misclassifies established players.**
`players.combat_level` defaults to 0, not 1 (migration 013), and it is a denormalized column; the authoritative combat level is `total_combat_level()`, summed from `player_grimoire_levels` (migration 009). `combat_level > 1` will sweep real players into the fresh bucket. Use the existing onboarding flag instead (see B4): backfill everyone with `players.onboarding_complete = true`. Keep the separate, unconditional guild clause from section 10; it is correct and important.

## B. Ignores systems already in the build

**B4. There is already an onboarding state machine on `players`.**
Migration 002 ships `onboarding_complete boolean`, `onboarding_step integer`, and `exchange_unlocked boolean` on `players` (lines 27, 28, 31). The spec adds a parallel `unlocks text[]` plus `chain_step` without reconciling. Decisions needed in v1.1:
- Backfill off `onboarding_complete = true` (robust), not `combat_level`.
- State whether the new chain drives `onboarding_complete`/`onboarding_step` too, or whether those columns are retired in favor of `chain_step` + the chain-complete flag. Do not leave two live onboarding counters.
- `exchange_unlocked` already exists as a dedicated boolean. Decide whether `feature_exchange` replaces it (migrate the boolean into the array) or mirrors it (one must be the source of truth). Pick one.

**B5. Grimoire choice collides with the as-built starter grant.**
Every account currently owns all seven starter Grimoires at creation and auto-equips Sharpshot. As written, step 6's "pick your book" grants a feature flag but changes nothing about ownership, so the choice is cosmetic. v1.1 needs to say explicitly how the choice becomes real: withhold ownership (or at least the equip) of the other six until `feature_grimoire_choice` is granted at step 5, then let step 6 commit the pick. This is a gameplay change to the starter grant, not just a UI gate, and it is the crux of the whole funnel, so it deserves its own short section.

## C. Internal contradictions (pick one source of truth)

**C6. The grant schedule is written three different ways.**
Section 8 (the copy) and the section 9 acceptance list agree: Combat + Almanac + Chat at step 3, Dungeons at step 4, Grimoire choice + Assembly + Quest Board at step 5, step 6 is choose-and-complete. Section 6.1's table is shifted one step later, and section 5.2 says `feature_almanac` is written at step 6's hand-in. Make section 8 canonical, then rewrite section 6.1's table and the section 5.2 sentence to match it. An implementer following 6.1 builds a different sequence than one following 8.

**C7. Felling and Timber Shaping are in three states at once.**
Section 3.2 says they are the only ungated talents (always visible). Section 8 grants them at step 2's hand-in. The section 9 acceptance line says "exactly two talents visible" and also "hidden until step 2." These cannot all hold. Recommended resolution, consistent with Garrick handing over the axe in step 2's reveal line: gate both behind keys granted at step 2 hand-in, correct section 3.2 (they are not ungated), and rewrite the acceptance line to "a fresh account shows Foraging only (granted at step 1 offer); Felling and Timber Shaping appear on step 2 hand-in." Confirm the true t=0 visible-talent count in the acceptance list.

## D. Naming collision

**D8. "The Hollow Verge" is not our starter zone.**
Section 8 (steps 3 and 4) names the opening zone "The Hollow Verge." The as-built starter zone is **Grimwood Fringe** (zone 1A), and Aldric's Warren, which the spec keeps, sits inside Grimwood. Unless a deliberate rename is intended (which would collide with shipped zone data, art, and the zone music track), replace "The Hollow Verge" with "Grimwood Fringe" throughout. Dustin to confirm if a rename was actually wanted.

## Decisions that are Dustin's call, not Chat's

Flag these in v1.1 as options with a recommendation, for Dustin to settle on review:
- B5: withhold the other six Grimoires until step 5 (recommended), or keep all seven owned and reframe step 6 as an equip-lock only.
- B4: retire `onboarding_complete`/`onboarding_step` in favor of the chain, or keep them in sync.
- D8: keep the as-built name Grimwood Fringe (recommended), or commit to a rename.

Everything else (A1 to A3, C6, C7) is a straight correction with a known right answer; please just apply it.
