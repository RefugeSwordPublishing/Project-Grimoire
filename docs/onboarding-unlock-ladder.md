# Project Grimoire, Onboarding & Progressive Unlock Ladder
### Version 1.0 · 2026-12-19

---

## Why this exists

Play-testing surfaced two distinct new-player problems:

- **Lack of direction:** "what do I do next?" The player lands in the hub with every system available and no single next step.
- **Overwhelm:** too many tabs, talents, zones, and features visible at once.

This doc defines a hard-locked, story-driven onboarding that solves both. One guide NPC runs the early game as a chain of bounties. Each bounty gives one clear next step, justifies one unlock in fiction, and teaches one system in isolation.

**This supersedes `docs/onboarding-flow.md` (v0.1).** That spec described a soft, fully skippable, under-5-minute intro whose philosophy was "everything is revealed naturally through play" with all systems available from the start. The new direction is the opposite: hard locks throughout, a non-skippable survival funnel, and systems that do not exist in the UI until a bounty reveals them. The old doc's Step 1 (world panels), Step 3 (first-combat tutorial), and Step 4 (Grimoire choice) are reused as building blocks below; its Step 5 ("natural tooltips take over, everything available") is replaced by this ladder.

---

## Three locked design decisions

1. **Pre-equipped starter, free choice after the funnel.** The player does not pick from 7 Grimoires cold. The Ambush uses a fixed starter (Sharpshot / Warden, which matches the existing Bowstring first-combat tutorial and the current default equip). After the first dungeon, the mentor opens the other six paths with this beat:
   > *"You handled yourself out there. But I feel like you might be gifted in other ways."*
   Only then does the 7-way Grimoire selection appear, and free swapping unlocks.
2. **Universal early crafting.** "A proper weapon" is one universal wood-based craft (Felling + Timber Shaping) for every player, so the funnel is path-agnostic. Path-specific crafting (Runesmithing for metal, etc.) unlocks later in Tier 2, not during onboarding.
3. **Story beats drive every unlock.** A guide NPC hands the next step as a named bounty; completing it is what lifts the hard lock. Talent/combat levels set the floor, the bounty is the key.

---

## The golden rule

**A system is not in the UI until its bounty reveals it.** Nav tabs appear one at a time. No greyed-out teaser tabs, no visible-but-locked zones during the funnel. The nav bar literally grows as the player progresses. This is stricter than Melvor (which shows all skills from the start): we hide, we do not grey.

---

## The onboarding ladder (Phases 0 to 5)

Mentor: **Garrick Stone**, cast as the recurring survival guide (he is already a quest giver, so no new NPC is invented).

| Phase | Beat | Unlocks (hard-locked until here) | Teaches |
|---|---|---|---|
| **0. The Refuge** (reuse old Step 1) | Atmospheric world panels | Starting path only (pre-equipped) | Fiction, tone |
| **1. The Ambush** (reuse old Step 3) | Scripted, unloseable fight in Grimwood Fringe with the pre-equipped Sharpshot bow | Combat view + Bowstring mechanic | Tap/draw/release, the hook |
| **2a. "Something to eat"** | Gather forage at a node | **Foraging** | The gather loop + Attunement choice |
| **2b. "A warm meal"** | Cook and eat to heal | **Cookery** | Sustain + the idle tick |
| **2c. "A proper weapon"** | Fell wood, craft the first upgraded weapon | **Felling + Timber Shaping** | The craft loop |
| **3. First Hunt** | Clear several Grimwood encounters with crafted gear | Idle/offline combat + the While-You-Were-Away surface | The core loop + idle payoff |
| **4. The First Door** | Clear **Aldric's Warren** (Grimwood's dungeon, rec. lvl 8) | The clear reveals free Grimoire choice (the "gifted in other ways" beat) and unlocks **Saltmarsh Shore** | Dungeons as capstones |
| **5. Open up** | Rail softens to a trellis | Hands direction to the existing Almanac "unlocks ahead" ladder + Expeditions | Self-directed play |

The combat-first opening is deliberate: the hub already tells players "start with combat, clearing zones raises your Combat Level." We lean into that, and the survival funnel reframes gathering as "so you survive the next fight," not as a detour.

---

## Post-funnel unlock cadence (the trellis)

After Aldric's Warren, the remaining 11 non-combat talents and the major features unlock as their own giver bounties, tied to when they first matter. By the end of Tier 2 all 15 talents are revealed; Tier 3 and up is depth, not new tabs.

| Band | Zones (TCL floor) | Talents revealed by a bounty here | Features revealed |
|---|---|---|---|
| **Tier 1 rest** | Saltmarsh Shore (1) | Trapping, Dredging, Gleaning; Tanning + Tailoring (leather/cloth armour) | Wayfarer's Exchange (goods to sell), full Quest board |
| **Tier 2** | Ashfen Mire (21), Ironspine Reaches (35) | Delving + Smelting + Runesmithing (metal gear); Alchemy (coatings/potions); Slaying talent | Guild (currently ungated, gate it here), per-zone Expeditions |
| **Tier 3+** | Dreadhollow (51), Cinderpeak (60), Veilborn (91), Shattered Citadel (91), Ashenwold (141), Elder Reaches (141) | Artificing, Inscription (utility/advanced) | Slaying Bounty Board (Slaying 50), Grimoire Ascension (endgame) |

Zones stay hard-gated by their Total Combat Level floor **plus** the prior zone's capstone-dungeon clear. One open balance note: TCL is the sum of all owned Grimoire levels, and the player owns all 7, so the unlock gate must key on the capstone bounty, not on raw TCL alone, or the floors will behave oddly once multiple Grimoires are leveled.

