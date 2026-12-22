---
type: as-built-reference
updated: 2026-12-21
purpose: The living, code-derived catalogue of what the game actually contains, so design work never invents items, talents, or unlock keys that do not exist.
audience: Claude Chat (design collaborator) and the team. Read this plus implementation-status.md before any spec that touches items, talents, quests, or unlocks.
---

# Project Grimoire, As-Built Game Reference

`implementation-status.md` records **how** systems are built. This file records **what content
exists**: the talent roster, every item each talent handles, the full unlock-key list, the quest
engine's real capabilities, and the zone bindings. It is the answer to "does X exist, and what is
it called?"

**Why this file exists.** Chat cannot read the private Unity repo, so design specs have repeatedly
named items and mechanics the engine does not have (Sinew Cord as a generic item, Spun Thread,
Rabbit Leather, zone-filtered kills, compound objectives). When a spec names content that is not in
this file, the content is the thing that is wrong, not the code.

**How it is kept current (LIVING doc).** The talent/item and unlock sections below are generated
from the code, not hand-maintained. To refresh after content changes, re-run the editor dump
(Unity MCP bridge) that walks `TalentData.activities` and `UnlockKeys.All`, then paste the result
here. Do not edit the item ladders by hand; regenerate them. Last regenerated 2026-12-21.

---

## 1. The naming rule Chat keeps breaking

Items are referenced **by exact `itemName` string**. Delivery quests, recipe inputs, and quest
targets all match on that string, so "Spun Thread" never resolves if the item is "Plain Thread".
Before a spec names a material, confirm it below. Material families and their real names:

- **Metal bars:** Copper, Tin, Bronze, Iron, Steel, Mithril, Void Alloy. (Ores: Copper/Tin/Iron/Mithril Ore, Soulite Crystal, Coal.)
- **Wood:** Pine, Ash, Oak, Ironwood, Heartwood Log -> the matching Haft. Alt feeders: Deadwood, Blightbark, Ancient Bark.
- **Hides:** Rabbit Pelt -> Rabbit Hide; Fox Fur -> Fox Leather; Wolf Pelt -> Wolf Leather; Direwolf Hide -> Direwolf Leather; Drake Leather.
- **Thread:** Plain Thread -> Woven Thread -> Fine Thread -> Masterspun Thread (Tailoring). Plain Thread is the base.
- **Sinew (these DO exist):** Rabbit Sinew Cord, Fox Sinew Cord, Wolf Sinew Cord, Direwolf Sinew Cord (Tanning "Draw Sinew" activities). There is no generic "Sinew Cord".
- **Vellum:** Vellum -> Fine Vellum -> Runed Vellum (Tanning), the Inscription feedstock.
- **Runic:** Crude Rune Shard, Minor Enchant Seal, Binding Sigil (Rough/Refined/Pristine/Masterwork), Runic Cog, Ancient Sigil (Gleaning).
- **Herbs:** Common Herb -> Rare Herb; Wildgrass Clump, Moonbloom Petal, Thornwood Bark, Ironroot Chunk (Foraging).

---

## 2. Talent roster (code-derived)

Every talent, its category, its unlock key, and its activity ladder (level -> inputs -> output,
with rare bonus drops in brackets). An empty key means intentionally unkeyed (Marksmanship, a
retired combat talent). `talent_assembly` is a reserved key with **no TalentData asset**; the
Assembly bench is a crafting surface, not a listed talent.

### Gathering

