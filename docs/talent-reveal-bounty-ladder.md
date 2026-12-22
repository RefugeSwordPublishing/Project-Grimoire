---
title: Talent Reveal Bounty Ladder
project: Project Grimoire
folder: games/project-grimoire
version: 1.0
date: 2026-12-21
responds-to: docs/talent-reveal-bounty-ladder-REQUEST.md
depends-on: starter-chain-and-unlock-gate-spec.md v1.3 (sections 2, 4, 5, 6.2, 6.3, 7)
status: design accepted; as-built reconciliation in the appendix governs the build
---

# Talent Reveal Bounty Ladder

This file is Chat's v1.0 design (sections 0-7 below) followed by an **as-built reconciliation
appendix** (section A). The appendix governs where the design and the private Unity code conflict,
per the project rule that the code wins. Two things in particular are adapted there: the data model
(the code's chain is client-first and unlock-derived, with no server `story_chain` rows), and several
asks whose items or mechanics do not exist in the build.

---

## 0. Decisions, up front

**The reveal ladder is one chain, not a new system.** Sixteen reveals, each gated on the previous
reveal's key. Step 6 of the starter chain ends the funnel; reveal step 1 becomes available then. Each
reveal grants its key, which makes the next one available. No standing-board concept, no auto-accept.

**Every reveal bounty is one-shot.** It completes, grants, and retires. A repeatable bounty carrying an
Unlock reward would re-grant a key the player already has.

**Marksmanship gets no key and no slot.** Already true in the build: Marksmanship, Spellcasting and
Warfare are retired and surface in no UI. Keying a retired talent would create a key nothing can grant.

**Artificing and Inscription get keys and slots,** as reveal steps 15 and 16. Two net-new keys, with a
migration consequence (section 5).

**`talent_assembly` stays a feature gate with no talent row.** The as-built talent inventory is 15 (6
gathering, 9 crafting) and Assembly gates the quality-upgrade bench, not a tile.

**Slaying's ask is a compound,** kill plus deliver; see step 12 (adapted in the appendix).

---

## 1. Two conflicts in the source docs

**The themed NPCs already own most of these talents.** Resolution: the reveal bounty comes from the
practitioner; the recurring quest pool stays with the starter spec's section 7 givers. A reveal is a
one-time introduction to a craft, so the person who does that craft delivers it. The ongoing asks stay
as specified. This also pays for the thirteen portraits already in the pipeline.

**Two zone id spellings are in the build.** Any bounty with a zone target must bind the id the live
`ZoneData` carries, read off the asset, not copied from this doc. (As built: Grimwood Fringe `zone_1a`,
Saltmarsh Shore `zone_1b`, Ashfen Mire `ashfen_mire`; Mirefall Barrow is a dungeon under `ashfen_mire`.)

---

## 2. The ladder (Chat v1.0 order)

Chat's original order placed Guild at step 13. The accepted build moves Guild to the first Tier-2 slot
(step 8); see appendix A.2. The table below is Chat's original; A.3 is the authoritative built order.

### Tier 1
| # | Reveals | Key | Prereq | Giver | Ask | Grants |
|---|---|---|---|---|---|---|
| 1 | Trapping | `talent_trapping` | funnel end | Old Harl | kill 10 in Grimwood Fringe | `talent_trapping` |
| 2 | Tanning | `talent_tanning` | `talent_trapping` | Mother Odell | deliver 8 Rabbit Hide | `talent_tanning` |
| 3 | Dredging | `talent_dredging` | `talent_tanning` | Tamsin Kettle | deliver 6 cooked meals | `talent_dredging` |
| 4 | Tailoring | `talent_tailoring` | `talent_dredging` | Mother Odell | deliver 6 Rabbit Leather | `talent_tailoring` |
| 5 | Gleaning | `talent_gleaning` | `talent_tailoring` | Nessa Fen | gather 20 raw ingredients | `talent_gleaning` |
| 6 | Wayfarer's Exchange | `feature_exchange` | `talent_gleaning` | Halvard Quinn | deliver 4 Spun Thread | `feature_exchange` |
| 7 | Traveling Merchant | `feature_merchant` | `feature_exchange` | Halvard Quinn | deliver 10 Binding Stone | `feature_merchant` |

### Tier 2
| # | Reveals | Key | Prereq | Giver | Ask | Grants |
|---|---|---|---|---|---|---|
| 8 | Delving | `talent_delving` | `feature_merchant` | Wren | deliver 4 shaped hafts | `talent_delving` |
| 9 | Smelting | `talent_smelting` | `talent_delving` | Garrick Stone | deliver 12 tier-1 ore | `talent_smelting` |
| 10 | Runesmithing | `talent_runesmithing` | `talent_smelting` | Master Ilric | deliver 6 Bronze Bar | `talent_runesmithing` |
| 11 | Alchemy | `talent_alchemy` | `talent_runesmithing` | Hestia Vale | deliver 10 Rare Herb | `talent_alchemy` |
| 12 | Slaying | `talent_slaying` | `talent_alchemy` | Sera Thorne | kill 25 in Ashfen Mire **and** deliver 10 cooked meals | `talent_slaying` |
| 13 | Guild | `feature_guild` | `talent_slaying` | Corwin Ash | deliver a matched set of 4 leather armour pieces | `feature_guild` |
| 14 | Expeditions | `feature_expeditions` | `feature_guild` | Dune Marrow | clear Mirefall Barrow | `feature_expeditions` |

### Tier 3
| # | Reveals | Key | Prereq | Giver | Ask | Grants |
|---|---|---|---|---|---|---|
| 15 | Artificing | `talent_artificing` | `feature_expeditions` | Bramblewick | deliver 8 Sinew Cord | `talent_artificing` |
| 16 | Inscription | `talent_inscription` | `talent_artificing` | Brother Aldis | deliver 6 Vellum | `talent_inscription` |

---

## 3. Bounty copy

One offer line and one hand-in line each, in the giver's voice. (Hand-in copy has no surface in the
as-built quest board today; see appendix A.5. Offer copy becomes `displayDescription`.)

