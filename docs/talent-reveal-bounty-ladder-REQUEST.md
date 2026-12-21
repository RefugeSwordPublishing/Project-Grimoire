---
title: Talent Reveal Bounty Ladder, Design Request
for: Chat (design)
from: Claude Code
date: 2026-12-21
related: starter-chain-and-unlock-gate-spec.md v1.3 (sections 6.2, 6.3, 7), onboarding-unlock-ladder.md
---

# Talent Reveal Bounty Ladder, Design Request

## Why this exists

The starter chain and unlock gate shipped. Talents now gate on an unlock key: a keyed talent
shows only once its key is granted, and a locked talent renders greyed with a LOCKED caption
(changed from hide-entirely on 2026-12-21). The four chain talents are keyed and granted by the
funnel, Foraging and Cookery at step 1, Felling and Timber Shaping at step 2.

The gap is the Tier-1 and Tier-2 bands. Sections 6.2 and 6.3 name ten more talents that are meant
to be "bounty-revealed," yet nothing grants their keys. Verified against the live project: no asset
and no script references any of `talent_trapping`, `talent_tanning`, `talent_dredging`,
`talent_tailoring`, `talent_gleaning`, `talent_delving`, `talent_smelting`, `talent_runesmithing`,
`talent_alchemy`, or `talent_slaying`. Until a bounty grants each key, keying those talents would
lock them permanently for a new account, so they stay unkeyed for now (visible once the funnel
ends) and the real fix is to author the reveal bounties.

This request asks you to design that ladder so Claude Code can build it.

## The grant mechanism, already built, do not redesign

- A quest or bounty carries an Unlock reward. On hand-in the client grants the key, reconciles from
  the server, and plays the reveal. One quest may carry several Unlock rewards.
- Granting a talent key makes its tile appear and ungreys live, with no reopen. Granting a feature
  key reveals that feature's nav entry and its Almanac ladder row.
- The Almanac shows one row per granted unlock, so each reveal also lands there as a record of what
  the player has opened.

## Keys in play (exact strings)

Talents: `talent_trapping`, `talent_tanning`, `talent_dredging`, `talent_tailoring`,
`talent_gleaning`, `talent_delving`, `talent_smelting`, `talent_runesmithing`, `talent_alchemy`,
`talent_slaying`.

Features that interleave in the same bands: `feature_exchange`, `feature_merchant` (Tier 1),
`feature_guild`, `feature_expeditions` (Tier 2).

## Hard constraints from the shipped spec

1. Order is fixed and each entry is gated behind the one before it. Tier 1 runs Trapping, Tanning,
   Dredging, Tailoring, Gleaning, Exchange, Merchant. Tier 2 runs Delving, Smelting, Runesmithing,
   Alchemy, Slaying, Guild, Expeditions.
2. Feeder rule: no crafting talent is revealed before the talent that feeds it. Trapping (hide
   source) precedes Tanning (consumes hide), Dredging (fibre) precedes Tailoring (Spun Thread),
   Delving (ore) precedes Smelting, Smelting precedes Runesmithing, and so on down both bands.
3. NPC owners already defined in section 7: Nessa Fen owns Foraging, Gleaning, and Dredging asks;
   Sera Thorne owns Cookery, Alchemy, and Slaying asks; Corwin Ash owns Exchange and Merchant; Dune
   Marrow owns dungeon, trophy, and upgrade-component asks. Assign owners for the rest.
4. The Quest Board is open from step 5, so the first Tier-1 bounty can appear the moment the funnel
   ends.

## What to design (the deliverable)

A buildable table with one row per reveal across both bands, each row giving:

- The talent or feature it reveals, with its key.
- The prerequisite that makes the bounty visible, which is the previous key in the order; the first
  Tier-1 bounty is visible at funnel end.
- The owning NPC.
- The ask, one of deliver, gather, craft, or kill, with the item or target and a quantity, drawn
  only from systems the player already has open at that point so the feeder rule holds.
- The Unlock reward key or keys the hand-in grants.
- Bounty copy in each NPC's voice (the voices are in section 7).

Alongside the table, settle two mechanics:

- How the first Trapping bounty reaches the board at funnel end, either an auto-insert like step 1
  or a standing board entry that is always present once `onboarding_complete` is true.
- Whether each reveal bounty is one-shot (completes, grants, retires) or repeatable.

## Open questions to settle

1. Three talents have no key and no ladder slot today: Artificing, Inscription, and Marksmanship. Do
   they get keys and a band position, or stay always open? Marksmanship reads as combat-side,
   Inscription and Artificing are crafting.
2. `talent_assembly` is a key with no talent asset and appears to gate a crafting bench rather than
   a tile. Confirm it stays a feature gate and needs no talent row here.
3. Slaying is marked combat-fed and sits late in Tier 2 behind a stocked kitchen. Confirm its ask
   and the kill tier it wants.

## Not in scope

Leave the grant RPC, the gate, and the Almanac as they are. Do not touch the four chain talents.
This request covers the content, order, and placement of the reveal bounties only.