```
Trapping (talent_trapping)
  Lv1   Rabbit Snare   -> Rabbit Pelt / Rabbit Meat
  Lv18  Fox Trap       -> Fox Fur / Fox Gland
  Lv38  Wolf Trap      -> Wolf Pelt
  Lv45  Trap Shadow Pelt -> Shadow Pelt
  Lv60  Direwolf Bait  -> Direwolf Hide / Dire Fang
  Lv65  Shadow Cat Lure -> Shadow Pelt

Foraging (talent_foraging)
  Lv1   Wildgrass        -> Wildgrass Clump / Common Herb
  Lv1   Gather Common Herb -> Common Herb
  Lv10  Thornwood Bark   -> Thornwood Bark / Resin Shard
  Lv15  Moonbloom        -> Moonbloom Petal / Rare Herb
  Lv50  Ironroot         -> Ironroot Chunk / Rare Earth

Felling (talent_felling)
  Lv1   Fell Pine     -> Pine Log [Crude Amber]
  Lv20  Fell Ash      -> Ash Log [Rough Amber]
  Lv40  Fell Oak      -> Oak Log [Refined Amber]
  Lv65  Fell Ironwood -> Ironwood Log [Pristine Amber]
  Lv85  Fell Heartwood -> Heartwood Log [Pristine Amber]

Delving (talent_delving)
  Lv1   Mine Copper / Mine Tin / Dig Flint -> Copper Ore / Tin Ore / Flint Fragment [Crude Gemstone]
  Lv10  Mine Iron     -> Iron Ore [Crude Gemstone]
  Lv20  Gather Coal / Dig Fossil -> Coal [Rough Gemstone] / Fossil Shard
  Lv45  Dig Ancient Fossil -> Ancient Fossil
  Lv60  Mine Mithril  -> Mithril Ore [Refined Gemstone]
  Lv85  Mine Soulite  -> Soulite Crystal [Pristine Gemstone]

Dredging (talent_dredging)
  Lv1   Pond Fishing   -> Pond Fish / Pond Weed
  Lv10  River Fishing  -> River Trout / River Stone
  Lv30  Saltmarsh Eel  -> Saltmarsh Eel / Eel Skin
  Lv55  Deep Dredge    -> Deep Clam / Black Pearl

Gleaning (talent_gleaning)
  Lv1   Glean Rune Shards   -> Crude Rune Shard
  Lv10  Glean Enchant Seals -> Minor Enchant Seal
  Lv20  Glean Runic Deposits -> Crude Rune Shard [Rough Binding Sigil / Runic Cog]
  Lv45  Glean Deep Runes    -> Minor Enchant Seal [Refined Binding Sigil]
  Lv70  Glean Ancient Runes -> Crude Rune Shard [Pristine Binding Sigil / Ancient Sigil]
  Lv88  Glean Voidtouched Runes -> Minor Enchant Seal [Masterwork Binding Sigil]
```

### Crafting (Processing folded in)

```
Smelting (talent_smelting)
  Copper Ore x2 -> Copper Bar; Tin Ore x2 -> Tin Bar; Copper+Tin -> Bronze Bar (Lv1)
  Iron Ore x3 -> Iron Bar (Lv10); Iron+Coal -> Steel Bar (Lv30)
  Mithril Ore x2 -> Mithril Bar (Lv60); Mithril Bar + Soulite Crystal -> Void Alloy (Lv85)

Tanning (talent_tanning)
  Rabbit Pelt x3 -> Rabbit Hide (Lv1); Rabbit Pelt x2 -> Vellum (Lv1); Rabbit Pelt x2 -> Rabbit Sinew Cord x2 (Lv8)
  Fox Fur x2 -> Fox Leather (Lv20); Wolf Pelt x2 -> Fine Vellum (Lv25); Fox Fur x2 -> Fox Sinew Cord x2 (Lv25)
  Wolf Pelt x2 -> Wolf Leather (Lv40); Wolf Pelt x2 -> Wolf Sinew Cord x2 (Lv45)
  Direwolf Hide -> Direwolf Leather / Runed Vellum / Direwolf Sinew Cord x2 (Lv65-68)

Tailoring (talent_tailoring)
  Rabbit Hide -> Rabbit-Hide armour (Helm/Chest/Legs/Boots/Gloves) (Lv1); Herb Extract -> Cloth Vestment set (Lv1)
  Wildgrass Clump x3 -> Plain Thread x2 (Lv10); Plain Thread + Wildgrass -> Woven Thread (Lv30); -> Fine Thread (Lv55); -> Masterspun Thread (Lv75)
  Armour tiers: Rabbit-Hide -> Fox Leather (Lv21) -> Wolfhide (Lv42) -> Direwolf (Lv65) -> Drake Scale (Lv88); cloth: Cloth Vestment -> Woven -> Emberpetal -> Shadow -> Void Vestment

Runesmithing (talent_runesmithing)
  Weapons/armour by metal tier: Bronze (Lv1) -> Iron (Lv21) -> Steel (Lv42) -> Mithril (Lv65) -> Void (Lv88)
  Each tier covers Sword/Dagger/Battle Axe/Greataxe/Shield + full Plate set (Helm/Chest/Legs/Boots/Gloves)
  Also Limbs (for crossbows) and Fittings per tier, and starter tools: Foraging Sickle, Pickaxe, Forge, Felling Axe

Timber Shaping (talent_timber_shaping)
  Hafts by wood tier (Pine Lv1 -> Ash Lv20 -> Oak Lv40 -> Ironwood Lv65 -> Heartwood Lv85)
  Bows upgrade in place: Pine (Short/Long) Lv1 -> Ash Lv21 -> Oak Lv42 -> Yew Lv65 -> Heartwood Lv88
  Crossbows: Bronze Lv1 -> Iron Lv21 -> Steel Lv42 -> Mithril Lv65 -> Void Lv88; also Fishing Rod

Alchemy (talent_alchemy)
  Healing Draughts (Crude Lv1 -> Refined Lv35 -> Masterwork Lv70); Herb Extract, Base Oil, Clear Extract, Pure Catalyst
  Tonics/elixirs: Clarity Tonic, Speed Draught, Power Elixir; essences from Shadow Pelt / Ectoplasm / Void Ichor

Cookery (talent_cookery)
  Simple Stew (Lv1), Broth, Herb Broth (Lv10), Traveler's Ration (Lv25), Warden's Feast (Lv55)

Artificing (talent_artificing)
  Apparatus by tier (Bronze Lv1 -> Iron Lv15 -> Steel Lv35 -> Mithril Lv65 -> Adamantine/Void Lv85-88)
  Staves + Wands upgrade in place (Pine Lv1 -> Ash Lv21 -> Oak Lv42 -> Yew Lv65 -> Heartwood Lv88)
  Tool kits: Trapper's Kit, Tanning Knife, Alchemy Kit, Cookery Set, Inscription Set, Artificer's Tools, Gleaner's Kit; trinkets/totems/relics

Inscription (talent_inscription)
  Scroll of Precision (Lv1), Scroll of Warding (Lv10), Codex of Insight (Lv25), Codex of the Hunt (Lv45), Ancient Glyph (Lv70)
  Feedstock: Vellum / Fine Vellum / Runed Vellum + runic components
```