**1. Old Harl, Trapping.**
Offer: "You have been swinging at things in the Fringe. Fine. Swing at ten more and come back, and I will show you how to make them walk into it instead."
Hand-in: "Ten. Now stop chasing. A snare works while you sleep, which is more than you manage."

**2. Mother Odell, Tanning.**
Offer: "Bring me eight rabbit hides. Raw, not scraped, I will know the difference."
Hand-in: "Eight, and three of them butchered badly. The vat is yours now. You will learn to cut cleaner when it is your own work you are ruining."

**3. Tamsin Kettle, Dredging.**
Offer: "Six hot meals, love, and I am not fussy which. Feed the dock crew and they will let you borrow a net."
Hand-in: "They ate the lot and asked after you. Net is by the post. The water gives up more than the ground does, if you know where to drag."

**4. Mother Odell, Tailoring.**
Offer: "Six pieces of cured leather. You made the vat work, now make it work twice."
Hand-in: "Good enough to cut. Needle and awl are on the bench. Leather that fits is worth two that do not."

**5. Nessa Fen, Gleaning.**
Offer: "Twenty things pulled out of the ground, any twenty. I want to see whether you have started looking properly or you are still grabbing."
Hand-in: "Half of that was worth keeping, which is better than I expected. There are things growing out there that do not look like food and are worth more. I will show you what to watch for."

**6. Halvard Quinn, Wayfarer's Exchange.**
Offer: "Four lengths of spun thread. Not for me, for a buyer who wants to know whether you can produce to order."
Hand-in: "He took them and asked for more. That is the whole business. The Exchange is open to you; list what you have, and find out what people will actually pay."

**7. Halvard Quinn, Traveling Merchant.**
Offer: "Ten binding stones. The cart comes through on a circuit and it will not wait while you dig."
Hand-in: "Loaded and gone. The driver has your name now. He pays worse than the Exchange and he pays today, which suits some weeks better than others."

**8. Wren, Delving.**
Offer: "Four hafts. Proper ones, shaped, not sticks. My last pick handle snapped in the dark and I would rather not do that again."
Hand-in: "These will hold. Come down with me and I will show you where the copper runs. It is not hidden, it is just under things."

**9. Garrick Stone, Smelting.**
Offer: "Twelve ore. Bring it to the forge rather than the vendor, for once."
Hand-in: "Ore is rock until someone cooks it. Stand at the furnace and watch the colour. When you can read it you can pour, and when you can pour you stop buying bars."

**10. Master Ilric, Runesmithing.**
Offer: "Six bars of bronze. Clean ones. Slag ruins a cut before the first mark goes in."
Hand-in: "Acceptable. Metal will hold a rune where wood will not, which is why the good weapons are heavy. Sit. This takes longer to explain than to do."

**11. Hestia Vale, Alchemy.**
Offer: "Ten of the rare herb, and mind the roots. Torn roots are half-strength and I will still have to pay you."
Hand-in: "Whole, mostly. There is more in a plant than a cook can get out of it. The still is through there, and no, you cannot drink what comes off it first."

