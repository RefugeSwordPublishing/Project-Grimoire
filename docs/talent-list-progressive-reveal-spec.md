---
type: spec
status: BUILT (rule confirmed by Dustin 2026-12-27: dim + name the gate; UI implemented)
updated: 2026-12-27
purpose: Approach C. Make the Talents / crafting list reveal recipes in step with the talents
  the player has unlocked, so the list never presents a recipe whose ingredients are locked
  behind a talent they have not revealed yet (the #118 / #119 class of confusion).
audience: Claude Code (build), Claude Chat (design), Dustin (decision)
---

# Talent list: progressive, reveal-aware recipe display (approach C)

## 1. The problem (what playtesters hit)

Bugs #118 (Simple Stew wanted a Dredging fish) and #119 (the tier-1 bow wanted Tailoring
thread) were the visible tip. Both were patched surgically in **approach A** (entry recipes
re-pointed at already-unlocked foraged mats, submodule `a98ea81`, a separate branch). Those
two fixes are **not touched here**.

Approach C is the systemic backstop: the detail view currently shows a recipe as a normal,
tappable, "unlocked" card the moment the player's **talent level** clears `levelRequired`, with
no regard for whether the recipe's **ingredients are reachable yet**. So a newly-revealed talent
can display recipes that silently can't be made, read only as red `0/2` quantities and a dead
Start button, with nothing saying *why* or *what to unlock*. That is the onboarding confusion.

## 2. What already exists (reuse, do not rebuild)

Two gating axes are already in place:

- **Talent reveal (list view).** `CategoryTalentPanelUI.RebuildList` greys a talent until its
  `unlockKey` is granted (`UnlockGate.IsUnlocked`), captioned `LOCKED` or `ASK {giver}` when its
  reveal bounty is the active step. Locked talents are **shown greyed, not hidden** (Dustin's
  call, `56d3997`, 2026-12-21). Keys are earned by the starter chain then the reveal-bounty
  ladder. 29 unlock keys catalogued in `as-built-game-reference.md` §3.
- **Activity level gate (detail view).** `BuildActivityTiles` marks each activity
  `unlocked = currentLevel >= act.levelRequired`, dims the rest, and stamps a `Lv. X` badge.
- **Editor audit (level axis).** `RecipeValidator` (`Tools > Grimoire > Validate > Recipe Level
  Locks`) already flags recipes whose ingredient's earliest *production level* exceeds the
  recipe's own level, treating enemy drops as early-obtainable.

What is **missing** is the **reveal axis**: "is the talent that produces this ingredient
revealed to the player yet?" That is the one new thing approach C adds. It mirrors
`RecipeValidator`'s notion of "obtainable", but on unlock-key state instead of level.

## 3. The audit: why a blanket "hide what you can't make" rule is WRONG

I ran a reveal-order dependency audit over all 17 talent assets (script in session scratchpad;
reveal order from `as-built-game-reference.md` §5; starter-chain talents = Felling, Timber
Shaping, Foraging, Cookery). **29 recipes** take an ingredient produced by a talent revealed
*later* than the recipe's own talent. This is not a two-recipe bug; it is how the content graph
was authored (back when every talent was always available). The graph is a **web, not a tree**:

- **Cookery** (a starter talent): Simple Stew→Pond Fish (Dredging), Herb Broth→River Trout
  (Dredging), Traveler's Ration→Rabbit Meat (Trapping), Warden's Feast→Saltmarsh Eel (Dredging).