### As-built reference (zones and dungeons)

| Zone | zoneId | Tier | TCL floor | Dungeon (rec. lvl) |
|---|---|---|---|---|
| Grimwood Fringe (START) | zone_1a | 1 | 1 | Aldric's Warren (8) |
| Saltmarsh Shore | zone_1b | 1 | 1 | Crestfall Cove (12) |
| Ashfen Mire | ashfen_mire | 2 | 21 | Mirefall Barrow (25) |
| Ironspine Reaches | ironspine_reaches | 2 | 35 | Warden's Folly (25) |
| Dreadhollow | dreadhollow | 3 | 51 | Gravenspire (45) |
| Cinderpeak | cinderpeak | 3 | 60 | Ignarath's Maw (45) |
| Veilborn Wastes | veilborn_wastes | 4 | 91 | The Breach (65) |
| Shattered Citadel | shattered_citadel | 4 | 91 | Valdren's Keep (70) |
| Ashenwold | ashenwold | 5 | 141 | The Pale Vault (82) |
| Elder Reaches | elder_reaches | 5 | 141 | Firststone Sanctum (90) |

### Talent inventory (15 non-combat, as built)

Gathering (6): Foraging, Felling, Delving, Trapping, Dredging, Gleaning.
Crafting (9): Smelting, Tanning, Timber Shaping, Runesmithing, Tailoring, Alchemy, Cookery, Artificing, Inscription.

---

## What this costs to build (net-new systems)

The chosen direction is buildable on top of real systems but needs a genuine new gating layer. None of the following exists today:

1. **A feature/talent unlock flag + gate.** All 15 talents are open from minute one right now; `TalentData` has no unlock or prerequisite field. Needs a locked-by-default layer the UI respects (hide, not grey).
2. **An `UnlockReward` quest-reward type.** `QuestRewardType` is only `{ TalentXP, CombatXP, Item, SilverMarks, GoldMarks }`. We need a reward that flips an unlock flag, wired to the gate above.
3. **A sequential starter quest chain.** The current board (`QuestManager`, 85 quests) is a random daily/weekly offer pool with accept-to-pin. The funnel needs an ordered, non-random, non-skippable chain authored from the existing `QuestDefinition` / giver framework.
4. **Revive onboarding Steps 2 and 3.** The interactive first-gather (Foraging) and first-fight (Bowstring) beats are specced in the old `onboarding-flow.md` but were never built (`OnboardingUI.cs` is spine-only: intro text, then Grimoire pick).

What we reuse as-is: the hard TCL zone gate (`ZoneAccess.cs`), dungeon progressive-disclosure (button hidden until zone entered), the Almanac "unlocks ahead" ladder (`UnlockLadderSection` / `AlmanacLadders`), and the named-NPC quest/giver framework.

---

## NPC dialogue portraits (new art)

Each unlock bounty is delivered by its giver, so the giver should appear as a portrait when they speak to the player. Art matches the game's character style (full-body realistic pixel art, Blasphemous / Dead Cells proportions, limited palette, dark pixel outline, HD-2D), framed as a dialogue bust.

The 14 talking NPCs and their archetype (for art direction and voice):

| NPC | Role / talent tie | Archetype for portrait |
|---|---|---|
| Garrick Stone | Smith; the survival mentor | Weathered, broad, grey-stubbled smith; leather apron |
| Hestia Vale | Apothecary (Alchemy, herbs) | Careworn herbalist; stained apron, bundled herbs |
| Old Harl | Trapper (pelts) | Grizzled old hunter; fur-trimmed coat, snare cord |
| Tamsin Kettle | Fisher / cook (Dredging, Cookery) | Ruddy, cheerful fishwife; oilskins |
| Wren | Young miner (copper) | Eager youth, soot-smudged; oversized pick |
| Bramblewick | Woodcutter (Felling, Timber) | Burly, mossy-bearded logger; axe over shoulder |
| Master Ilric | Scholar (Inscription, runes) | Austere elder scholar; spectacles, rune-marked robe |
| Mother Odell | Tanner (leather) | Stern matron; rolled sleeves, leather-worker's hands |
| Brother Aldis | Scribe (vellum) | Quiet monk; tonsure, ink-stained fingers |
| Corwin Ash | (quest giver) | To define |
| Nessa Fen | (quest giver) | To define |
| Sera Thorne | (quest giver) | To define |
| Dune Marrow | (quest giver) | To define |
| Halvard Quinn | Exchange / merchant | Shrewd trader; fine coat, coin pouch, ledger |

Pipeline: generate a Garrick pilot first to lock the portrait style, get sign-off, then batch the remaining 13. Host each and add an "NPC Portraits" sheet to the asset tracker (Characters category, one cell per NPC). Import to Unity under `Assets/Sprites/Characters/NPCs/`.

---

## Open items to resolve during spec

- Archetype lines for Corwin Ash, Nessa Fen, Sera Thorne, Dune Marrow (not yet themed in the quest pool beyond their names and factions).
- Exact talent dependency order for the Tier 1 / Tier 2 reveal bounties, so a crafting talent is never revealed before the gathering talent that feeds it.
- Whether the mentor portrait appears as a persistent dialogue frame or only on bounty hand-in.

---

*Document version 1.0. Supersedes `onboarding-flow.md` v0.1. Next: hand to Chat for the detailed starter-quest-chain copy and the unlock-gate data spec.*