### Combat (idle combat talents; see CLAUDE.md for the Grimoire combat-level system)

```
Slaying (talent_slaying)
  Lv1 Grimwood Fringe / Lv10 Saltmarsh Shore / Lv30 The Hollows / Lv60 Ashfall Reach -> pelts/scales + Silver/Gold Mark
Marksmanship (unkeyed, retired)
  Target Practice / Field Skirmish / Elite Skirmish / Vanguard Assault
```

---

## 3. Unlock keys (all 29) and what gates what

`UnlockKeys.All` is the full set, kept in sync with `074_backfill_unlocks.sql`. A key is granted by
the starter chain, a reveal bounty, or the backfill (established accounts). `UnlockGate.IsUnlocked`
is simple set membership.

**Talent keys (17):** `talent_felling`, `talent_timber_shaping`, `talent_foraging`,
`talent_cookery`, `talent_trapping`, `talent_tanning`, `talent_dredging`, `talent_tailoring`,
`talent_gleaning`, `talent_delving`, `talent_smelting`, `talent_runesmithing`, `talent_alchemy`,
`talent_slaying`, `talent_assembly` (no asset; Assembly bench gate), `talent_artificing`,
`talent_inscription`.

**Feature keys (12):** `feature_combat`, `feature_dungeons`, `feature_grimoire_choice`,
`feature_almanac`, `feature_bestiary`, `feature_quest_board`, `feature_exchange`,
`feature_merchant`, `feature_guild`, `feature_expeditions`, `feature_ascension`, `feature_chat`.

Keyed talents hide behind a greyed "LOCKED" overlay on the Talents page until their key is granted
(CategoryTalentPanelUI). Marksmanship is unkeyed and always shown. The two net-new keys
(`talent_artificing`, `talent_inscription`, added 2026-12-21) must be backfilled to established
accounts by migration 079 or those tiles relock for existing players.

**How keys are earned now:** the starter chain grants the first keys (Felling, Timber Shaping,
Foraging, Cookery and the opening features), then the **reveal bounty ladder** grants the rest one
at a time. See section 5 and `talent-reveal-bounty-ladder.md`.

---

## 4. Quest engine, real capabilities and limits