- **Timber Shaping** (a starter talent): the **entire bow line** needs Thread (Tailoring, reveal
  #4) and every crossbow needs Limbs (Runesmithing, reveal #8). That is Timber Shaping's main
  content.
- **Tailoring**: all Cloth Vestment pieces need Herb Extract (Alchemy, reveal #9); Shadow
  Vestment needs Shadow Essence (Alchemy).

If we literally *hid* every recipe whose ingredient traces to a not-yet-revealed talent, the two
starter talents a brand-new player opens first would show almost nothing. That is the opposite of
good onboarding. **So "never show a recipe you can't make yet" must mean "show it, but make the
gate honest," not "hide it."** (This is the challenge-don't-validate point: the literal brief
would gut the early game.)

Full list of the 29 in Appendix A. Enemy-drop / world ingredients (Drake Leather, Void Creature
Part, Ectoplasm, the `Ember Core` / `Ember Shard` smelting feeders, etc., 34 items with no talent
producer) are treated as **always reachable** and never flagged, matching `RecipeValidator`.

## 4. The rule (RECOMMENDED, pending Dustin)

**Runtime, live, driven by the existing `UnlockGate` state (no hardcoded order):** when a recipe
is level-unlocked but at least one ingredient's producer talent is not yet revealed, show the
card **dimmed and non-startable, with a caption naming the gating talent** instead of letting it
masquerade as craftable, e.g. `Needs Tailoring` (or `Ask {giver}` while that talent's reveal
bounty is the active step, to match the talent tile). Fully-reachable recipes are unchanged.

Precedence per card:
1. Level-locked (`currentLevel < levelRequired`) -> existing `Lv. X` badge. Unchanged.
2. Level-unlocked **and** an ingredient is behind an unrevealed talent -> **new** `Needs {talent}`
   gated state (dimmed, Start disabled).
3. Level-unlocked and reachable -> existing available / `has-materials` behaviour. Unchanged.

An ingredient counts as reachable if it has **no** talent producer (drop/world) **or any** of its
producer talents is revealed **or** its producer is the recipe's own talent (an intermediate the
level gate already covers). The rule reads live unlock state, so it stays correct if the reveal
ladder is ever reordered.

Why dim-and-caption, not hide:
- Consistent with Dustin's deliberate "grey out locked talents, don't hide" choice (`56d3997`).
- Content stays legible: a player sees the Pine Longbow exists and that Tailoring is the key,
  which is a *reason to advance*, not a dead end. (Ties into the retention / reason-to-advance
  work.)
- No "the list keeps changing under me" surprise that hard-hiding causes.
- The reveal bounty ladder and this surface then name the **same** gating talent, so the Quest
  Board and the Talents page stop being two separate puzzles (no double-gating; §6).

## 5. Build (surgical, no re-bake)

All changes are runtime population inside `CategoryTalentPanelUI`; the panel is hand-skinned, so
**no destroy+rebuild baker runs** (memory `all-panels-skinned-nondestructive`). Baker `.cs` is
edited for the record only if a new template child is needed — the chosen caption reuses the
existing `LvBadge`/`Bottom` children, so **no template change is required**.

New helpers (mirroring the existing `SourceOf`):
- `ProducerTalents(itemName)` -> the talent(s) whose `possibleLoot` includes the item.
- `IsTalentRevealed(TalentData)` -> same logic `RebuildList` uses (key granted, or unkeyed and
  onboarding complete).
- `IngredientLockTalent(act)` -> the first ingredient's gating talent, or null if reachable.

Wire into `BuildActivityTiles` + `PopulateActivityCard` (and the legacy fallback build): compute
`ingredientLockTalent`; when set and the activity is level-unlocked, render the gated state
(dim via `ApplyCardState(..., locked:true)`, repurpose the `LvBadge`/`Bottom` text to
`Needs {talent}`, leave Start disabled). Rebuilds already fire on `UnlockGate.OnUnlocked`, so a
card ungates live the instant its producer talent is revealed.

Verify compile clean via the Unity bridge (`GetConsoleLogs`, Error = 0). Device playtest is
Dustin's.