**12. Sera Thorne, Slaying.**
Offer: "Twenty-five dead in the Mire and ten cooked meals on my table. The meals are not a reward for the killing, they are how you come back from it."
Hand-in: "Twenty-five, and you are still standing, and my ward is fed. There is a way of fighting that treats a kill as a question of where and when. Learn it and you will need me less."

**13. Corwin Ash, Guild.**
Offer: "Four pieces of leather, matched. Same hide, same hand, same day. A full set, not four things that happen to be leather."
Hand-in: "Matched. I have been handing you work for a season and you have not once brought me a half-order. People form companies on less. There is a hall that will take your name, if you want it on something."

**14. Dune Marrow, Expeditions.**
Offer: "Mirefall Barrow. Go down, come up, and tell me what is worth carrying out. I will price the rest off your description."
Hand-in: "You have a clearer eye than the last four. There is money in going where nobody is going, and I can put a crew behind you. Standing arrangement, if you want it."

**15. Bramblewick, Artificing.**
Offer: "Eight sinew cords. Drawn, not twisted from scraps. I can tell by the feel and so can a bow."
Hand-in: "Drawn clean. A limb is wood and a bow is wood plus everything else, and the everything else is the part worth knowing. Bring your axe, we start at the tree."

**16. Brother Aldis, Inscription.**
Offer: "Six sheets of vellum. Even thickness. Ink pools where the hide is thin and the whole page is wasted."
Hand-in: "These will take a line. Most of what is written here is copied, and copying is how you learn what is worth writing. Start at the desk by the window; the light is better and you will need it."

---

## 4. Data shape (Chat's model; superseded by A.1)

Chat modelled the ladder as a server-row chain (`chain_id='reveal'`, insert-next-on-hand-in). The
as-built code has no such rows; see appendix A.1 for the model actually used.

---

## 5. Migration consequence of the two new keys

`talent_artificing` and `talent_inscription` did not exist before. Adding them means:
1. Two new constants in `UnlockKeys` (done 2026-12-21).
2. Both strings appended to the 074 backfill array (done 2026-12-21).
3. A one-off migration granting both to every `onboarding_complete` account (079, written 2026-12-21,
   held with 074 until the grant path is live and Dustin gives the go).

---

## 6. Acceptance criteria

See Chat's original list in the request doc. The appendix notes which criteria change under the as-built
model (notably: the zone-filtered-kill criteria for steps 1 and 12 cannot be met by the quest engine and
are adapted; the "exactly one reveal bounty offered" criterion holds because the chain is linear).

---

## 7. Guild gating

Chat gated Guild at step 13 and flagged that a new player invited by a friend could not join until deep
in Tier 2. Accepted resolution: **move Guild to the first Tier-2 slot (step 8)**, keeping it gated (the
hall never opens before the content) while an invited player only needs to clear Tier 1. Existing guild
members stay grandfathered via the unconditional `feature_guild` clause in 074. See A.3 for the built order.

---

# Appendix A. As-built reconciliation (governs the build)

## A.1 Data model: client-first, unlock-derived (no server chain rows)

`StoryChainManager` stores no step rows. It derives the active step purely from which unlock keys are
granted. The reveal ladder reuses this idea without any new table: a reveal bounty is a `QuestDefinition`
with `cadence = Bounty` and a `prerequisiteUnlockKey`. The sequence is emergent:

> A reveal bounty is OFFERED iff `onboarding_complete` is true AND (`prerequisiteUnlockKey` is empty OR
> that key is granted) AND the bounty's own Unlock-reward key is NOT yet granted.