Authored content is `QuestDefinition` ScriptableObjects; live assignment + progress is client-side
in `QuestManager` (mirrored to `player_quests`). Design against these capabilities, not against
mechanics the engine lacks.

**Cadence:** `Daily`, `Weekly`, `Bounty`. Daily/Weekly are a weighted accept-to-pin pool with
accept caps. Bounty is the reveal ladder: never resets, not in the pool, exempt from caps, retires
permanently once its unlock reward is granted.

**Fulfillment:** `Delivery` (names a held item; progress is the LIVE inventory balance; turn-in
CONSUMES the goods, lowest-quality first, a sink) or `Track` (names an event; counted from accept,
consumes nothing).

**QuestType (what an objective can be):**
- `GatherItem` / `ProcessItem` / `CraftItem`: `targetId` is the exact item name. CraftItem can also
  target a weapon/armour CATEGORY (`deliverWeaponType` / `deliverArmorType`) with a quality cap.
- `DefeatEnemies` / `DefeatElites`: filter by `factionTags` (empty = any). **Not** by zone.
- `DefeatBoss`: `targetId` = enemy name (empty = any boss).
- `CompleteDungeon`: `targetId` = dungeon zoneId (empty = any dungeon).
- `EarnTalentXP`: `targetId` = talentName (empty = any); cumulative XP in the window.
- `ReachZone`: `targetId` = zoneId.
- `SellOnExchange`: counts items sold.

**Hard limits to design around:**
- **One objective per quest.** There is no compound objective ("kill 10 wolves AND cook 5 meals").
  Split it into two quests or pick one.
- **Kills filter by faction tag, never by zone.** "Kill 10 things in Ashfen" can only be expressed
  as "kill 10 Nature-faction enemies"; name the zone in flavour copy only.
- **Reward types:** `TalentXP`, `CombatXP`, `Item`, `SilverMarks`, `GoldMarks`, `Unlock`. For
  `Unlock`, `QuestReward.id` carries the unlock key. Multiple unlocks = multiple reward entries, not
  a comma-joined string. Currency bonus rewards are not server-authoritative; a chance-based bonus
  should be an Item or XP so it persists.

---

## 5. The reveal bounty ladder (as built 2026-12-21)

A chain of Bounty-cadence quests, each gated by the previous step's unlock key, that reveals the
post-funnel talents and mid-game features one at a time on the Quest Board's Daily tab under a
`REVEALS` header. Exactly one is eligible at a time (emergent, no stored step counter). Full design
and the as-built bindings are in `talent-reveal-bounty-ladder.md` (appendix A.3 is authoritative;
several of the original asks named items/mechanics the engine lacks and were substituted). The
Guild reveal sits in the first Tier-2 slot per Dustin.

Built order and keys: Trapping -> Tanning -> Dredging -> Tailoring -> Gleaning -> Exchange ->
Merchant -> Guild -> Delving -> Smelting -> Runesmithing -> Alchemy -> Slaying -> Expeditions ->
Artificing -> Inscription.

---

## 6. Zones and dungeons (id -> name, combat-level tier)

Zone tier bands (total Grimoire combat level, CLAUDE.md): T1 = 1-20, T2 = 21-50, T3 = 51-90,
T4 = 91-140, T5 = 141+.

| zoneId | Name | Band |
|--------|------|------|
| `zone_1a` | Grimwood Fringe | T1 |
| `zone_1b` | Saltmarsh Shore | T1 |
| `ashfen_mire` | Ashfen Mire | T2 (Nature-faction enemies; Mirefall Barrow dungeon) |
| `ironspine_reaches` | Ironspine Reaches | T2/T3 |
| `dreadhollow` | Dreadhollow | T3 |
| `cinderpeak` | Cinderpeak | T3/T4 |
| `veilborn_wastes` | Veilborn Wastes | T4 |
| `shattered_citadel` | Shattered Citadel | T4/T5 |
| `ashenwold` | Ashenwold | T5 |
| `elder_reaches` | Elder Reaches | T5 |

Enemy faction tags (on every enemy): `Outlaw`, `Beast`, `Undead`, `Arcane`, `Void`, `Nature`.
These are what `DefeatEnemies` quests filter on.

---

*Regenerate sections 2 and 3 from the Unity bridge dump whenever talent activities or unlock keys
change. Everything else is reviewed by hand against the code.*