**Known limitation (drop-dual-sourced items).** `RecipeValidator` treats enemy-droppable items as
early-obtainable; this runtime rule does **not** consult the enemy drop table (no runtime
"does item X drop?" registry exists; `BestiaryManager` only tracks kills). So an ingredient that is
*both* produced by a locked talent *and* an enemy drop would be captioned `Needs {talent}` even
though it is farmable. Exactly **one** ingredient in the whole content set is dual-sourced:
**Shadow Essence** (Alchemy `Distill Shadow Essence` Lv60, *and* a Dreadhollow enemy drop), used by
Tailoring's Lv65 Shadow Vestment. By the time a player is at Tailoring 65 with Dreadhollow access
they have all-but-certainly already revealed Alchemy (reveal #9, mid-ladder), so the caption
realistically never misfires. Cheap future fix: have `IngredientLockTalent` also return "reachable"
when the item is in any enemy's drop table, once a runtime enemy catalogue accessor exists.

## 6. Collision check with the reveal-bounty ladder

Both surfaces read the **same** `UnlockGate` keys, so they cannot disagree. The ladder reveals a
*talent*; this rule reveals that talent's *recipes-as-dependencies elsewhere*. Using
`RevealGiverForKey` for the caption (option in §4) keeps the wording identical to the talent tile.
No new key, no second gate.

## 7. Follow-up (NOT this task): the 29-recipe content pass

The rule makes the game honest, but the 29 reveal-order gaps are a **content** decision for
Dustin, three options per gap: (a) reorder the reveal ladder so a producer precedes its consumer;
(b) re-point the recipe at an already-available mat (what approach A did for the two entry
recipes); (c) accept it and let the card sit greyed as "Needs X" until earned. Appendix A is the
worklist. Recommend extending `RecipeValidator` with a reveal-axis pass so this audit is
re-runnable in-editor.

## Appendix A. Reveal-order dependency gaps (29)

Starter talents (reveal #0): Felling, Timber Shaping, Foraging, Cookery.
Ladder: Trapping1, Tanning2, Dredging3, Tailoring4, Gleaning5, Delving6, Smelting7,
Runesmithing8, Alchemy9, Slaying10, Artificing11, Inscription12.

| Recipe talent | Recipe (level) | Ingredient | Produced by (reveal#) |
|---|---|---|---|
| Cookery | Simple Stew (1) | Pond Fish | Dredging (3) |
| Cookery | Herb Broth (10) | River Trout | Dredging (3) |
| Cookery | Traveler's Ration (25) | Rabbit Meat | Trapping (1) |
| Cookery | Warden's Feast (55) | Saltmarsh Eel | Dredging (3) |
| Timber Shaping | Craft Pine Shortbow (1) | Plain Thread | Tailoring (4) |
| Timber Shaping | Craft Pine Longbow (1) | Plain Thread | Tailoring (4) |
| Timber Shaping | Craft Bronze Crossbow (1) | Bronze Limbs | Runesmithing (8) |
| Timber Shaping | Craft Ash Shortbow (21) | Plain Thread | Tailoring (4) |
| Timber Shaping | Craft Ash Longbow (21) | Plain Thread | Tailoring (4) |
| Timber Shaping | Craft Iron Crossbow (21) | Iron Limbs | Runesmithing (8) |
| Timber Shaping | Craft Oak Shortbow (42) | Woven Thread | Tailoring (4) |
| Timber Shaping | Craft Oak Longbow (42) | Woven Thread | Tailoring (4) |
| Timber Shaping | Craft Steel Crossbow (42) | Steel Limbs | Runesmithing (8) |
| Timber Shaping | Craft Yew Shortbow (65) | Fine Thread | Tailoring (4) |
| Timber Shaping | Craft Yew Longbow (65) | Fine Thread | Tailoring (4) |
| Timber Shaping | Craft Mithril Crossbow (65) | Mithril Limbs | Runesmithing (8) |
| Timber Shaping | Craft Heartwood Shortbow (88) | Masterspun Thread | Tailoring (4) |
| Timber Shaping | Craft Heartwood Longbow (88) | Masterspun Thread | Tailoring (4) |
| Timber Shaping | Craft Void Crossbow (88) | Void Limbs | Runesmithing (8) |
| Tailoring | Cloth Vestment Helm/Chest/Legs/Boots/Gloves (1) | Herb Extract | Alchemy (9) |
| Tailoring | Shadow Vestment Helm/Chest/Legs/Boots/Gloves (65) | Shadow Essence | Alchemy (9) |

(The two entry recipes, Simple Stew and the Lv1 Pine bows, are already addressed by approach A on
its own branch; listed here for completeness so the audit matches the raw data in this worktree.)