Because the chain is linear (each prereq = the previous reveal's granted key), exactly one reveal bounty
is eligible at a time. Claiming it grants its key (existing `QuestRewardType.Unlock` -> `grant_unlock`
path) and, by removing it from the eligible set, makes the next one appear. Legacy/established accounts
already hold every reveal key, so none are offered to them.

Bounty cadence is one-shot: not drawn from the weighted Daily/Weekly pool, no reset window, not counted
against the accept caps, retires permanently on claim.

## A.2 Guild moved to step 8

Accepted per section 7. In the emergent model this is just a re-pointing of prerequisite keys; no
reorder machinery exists to touch.

## A.3 Authoritative built order and item/mechanic bindings

Items and ids below are bound to real `ItemData` / `ZoneData` / enums in the build. Rows marked ADAPTED
deviate from Chat's ask because the referenced item or mechanic does not exist in the engine.

| # | Reveals | Key granted | Prereq key | Giver | Built ask | Notes |
|---|---|---|---|---|---|---|
| 1 | Trapping | `talent_trapping` | (empty) | Old Harl | DefeatEnemies, Beast, x10 | ADAPTED: no zone-filtered kill quest type; `DefeatEnemies` filters by faction. Grimwood is where the player already is. |
| 2 | Tanning | `talent_tanning` | `talent_trapping` | Mother Odell | Deliver `Rabbit Pelt` x8 | FIX: "Rabbit Hide" is the Tanning OUTPUT; the raw feeder from Trapping is `Rabbit Pelt`. |
| 3 | Dredging | `talent_dredging` | `talent_tanning` | Tamsin Kettle | Deliver `Simple Stew` x6 | ADAPTED: delivery targets one item; "cooked meals" -> the tier-1 meal. |
| 4 | Tailoring | `talent_tailoring` | `talent_dredging` | Mother Odell | Deliver `Rabbit Hide` x6 | FIX: "Rabbit Leather" does not exist; cured Tanning output is `Rabbit Hide`. |
| 5 | Gleaning | `talent_gleaning` | `talent_tailoring` | Nessa Fen | Gather `Common Herb` x20 | "raw ingredients" -> a real Foraging output. |
| 6 | Exchange | `feature_exchange` | `talent_gleaning` | Halvard Quinn | Deliver `Plain Thread` x4 | FIX: "Spun Thread" does not exist; tier-1 thread is `Plain Thread`. |
| 7 | Merchant | `feature_merchant` | `feature_exchange` | Halvard Quinn | Deliver `Binding Stone` x10 | exact. |
| 8 | Guild | `feature_guild` | `feature_merchant` | Corwin Ash | Deliver `ArmorType.Leather` x4, maxQuality Rough | MOVED here. Category delivery via `deliverArmorType`. |
| 9 | Delving | `talent_delving` | `feature_guild` | Wren | Deliver `Pine Haft` x4 | "shaped hafts" -> tier-1 haft (Timber Shaping, open since funnel). |
| 10 | Smelting | `talent_smelting` | `talent_delving` | Garrick Stone | Deliver `Copper Ore` x12 | "tier-1 ore" -> Delving's `Copper Ore`. |
| 11 | Runesmithing | `talent_runesmithing` | `talent_smelting` | Master Ilric | Deliver `Bronze Bar` x6 | exact. |
| 12 | Alchemy | `talent_alchemy` | `talent_runesmithing` | Hestia Vale | Deliver `Rare Herb` x10 | exact. |
| 13 | Slaying | `talent_slaying` | `talent_alchemy` | Sera Thorne | DefeatEnemies, any, x25 | ADAPTED: no zone-filtered kill and no compound ask; the meal half of the compound is dropped (kept in copy flavour). |
| 14 | Expeditions | `feature_expeditions` | `talent_slaying` | Dune Marrow | CompleteDungeon, Mirefall Barrow | exact (bind dungeon id off the asset). |
| 15 | Artificing | `talent_artificing` | `feature_expeditions` | Bramblewick | Deliver `Plain Thread` x8 | ADAPTED: "Sinew Cord" does not exist; substituted the bowstring material (a bow is "wood plus everything else"). Candidate to revisit. |
| 16 | Inscription | `talent_inscription` | `talent_artificing` | Brother Aldis | Deliver `Vellum` x6 | exact (Vellum is a Tanning output, open since step 2). |

## A.4 Schema changes (done 2026-12-21, compile-verified)

- `UnlockKeys`: added `Artificing`, `Inscription`; both appended to `All` and to the 074 backfill array.
- `QuestDefinition`: added `QuestCadence.Bounty` (appended last) and `string prerequisiteUnlockKey`.
- Migration 079 written (held) to grant the two new keys to established accounts.

## A.5 Remaining build (as of 2026-12-21)

- `QuestManager`: load reveal bounties (own Resources folder), compute the eligible set per A.1, surface
  as offers outside the Daily/Weekly pool and accept caps, reuse the existing accept-to-pin, delivery-
  consume, and Unlock-reward-grant paths.
- `CreateRevealBounties` editor tool: author the 16 assets per A.3 into their own Resources folder.
- `QuestBoardUI`: a reveal-bounty offers section, added surgically (the board is skinned; no re-bake).
- Hand-in copy from section 3 has no surface on the board today; either add a one-line claim beat or
  accept offer-copy only for v1.
- `CategoryTalentPanelUI`: when a locked talent's reveal bounty is the active eligible step, its tile
  caption reads the giver's name ("ASK MOTHER ODELL") instead of "LOCKED".
- Key the 12 talents (10 Tier-1/2 + Artificing + Inscription) LAST, only once the grant path is live,
  or they lock for new accounts with no way to earn them.
