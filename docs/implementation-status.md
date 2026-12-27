---
type: implementation-status
updated: 2026-12-26
purpose: Single source of truth for WHAT IS ACTUALLY BUILT vs. design intent in the specs.
audience: Claude (Chat or Code) starting a session. Read this FIRST, then the relevant spec.
---

# Project Grimoire, Implementation Status (as-built)

The spec files in `docs/` describe **design intent**. This file records **what is actually
implemented in code** where the two diverge. When they conflict, the code (and this file) win.
Claude Code updates this file as features land; Claude Chat should read it before any design work
so it builds on the current state rather than the original design.

## Session 2026-12-26, quest-board givers get a face and a voice

Playtest note: the board felt "mechanical and impersonal." The writing was fine (per-giver flavor was
already there), but the board stripped each quest to a grey name + one description line with no face and
no reaction at accept or hand-in, where the starter chain gives Garrick offer/hand-in beats. Fixed by
wiring the existing 14 NPC portrait busts into the board and adding a per-giver accept line and hand-in
line, so accepting and turning in a board quest reads as talking to that person.

- **Data model.** `QuestDefinition` gained `giverAcceptLine` + `giverTurnInLine` (TextArea, empty = silent),
  appended after `displayDescription`; a per-quest override is supported but not authored in v1.
- **Content (`CreateQuests.cs`, re-run).** Static `GiverLines` table (14 givers, voice-matched) fills the two
  fields in `Author()`; every quest in the 55 daily + 30 weekly pool now carries its giver's two lines.
- **UI (`QuestBoardUI`).** Serialized `_giverPortraits` giver->Sprite map. Expanded offer card shows the giver
  bust and, on Accept, toasts the accept line via `LootToastUI`. The turn-in modal leads with the bust + the
  hand-in line above the goods/reward breakdown. Runtime fallback builds the `Portrait`/`GiverLine` children if
  absent, so it works before the additive tool is run.
- **Additive tool.** `Tools > Grimoire > Fix > Add NPC Portraits To Quest Board` (idempotent, mirrors the
  CompleteStamp pattern) inserts `Portrait` into the offer-card template + `Portrait`/`GiverLine` into the
  turn-in modal, then scans `Assets/Sprites/Characters/NPCs/` and writes the 14-entry map. **Does NOT re-bake
  the board.**
- **Verification.** Compile-clean (bridge); Create Quests re-authored all 85 with lines; portrait tool wired
  14/14; scene saved. Default bust placement (offer 72px top-right overlay, modal 120px centered) and the feel
  on-device are Dustin's editor skin pass + play-test. Per-quest unique lines (~170) and starter-chain portraits
  deferred.

## Session 2026-12-22, unlock backfill applied + two stale tasks closed

**Migrations 074 + 079 applied** to the Grimoire project (`mvyxponuacmicqlriwqq`) via the Management API,
unblocking the reveal ladder for established accounts. 074 needed a one-line fix first: `text[] || 'literal'`
throws Postgres 22P02 (malformed array literal), so the `feature_guild` / `feature_exchange` appends now use
`|| array['...']`. Verified against live data: of 3 players, the 1 `onboarding_complete` account gained
`talent_artificing` + `talent_inscription`, and all 3 (guild members) carry `feature_guild`. 079 is a no-op
after 074 and is kept for ordering safety.

**Shields "not buildable" (TaskBoard) was already fixed; verified end-to-end.** No code change. Live-data dump
confirmed all five shield recipes are on Runesmithing (`Craft Bronze/Iron/Steel/Mithril/Void Shield`, levels
1/21/42/65/88) and the shield items are registered as `EquipmentSlot.OffHand`. The craft UI surfaces them:
`CategoryTalentPanelUI.ActivityCategory` maps `OffHand -> "Armor"` (committed 2026-09-11, `b0c8fa7`), so all five
group under the Armor header (grouping simulation confirmed). Equip path is whole: `EquipmentManager` has the
OffHand gear slot with handedness rules (shield needs a one-handed weapon; a two-hander stows it), `Recompute`
sets block chance / reduction / token armour from `ShieldStats`, and `CombatManager.ResolveEnemyAttack` rolls the
block via `PlayerData.GetBlockChance/GetBlockReduction`. Only device confirmation on a current build remains.

**Wayfarer's Exchange "Price Range by Rarity" (TaskBoard) was already remapped; verified.** No change. The table
in `wayferers-exchange-and-grimoire-system.md` is "Price Range by Quality" on the 6-name ladder
(Crude..Legendary) since 2026-09-15 (`31169f9`). Corrected the stale "STILL NEEDS a design call" note in the
terminology section below.

## Session 2026-12-21, talent reveal bounty ladder built + idle SFX gap

Code-only session. Not yet committed at time of writing; see the commit that lands with this entry.

**Talent reveal bounty ladder (talent-reveal-bounty-ladder.md) BUILT.** The post-funnel talents and
mid-game features now reveal one at a time through a chain of Quest Board bounties, each gated by the
previous one's unlock key. This is what finally grants the keys that key-gated talents were waiting on,
so the 12 talents are now keyed (keying them before a grant path existed would have locked them for new
accounts). The chain is emergent, not a stored row sequence: a reveal Bounty is offered iff onboarding is
complete, its prerequisite key is granted (or empty), and its own key is not yet granted, so exactly one
is eligible at a time.

- **Schema.** `QuestCadence` gained `Bounty` (appended, =2); `QuestDefinition` gained
  `prerequisiteUnlockKey`. Two net-new unlock keys added to `UnlockKeys` (now 29): `talent_artificing`,
  `talent_inscription`.
- **QuestManager reveal engine.** `_reveal` pool loaded from `Resources/RevealBounties`; `EnsureRevealBounties`
  (reentrancy-guarded) adds eligible offers and retires granted/ineligible ones, re-run on every
  `UnlockGate.OnUnlocked`. Bounty cadence is exempt from accept caps. An Unlock reward is now **server-persisted**
  via `rpc/grant_unlock` (`PersistUnlock`), mirroring StoryChainManager, so a reveal does not reappear after a
  server reload; accepted/in-progress bounties survive reload via `MergeSavedRevealBounties` (PlayerPrefs).
  `RevealGiverForKey(key)` returns the active reveal's giver for the Talents page.
- **16 bounties** authored by `Tools > Grimoire > Content > Create Reveal Bounties` (non-destructive upsert into
  `Assets/Resources/RevealBounties/`). Order + bindings per appendix A.3 (several of Chat's asks named items or
  mechanics the engine lacks; substitutions documented there). Guild reveal moved to the first Tier-2 slot per
  Dustin.
- **Quest Board.** A `REVEALS` section at the top of the Daily tab shows the one eligible reveal (offer -> Accept,
  accepted -> turn-in / claim), reusing the baked offer/active-card templates (no re-bake). `FillRewardText` now
  renders an Unlock reward as "Unlocks <Name>".
- **Talents page.** A locked talent whose reveal is the active step now captions "ASK <GIVER>" instead of
  "LOCKED" (CategoryTalentPanelUI), so the tile and the board are one puzzle.
- **12 talents keyed:** Trapping, Tanning, Dredging, Tailoring, Gleaning, Delving, Smelting, Runesmithing,
  Alchemy, Slaying, Artificing, Inscription. (Foraging/Cookery/Felling/Timber Shaping were already keyed by the
  starter chain; Marksmanship stays unkeyed, retired.)
- **Migrations 074 (amended) + 079 (new), APPLIED 2026-12-22** (see that session below). 079 backfills
  `talent_artificing` + `talent_inscription` to `onboarding_complete` accounts so established players do not see
  them relock; new accounts get them through the ladder.
- **Verification:** all compile-clean (bridge), 16 assets verified on disk with the correct prereq chain.
  End-to-end funnel -> reveal -> accept -> complete -> next-reveal flow is Dustin's device play-test (dev-console
  `reset` iterates quickly).

**Idle skill SFX timing.** The per-action idle sound loop was a fixed 0.45s start-to-start period (clips stacked);
changed to a true end-to-start **gap** of 1.2s (`AudioManager.IdleLoopGap`, timer = clip.length + gap). Folded
into this push per Dustin.

## Session 2026-12-20, guild buffs go live + per-zone music loop pass

Code-only session (skinning is Dustin's PC pass). All committed + pushed (submodule + parent bumped each).

**Guild buffs: now fully wired end to end (were flavor-only before).**
- **Client effect layer** (`GuildBuffManager`, GameManager-registered): RLS-scoped SELECT on
  `guild_active_buffs` (no guild id needed), 60s refresh, expiry-filtered locally; typed accessors
  `GatherYieldMult / RareDropMult / CurrencyDropMult / LuckBonus / ExchangeTaxFree`, neutral when no buff.
  Hooked into `IdleManager` (gather yield, rare drop) and `CombatManager` (drop-table mult, SM/GM amounts, LCK).
- **Shop enabled.** `BuffShopEnabled = true`; the buy button calls **`activate_guild_buff`** (migration **077,
  applied**): officer-gated SECURITY DEFINER RPC that deducts `guilds.bank_gold` and inserts/refreshes the
  `guild_active_buffs` row. Client re-reads on success (no optimistic deduct) and refreshes GuildBuffManager.
  Per-buff durations added (Prospector/Merchant/Bountiful/Hunter 24h, Lucky 12h).
- **Merchant's Window server tax** (migration **078, applied**): helper `_guild_has_tax_free_buff(guild_id)`
  injected into `purchase_store_listing` and `_exchange_sale_fee` so an active Merchant's Window zeroes the
  guild Exchange tax. Buy orders were already 0%; the Guild Merchant is a separate marketplace, untouched.
- **Buff-shop row template was never baked** (`_buffShopRowTemplate` was null; the shop was off from creation,
  so flipping the flag would have thrown). Built `BuffRowTemplate` (sibling of BuffShop under UpgradesPanel
  content, inactive): Name/Desc/Cost labels (Pixel Operator) + a dedicated Buy button reusing the panel's
  claim-button sprite; `RefreshBuffShop` now uses `GetComponentInChildren<Button>` (non-officers see the list,
  cannot buy) with a null-template guard. Skinned the row with the panel's `32x32-Tilesheet_46` card inset so
  each buff reads as its own bordered card. Container already had VerticalLayoutGroup + ContentSizeFitter.
- **All 4 guild-BOUNTY reward buffs now mapped** (first-pass magnitudes, tunable), one per existing channel:
  `gatherers_boon` +15% gather yield, `dungeoneers_edge` +15% rare drop, `slayers_fervor` +20% SM/GM currency
  drop, `champions_might` +10% LCK. No combat-damage channel was added. They key on the EXACT
  `guild_bounties.reward_buff_name` string, so a bounty template must author that machine name verbatim (none do
  yet). Same-channel stacking with a shop buff is additive, intended.
- **Offline mirror: no-op by design.** `calculate-idle-rewards` grants only XP + a flat Slaying silver
  (`items_gained: []`); there is no offline item yield/drop for the buff channels to multiply. Revisit only if
  offline idle later grants real drops.
- **Still open (Dustin):** a live-guild purchase test (needs a real guild + bank gold); authoring bounty
  templates' `reward_buff_name` to the four machine names; balancing the first-pass magnitudes.

**Per-zone / per-dungeon combat music + level-up chime (shipped earlier this session).** All 20 zone/dungeon
beds re-looped in place with an ffmpeg acrossfade (seamless under AudioSource.loop; preserves the approved
takes, unlike a regenerate). `AudioManager.SetCombatState` loads the active dungeon's bed (priority) or the
zone's by slug, falling back to the default; a level-up chime plays via `LootToastUI`.

**Confirmed already-built (verified, no change needed):** enemy attack cadence (`AssignEnemyAttackCadence` is
idempotent and authored cadences on all EnemyData; re-run changed 0); party ally cards (all 3 slices built,
baked, wired, committed; `AllyCardsUI` present in GameScene; migrations 060/061 applied). Both only await a
live multi-account test.

**Starter-chain onboarding gating.** Almanac section gated behind the `feature_almanac` unlock (established
and legacy accounts mirrored, so unaffected). Keyed the 4 chain-granted talents that have a grant path
(Foraging, Cookery, Felling, Timber Shaping); the 10 Tier 1/2 band talents stay unkeyed deliberately (their
`Bounty` grant cadence is unwritten, so keying them would hide them permanently for new accounts).

## Session 2026-12-11, UI readability + hub nav discoverability

A UI-polish chain, all shipped (submodule + parent bumped each time):

- **Font roles pass.** Alagard is now titles/headers only; Pixel Operator (CC0) drives all
  functional/body text. Applied surgically through the re-runnable `ApplyFontRoles` tool, not a
  destructive re-bake.
- **Contrast pass.** Section headers brightened (`#406c91` -> `#8FB8DC`), guild inactive tabs
  recolored to dark slate with light labels, dim talent/secondary text lifted for legibility.
- **Dead nav refs removed.** The retired Processing/Crafting panel references that warned on every
  `ShowPanel` are gone; both now route to the Gathering/Talents page.
- **Hub nav discoverability (glow + floating labels).** Every tappable hub prop gets a subtle warm
  pulse/glow plus a small floating world-space label naming its destination (Quests / Slaying /
  Upgrades / Guild / Notices). New components: `HubPropAffordance` (runtime bob + glow pulse) and
  the re-runnable editor tool `AddHubNavAffordances` (menu `Tools/Grimoire/Build/Hub/Add Nav
  Affordances`; headless path edits prefabs via `LoadPrefabContents`/`SaveAsPrefabAsset`). Generated
  glow sprite at `Assets/Art/UI/hub_prop_glow.png`. Applied to Env_Hub_00 (5 props) + Env_Hub_SoloCamp
  (1 prop). The other prestige stages (Env_Hub_01..07) are still empty shells; re-run the tool on them
  once they are dressed.
- **Guild banner tap: verified working.** No new code needed; it was patched earlier (banner prop
  wired to Guild nav + an input-blocking context-menu overlay fixed). GuildBannerDisplay = target
  NavPanel, panel Guild, with a collider; member -> full guild menu, non-member -> create/join.
  There is NO skill/level gate before guild unlock (never implemented).

## Session 2026-10-09, quest board polish (BUG-087)

Two issues on the Quest Board. (1) Completed quests looked "wonky": the `CompleteStamp` on the
`QuestActiveCard` template had been resized to a tall-narrow rect (64x212), so "COMPLETE" wrapped one
letter per line into a vertical stack. Fixed to a wide single-line diagonal stamp (520x130, 28deg,
NoWrap, autosize 40-120). (2) Requirements were hidden behind the expand tap: `BuildOfferCard` only
showed the `ObjectiveLine` when expanded. Now the objective is always visible on the collapsed offer
card (rewards + bonus were already shown), so the player sees what's required and what they get without
tapping; the story flavour + Accept still open on expand.

## Session 2026-10-09, inventory detail popup text expansion (BUG-093)

The inventory context-menu item-detail stats text overflowed one line and clipped/overlapped the action
buttons instead of growing the popup. The wrapping + ContentSizeFitter chain (StatsLabel -> StatsCard
-> MenuBox) was already built, but `StatsLabel`'s LayoutElement had a stray fixed `preferredHeight`
(~34.5, one line) that overrode TMP's wrapped-text height, so the box never grew. Fix: cleared the
LayoutElement overrides (preferredHeight/minHeight/flexibleHeight = -1) so TMP drives the height.
(The ticket also suggests brief per-item flavor text: the mechanism already exists - `ItemData.description`
is shown as the flavor line - but most items have no authored description yet; that is a content pass.)

## Session 2026-10-09, fix BUG-095 regression (nav blocked)

The BUG-095 fix reparented each modal dim to its panel root. That was wrong for `InventoryContextMenu`,
whose root is ALWAYS active: the dim became a permanently-active full-screen raycast Button that blocked
all input (tapping Menu flickered the drawer but it couldn't open). Reverted that one: the context-menu
Dim is back inside its toggled `Popup` (safe-area-inset again, acceptable for a small anchored popup).
SendToPlayerPanel + QuestsPanel were fine (their roots toggle inactive, so their full-screen dims only
show when the panel opens). Lesson: a modal dim may only move to a root that shares the modal's toggled
active-state.

## Session 2026-10-09, modal dim full-screen (BUG-095)

Modal dim scrims were parented INSIDE a panel's `SafeArea`, so they only covered the safe-area rect
and left the notch/status-bar strip undimmed ("dim fits the safe zone"). Fixed by reparenting the dim
out of SafeArea to the full-screen panel root (sibling of SafeArea, first child so it sits behind the
card): QuestsPanel `Backdrop`, SendToPlayerPanel `Dim`, InventoryContextMenu `Dim`. The cards stay
safe-area-fitted; tap-to-close is preserved (dims are serialized refs / baked listeners, not path
lookups). Left as-is: the quest turn-in sub-modal Backdrop (referenced by path within the sub-modal;
the now-full-screen main backdrop sits behind it). NOTE: the bakers still build these dims inside
SafeArea, so a clean re-bake would reintroduce it. (The tab selected-state note in the ticket is a
skin pass Dustin is handling.)

## Session 2026-10-09, Royal Merchant Gold->Silver drag bar (BUG-096)

The Gold->Silver converter showed a fixed "exchange 1 GM" confirm (no quantity bar). The drag-bar code
already existed (`RoyalMerchantUI._convertPicker` + `OpenConverter`, pick 1..all Gold, live balance
preview), but the shared QuantityPicker wasn't baked into the confirm modal, so it fell back to the
single-GM step. Added a non-destructive baker `Tools/Grimoire/Build/Panels/Bake Royal Merchant Convert
Bar` (runs only `EnsureConvertPicker`, not the chrome-rebuilding `EditorBuild`) and ran it: the
`ConvertQuantityPicker` (QtyInput/QtySlider/QtyMax) is now seated in the confirm Card above the buttons
and wired. Still needs a skin pass on the bar to match the other quantity popups.

## Session 2026-10-09, dungeon lobby-entry fix (BUG-097)

**Co-op/invite lobby dungeon entry showed a blank combat screen.** `PreBossLobbyUI.BeginDungeonRun`
(and its offline fallback) opened the combat view BEFORE calling `CombatManager.EnterDungeon`.
`ZoneCombatView` builds its header, enemy and scenery from the live combat state on open, so opening
first left it on the empty pre-dungeon state (generic "Zone" header, black stage, no enemy). The solo
path (`CombatHubUI.EnterFromSection`) already entered first then opened. Fix: reorder both lobby paths
to `EnterDungeon(...)` then `OpenCombatView()`. Affected every dungeon entered via the lobby, not just
Aldric's Warren; the dungeon data was intact.

## Session 2026-10-02, floor art pass + talent-card templates + guild tab merges

**Floor art (gritty-pixel terrain pass).** The painterly/illustrated combat floors were replaced with
minimal, even gritty-pixel terrain textures (references: the Ironspine/Saltmarsh/HUB/Grimwood floors).
Regenerated via Layer (Nano Banana) and imported as SIDECAR files `<zone>/floor_pixel.png` beside the
originals (originals untouched; Point-filter metas). Done: 7 zones (Elder, Ashenwold, Ashfen,
Cinderpeak, Dreadhollow, Shattered, Veilborn) + 9 dungeons (AldricsWarren, Breach, CrestfallCove,
FirststoneSanctum, Gravenspire, IgnarathMaw, MirefallBarrow, PaleVault, WardensFolly). PENDING:
ValdrensKeep floor; swapping `floor_pixel` onto each floor material in-editor.

**Talent pages (CategoryTalentPanelUI) now template-driven + skinnable.** Three editable templates are
baked under GatheringPanel and cloned+filled at runtime: `TalentTileTemplate` (list tile + XP bar,
`PopulateTalentTile`), `SortFilterRowTemplate` (`_sortFilterTemplate`/`PopulateSortFilterRow`),
`ActivityCardTemplate` (recipe/gather cards, `_activityCardTemplate`/`PopulateActivityCard`). Bakers:
`Tools/Grimoire/Build/Panels/Bake {Talent Tile|Sort-Filter Row|Activity Card} Template`. The runtime
olive state-tint that overwrote the editor skin is replaced by `ApplyCardState`: a skinned card keeps
its sprite (dims grey when locked, shows an optional `ActiveHighlight` child when active); unskinned
cards still fall back to the flat colours. `UISkin.fillXP` rebound to the `fill_gold_0` sub-sprite and
`RefreshUISkin.ImportFill` is now Multiple-sprite-aware, so the gold XP fill no longer reverts to a
blank box.

**Guild page (GuildBankUI) tab merges (instance-level; BuildGuildBankUI NOT re-run).** Prestige is
folded into the Upgrades tab (its 5 items reparented below the buff shop; Prestige tab hidden).
Merchant is split into the Bank tab: MerchantPanel = top half, BankPanel = bottom half, independent
scroll; `ShowTab` shows both on index 2, the Merchant tab is hidden, and the "List an Item" deep-links
land on the Bank tab. Result: 5 tabs (Home, Roster, Bank, Upgrades, Settings).

**Guild banner nav fix.** `GuildBannerView` now composes a BLANK default banner (default cloth, no
decals) when the player is guildless instead of disabling the Image. The banner doubles as the nav
control into the guild page, so guildless players can still open it to create/join; it auto-refreshes
to the real banner on join (GuildBannerState.Changed).

## Session 2026-09-28, guild banner customization system

**Officer-designed guild banners (migrations 069-071, all live).** A guild banner is a cloth
tincture + up to 3 decals, each with its own emblem, metal, position, rotation and scale.

- **Schema:** `guilds.banner_cloth` (smallint 0-11) + `guilds.banner_decals` (jsonb array of
  `{e,m,x,y,r,s}`, max 3). RPC `set_guild_banner(guild_id, cloth, decals jsonb)` SECURITY DEFINER,
  officer/guild_master gated, validates ranges + decal count.
- **Special gated emblems:** indices 16 Early Access / 17 Creator / 18 Supporter (tintable like the
  16 base emblems). `player_entitlements` table (read-own RLS, service-granted only) +
  `banner_emblem_entitlement()` map; the RPC rejects a special-emblem decal unless the applying
  officer holds the matching grant. Server-enforced, unspoofable.
- **Client:** `GuildBannerPalette` (12 cloth / 6 metal / 19 emblem names + entitlement map),
  `GuildBannerArt` (Resources ScriptableObject; luminance-preserving CPU tint, mask-ready via an
  optional `base_cloth_mask.png`, blits scaled/rotated/positioned decals), `GuildBannerState`
  (loaded from GuildBankUI), `GuildBannerView` (paints UI Image or world SpriteRenderer),
  `GuildBannerEditorUI` (officer designer, gated emblems lock). Built by
  `Tools/Grimoire/Build/Guild/Build Guild Banner Editor`.
- **PENDING (edit-time):** run the baker in GameScene + skin the panel + move the "Design Banner"
  button into the guild Settings tab; author `base_cloth_mask.png` to confine the tint; drop a
  GuildBannerView on the guild-hall pole prop once those props exist.

**Player chat badges (migration 072, live).** A player may display one entitlement emblem next to
their chat name. `players.badge` (a trigger guarantees it is null or an entitlement the player holds,
on any write path); `set_player_badge(text)` sets/clears it; `chat_badge(uuid)` resolves it for the
feed; `fetch_chat_feed` now returns `badge` per row (ChatMessage.badge). ChatPanelUI renders a small
emblem before the name (MessageRow gained a NameLine + Badge Image via BakeChatBadge). Players pick
their badge in `ChatBadgePickerUI` (built by `Tools/Grimoire/Build/Chat/Build Chat Badge Picker`).
- **PENDING (edit-time):** run the picker baker in GameScene + move its "Chat Badge" button into
  Settings > Account (or the chat dock) + skin; re-bake reruns are idempotent.

## Session 2026-09-25, bridge pass + bug fixes + icon backlog cleared

Long Unity-bridge session. All changes committed + pushed (submodule + parent).

- **Editor/bridge tasks:** deleted the 2 dead talent panels (Crafting/Processing); `AssignEnemyAttackCadence`
  (86/86 enemies, 1.8–3.4s); `GenerateZoneExpeditions` (10 ZoneExpedition assets + ExpeditionManager wired);
  CombatHub `_roomTypeIcons` (7) + ui_misc icons (locked overlay -> `_lockedOverlaySprite`, dungeon marker ->
  `_zoneDetailDungeonIcon`, Settings gear into `Nav_Settings`); Grimoire Book Ascend UI verified already baked.
- **Guild Bounties:** `Bake Guild Bounty Activate` (Fund control, skinned). **Pool tuned in GuildBountyManager:**
  real ItemData rewards (Void Core / Starstone Fragment / Soul Essence / Runic Cog via pending_transfers); NEW
  4th boss-kill bounty "Cull the Champions" (gb_slay) on a real `boss` track (OnKill counts `EnemyData.isBoss`
  -> `_bossKills` -> `Contribute("boss")`, server-weighted, no migration); targets are PER-MEMBER, scaled by
  `_guild.member_count` in `Activate(...)`. 4 bounties / 4-week rotation. OPEN: confirm the guild-buff system
  applies `guild_active_buffs` (buff names may be flavor-only).
- **Royal Merchant:** Gold->Silver converter now uses the shared QuantityPicker **drag bar** (`_convertPicker`
  baked into the confirm Card by `BuildRoyalMerchantUI.EnsureConvertPicker`, skinned via the donate-skin copy tool).
- **Bug fixes:** talent activity **Sort/filter row** never rendered because `MakeSortButton` didn't parent SortRow
  to `_tierContainer` (fixed). **WYWA double-toast**: `LootToastUI.ShowGrimoireLevelUp` now honors
  `IdleManager.ApplyingOfflineResult` (matches the talent path).
- **Icons:** recreated `scratchpad/export_icons.py` (tracker Approved Items -> manifest); `ImportGeneratedIcons`
  assigned **82 item icons -> 380/381 ItemData now iconned** (only Flint Fragment lacks art; 12 bows/Yew staff+wand
  blocked on weapon ItemData renames). 6 dungeon hazard icons wired (`ImportHazardIcons` covers only A1-B2). 15
  enemy anim cells reconciled. 32 orphan tracker status rows purged.
- **Art (Layer + PixelLab):** guild hall reframed to PROP-DRESSED (backdrop + sprite props); 3 new far-layer
  backdrops + 20 shared props; 6 Summoner Constructs (back-facing; Storm Wisp = gritty cloud); 4 ui_misc icons;
  Aldric/Bandit forward-attack regens — all imported. **Tool-quality upgrade left as-is** (intended); only the
  idle-time tooltip reworded to a %.

## Session 2026-09-23, late-zone enemies + dungeon art generated & imported

Big art-production + import pass. **Layer.ai is now MCP-connected** (drive it directly; the CLAUDE.md
"NO MCP connection" line is stale). Enemy base art via Layer `gemini-3.1-flash-image` (image-editing,
style-locked to existing enemies) + bg-removed via Layer `birefnet-v2` or a local PIL flood-fill key;
enemy ANIMATIONS via PixelLab `animate_image_pixminimax` -> `GET /v2/background-jobs/{id}` base64 frames
-> packed into horizontal 16-frame strips (the game's format). Dungeon/prop art via Layer gemini + local key.

**Enemies IMPORTED (verified 13/13 wired via `ImportEnemyAnimations`):** the late-zone rosters now have
base icon + 16-frame idle + 16-frame attack (+ 16-frame death on bosses):
- **Elder Reaches (enemies_elder):** Ancient Wyvern, Elder Relic, Primordial Drake, World Golem, Primordial
  Alpha, Rune Colossus, The World Warden. (Non-boss death cells intentionally omitted per boss-only rule.)
- **Veilborn (enemies_veilborn):** Sundered Revenant, Veil Stalker, The Veil Sovereign (elites/boss anims;
  base creatures were already in).
- **T4-5 dungeon bosses (enemies_dungeons_t45):** Firststone Warden, Pale Vault Warden, Veil Harbinger,
  Valdren the Unfinished (full base+idle+attack+death).
- **Attack direction fix:** pixminimax defaulted attacks to a side-swing; all 14 attacks regenerated with
  `direction:"south"` + `enhance_prompt` so they strike FORWARD toward the camera.
- **Overhead-clip reframe:** an edge-clip audit found 6 enemies whose raised weapon/arms ran off-frame
  (Firststone/World Warden/Pale Vault hammer&sword, Rune Colossus, Ancient Wyvern, Primordial Alpha). Each
  full set (base+idle+attack+death) was reframed into the lower ~60-66% of the frame (headroom for the swing);
  `EnemyData.sizeScale` set to 1.5-1.7 on those 6 (via the Unity bridge) so they render boss-sized with the
  arc living above the enemy line. Re-audited to 0-3% edge contact.

**Dungeon environment art GENERATED + STAGED (not dressed):** ~78 sprites on the tracker (Approved), files
placed into Unity for the manual dressing pass:
- **7 bespoke dungeons** (Gravenspire, Warden's Folly, Ignarath's Maw, Firststone Sanctum, Pale Vault, The
  Breach, Valdren's Keep): portrait backdrop + top-down floor + 6 organic dressing props each. Staged at
  `Assets/Sprites/backgrounds/Dungeons/<Dungeon>/` (backdrop.png, floor.png, prop_*.png).
- **12 shared hero props** (chest/dais/campfire-shrine/trap x 3 tier variants) + **10 puzzle props**
  (6 idle + 4 examine) staged at `Assets/Sprites/Props/DungeonHero/` and `Props/DungeonPuzzle/`.
- 6 empty `Env_Dungeon_*` prefab scaffolds exist; the 3 dungeons with prior interior art + these 7 still need
  Dustin's Prefab-Mode dressing (assign backdrop/floor + place props + URP 2D lights). `DungeonData.environmentPrefab`
  stays null (host-zone fallback) until dressed. Also 2 Saltmarsh combat props (bg_saltmarsh D1/D2) regenerated.

**Tracker:** dungeon art slots added to grimoire-asset-tracker `sheets.js` (7 `bg_dungeon_*` + `dungeon_hero_props`
+ `dungeon_puzzle_props`, category Dungeon; pushed). Wired enemy cells flipped to "Imported to Unity".

**Design (Chat, NOT built):** `docs/dungeon-diegetic-puzzles-spec.md` v1.0 - diegetic tap-a-prop puzzle
presentation (ExamineFrame + InRoomPuzzleController + RoomDressing; 2 modes: 4 examine, 2 in-room; world-space
framing + screen-space input; room variety from camera-yaw x layout x dressing subsets). Art (puzzle props) done.

**Git:** enemy `EnemyData` (icon/frames/sizeScale) + ~144 staged art files are uncommitted in the SUBMODULE
(Dustin's tree) - he commits + bumps the submodule. Scene NOT modified (enemies are assets; no Ctrl+S needed).
**Pending (Dustin, editor):** dress the `Env_Dungeon_*` prefabs with the staged art; build the diegetic-puzzle
system per spec; approve remaining Generated cells; per-tier weapon/UI/item icon imports (separate pipelines).

## Session 2026-09-21, HD-2D combat props imported (55 sprites)

Submodule `136afa8`, parent `6d36340`. The approved PixelLab combat/hub props were pulled from the asset
tracker into `Assets/Sprites/Props/<Zone>/` and configured to match the existing Grimwood props (Point
filter, PPU 100, Single sprite, BottomCenter pivot, alpha-is-transparency). 55 sprites total:

- **9 zones x 5 props** (`C2-D3` on each `bg_<zone>` tracker sheet): Saltmarsh, Ashfen, Ironspine, Dreadhollow,
  Cinderpeak, Veilborn, Shattered, Ashenwold, Elder. Each set is organic/gritty and matched to that zone's
  backdrop theme (e.g. Ironspine arid sandstone + dead wood, Shattered cold blue stone + arcane cyan).
- **Hub** (`Props/GuildHall/`): hero campfire + 4 bare trees.
- **Common** (`Props/Common/`): sit log, boulder, grass tuft, bush, rock cluster (shared across zones).

Grimwood props were already native (the style reference) and were not re-imported. Zone FLOOR textures are
NOT imported yet (separate Layer.ai gpt-image pipeline, still pending tracker approval). **Editor step (Dustin):**
the sprites are imported but not yet PLACED, dressing them into the combat scenes + hub is the manual editor pass.

## Session 2026-09-21, retention suite complete (Bestiary, Expeditions, Ascension)

The four-part retention loop is built on top of the Almanac unlock-visibility base (retention 1/5).
Submodule `8bbaeff`, parent `e23135c`. Migrations 065/066/067 applied to Supabase.

**Bestiary (2/5).** `migration 065` adds `player_bestiary` (own-row RLS) + `increment_bestiary(p_kills jsonb)`
(batch increment, never overwrite). `BestiaryManager` tracks kills keyed by `enemyName`, classes each enemy
Standard/Elite/Boss, and grades Observed/Studied/Mastered by kill thresholds (Standard 10/50/150, Elite 3/10/30,
Boss 1/3/10). Each Mastered entry grants +2% mastery damage against that enemy. 15s flush via the RPC,
`LoadFromServer` on startup. `BestiaryEntryPanel` (runtime populator over a baked panel) + `BakeBestiaryEntry`;
the CombatHub enemy chip shows progress ("73/150" or "MAX" when mastered). Combat wires `RecordKill` and the
mastery multiplier at the affix seam in `CombatManager`.

**Expeditions (3/5).** `migration 066` adds `player_expeditions` + `upsert_expeditions(p_rows jsonb)` (monotonic
progress, stamps `completed_at` once). `ExpeditionManager` runs a per-zone 12-task achievement diary
(5 Novice / 4 Adept / 3 Expert) across 8 templates (DefeatEnemy, DefeatZoneBoss, CompleteDungeon,
CompleteDungeonNoDown, GatherMaterial, CraftZoneItem, ReachTalentLevel, MasterBestiaryEntry), fed by the existing
quest event rails. Tier completion grants standing multipliers: Novice +10% gather yield, Adept +15% rare drop,
Expert halves that zone's Bestiary thresholds, plus a cosmetic zone title. `ZoneExpeditionData` SO +
`ZoneData.expedition`; `GenerateZoneExpeditions` authors 10 zones x 12 tasks and wires the manager (PC step, needs
the scene open). Interlocks live in `IdleManager` (gather yield) and the Bestiary/loot paths.

**Grimoire Ascension (4/5, closes the suite).** `migration 067` adds `ascension_rank` + `peak_level` to
`player_grimoire_levels` and a server-authoritative `ascend_grimoire(text)` RPC (re-validates level 100, bumps rank
to a cap of 10, banks `peak_level`, resets level/xp to 1/0). `CombatXPManager`: `TotalCombatLevel` now sums
`max(level, peakLevel)` so ascending never lowers TCL or zone access (this auto-propagates to `GetMaxHP` and the
cached `players.combat_level`); +8% combat XP per rank (damage-scoped in `AwardDamageXP`); +1 to the path primary
per rank, routed through the same `GetStatBonus` channel as the level milestones (so it shows on the character sheet
as a Grimoire bonus and, like those milestones, does not yet feed the offense formulas, that is the same deferred
stat-pipeline task). `AscendGrimoire` calls the RPC and mirrors the row. `GrimoireBookUI` gains a frontispiece Ascend
button (shown only at level 100, below cap) + a confirmation modal that names the relock cost before the rewards
(grimoire-ascension-spec section 5); `BakeGrimoireBook` builds both. Ability rings relock for free (they gate on the
current level, which the reset drops to 1).

**Also merged this session:** talent tile XP-bar skin guard + auto-save in `BuildTalentTileTemplate` (fill bar no
longer reverts to a blank box).

**Outstanding PC/editor steps (Dustin, at the PC):** Generate Zone Expeditions (scene open); Bake Bestiary Entry +
re-Bake Combat Hub; re-Bake Grimoire Book (DELETE `GrimoireBookRoot` + `GrimoireBookTemplates` first, the baker
early-returns on an existing root) for the Ascend UI; skin the new panels. **Still TODO in code:** the Expeditions
UI section (task list) on the zone detail panel.

## Session 2026-09-18, v0.1.5 art + audio wiring ("The World Stirs")

**Enemy animations wired.** New `EnemyAnimMap` (full tracker cell -> enemy/role table) + `ImportEnemyAnimations`
(Tools > Grimoire > Art) slice the 16-frame horizontal strips (bottom-centre pivot) and set `EnemyData.icon`
+ `idleFrames`/`attackFrames`/`deathFrames`. 192 approved cells imported (36 base, 68 idle, 68 attack, 20 death)
across ~67 enemies; those tracker cells flipped to "Imported to Unity". Death anims are BOSS-ONLY now (standard/elite
enemies get base+idle+attack; ~36 existing non-boss deaths left in place, not purged). `CombatSceneController`
already played these arrays, so enemies now animate in combat. Supersedes the base-only `ImportEnemyIcons`.

**Zone parallax (real, all 10 zones).** `ZoneData` gained `backgroundMid`/`backgroundNear` (tracker C2/C3);
`CombatSceneController.SetParallax(far,mid,near)` + `ImportZoneParallax` (matches each ZoneData to its
`Assets/Sprites/Backgrounds/<Zone>/` C1/C2/C3) + updated `BakeCombatParallax` (wires the mid/near renderers into
the controller). Backgrounds generated via Layer.ai flux-2-dev heroes -> Seedream Layerize into far/mid/near.
The old "single-backdrop by design" note is superseded; every zone is A1 backdrop + A2 crop + C1/C2/C3 planes.

**Animated splash.** Seamless-loop grimoire clip (`Assets/UI/Splash/splash_loop.mp4`) + `BakeAuthGateSplashVideo`
(VideoPlayer -> RenderTexture -> RawImage behind the AuthGate, cover-crop + dimming scrim). Still image stays the
tracker's `ui_splash A2`.

**Adaptive music system (wired, tracks TBD).** `AudioManager` reworked from single-clip-per-state to stem-layered
vertical remixing: `MusicStem[]` for "Forest of the Whispering" (all stems play sample-locked, volumes crossfade per
`MusicContext`) + Moonlit Caravan for Intro. Context flags resolve by priority Intro > Combat > Attunement > Idle >
Hub/Menu. Triggers wired: AuthGate/Onboarding (Intro), ZoneCombatView show/hide (Combat), IdleManager (Idle),
AttunementUI window (Attunement), NavigationDrawer (Hub/Menu ambient). Clips + per-stem context checkboxes are assigned
in the GameManager > AudioManager inspector next pass; empty = silent + stable. Guild/Exchange scroll music deferred.

**Exchange UI.** Inventory listing flow goes straight Guild/Exchange (no Auction/Sell-Order sub-step); store listings
take dual currency (SM+GM, either blank = 0); store + auction quantity use the shared QuantityPicker; toggle tints are
light/dark instead of yellow. Bakers: `BuildExchangeUI` + `CopyQuantityPopupSkin` updated; re-run order is Build Exchange
UI -> Bake Fresh Market -> Copy Donate Skin (each Build resets the Fresh Market band).

**Enemy sprite fixes.** White-fill chroma-keyed on Phase 4 zones (Ashenwold/Shattered/Veilborn); Ashen Sovereign attack
re-rolled to swing from the sword side; Veilborn Wraith idle rebuilt (was a broken grid).

## Session 2026-09-11, phantom drop audit [Buckets 1 and 2 fixed in data; Bucket 3 deferred to spec]

Swept every enemy and zone drop table (`Assets/Data/Enemies/**`, `Assets/Data/Zones/*`) against the
`itemName` field of all `ItemData` under `Assets/Data/Items`, cross-checked against `ItemRegistry.asset`.
Found 65 drop `itemName` values with no matching item: `AddItemByName` failed, no icon, drop never awarded.
All 336 existing ItemData were already registered, so the gap was purely missing assets. Dungeon room
assets carry only a free-text `lootNote`, not a mechanical drop table, so they are not a drop source.

- **Root cause (Bucket 1):** drop tables used a `Crude/Rough/Refined/Pristine/Masterwork <material>`
  scheme the item system never adopted. Quality is a per-stack instance flag and crafting recipes consume
  base names. Fix: created the 3 base materials that had no asset at any rung (Void Spore, Phantom Pelt,
  Abyssal Pearl) and stripped the stale prefixes off 60 drop rows so they resolve to
  the base. Two exceptions kept their per-tier identity: the gem ladder (Amber, Gemstone) uses distinct
  per-tier assets, so the missing top rungs Masterwork Amber and Masterwork Gemstone were created rather
  than folded. Masterwork Ancient Sigil already exists as a distinct asset and was left as a literal drop.
  The drop "Crude Aetheric Filament" was repointed to the canonical existing rare reagent Aetheric Fragment
  (per the asset-tracker rare-reagents sheet), not made into a new item. Open for Chat: whether Void Spore,
  Phantom Pelt, and Abyssal Pearl should stay as new rare materials or be repointed to existing canonical
  rares (Void Core/Crystal/Shard, Shadow Pelt, Black Pearl). See phantom-drops-followup-REQUEST.md.
- **Bucket 2:** created 24 creature/gathered raw materials as `RawMaterials` (quality Crude, sell 3 to 8):
  Bear Claw, Wolf Fang, Drake Fang, Wyvern Talon, Venom Sac, Feathers, Fish Scraps, Ancient Bark, Deadwood,
  Blightbark, Bog Herb, Ectoplasm, Spectral Essence, Ember Core, Ember Shard, Mountain Core, Mountain Quartz,
  Iron Scraps, Worn Cloth, Rough Cloth, Grave Cloth, Void Ichor, Aquatic Reagent, Ashfen Spore. ("Crude Sword"
  was removed entirely per Dustin: item deleted, its two drop rows (Rotting Soldier, Warband Raider) removed.)
  **Recipes WIRED (spec v1.1 section 9):** 24 new non-destructive TalentActivity recipes added across Smelting (4),
  Artificing (5), Tailoring (3), Timber Shaping (4), Cookery (1), Alchemy (7). Each consumes a Bucket 2 mat into
  an existing intermediate at the mat's tier level; no existing recipe was modified, so no craftable got more
  expensive. RecipeValidator-clean by construction (every primary input is an enemy drop, so never a hard lock;
  secondary inputs Iron Bar/Mithril Ore are obtainable at/below each recipe level). xp/cycle are first-pass
  mirrors of the Smelting scale, tunable. **Run Tools > Grimoire > Validate > Recipe Level Locks to confirm.**
- **Total created:** 48 ItemData (24 Bucket 2 mats + 5 Bucket 1 rares + 19 trophies), appended to
  `ItemRegistry.asset` (336 -> 384). Material/trophy icons are `icon: {fileID: 0}`; iconless until the sprite pass.
- **Bucket 3 (19 boss/dungeon trophies), NOW AUTHORED** per `phantom-boss-trophies-spec.md` v1.1: 7 faction
  accessories (band under the shipped T4/T5 dungeon trophies: T1 4/5, T2 6/7, T3 8/10; Archbishop's Seal
  inverted 6/12), 9 Refined equipment at zone material tier (Deserter's Arms = Gloves, Turncoat's Blade =
  one-handed Sword, Ironspine Colossus Pauldrons in Chest), 2 Inscription Codex tomes (ScrollsAndCodex,
  Spectral 25 / Summoner's 40), and Aldric's Key (QuestItems, protected, consumed-on-use is game logic still
  to wire). Registry now 384 items (336 base + 29 material fixes + 19 trophies). **The phantom sweep across all
  enemy/zone drop tables now reports ZERO remaining phantoms.**
- **Still open:** Bucket 1 rare reconciliation (Void Spore / Phantom Pelt / Abyssal Pearl ratify-or-repoint,
  Chat); Aldric's Key consume-on-use game logic; and all icons (48 new cells added to the asset tracker but
  Pending, awaiting Chat art prompts + the sprite pass, including the new `boss_trophies_equipment` atlas).
- **Follow-ups (in-editor, Dustin):** run **Tools > Grimoire > Validate > Recipe Level Locks** to confirm the
  Bucket 2 wiring is deadlock-free (expected clean); re-run **Populate Item Registry** (idempotent; confirms the
  48 hand-added GUIDs); run the sprite pass. Recipe xp/cycle values are first-pass and open to balancing.

## Session 2026-09-04, weapon handedness revision [built, pending Create Equipment + compile]

Built `weapon-handedness-revision-spec.md` v2.0 (supersedes the shields-crossbow-followup handedness). The
base melee + wand are now one-handed and shield-capable; the two-handed set is Staff/Shortbow/Longbow + a
new Greataxe. **Not yet recompiled or re-authored in Unity.**

- **Handedness:** `ItemData.IsOneHanded` = Sword, Dagger, Axe, Wand, Crossbow. Two-handed: Staff, Shortbow,
  Longbow, Greataxe (new `WeaponType.Greataxe`, appended; ArmingSword/HandAxe kept in the enum, deprecated,
  for save deserialization). Off-hand slot, block channel, swap/refusal rules unchanged.
- **Balance (`WeaponSpeed`):** the DPS gradient is now the ONE-handed baseline. Wand `damageFactor` 0.72 ->
  0.83 (the 1H penalty is deleted), Staff 1.13 -> 1.37 (a +14.8% two-handed premium, since it has no mechanic
  to differentiate it from the wand). New Greataxe: speed 1.35 (2.70s) / damage 1.49 (+15% over Axe). The two
  drawn bows are UNCHANGED (they already carry the Bowstring weak-point as their two-handed premium). Removed
  the ArmingSword/HandAxe rows.
- **Items:** `CreateEquipment` drops Arming Sword + Hand Axe (re-running purges those 10 assets) and adds 5
  Greataxe (Bronze..Void, metal-named). **Re-run Create Equipment.**
- **Save migration:** `ItemRegistry.Get` name fallback now remaps "X Arming Sword" -> "X Sword" and
  "X Hand Axe" -> "X Axe" (alongside the existing "X Bow" -> "X Longbow"), so a saved variant loads as the
  base weapon of the same tier (slightly stronger; nobody loses anything). Client-side on load, no SQL pass.
- **Tracker:** weapons sheet swaps the two variant slots for a Greataxe slot; `sync-tracker-items.mjs` WEAPON
  array gains Greataxe; the 10 Arming Sword/Hand Axe game_items rows were removed. Pushed (asset tracker
  c6c7f9d). EquipmentStats/GearTalents updated (Greataxe = STR/DEX, Runesmith).

## Session 2026-09-04, party ally cards, FEATURE COMPLETE (all 3 slices) [pending 2-account co-op verify]

All of `party-ally-cards-spec.md` v1.0 is built. Migrations 060 (lobby_member_state + sync_member_state)
and 061 (inspect_player) are APPLIED. Client: `MemberStateSync` (four-tier cadence, one-RPC write+read,
status serialization, freshness), `AllyCardsUI` (cards with name/class/live HP, debuff chip row, downed/
left/stale states, tap-to-inspect runtime modal), `BakeAllyCards` (non-destructive baker above the player
HP bar). `CombatManager.CoopLobbyId` feeds the lobby id. inspect_player was reconciled to the real schema
(no derived stat columns; INT emitted as "intl"; equipment = player_equipment.data). Raid plumbing (5-slot)
is in; raid combat stays deferred. Remaining is a live 2-account co-op test.

## Session 2026-09-04, party ally cards, server slice 1 [superseded by the entry above]

Started `party-ally-cards-spec.md` v1.0 (co-op ally cards + live member-state sync). **Migration 060
APPLIED to prod.** Client is NOT built yet.

- **`lobby_member_state` table (migration 060, live):** one row per member per lobby (current_hp, max_hp,
  statuses jsonb, member_status alive/downed/left, denormalized username/grimoire_id/combat_level). Self
  -referential RLS ("read the party if you're in the party") so it works at any party size. Chosen over
  widening `boss_lobby` so five clients writing ~3x/sec never contend on one shared row.
- **`sync_member_state(lobby_id, hp, max_hp, statuses, full)` RPC (live):** writes the caller's own row and
  returns every OTHER member's state in one round trip (the halving that makes a 300ms cadence affordable).
  Self-healing UPSERT (row created on first sync, static fields from `players`), so the working join RPC is
  untouched. Membership gated against the real `boss_lobby` roster including the new raid slots. `p_full`
  toggles fast shape (hp+ms+ts) vs full (adds roster + status list). `leave_member_state` marks 'left'.
- **`boss_lobby` gains player_4_id/player_5_id (+ready) (live):** nullable, inert until raids; lets the gate
  be written raid-ready once. Raid COMBAT stays deferred.
- **NOT built:** the whole client (MemberStateSync cadence controller, AllyCardContainer + baker, debuff
  row, states, inspect panel) and the `inspect_player` RPC (slice 3; its spec SQL needs column reconciliation,
  see docs/README.md note). Build order: slice 1 (C1+C3) = cards with name/class/live HP.

## Session 2026-09-04, shields for melee/arcane (Q2) + follow-up decisions [built, pending Create Equipment + compile]

Built the Question 2 half of `shields-crossbow-followup-spec.md` v1.0. Question 1 (crossbow technique
conversions) is NOT built and should not be, see the note at the end.

- **Two one-handed weapon types (`WeaponType`, append-only):** `ArmingSword` (0.90 / 1.80s / dmg 0.80) and
  `HandAxe` (1.10 / 2.20s / dmg 0.94), both ~13% below the two-handed DPS gradient, the band cut being the
  price of the off-hand. `ItemData.IsOneHanded` now covers Crossbow, ArmingSword, HandAxe, and Wand.
- **Wand reclassified one-handed (Dustin's call, spec 6.3):** `damageFactor` 0.83 -> 0.72, speed unchanged
  (1.60s). This is a LIVE nerf to every shipped Wand (~13% less offence) in exchange for off-hand access;
  chosen over adding a separate Focus weapon because the tester population is tiny. The Wand asset is
  unchanged (weaponType stays Wand); only the code table moved.
- **Favoured stats / accuracy / crafting talent:** ArmingSword = STR/VIT/acc 6 (like Sword), HandAxe =
  STR/DEX/acc 3 (like Axe), both Runesmithing.
- **Shield aggro 15% -> 10%, flat for all paths** (spec 6.1, `ShieldStats.AggroBonusPct`). Still inert until
  Phase 4 parties. Vanguard combos are NOT gated on two-handedness (the band cut flows through the combo
  multiplier, so a one-handed combo build is simply lower, spec 6.2). No per-class shield restriction (spec
  6.4): the damageFactor penalty is the gate.
- **Rename fallout fixed:** the v1.0 Bow->Longbow rename had silently broken Corwin's "craft a Bow" delivery
  quests (they matched `WeaponType.Bow`, which no item is anymore). `QuestManager.WeaponMatches` now treats a
  Bow-typed delivery quest as "any bow archetype" (Shortbow/Longbow/Crossbow). Runtime-only, no quest re-author.
- **Authoring:** `CreateEquipment` gains Arming Sword + Hand Axe rows (10 new ItemData, metal-named). **Re-run
  Create Equipment.** New weapon types have NO icon atlas entry yet (`ImportGeneratedIcons`), that is art-pass
  work, not a blocker.
- **Question 1 deliberately NOT built:** the spec's crossbow technique-conversion table assumes the Warden
  technique tree is a wired runtime system. It is not, `WardenTechniqueLibrary` is DISPLAY-ONLY handbook text
  (only the 3-ability ring, draw crit, Fade, Barbed bleed, and Armor Piercer are actually wired). So the
  conversions are a display-text change now + real mechanical wiring later, when/if the technique system is
  built. The one real mechanical part, "a crossbow can never weak-point", already shipped in v1.0. Chat's
  audit (Sharpshot 12/15 draw-dead, Lone Wanderer nearly crossbow-ready) is kept as the blueprint for that work.

## Session 2026-09-04, Warden weapons + shield off-hand [built, pending Create Equipment + Unity compile]

Implemented `warden-weapons-shield-spec.md` v1.0 (from Chat). Three real bow archetypes, a shield off-hand,
and a player block channel. **Not yet compiled or re-authored in Unity**, so treat as landed-but-unverified.

- **Weapon types (`ItemData.WeaponType`, append-only):** added `Shortbow` / `Longbow` / `Crossbow`; `Bow`
  kept but DEPRECATED. `WeaponSpeed` rows: Shortbow 0.82 (1.64s, "Brisk"), Longbow 1.18 (2.36s, "Weighty"),
  Crossbow 1.45 (2.90s, "Ponderous", the slowest weapon in the game). Deprecated `Bow` now resolves to
  Longbow's numbers. `ItemData.IsOneHanded => weaponType == Crossbow` (only the crossbow; sword+shield later).
- **Bow rename + save migration:** the five per-tier bows become **Longbows** (CreateEquipment renames in
  place and purges the old "X Bow" assets). `ItemRegistry.Get` falls back "X Bow" -> "X Longbow", so any
  saved equipment row / inventory entry / recipe naming a legacy bow still resolves. One mapping, no data loss.
- **Off-hand slot (`EquipmentSlot.OffHand`, append-only):** shields only. Distinct from the Quiver (a crossbow
  Warden wears Crossbow + Quiver + Shield at once). `EquipmentManager` adds it to `GearSlots`; handedness rules
  in `Equip`/`EquipBlockReason`: equipping a 2H weapon stows an equipped shield first (refuses "No room to stow
  your shield" if the bag is full, via new `InventoryManager.HasFreeSlot`); equipping a shield is refused
  unless a 1H weapon is in hand ("Two-handed weapon equipped." / "Equip a one-handed weapon first.").
- **Shields + block (`ShieldStats.cs`, new):** block is a NET-NEW third defensive channel. `PlayerData` gains
  `blockChance` (0-100), `blockReduction` (0-1), `braceActive`, and `GetBlockChance/GetBlockReduction` (fold in
  the Brace boost). `CombatManager.ResolveEnemyAttack` inserts the roll **between evade and mitigate**: a chance
  to REDUCE the hit by a percentage, never negate. Chance scales with quality (20-34%), reduction with tier
  (50-58%); shields carry only token armour (2/tier) and an authored-but-inert +15% aggro (Phase 4). Effective
  HP ~16-25%. Item card shows the block line + a handedness line on weapons.
- **Crossbow = idle/emergency build:** `ResolveAttack` forces `isActivePlay = false` when a Crossbow is
  equipped, so it can NEVER roll the Bowstring weak-point (pure auto-fire). It keeps quiver coatings/bleeds and
  per-swing proc normalization (PlayerInterval already reads the crossbow's 2.90s). Character page shows a
  runtime-cloned `Slot_OffHand` (mirrors the Accessory slot) with locked / empty / filled states.
- **Authoring:** `CreateEquipment` (Content menu) now writes 20 ItemData: 5 renamed Longbows + 5 Shortbows +
  5 Crossbows + 5 metal Shields, and rebuilds the registry. **Run Create Equipment.** No new baker.
- **DEFERRED (flagged to Dustin, spec allows):** Brace crossbow active (fields ready, no input wiring, spec
  5.2); the crossbow progression gap (spec 5.3, draw-gated Warden techniques do nothing on a crossbow, needs a
  design call before crossbow ships); real bow/shield art; sword+shield (spec 7). Note: weapons are not
  path-gated in this codebase, so the shield is crossbow-gated by handedness rather than Warden-only.

## Session 2026-08-31, themed quests v2.0 (accept-to-pin bounties + Delivery turn-in) [built, pending bake + Unity compile]

Reworked the daily/weekly quest system per `daily-weekly-quest-system.md` v2.0 (from Chat). Themed NPC-giver
bounties replace the generic pool. **Not yet compiled in Unity or baked**, so treat as landed-but-unverified.

- **Data model:** `QuestDefinition` gains `giverName`, `fulfillment` (Delivery|Track), and gear-delivery
  fields (`deliverWeaponType` / `deliverArmorType` / `maxDeliverQuality`). `PlayerQuest` gains `accepted` +
  `acceptedAtTicks`. Migration **059 (applied live + verified)** adds `player_quests.accepted` (bool default
  false) + `accepted_at` (timestamptz).
- **Accept-to-pin (`QuestManager`):** `EnsureCadence` now draws a BOARD of offers (6 daily / 4 weekly,
  `accepted=false`) instead of auto-active quests. `Accept()` enforces the accept cap (3 daily / 2 weekly +
  Royal Merchant bonus slots, now feeding the cap not the board size), stamps `acceptedAt`, and completes a
  ReachZone-while-already-there edge case. Every `Notify*` progress path is gated on `q.accepted`.
- **Delivery turn-in (client-authoritative, merchant rails):** Delivery quests (Gather/Process/Craft) are
  NOT event-counted; progress is the live inventory balance (`DeliveryHave`, excludes locked/protected).
  `TurnIn()` consumes lowest-quality-first (skips locked), grants rewards, and persists inventory + SM via
  `PersistAfterRecycle()` (same path as the Traveling Merchant sell); `PatchTurnIn` marks the row done.
  Gear quests match by weapon/armour CATEGORY with a Rough quality cap (`MatchesDelivery`), which the old
  name-only matcher could not do. Track quests still claim through `collect_quest_reward`.
- **Scaling (`QuestScaler`):** Delivery SM scales by the item-count multiplier (keeps the ~1.8x merchant-floor
  ratio flat across tiers); gear counts stay fixed and scale reward by tier only.
- **Pool (`CreateQuests.cs`, re-run required):** 17 daily + 11 weekly, 10 named givers, SM-led rewards, GM
  only on 3 weekly capstones. `EarnTalentXP` retired as an objective (enum kept for save-compat).
- **UI (`QuestBoardUI` + `BakeQuestBoard`, re-bake required):** Daily/Weekly tabs now show an ACCEPTED
  section over TODAY'S BOARD with Accept buttons, Delivery Turn-In (+ a confirm modal that names the consumed
  quality), and Track Claim. Bounties tab unchanged. Five new baked templates (QuestOfferCard /
  QuestActiveCard / SectionHeader / QuestTurnInModal / QuestLineRow). **Re-baking re-skins the quest board.**
- **Exchange-sale wiring:** `MarketManager.OnEarningsCollected` (new) -> `QuestProgressTracker` ->
  `NotifyExchangeSale(1)`, so the previously-dead SellOnExchange path now advances (`quinn_exchange` counts
  each earnings collection; count set to 3).

**Pool expanded to 85 (2026-09-01):** `CreateQuests.cs` now authors the full v2.1 pool from
`daily-weekly-quest-system-pool.md` (Chat): 55 daily + 30 weekly, all 15 non-combat talents (>=2 daily +
1 weekly) + all 6 factions, 4 new givers (Tamsin Kettle / Brother Aldis / Nessa Fen / Old Harl). Every
item/faction/gear name vetted against real ItemData. Re-run **Create Quests** to regenerate. `nessa_zone`
(the one ReachZone quest) targets `zone_1b` (Saltmarsh Shore); zone-entry tracking is now wired
(`CombatManager.OnZoneEntered` -> `QuestProgressTracker` -> `NotifyZoneReached`), so it completes on entering
that zone.

**As-built deviations from the spec (Dustin-approved / reconciliation):** (1) XP is a small side bonus
(base 120 daily / 500 weekly, tier-scaled), NOT the spec's primary talent-scaled XP. (2) Four bonus items
that have no `ItemData` (Refined/Pristine Phantom Pelt + Void Spore) swapped to Amber (undead) / Gemstone
(void); "rare material" placeholders -> Gemstone. (3) "Sword or Dagger" gear quest is Sword-only (single
`deliverWeaponType`). (4) SellOnExchange counts earnings-collections, not individual items sold.

## Session 2026-08-28, tester bug pass #48-#54 (send/guild/merchant fixes; #54 to Chat)

- **#49 (send-to-friend button greys out after first send):** `SendToPlayerUI.OnConfirm` disabled the
  confirm button while sending and re-enabled it only on failure; a successful send left it disabled, so
  the next open showed a greyed button. `Open()` now resets `interactable`.
- **#50 (guild bank deposit: no quantity picker + items vanish):** the inventory "To Guild Bank" paths
  (`InventoryContextMenuUI.OnSendGuild`, `InventoryUI.OnBulkSendToGuildBank`) called
  `GuildBankManager.Deposit` (in-memory only) and never wrote the `upsert_guild_bank_slot` RPC, so items
  left the bag but were wiped on the next `LoadFromServer`. Single-item now routes through the donate
  panel (quantity picker + persist); bulk routes through new `GuildBankUI.DepositManyAndPersist`
  (loads the guild once via `EnsureLoaded`, then `DoDeposit` + persist per stack). Guarded
  `OnDonateConfirm` so it can't remove an item when the deposit can't persist.
- **#48 (Auto-Eat: Quick "Confirm does nothing"):** the confirm button was wired correctly; the defect
  was `RoyalMerchantUI.PurchaseMerchant` swallowing every failure (only `Debug.LogWarning`) and calling
  `onApplied` unconditionally. Now the unlock is gated on `res.success`, failures show a `LootToastUI`
  message, and an `already_purchased` error (server granted it but the client's success response was
  dropped, looping the row on Buy) self-heals by applying the unlock locally and syncing.
- **#54 (Ash staff weaker than upgraded Pine staff):** root-caused. Tier bonuses apply to the physical
  weapon band + armour rating (`TierWeaponBonus`/`Tier*Bonus`) but NOT to the primary/secondary stat
  bonus (`EquipmentStats.BonusPrimary/Secondary` are quality-only). So a caster's INT (which drives
  damage) rises with quality but not tier, making a low-tier upgraded piece beat a fresh higher-tier one.
  Handed to Chat for a `TierPrimaryBonus`/`TierSecondaryBonus` curve (`tier-quality-stat-curve-REQUEST.md`).
- **#53 (don't know what meals do):** the 4 craftable Cookery meals had `effectType: None` + empty
  `buffStats`, so eating them did nothing. Authored timed buffs per consumables-spec.md (Simple Stew
  VIT +2, Herb Broth WIL +2, Traveler's Ration HP regen +2/sec, Warden's Feast DEX +3/LCK +2) and
  clearer descriptions; `BuffManager.ApplyMeal` already applies them and `ItemStats.BuffLine`
  auto-generates the on-item text. Data-only, no baker. (Note: the spec's other meals, e.g. Roasted
  Rabbit/Venison Stew, exist as items but aren't in the current Cookery talent, a later reconciliation.)
- **#52 (broken dungeon screen / safe room):** the combat UI rebuild left `ZoneCombatView` with no
  dungeon awareness; `EnterDungeon` nulls `CurrentZone`, so the title stayed the scene default "Zone" and
  non-combat rooms showed the bare "..." enemy placeholder. `ZoneCombatView` now sets the header to the
  dungeon name during a crawl (`RefreshHeader`, subscribed to `OnDungeonRoom`) and shows a room label
  ("Safe Room. Recover, then Advance." etc.) when a room has no enemy. The safe-room logic itself was
  already correct (heal + mark cleared; advancing is the `DungeonRunUI` banner button). **Follow-up
  flagged:** `EnterDungeon` skips `StartZoneCombat`, so it never sets `_grimoireId`/`_subclass`/`_tally`,
  meaning dungeon combat XP + the WYWA tally are only correct if a zone was entered earlier that session.
- **#54 (Ash staff), IMPLEMENTED (Chat's tier-quality-stat-curve v1.0):** tier now raises a piece's STAT
  bonus, not just the physical band. Added 4 flat tables to `EquipmentStats` (`TierWeaponPrimary/Secondary`
  {7,15,24,34}/{5,11,18,26} for weapons/foci; gentler `TierArmorPrimary/Secondary` {4,9,14,20}/{3,7,11,16}
  for armour, to avoid compounding across 5 slots) and added the tier term in `EquipmentManager`'s weapon +
  armour stat additions. One tier = two quality steps: a fresh Tier N piece beats a Tier N-1 upgraded once,
  ties one upgraded twice, loses to one upgraded three times (verified: Ash T2 Crude INT 9 vs Pine T1 Rough
  5 / Refined 9 / Pristine 14). **Not applied (Chat flagged for a decision):** the `TierWeaponBonus`
  physical-band acceleration at T5 (section 4.2), and Chat wants the armour-rating quality table to verify
  the armour tier bonuses. Expect an endgame enemy HP/defense tuning pass (~2.2x primary-stat gear inflation).
- **#52 follow-up (dungeon combat XP), FIXED:** extracted `CombatManager.BeginCombatSession` (grimoire
  resolve, WYWA tally, XP hook, aggro, Summoner constructs) and call it from both `StartZoneCombat` and
  `EnterDungeon`, which previously skipped it, so dungeon combat XP + tally are now correct and a Summoner
  gets its construct HP pool in dungeons.
- **#51 (editable consumable hotbar), BUILT:** 3 slots, fully free-assign, combat instants only
  (HP/Mana/Stamina/Cure). Assignments store the base consumable TYPE in `SettingsManager.HotbarSlots`
  (persisted to `player_settings.hotbar_slots`, migration 047, gated behind the settings load) and the bar
  surfaces the player's best quality of each (`CombatHotbarUI.ResolveBest`); falls back to the old auto-fill
  when unassigned. Sprites now show per slot. Editor `HotbarEditUI` lives in the character panel.
  **Bakers to run (Dustin):** `Tools > Grimoire > Build > Bake Hotbar Icons` (adds skinnable Icon to the
  existing combat bar, surgical) and `Bake Hotbar Editor` (appends a skinnable editor section after the
  character page ToolRow, touches nothing existing). Then skin + save the scene.

## Session 2026-08-25, thematic upgrade recipes (upgrade-component-economy v3, IMPLEMENTED)

Chat's v3 spec built in full (the Spun Thread path, not the lean alternative). Upgrade materials now
match the item's material class; the metal Fitting no longer appears on wood, leather, or cloth.

- **`AssemblyManager` recipe table + resolver rewritten.** `ResolveRecipe` now takes the `ItemData` and
  keys on `(assemblerTalent, armorType)`: Tailoring splits into `Tailoring:Leather` and
  `Tailoring:Vestments`; every other discipline keys on the talent alone. A Generic fallback now
  `Debug.LogWarning`s naming the item (per spec 7.1, so the next silent-fallback data bug is audible).
  New recipes: Timber Shaping = Haft + **Sinew Cord** + Amber; Leather = hide grade + **Sinew Cord** +
  Amber; Vestments = **Spun Thread** + matching botanical (Herb Extract/Rare Herb/Moonbloom Petal/Shadow
  Essence) + Binding Sigil. Runesmithing and Artificing unchanged.
- **8 new component ItemData assets** in `Assets/Data/Items/Assembly/` (category RawMaterials, no
  equip/quality): Rabbit/Fox/Wolf/Direwolf **Sinew Cord** (materialTier 1-4) and Plain/Woven/Fine/
  **Masterspun Thread** (tier 1-4). Added to `Assets/ItemRegistry.asset` (308 -> 316 items). Icons are
  **placeholders** (Sinew reuses the Rabbit Hide icon, Thread the Wildgrass Clump icon); 8 real 64x64
  icons are pending an art pass.
- **8 new producer activities.** Tanning gains Draw Sinew Rabbit/Fox/Wolf/Direwolf (L8/25/45/68, cycle
  20/30/45/60s, yield 2, xpPerCycle 7/15/26/36 -> raw xp/s 0.35/0.50/0.58/0.60, rising and just below the
  leather ladder). Tailoring gains Spin Thread / Weave Thread / Spin Fine Thread / Masterspin
  (L10/30/55/75, cycle 25/40/60/85s, yield 2, xpPerCycle 10/20/35/53 -> raw xp/s 0.40/0.50/0.58/0.62,
  rising and well below the armor ladder). Neither is the fastest xp/s in its talent, so neither is an XP
  bypass. Thread inputs escalate Wildgrass Clump (its first real sink) + the previous grade.
- **Notes:** Drake Leather remains a tier material with no upgrade band (bands top out at Direwolf); this
  is correct under Quality-vs-Tier and flagged in the spec as a UI-copy item, not a design change. The
  8 talent-`.asset` edits and item assets need **no baker** (Unity auto-reimports), but the registry and
  new assets require Unity to reimport on focus.

## Session 2026-08-24, four tester bug fixes #44-#47 (for 0.1.3)

All four from playtester Ryan (Android), all code-only fixes (no baker / tool runs needed):

- **#47 (critical) combat XP resets on leave:** `CombatXPManager` was the only persisted system with
  no server-load gate. `LoadFromServer` cleared `_grimoires` up front, so combat started during the
  async load window saw an empty dict, `EnsureGrimoire` fabricated a level-1 row, and `PersistLevel`
  PATCHed it over the real server value. Added a `_serverLoaded` gate (same pattern as inventory/
  talents/currency/equipment): the clear now happens inside the GET callback; `PersistLevel`/
  `FlushDirty`/`EnsureGrimoire` writes are blocked until the load resolves; pending XP flushes before a
  reload overwrites in-memory state.
- **#45 (high) quest combat XP awards 0:** `QuestManager.GrantOne` passed the raw `subclassName` to
  `AddCombatXP`, but the dict is keyed by the normalized `ToLower().Replace(" ","")` id every other
  caller uses, so the lookup missed and awarded 0 while the toast still read "+Combat XP". Normalized
  the id. Same raw-id bug also fixed in `ZoneCombatView.HasWeakPointRevealTalent` (was making the
  Warden weak-point reveal never unlock).
- **#44 (medium) "Earn 8,000 talent XP" quest needed 16,800:** authored title/description embed a base
  count, but `QuestScaler` derives the live target from player state (weekly `EarnTalentXP` =
  `0.60 x 3.5 x xpToNext`). Added `QuestBoardUI.Requantify()` to rewrite the stale number to the real
  `targetCount` so header, description, and progress bar agree. Generalizes to every scaled quest.
- **#46 (critical) can't select Ready on a zone boss:** the co-op pre-boss lobby canvas sat at
  `sortingOrder` 5200, below the 5300 transient panels (`EatQuantityUI`/`RoyalMerchantUI`/
  `SlayingPanelUI`), so it opened behind them with Ready/START unreachable. Raised to 5400. Also made
  START independent of the ready handshake for a solo host (`PartySize <= 1`). Lobby kept for party play
  (per decision); solo is not bypassed.

## Session 2026-08-24, XP curve audit (gathering/Cookery no longer regress, for 0.1.3)

- **Rising xp/sec for the 7 pure-gathering/processing talents** (Delving, Dredging, Felling, Foraging,
  Gleaning, Trapping, Cookery). They previously had xp/sec **decreasing** with tier: higher-tier nodes use
  longer cycles (thematic) but paid a roughly flat `xpPerCycle`, so an XP-optimizing player never left tier 1
  (the "5-every-15s beats 7-every-24s" trap). Reset `xpPerCycle = round(cycleSeconds * (0.35 + level*0.008))`,
  giving a monotonically rising ~0.33 -> ~1.05 xp/sec across L1->L88. Cycle times unchanged; rare-loot and
  attunement fields untouched. **Talent .asset edits only, no baker needed** (Unity auto-reimports).
- **Crafting main ladders were already correct** and left alone: `IdleManager.RecipeXpMultiplier` scales
  xpPerCycle by input count + total units + avg material tier (clamped 1-6x), so higher-tier weapons/staves/
  bows/apparatus already rise (e.g. Runesmithing swords 1.36 -> 11.44 xp/sec). Component/processing sub-recipes
  (Fittings, Bars, Vellum, Limbs, distillations) sit below the main ladder but are **not a trap**: at every
  level the best option is the main ladder, which rises. Left as-is to avoid churning the v2 component economy.

## Session 2026-08-23, data-safety + combat UI rebuild (shipped 0.1.2, gear-backing for 0.1.3)

- **Save-races-load data loss fixed:** the 4s autosave could fire before inventory/talents/currency
  finished loading on a cold boot and clobber the server. Per-section load gates
  (`_currencyLoaded`/`_talentsLoaded`/`_inventoryLoaded` in `GameManager`) now block a save until each
  section confirms loaded. Fixed accounts reverting on update (potions/gold/talent XP).
- **Server-backed equipped gear (migration 046, applied live):** `player_equipment` table + one JSON blob
  per player + `upsert_player_equipment` RPC (RLS own-row). `EquipmentManager.LoadFromServer` loads on boot
  (prefers server, migrates prefs-only players up, gated against boot-time clobber), `Persist()` writes
  server + PlayerPrefs cache. Fixes worn gear lost on reinstall/new-device (equipping removes the item from
  the server inventory, so prefs-only loss was permanent). Also guarded `UnequipOverTier` so it can't strip
  gear while the combat level reads the unloaded default of 1. **Client lands in the build AFTER 0.1.2.**
- **Combat UI rebuild** (`combat-screen-clarity-spec.md` + `combat-navigation-flow-spec.md`): Combat nav
  opens the encounter list directly (section menu deleted); locked tiles show the arithmetic; pinned
  Grimoire header (name/level/XP + See-all deep-link); inline dungeon sub-rows; Raids placeholder; Continue
  row; Leave shows a session summary; back keeps combat running; baked dungeon result screen with Run Again;
  coach-mark tours + milestone marks; per-element `[i]` tooltips (`InfoTip`/`CombatTooltips`). All baked/
  skinnable via `Bake Combat Hub` / `Bake Combat Result` / `Bake Coach Marks`; runtime fallbacks exist.
  Retired the Resume Combat pill (MinimizedCombatBarUI is the single minimized surface).
- **Combat menu HUB REDESIGN, Stages 1-3 BUILT** (`combat-menu-hub-spec.md`, Chat; amends
  `combat-navigation-flow-spec.md` section 5). Client-side only; needs `Bake Combat Hub` re-run + a skin
  pass + Dustin to assign the 7 room-type icons on `CombatHubUI._roomTypeIcons`. Replaces the flat card
  list with a hub: a Continue strip, then the zone ladder as tier-grouped **two-column TILES** (`TIER`
  header + a `GridLayoutGroup` per tier), then Raids. **Tapping a tile body opens a separate
  `ZoneDetailPanel` surface** (not an in-place expansion, the root cause of the "deep menu" feel): hero
  art, description, enemies as **chips grouped Standard/Elite/Boss** (spawn % on standard only; a marker on
  elites/bosses), and `ENTER ZONE` + `Dungeon` buttons at the bottom. The tile's own Enter button enters
  directly (cold start stays 2 taps). The Dungeon button honours progressive disclosure (hidden until a
  zone has been entered) and, when not enterable, shows disabled with the reason. The Dungeon button opens
  a baked **`DungeonInfoPopup`** (name, tier + recommended level, room count = pool min/max + the 3 fixed
  rooms, boss name via `DungeonData.boss`, first-clear XP, room-type mix chips) with `ENTER LOBBY` /
  `Cancel`. `Bake Combat Hub` builds/wires all nine new baked templates; runtime is populate-only (grid
  cell sizes authored in the baker per spec 7.3); the legacy flat-card list stays as the pre-bake fallback.
- **Stage 4 CO-OP DUNGEON LOBBY, Phase 1 BUILT** (shared lobby + shared layout). Rather than a parallel
  system, the boss-lobby infra is generalized: **migration 048** adds `kind`/`dungeon_id`/`run_seed` to
  `boss_lobby` and makes `boss_id` nullable (the join/leave RPCs, participant RLS, and realtime from 027
  are unchanged, they key on the party columns only). `BossLobbyManager` gains `CreateDungeonLobby` /
  `StartDungeon(seed)` and `IsDungeonLobby`/`DungeonId`/`RunSeed`. `PreBossLobbyUI.OpenForDungeon(zone)`
  reuses the whole boss-lobby screen (party slots, Ready, **invite-on-empty-slot via the existing
  guild-invite path**, party chat, poll sync); the header shows the dungeon name and the start button
  reads `ENTER DUNGEON`. On start the host stamps a random `run_seed`; `DungeonGenerator.Generate(d, seed)`
  (new seeded overload) + `CombatManager.EnterDungeon(d, seed)` make **every member build the IDENTICAL
  room layout**. Guests who were invited resolve the `DungeonData` from `dungeon_id` via
  `CombatHubUI.ResolveDungeon`. The Dungeon popup's `ENTER LOBBY` now opens this lobby (solo fallback if
  the lobby UI is absent).
- **Stage 4 CO-OP DUNGEON, Phase 2 BUILT** (shared enemy HP). **Migration 049** adds a `dungeon_encounter`
  table (`lobby_id, seq, current_hp, max_hp`, RLS on, participant-read) + a SECURITY DEFINER
  `dungeon_take_damage(lobby, seq, max, amount)` RPC that upserts the pool at max on first contact and
  decrements atomically, mirroring `boss_take_damage`. Client: `CombatManager.EnterDungeon(d, seed,
  lobbyId, partySize)` marks the run co-op; each dungeon combat enemy shares its HP with the party keyed
  by `_coopSeq`, a **deterministic per-combat-enemy counter** identical on every client (the room/enemy
  sequence is seeded and the room queue is array-order with no RNG). Enemy HP scales by party size via
  `ScaledBossHP`. The same accrue -> flush -> adopt loop as the boss fight (`ReportDungeonDamage`), so
  mobs melt faster with more attackers and the server-confirmed kill advances everyone together. Rooms and
  the Advance button stay each client's own; a client that drifts ahead just fights the next seq's pool
  until the others catch up (graceful, no lockstep). Degrades to local HP on any network error. **Known
  boundaries** (deferred): puzzles/hazards are client-local; "Run Again" from the result screen re-runs
  solo; a KO'd member drops out and the rest continue; orphaned `active` lobby rows aren't swept yet.
  **Untested, needs 2-device co-op verification.**
- **MATERIAL RECYCLING Stage 1 BUILT** (`material-recycling-spec.md`). Reclaimed Essence is a bound
  per-player token (`PlayerData.ReclaimedEssence`, `player_currency.reclaimed_essence`, migration 052),
  client-authoritative like SM/GM. `RecycleManager` holds the essence value table (quality x tier, spec
  3.3) with Preview/Recycle; guardrails exclude protected/locked/placeholder/Legendary, and BULK touches
  only Crude/Rough/Refined (Pristine/Masterwork need single-item recycle, a later pass, so no confirm
  modal is needed to prevent valuable loss). `InventoryUI` gains a Recycle bulk action + an Essence chip;
  `GameManager.PersistAfterRecycle` saves inventory + currency. Editor tool **Bake Recycle UI** clones the
  Discard button + gold label into a Recycle button + Essence chip. **Stages 2-4 NOT built:** Stage 2
  (Royal Merchant Reclamation sink) needs an essence-purchase path + cross-system effect wiring; Stage 3
  (talent-XP return) is blocked, items carry no source-talent field; Stage 4 (auto-recycle) is QoL.
- **DOCKED CHAT PANEL Stages 1-3 BUILT** (`chat-dock-panel-spec.md`), replacing the chat pill. **Stage 1:**
  `ChatManager` multi-channel dock API (`OpenDock`/`SetDockExpanded`/`CloseDock`, merged `fetch_chat_feed`
  poll at 3s expanded / 10s minimized, `OnFeedChanged`, `SendTo`; migration 053 adds the RLS-respecting
  merged-feed RPC). New `ChatDockUI` (populate-only): minimized one-line preview + expanded merged feed
  with Guild/Private/Lobby filter chips, group-tagged rows, a cycling send target, and a reply pill routing
  Send to a tapped DM. Subscribes to guild + every DM thread + the current lobby. **Bake Chat Dock** builds
  + wires it and removes `ChatPill` (do NOT re-run Build Chat Pill). **Stage 2:** World/general channel
  (migration 054, general read policy + `chat_can_post` allows general; the 500-char cap + 5/10s rate limit
  were already in `send_chat_message`); the dock always subscribes to World with a World chip + target.
  **Stage 3:** @mentions, migration 055 adds `chat_mentions` + server-side mention extraction inside
  `send_chat_message` + `chat_mention_count`; the dock highlights @names (self stronger), shows a
  self-mention overlay, and a mention pip on the minimized line. **Stage 4 NOT built** (FCM push for
  backgrounded mentions/DMs, per-group mute, resize handle). Run Bake Chat Dock, skin, position above the
  idle bar, save. DM-thread subscription is present but per-group unread beyond Private is a refinement.
- **BOSS LOBBY REPAIR.** The live `boss_lobby` table was missing `host_ready`/`p2_ready`/`p3_ready` and
  `boss_max_hp` (migration 027 used `create table if not exists` over an earlier reduced table, so the
  ready flags + HP snapshot were never added). The client wrote them, so `SetReady` PATCHed a nonexistent
  column (Ready button did nothing) and `StartFight` PATCHed `boss_max_hp` (400 -> status never went
  active -> solo host could not start). **Migration 051** adds the four columns; this fixes the current
  0.1.3 build with no rebuild (client already writes them). Also widened the invite "recently active"
  window from 5 to 30 minutes (`BossLobbyManager`), since 5 min made the invite list read as empty in an
  idle game (needs the next build). The empty invite list was not a bug on its own: no other guildmate was
  actually online. **AUDIT FOLLOW-UP:** other `create table if not exists` migrations may have the same
  drift; worth checking columns vs. code for boss_lobby's siblings.
- **HP PROGRESSION Stages 1-3 BUILT** (`hp-progression-spec.md`, fixes squishy-tier-scaling). **Stage 1:**
  `PlayerData.GetMaxHP` is now `round((50 + TotalCombatLevel*2.5 + totalVIT*6) * HPPoolMultiplier)`. Two
  changes from as-built: a Total-Combat-Level baseline term couples survivability to the content gate, and
  VIT is a flat 6 HP/point (killed the old 4-base-vs-7-bonus/equip double-count). `totalVIT` now also
  includes the **Grimoire milestone VIT channel** (`CombatXP.GetStatBonus("VIT")`), which the old formula
  omitted, so per-path VIT milestones actually raise HP. **Stage 2:** `GrimoireManager.ApplyHPPool` reads a
  per-subclass `HPPoolMultiplier` table (Warlord 1.25, Bulwark 1.40, Shadowblade/Sharpshot 1.00, Lone
  Wanderer 0.95, Runeweaver/Summoner 0.90, Lifebinder 1.60) instead of the Lifebinder-only 1.6. **Stage 3:**
  `CombatXPManager.Milestones` gains VIT ladders for every path (Vanguard +8 total, Warden +4, Arcanist +3);
  Warden/Arcanist previously gained zero permanent HP. **Migration 050** adds `stat_type` to the
  `player_stat_bonuses` PK so Vanguard's two Lv-23 grants (STR+VIT) no longer collide on insert. Existing
  high-level accounts get the new VIT on the next level-past-milestone or offline table rebuild. **Stage 4
  NOT built** (flagged): mitigation cap at 75%, revive 10%->25% + immunity, percentage healing. The
  uncapped-mitigation immortality risk pre-exists and is independent of the HP change.
- **Element spell projectiles BUILT + APPLIED.** Arcanist casts fire the element's own projectile sprite:
  `CombatSceneController._spellProjectiles` (per-`RuneType` sprite) + `FireSpellBolt(rune)` /
  `FireBolt(spriteOverride)`; `ZoneCombatView.OnSpellCastVisual` paints the bolt with the spell's lead
  rune (`spell.sequence[0]`), plain-bolt fallback when unassigned. Editor tool **Import Spell Projectiles**
  wires the 8 approved sprites (Ignis/Glacius/Tempest/Ventus/Terra/Vita/Umbra/Lux) from
  `Assets/Art/GeneratedUI/combat_spell_projectiles` (staged from the tracker, flipped to Imported). Run it
  in the combat scene + save.
- **Element spell projectile FIX:** the bolt is a mesh Quad (not a SpriteRenderer), so the first cut
  showed the plain yellow quad. `FireBolt`/`ApplyBoltSprite` now texture the quad's per-instance material
  (UVs mapped to the sprite rect, white tint over the sheet yellow), square it to the sprite aspect, and
  face spell bolts at the camera (shots fly into the screen).
- **More tracker art imported + APPLIED** (importers + wiring built):
  - **Import Debuff Icons** -> `ZoneCombatView._debuffIcons` (poison/barbed/hemorrhage); the enemy debuff
    row already renders them.
  - **Import Inventory Tab Icons** -> the 5 `InventoryUI` category-tab buttons (adds an `Icon` child Image
    per tab; reposition/skin in-editor).
  - **Import Hazard Icons** -> `DungeonRunUI._hazardSprites`; a new hazard chip (icon + readable name) on
    the dungeon banner shows when the current room is hazardous (`HazardArtIndex` maps the many
    `DungeonHazard` values onto the 6 art icons).
- **Tracker art staged:** 27 item icons (arcanist/vanguard materials, run `Import Generated Icons`) + the
  three sets above, all flipped to Imported. Still Approved with NO importer (needs building or manual
  placement): backgrounds (`bg_*`, 18), `ui_guild_emblems` (16), `ui_hub_stations`/`ui_hub_ambient` (6),
  `ui_guild_banner_kit` (1).
- **Other 0.1.2 fixes:** tanning/hide economy realigned to the Trapping talent (added Wolf Trap, re-leveled
  Direwolf, stripped 10 stray/dead pelt drops); upgrade recipes now vary by assembler talent
  (`AssemblyManager`, no new items); Exchange buy-order raw-error leak wrapped; ingredient-source tap
  resolves on any tap of the name; post-choice onboarding hub guide; DevConsole guarded against the new
  Input System (legacy `Input` was throwing every frame).

## Session 2026-08-20, Economy/UX/combat batch + bug tracker pass

- **Icon atlases fixed:** the old Reassign mis-mapped 92 item icons (atlas layout != cell manifest);
  reverted item icons to their individual PNGs, then built `tools/build_atlases.py` (pulls each material
  sheet's Approved/Imported per-cell art from the tracker, stitches ordered atlases matching sheets.js,
  rewrites the manifest). 13 material sheets re-composited + verified name-under-art. Run Slice + Reassign
  to batch. Weapons/armor stay on individual PNGs.
- **Hub HUD reskin tools (editor):** `Skin Hub Bars` (UISkin frame+fill on HP + idle bars), `Add Currency
  Icons` (existing), `Toggle Resume Bar (Editor)`.
- **Chat keyboard UX:** input lifts above the on-screen keyboard and closes on send (guild/DM/lobby share
  `ChatPanelUI`).
- **XP scales with recipe complexity:** `IdleManager` multiplies xpPerCycle by inputs count + total units +
  input materialTier (active + offline), capped x6; simple gathers unchanged. `QuestScaler` unaffected.
- **Royal Merchant capacity, all 6 categories** (migrations 042 + 043, applied live): inventory packs,
  exchange-slot cap, quest slots, slaying task slots, auto-drink mana (all per-player on player_settings),
  and guild-bank expansion (guilds.bank_slot_bonus + officer-gated `purchase_guild_bank_slots` RPC).
  `RoyalMerchantUI` has a generic Gm purchase path + owned/order/level gating. Persist now load-guarded
  (fixes BUG-004 clobber).
- **Status-effect foundation completed:** player DoTs now tick (ApplyPlayerDoT) + are cleansable, mirroring
  enemy DoTs; shields/cleanse/HOTs were already in.
- **Server hardening:** `boss-invite-notify` edge function built + deployed (anon-callable, host-gated,
  delegates to send-notification); exchange auto-close cron verified already live; asset-prompts seed
  confirmed STALE (do NOT upsert, would regress prompts).
- **Quest Board redesign:** reward icons + % progress + guaranteed-base/chance-bonus model (bonus = a
  tier-scaled rare material, gemstone/amber, 15%); accordion cards (tap-to-expand, red->green progress);
  base counts 4 daily / 3 weekly; claim toast (LootToastUI, XP + bonus); Bounties as a third tab.
- **Summoner 2-rune combos:** Siege Formation / Void Chain / Frozen Vanguard now drive the board
  (ConstructManager BuffDamage/FocusAll/SpikeAggro + status DoTs); unlock-gated, mana-paid. Numbers
  first-pass. Literal Frozen-Vanguard slow is a follow-up.
- **Bug tracker (`games/bug-report`) pass:** fixed BUG-007 (New Game title screen), BUG-008 (tap-driven
  intro); in_progress w/ committed fixes needing device retest: BUG-005/006 (Grimoire confirm null-guard),
  BUG-004 (settings load-guard); BUG-009 layout done (lore needs Create Grimoires re-bake); BUG-001 built
  (needs Build Item Source Index). BUG-002 left for the sprite pass.
- **Deferred (task chips):** literal Frozen-Vanguard enemy slow; combat marker timing at projectile impact.

## Session 2026-08-17, Multiplayer Chat P1 (guild chat over RPCs; realtime pending) (`multiplayer-chat-spec.md`)

- **Migration 037 (applied live + verified):** `chat_messages` (channel_type/channel_ref/sender/body,
  500-char check) + `chat_read_state` (both RLS-on). Guild-channel SELECT policy (realtime honors it).
  SECURITY DEFINER RPCs: `send_chat_message` (membership via `chat_can_post` + 5-msg/10s rate limit +
  length), `fetch_chat_messages` (with usernames, newest-first), `mark_chat_read`, `chat_guild_unread`.
  `chat_messages` published to `supabase_realtime`. Transport-agnostic (serves realtime + poll).
- **`ChatManager` (client, `GameManager.Chat`):** send/fetch/mark-read/unread; resolves the caller's
  guild id (`guild_members`) for the guild channel; one open channel kept fresh by a 3s poll.
- **`ChatPanelUI` + `BuildChatPanel` (Tools > Grimoire > Build > Build Chat Panel):** guild chat window,
  message list + bottom input, auto-scroll, "Join a guild" empty state; clones editable `MessageRow`
  prefab. Temp top-left "Guild Chat" hub button. Reuses hardened FriendPanel patterns (SafeArea,
  raycastTarget-off text, controller-on-root, AuthGate input).
- **Sequencing decision:** guild chat built RPC/poll-first (working + testable now); the realtime
  `RealtimeManager` (first websocket, Phoenix protocol) is the next step and drops in without schema/UI
  rework. **Remaining manual:** run the baker in-editor, art pass, two-account test (both in one guild).
- **Not built:** RealtimeManager (live delivery), lobby/DM/general channels, the unified chat pill.

## Session 2026-08-17, Multiplayer Chat P0, friend system + block + presence (`multiplayer-chat-spec.md`)

- **Migration 036 (applied live + verified):** `player_friendships` (requester/addressee, status
  pending/accepted/declined, unique pair) + `player_blocks` (both RLS-on). Presence reuses
  `players.last_active` (already bumped by PlayerDataService); online = within 5 min (matches the
  guild roster). Because `players` is "own row only" under RLS, all cross-player reads go through
  SECURITY DEFINER RPCs: `friend_search`, `friend_request` (auto-accepts a reciprocal request,
  re-opens a declined one), `friend_respond`, `friend_remove`, `friend_block` (also drops the
  friendship), `friend_unblock`, `friend_list` (accepted + incoming/outgoing pending, each with
  username + online), `friend_blocked_list`, `touch_presence`.
- **`FriendManager` (client, component on GameManager, `GameManager.Friends`):** wraps those RPCs;
  `SendRequestByUsername` chains search then request; presence heartbeat calls `touch_presence`
  every 60s while foregrounded. `IncomingRequestCount` for the future badge.
- **`FriendPanelUI` + `BuildFriendPanel` (Tools > Grimoire > Build > Build Friend Panel):** the P0
  Friends screen. Search-to-add, accept/decline incoming, friends list with online/offline dot,
  remove/block. Rows clone an editable `FriendRow` prefab; controller sits on an always-active root
  that toggles the panel child. Temporary top-left "Friends" hub button is the P0 entry (replaced by
  the chat pill in P1).
- **Remaining manual steps (not code):** run the baker in-editor, do the art pass on the panel +
  FriendRow prefab, and verify the flow across two accounts on-device. UI not yet skinned/tested.
- **Not built (later phases):** chat_messages/read_state, realtime `RealtimeManager`, guild/lobby/DM
  channels, general chat. See the spec's P1-P4.

## Session 2026-08-17, unified status-effect system + debuff scoping (`combat-engagement-spec.md`)

- **`StatusEffect` (new, `Combat/`):** typed effect model, `Dot`/`Hot`/`Buff`/`Debuff`/`Shield`,
  per-tick magnitude, radial-timer fraction. `Shield` is reserved and unused (player shields live on
  `PlayerData.ShieldHP`, not the list).
- **`CombatManager`:** enemy + player status lists (`EnemyStatuses`/`PlayerStatuses`), `TickStatuses`
  tick loop, change events. The single enemy DoT (weapon coatings, Barbed Shot) migrated onto
  `ApplyEnemyDebuff` so DoTs stack; `ApplyEnemyDot` kept as a delegating shim. `ApplyPlayerDebuff` +
  `CleansePlayer` exist and are **dormant** (nothing applies a player debuff yet).
- **Shields, single source:** `PlayerData.ShieldHP` (absorbed inside `PlayerData.DamageHP`), set by the
  Lifebinder shield spells. An earlier parallel status-shield pool was removed (it double-absorbed).
  `CombatManager.PlayerShield` reads `ShieldHP` for the HUD.
- **Lifebinder wiring (Phase 2 complete 2026-08-21):** Glacial Shield / Holy Aegis resolve as shields
  (matched by name/"absorb"/"aegis"). Cleanse now runs before the HOT/shield returns so HOT+cleanse
  (Cleansing Flame) and heal+cleanse (Radiant Heal, Mass Miracle) both fire; detection broadened to
  "remove ... debuff" phrasings, and a "one debuff" spell strips one via `CleansePlayer(int max)`.
  Phoenix Wave revive implemented: resolved before the HP cost so a near-dead caster can fire it; cast
  below 20% HP it restores 60% max HP plus a 15% absorb buffer, once per combat (reset in Configure).
  NOTE: cleanse stays effectively dormant until an enemy applies a player debuff (`ApplyPlayerDebuff`
  is unused in content so far).
- **UI:** `ZoneCombatView` enemy-debuff icon row (radial countdown, `ui_debuff_icons`);
  `CombatBuffBarUI` adds a shield chip + player-debuff chips to the HOT/meal aggregation.
- **Design decision, debuffs are dungeon/raid-scoped:** enemy-applied player debuffs + cleanse belong to
  dungeons/raids (active play), not idle zone combat (auto-resolved, no counterplay). Stripped the two
  Ashfen zone-elite player debuffs (Barrow Revenant Necrotic Aura, Thornwood Ancient Root Snare),
  replaced with non-debuff active mechanics (Grave Volley telegraph, Bramble Guard self-buff). Zone
  bosses keep control effects. Player-applied DoTs on enemies unchanged. See spec `## Dungeon Combat`.
- **`InventoryManager`:** initialize `_slots` to fix an NRE in `UsedSlots` before `Initialize`.

## Session 2026-08-02, Slaying Phase 2a, Slayer Hunts (`slaying-content-spec.md` S4)

- **`HuntManager` (static, PlayerPrefs, like SlayerProgress):** one active Hunt slot. A hunt pool of 6
  faction hunts (Beast/Outlaw @40, Undead @50, Void/Arcane @60, Nature @70) with kill target, duration,
  Slaying XP + GM + material rewards + a 10% exclusive-trophy chance. `StartHunt`, `OnKill` (counts
  target-faction kills, completes at target), lazy timer expiry (partial reward at >=50% kills, else none),
  4h cooldown. Timers are Unix timestamps (survive restarts).
- **`CombatManager`:** `OnEnemyKilled` -> `HuntManager.OnKill`; the active hunt's target faction spawns
  **2x** (`EffectiveWeight` in `PickWeighted`); hunt completion/expiry surfaces in the combat log.
- **`SlayingPanelUI`:** an interactive **Slayer Hunts** section, lists available hunts with Activate,
  shows the active hunt's kills/target + a live countdown (throttled `Update`), or the cooldown.
- **`CreateAccessories`:** the 6 exclusive Hunt Trophies (Outlaw Trophy, Beast Fang Necklace, Wraith
  Binding, Void Shard Pendant, Arcane Focus Shard, Nature Crown), accessories with +2% faction damage,
  matching the hunt reward names. Dev: Tools > Grimoire > Dev > Reset Slayer Hunt.
- **`HuntBannerUI`:** global live hunt-progress banner (own high-sort canvas, self-installed) on the hub +
  combat pages; kill count updates live as enemies die, tap opens the Slaying page. Hidden on
  Settings/Inventory; sits just below the boss-banner slot.
- **Crafting live-refresh (bug fix):** `CategoryTalentPanelUI` now subscribes to
  `InventoryManager.OnInventoryChanged`, so a recipe's "Needs X/Y held" + the Start button + tile
  highlights update the moment materials are consumed/acquired (was stale until page re-open).
- **Deferred to Phase 2b:** the Bounty Board (built, see next section), Boss Hunt (Lv85), 2nd hunt slot
  (Lv70), Hunt reward +20% XP (Lv60), 3x hunted-variant boost.

## Session 2026-08-07, Slaying Phase 2b, Bounty Board (`slaying-content-spec.md` S5)

- **`BountyManager` (static, PlayerPrefs, like HuntManager):** a weekly Bounty Board. A 15-target pool
  of named enemies across all tiers (bosses require 1 kill, elites 3, standard 8-10) with Slaying XP +
  GM + material rewards. **3 bounties drawn per week**, reset Monday 00:00 UTC (`NextMondayUtc`, redraws
  three distinct). `OnKill` ticks progress when the named target dies; `Claim` grants the reward once
  complete. Unlocks at Slaying 50. Reset timer is a Unix timestamp (survives restarts). Server
  `player_quests` cadence='bounty' reuse remains a future account-sync pass.
- **`CombatManager`:** `OnEnemyKilled` -> `BountyManager.OnKill` (alongside the Hunt hook).
- **`SlayingPanelUI`:** a **Bounty Board** section below Slayer Hunts, the 3 active bounties with
  progress/required, a live reset countdown, and a Claim button per completed bounty. Row helpers
  generalized (`InfoRowIn`/`ButtonRowIn`) so Hunts and Bounties share them. Dev: Reset Bounties (redraw 3).
- **`HuntBannerUI` (scope fix):** the hunt banner now shows **only** over the home hub and during an
  active fight (`CombatManager.SessionActive`), not on menu pages where it sat on top of content and was
  hard to read behind. (Was: everywhere except Settings/Inventory.)
- **Deferred to later Phase 2b:** Boss Hunt (Lv85), 2nd hunt slot (Lv70), Hunt reward +20% XP (Lv60),
  bounty "zone access required" marking, and the Quest Board display of active bounties.

## Session 2026-08-02, accessory equipment slot

- **New `EquipmentSlot.Accessory`** + `EnemyFactionTag.None` (all-faction sentinel). `ItemData` gains
  accessory fields (`accessoryFaction`, `accessoryDamagePct`, `accessoryResistPct`). Accessories grant a
  **faction-scoped combat bonus** (+damage vs the faction, -damage taken from it) rather than the
  quality-derived stat gear gets; `faction = None` = all enemies.
- **Wiring:** `PlayerData` carries the equipped-accessory channel + `GetAccessoryDamageMult` /
  `GetAccessoryResistMult`; `EquipmentManager` adds Accessory to the gear slots + reads it in `Recompute`
  (persists like other slots); `CombatManager` applies the damage mult in `ResolveAttack` and the resist
  in `EnemyStrike`; `CharacterPanelUI` shows the Accessory slot (equips via the existing picker).
- **`CreateAccessories` (editor tool):** authors the 4 dungeon-boss trophies as accessories,
  Harbinger's Mark (Void +10%/12%), Valdren's Apparatus Key (Arcane +10%/12%), Warden's Seal
  (Void +12%/15%), Firststone Key (Arcane +12%/15%), updating the two that CreatePhase4Items had made
  RareMaterials. Run it after the dungeon tools. Dual-faction trophies model their PRIMARY faction only
  (secondary +8% dropped for the single-slot model).
- **Unblocks:** boss-trophy drops now resolve to real equippable items; the same channel powers Slaying
  Hunt Trophies (add to CreateAccessories when Hunts land) and any faction-damage cosmetic.

## Session 2026-08-02, T4/T5 dungeons built, `dungeon-room-pools-t4t5-brief.md`

- **`CreatePhase4Dungeons` (editor tool):** authors the 4 dungeon bosses (The Veil Harbinger 18.5k,
  Valdren the Unfinished 20k, The Pale Vault Warden 32k, The Firststone Warden 38k, in
  Assets/Data/Enemies/Dungeons) + all 44 rooms (entrance/safe/boss + 8-room weighted pool each) + the 4
  `DungeonData` (The Breach 4A / Valdren's Keep 4B / The Pale Vault 5A / Firststone Sanctum 5B), wired to
  their host zones (`zone.dungeon`). Rooms reference the T4/T5 enemies (run Create Phase 4 Enemies first).
  Rec levels 65/70/82/90, first-clear XP 3500/3500/5000/5000. Re-runnable.
- **Two new puzzle minigames in `DungeonPuzzleUI`:** **VoidRiftSeal** (Pale Vault, seal 5 rifts dim to
  bright within 8s, brightness is the cue, wrong/timeout = 10 dmg + reopen) and **RuneLock** (Firststone, 3
  interdependent wheels: outer shifts middle, middle shifts inner, confirm to match target, no timer, wrong
  confirm = 10 dmg no reset). Breach reuses Glyph, Valdren's Keep reuses Weight.
- **Hazards** (RealityFracture / ArcaneSurge / AshStorm / StoneCollapseWide) stay reference-level, behaviour
  deferred, consistent with T1-T3.
- **Run to finalize:** Tools > Grimoire > Content > Create Phase 4 Dungeons (after Create Phase 4 Enemies),
  then save the scene. Boss accessory drops (Harbinger's Mark, Valdren's Apparatus Key, Warden's Seal,
  Firststone Key) reference items that need the accessory slot / item authoring; they no-op until then.

## Session 2026-08-07, Royal Merchant Phase 2 foundation, server-authoritative GM purchase (`royal-merchant-store-spec.md` S9)

- **Migration 031 (applied to live DB, verified):** `players.merchant_purchases text[]` idempotency ledger
  + `purchase_merchant_item(p_item_id, p_gm_cost)` RPC. One-time unlocks cannot be re-bought
  (`already_purchased`).
- **Currency-split resolved for the merchant path:** the spec's example RPC (S9.1) deducted from
  `players.gold_marks`, the **stale** side of the split. The client reads/writes `player_currency`, so that
  would have charged a wallet the player never sees (GM reappears on relog). The RPC deducts from
  `player_currency`, exactly like the exchange RPCs (020/025). A loud comment in the migration guards
  against a "fix" back to `players.*`.
- **`RoyalMerchantUI` reroute:** the auto-eat purchase no longer does a client-side `GoldMarks -= cost`
  (which never persisted). It calls `rpc/purchase_merchant_item`, **adopts** the server-returned balance
  (same pattern as buy orders/auctions), then applies the tier via `SettingsManager`. Offline/dev falls
  back to a local deduction so it stays testable without a backend (`ServerMode` = authed + configured).
- **Still stubbed (each a follow-up increment; the RPC + adopt-balance pattern is now in place for all):**
  auto-drink tiers, inventory packs, exchange slots, guild bank (existing `expand_guild_bank`), quest
  slots, Slaying task slots 5-7. Each is an item-id + an ApplyUnlock branch + its consuming-system wiring.
- **Not built:** a standalone `RoyalMerchantManager` (the purchase helper lives in `RoyalMerchantUI` for
  now, mirroring how `ExchangeUI` drives `MarketManager`); a visible failure toast (failures are logged +
  the balance simply stays put).

## Session 2026-08-02, Royal Merchant full store (Phase 1), `royal-merchant-store-spec.md`

- **`RoyalMerchantUI` rebuilt** from the auto-eat-only page into the full **5-tab categorized store**
  (Consumables / Inventory / Quests & Tasks / Cosmetics / Grimoires & DLC), a top-level nav page (spec
  decision 1.1). Scrollable, RectMask2D + SafeArea, tab bar, per-row cards, GM balance, confirm dialog.
  `OpenToCategory` deep-link entry added (callers are Phase 2).
- **Live:** Consumables > Auto-Eat tiers 1-3 (reuse the existing `SettingsManager.AutoEatTier` path +
  costs, unchanged per spec 1.2). **Honest stubs:** the Auto-Drink/mana tier + all GM slot rows
  (inventory/exchange/quest/slaying) render "Soon" (effect not wired); Cosmetics + Grimoires & DLC +
  large packs + task slot 8 render "In-app" (IAP, per CLAUDE.md do not hand-build receipt validation).
- **Deferred to Phase 2 (deliberately, flagged):** the `purchase_merchant_item` RPC + `merchant_purchases`
  column + `RoyalMerchantManager`, and the slot-effect wiring. Reason: Gold Marks have a **known
  currency-split** (`players.gold_marks` vs `player_currency.gold_marks`, noted in migration 020), and
  `GameManager` reloads GM from `player_currency`; the server deduct must be built against that once, when
  the first merchant_purchases item goes live. No live Phase-1 purchase needs the RPC (auto-eat uses the
  settings path). Auto-drink combat effect also Phase 2.

## Session 2026-08-02, crafting recipe deadlock audit + fix + validator

- **Audited all 213 talent recipes** for progression deadlocks (an ingredient whose earliest obtainable
  level exceeds the recipe's own level). Found 20 hard locks; the trigger was the Lv1 wand needing a
  Lv15 Iron Apparatus.
- **Fixed by aligning every ingredient at or before its earliest consumer.** Lowered 9 intermediates
  (Bronze Bar 5->1, Vellum 5->1, Fine Vellum 40->25, Glean Enchant Seal 20->10, Runic Cog 35->25,
  Binding Sigil 55->45, Moonbloom 25->15, River Fishing 15->10, Steel Clockwork Apparatus 50->35;
  Adamantine Apparatus 80->85 for its Void Alloy input). For arcane weapons, added a tier-1 **Bronze
  Apparatus** (item + Lv1 assembly recipe) so the apparatus ladder mirrors bow limbs
  (Bronze/Iron/Steel/Mithril/Void) and wands/staves stay at their tier level (wand back to Lv1).
- **Durability:** intermediate levels updated in `CreateEconomyTalents`; `StaffMats` remap + Bronze
  Apparatus in `AddGearRecipes` + `CreateEconomyMaterials`; apparatus assembly recipes are hand-authored
  in `Artificing.asset` (edited directly). Re-audit: **0 locks**.
- **`RecipeValidator`** (Tools > Grimoire > Validate > Recipe Level Locks) re-runs the same check over
  all TalentData + enemy drops to catch regressions.
- **Unity re-run to finalize option A:** Create Economy Materials -> Add Gear Recipes -> Validate Recipes
  (creates the Bronze Apparatus item + remaps the wand/staff recipes to it; assets are already lock-free
  in the interim).

## Session 2026-08-02, email-OTP password recovery + enemy-icon recovery

- **Password recovery via email OTP (built + verified).** `AuthManager.VerifyRecoveryOtp`
  (`POST /verify` type=recovery -> session) + `UpdatePassword` (`PUT /user`, new `Put` helper).
  `AuthGateUI` gains a runtime "Forgot password?" link -> a `Recover` mode reusing the wired fields
  (username=code, password=new password): send code -> verify + set password -> signed in. No Site URL /
  localhost redirect involved. **Dashboard requirement:** the Supabase "Reset Password" email template
  must send `{{ .Token }}` (the 6-digit OTP), not `{{ .ConfirmationURL }}` (done). Domain + a branded
  reset page / App Links are a launch-time upgrade (roadmap).
- **Enemy-icon loss fixed + guarded.** The `CreateXEnemies` tools set `icon=null` on every run, so an
  earlier zone-1 regen wiped 7 zone-1 enemy icons. Restored them from git (`6b76f71`, refs verified) and
  guarded the null with `if (isNew)` in `CreatePhase2/3/4Enemies` + `CreateZoneEnemies` so regeneration
  now preserves assigned art. Note: committed art peaked at 8 icons; anything assigned beyond that was
  never committed and isn't recoverable, commit after an art pass.

## Session 2026-08-01, combat-hub section rework + Slaying re-home + store REQUEST

- **Combat page reworked into a section hub** (`combat-engagement-spec.md` IA): `CombatHubUI` now shows a
  runtime **section overlay** (opaque, in front of the legacy zone/dungeon lists so no prefab rewiring)
  with four cards, **Slayer / Zone Combat / Dungeons / Raids**. Slayer opens the full Slaying page; Zone
  Combat and Dungeons drill into a back-able scrollable list built at runtime from `_zones` + `ZoneAccess`
  (routes through `CombatManager.EnterZone`/`EnterDungeon`, reports to its own status line); Raids is a
  locked "coming in a later update" card (Raids stay hard-deferred per CLAUDE.md). The legacy `BuildTiles`
  lists still exist underneath but are covered.
- **Full Slaying page re-homed** to Combat > Slayer. `CombatTabUI` (Combat Progression) no longer launches
  it, it keeps only an informational Slaying level line pointing to Combat > Slayer.
- **Royal Merchant store: reconcile handed to Chat** as `royal-merchant-store-REQUEST.md`. The as-built
  `RoyalMerchantUI` (GM auto-eat store) conflicts with `monetization-scope.md` (Royal Merchant = IAP vendor
  inside the Exchange; tickets/cosmetics/Grimoires; the auto-eat tiers are not in it). The full categorized
  store (Consumables/Inventory/Cosmetics/etc.) is BLOCKED on that reconcile before building.
- **Deferred/next:** Slayer bounties on the quest board (they ride `player_quests` cadence='bounty'; render
  once bounties are built); an **accessory equipment slot** keeps coming up (boss trophies + Slaying Hunt
  Trophies both assume one), worth doing as its own task.

## Session 2026-08-01, T4/T5 enemies + zones, `phase4-enemy-content-brief.md`

Authored the T4/T5 enemy content (the prerequisite that unblocks the T4/T5 dungeons). Chat delivered
`phase4-enemy-content-brief.md` (resolves the earlier REQUEST); Code authored it.

- **`CreatePhase4Enemies` (editor tool, Tools > Grimoire > Content):** 28 EnemyData, 24 standard/elite
  + 4 zone bosses, across **Veilborn Wastes (4A)**, **Shattered Citadel (4B)**, **Ashenwold (5A)**,
  **Elder Reaches (5B)**. Full per-enemy stats from the brief (defense/accuracy/evasion/block, not
  role-defaults; block stored as a 0-100 percent). Creates the four `ZoneData` (tier 4 gate 91, tier 5
  gate 141), wires the enemy pool + zone boss, sets `hasDungeon`/`dungeonName` (The Breach / Valdren's
  Keep / The Pale Vault / Firststone Sanctum), VoidPulse combat event on the two void zones, and
  registers all four in the CombatHub. Special/boss abilities are reference text (behaviour deferred,
  same as Phase 2/3). Re-runnable.
- **`CreatePhase4Items` (editor tool):** authors the new T4/T5 materials (Soul Residue, Void Crystal/
  Core/Shard, Aetheric Fragment, Starstone Ore Chunk, Soulite Dust/Fragment, Soul Essence, Grimoire
  Steel Fragment, Wyvern Heart, Ancient Fang, Worldtree Shard, Masterwork Ancient Sigil, etc.) + the
  four zone-boss trophies, idempotent (skips anything already in the ItemRegistry), registered so drops
  resolve. Run it after Create Phase 4 Enemies.
- **Known gaps / notes:**
  - Boss spawn still uses `CombatManager`'s flat 5% const (`BossSpawnChance`), so the brief's 1-in-15
    for T5 bosses is recorded on the zone asset (`bossSpawnChance`) but not honoured at runtime yet.
  - **No accessory slot exists** (`EquipmentSlot` has no Accessory). The zone-boss "accessory" drops
    (and the Slaying Hunt Trophies) are authored as Pristine collectible trophies for now; an accessory
    slot + the minor +faction-damage channel is a separate task.
  - A few generic boss-loot placeholders in the brief ("Pristine weapon", "Legendary weapon/component",
    "Pristine Vestments piece") are not authored (not concrete items); boss-loot polish later.
- **Next:** build the four dungeons, `CreatePhase4Dungeons` (rooms reference these EnemyData now that
  they exist) + the two new puzzle minigames (VoidRiftSeal, RuneLock) + wiring the four new hazard
  behaviours. The four dungeon bosses are already fully specced in `dungeon-room-pools-t4t5-brief.md`.

## Session 2026-08-01, Slaying content (foundation), `slaying-content-spec.md`

Built the client-side foundation of the Slaying content system (TB#21 follow-on). No new migration
(faction counters + titles persist in PlayerPrefs for the alpha, same posture as onboarding; the
server sync columns come with the account-sync pass).

- **`SlayingTalent` (rewritten):** full Lv1-100 unlock ladder. Elite spawn bonus is now the spec's
  cumulative curve (+2% Lv5 -> +20% cap Lv95). Adds `GetHuntedSpawnChance` (L15 5% -> L100 15% lerp),
  Finishing Blow params (unlock Lv10, threshold 15/20/25% at Lv10/45/80, cooldown 30s->20s at Lv80),
  and the feature gates (FactionTracking 30, Hunts 40, Bounty 50, 2nd Hunt 70, BossHunt 85,
  Slayer's Eye 90, Capstone 100). `Ladder[]` drives the page + Next-Unlocks.
- **`SlayerProgress` (new, Core):** per-faction kill counters + separate Hunted-kill counters (6
  factions), Faction Mastery titles (100 Hunter / 500 Slayer / 1000 Bane / 2500 Master), equipped
  display title, and the Lv100 capstone (`CapstoneDamageMult` = +5% vs all factions). Counting begins
  at Slaying 30 (spec S6). PlayerPrefs-backed with an in-memory cache.
- **`CombatManager`:** Hunted Variant overlay on non-elite standard spawns (`GetHuntedSpawnChance`):
  +40% HP (`_enemyMaxHpOverride`), +15% enemy damage (EnemyStrike), 2x Slaying XP + `dropChance` x1.3
  on kill; faction counters via `SlayerProgress.RecordKill` (fires `OnSlayerTitleEarned` on a crossing);
  Finishing Blow backend (`CanFinishingBlow`/`TryFinishingBlow`, cooldown gate, boss/co-op excluded);
  capstone +5% folded into `ResolveAttack` (direct hits; construct/coating-DoT damage does not get the
  5% yet). `CurrentEnemyHunted` + `EnemyHPRatio` exposed for the view.
- **`SlayingPanelUI` (rewritten):** full scrollable page (RectMask2D) per spec S7, passive bonuses,
  Faction Mastery rows (kills + current/next title), Titles-Earned selector (tap to display, incl.
  the capstone title), Next Unlocks, and Hunts/Bounty shown as "coming soon". `CombatTabUI` shows the
  Slaying summary (level, elite/hunted rates, active title) + a **View Full Slaying Page** button, its
  nav home (spec S1), not a top-level nav entry.
- **`ZoneCombatView`:** orange `[Hunted]` nameplate mark, the Finishing Blow tap button (appears only
  when the enemy is executable), and a title-earned toast via `TooltipManager`.
- **Dev:** Tools > Grimoire > Dev > Slaying +5,000 / +100,000 XP, Grant Test Faction Kills (600 each),
  Reset Slayer Progress.
- **Deferred (specced, not built):** Slayer Hunts (HuntData/BossHuntData SOs, HuntManager, hunt-spawn
  wiring, exclusive-drop ItemData), the Bounty Board (`player_quests` cadence='bounty' + 15 bounty
  defs + weekly reset), and title display on the guild roster. These are the next Slaying content pass.

## Session 2026-08-01, Royal Merchant (auto-eat tiers)

- **Royal Merchant (TB#27, `consumables-spec.md`):** the idle auto-eat upgrade tiers.
  `migration 030_auto_eat_tier.sql` adds `player_settings.auto_eat_tier` (int, applied);
  `SettingsManager.AutoEatTier` + `SetAutoEatTier` load/persist it. `CombatManager.CheckAutoEat` now
  reads the tier: Free 25%/2.0s/lowest-quality/1x; T1 threshold->40%; T2 best-quality pick; T3 delay
  0.5s + 3 auto-eats/encounter (`_autoEatUsed` bool -> `_autoEatCount`). `RoyalMerchantUI` storefront
  (5 tiers, current highlighted, sequential/additive GM purchase deducting `Player.GoldMarks`), opened
  from a "Royal Merchant" button on the combat hub; self-installed by `NavigationDrawerUI`.
  **Deferred:** T4 auto-mana for Arcanists (tier buyable, effect not wired), real-money IAP (Unity IAP
  + RevenueCat, per CLAUDE.md do not build custom), and a server-authoritative GM-purchase RPC (deducts
  client-side for now, like the Exchange).

## Session 2026-08-01, quest server layer (alpha swap-in)

- **Quest server layer (TB#14, `migration 029_player_quests.sql` applied):** `player_quests` table
  (assignment + progress + claimed + scaled rewards, keyed `(player, quest, cadence, resets_at)`) with
  own-row RLS, and `collect_quest_reward(p_id)` SECURITY DEFINER RPC that flips claimed atomically and
  grants the currency portion into `player_currency` (returns silver/gold + rewards_json).
- **`QuestManager` swapped to server-authoritative when authed** (falls back to PlayerPrefs offline,
  gated by `ServerMode`): `LoadFromServer` GETs the player's rows (filters expired, prunes them), assigns
  fresh windows via `UpsertNew`, patches progress via `PatchProgress`, and routes Claim through
  `collect_quest_reward` (then applies XP/items + optimistic currency locally). A `_serverLoading` guard
  prevents the board-open `EnsureAssigned` from racing the async load. The quest POOL stays in Unity
  Resources; the client assigns from it and persists the result. **Deferred:** the `assign_quests` Edge
  Function / pg_cron (client-driven reset works); per-progress PATCH is unthrottled (fine for kill/gather
  cadence). Migration applied to `mvyxponuacmicqlriwqq`.

## Session 2026-08-01, board sweep (onboarding, Slaying page, Aldric, tool pouch, T4/T5 ask)

- **Tool pouch (TB#10): already solved, closed.** Equipped tools live in `EquipmentManager._tools`
  (a per-talent dictionary), not the inventory; `EquipTool` moves the tool out of the bag and
  `UnequipTool` returns it. All 8 tool talents can be equipped at once with zero inventory cost. No build.
- **Aldric reconcile (TB#18):** kept the zone boss "Aldric the Poacher King"; renamed the T1 dungeon boss
  "Aldric the Wolf" -> **"Garrik the Wolf"** (the Poacher King's enforcer) in `CreatePhase1Dungeons.cs`.
  The Warren / Den / Key stay Aldric's lair. **Re-run Create Phase 1 Dungeons**; the old
  "Aldric the Wolf" enemy asset is orphaned, delete it.
- **T4/T5 dungeons (TB#20):** Dustin decided T4 (Veilborn Wastes) + T5 (Ashenwold) DO get dungeons;
  handed the design to Chat as `dungeon-room-pools-t4t5-REQUEST.md`.
- **Slaying Mastery page (TB#21, `SlayingPanelUI`):** a dedicated Slaying progression modal (level + XP
  bar, elite-spawn bonus + next threshold, level unlocks Lv10 Finishing Blow / Lv20 spawn scaling /
  Lv25 4th task slot / Lv100 cap, earn-XP note). Self-installed by `NavigationDrawerUI`, opened from a
  "Slaying Mastery" button on the combat hub. Marksmanship/Spellcasting/Warfare stay retired.

## Session 2026-08-01, T4/T5 dungeon brief landed (foundation + prereq)

- **`dungeon-room-pools-t4t5-brief.md` (Chat v1.0) placed.** Four dungeons (The Breach 4A, Valdren's Keep 4B, The Pale Vault 5A, Firststone Sanctum 5B), one per zone, with full boss stats, room pools, first-clear XP (T4 3500 / T5 5000), four new hazards, and two new puzzles.
- **Foundation added:** `DungeonHazard` gains RealityFracture/ArcaneSurge/AshStorm/StoneCollapseWide (HazardName wired, simplified tick like the others); `DungeonPuzzle` gains VoidRiftSeal/RuneLock (minigames come with the dungeon build).
- **BLOCKED prerequisite:** the ~20 T4/T5 ZONE enemies the rooms reference do NOT exist as EnemyData, and enemy-zone-tables.md lacks their combat stats. Handed to Chat as `phase4-enemy-content-REQUEST.md`. Sequence: Chat enemy brief -> author T4/T5 enemies + zones (CreatePhase4Enemies) -> build the dungeons (CreatePhase4Dungeons + the two new puzzle minigames). The four DUNGEON bosses are already fully specced in the dungeon brief.

## Session 2026-08-01, combat-hub cleanup + Royal Merchant nav

- Removed the Slaying Mastery + Royal Merchant buttons from the combat hub (kept the DEV Force Boss control).
- **Royal Merchant is now a nav entry:** `NavigationDrawerUI.AddRoyalMerchantNav` clones a drawer button at startup (matches the style), labels it "Royal Merchant", and opens the modal; added to `RelayoutNav`.
- **Slaying Mastery page parked:** `SlayingPanelUI` stays built + self-installed but unreachable until its content design lands. Handed the "what Slaying offers" question to Chat as `slaying-content-REQUEST.md` (slayer zones/hunts, hunted monster variants, progression track, page home).

## Session 2026-08-01, natural tooltips (onboarding Step 5)

- **`TooltipManager` (fire-once contextual hints):** any system calls `TooltipManager.Instance.Show(id, text)`; each id fires once per account (whole shown-set in one PlayerPrefs key, `tips_shown`). Self-installed by `NavigationDrawerUI`; `ShowPanel` fires first-open tips for Inventory/Combat/Exchange/Talents/Quests, and the first talent level-up fires one via `TalentManager.OnTalentLevelUp`. Dismissible card (X + 8s auto-hide). Dev: **Tools > Grimoire > Dev > Reset Tooltips**. Remaining onboarding-flow triggers (first WYWA welcome, boss spawn, Grimoire cooldown) are easy one-line `Show` adds.

## Session 2026-08-01, onboarding polish + combat-hub button move

- **Onboarding:** removed the Skip button (the Grimoire choice is required for new accounts). Added a
  per-step **background-sprite layer**: `OnboardingUI` loads `Resources/Onboarding/<key>` (`intro1`,
  `intro2`, `intro3`, `grimoire_choice`) and shows it behind the content, dark fallback when absent, so
  art just drops into `Assets/Resources/Onboarding/`. Added a `GrimoireData.lore` `[TextArea]` field,
  shown under the tagline on the Grimoire choice (content still needs authoring per subclass).
- **Combat-hub buttons** (DEV Force Boss / Slaying Mastery / Royal Merchant) moved from top-right to
  **top-left**, they were behind the S10e notch.
- Dev: re-test onboarding via **Tools > Grimoire > Dev > Reset Onboarding**, then Play.

## Session 2026-08-01, onboarding spine

- **Onboarding spine (`onboarding-flow.md`, `OnboardingUI`):** first-run flow on a top-most canvas that
  blocks the game until the player picks a Grimoire. Step 1 World intro (3 text panels, 8s auto-advance
  or tap, Skip jumps to the choice) and Step 4 Grimoire Choice (7 starters from `GrimoireMgr.Owned` in a
  horizontal scroll, per-subclass accent colour, tap -> preview of tagline + signature passive + idle
  behaviour, Confirm -> `EquipGrimoire` + `ResetSwapCooldown` so the first pick isn't a 24h swap ->
  `PlayerPrefs["onboarding_complete"]=1`). Self-installed by `NavigationDrawerUI`; self-destroys if
  already complete. Dev reset: **Tools > Grimoire > Dev > Reset Onboarding**.
  **Deferred (art/scripted, per the spec):** Step 2 interactive Foraging tutorial, Step 3 Bowstring
  combat tutorial (tutorial-combat no-death flag), the natural `TooltipManager` (fire-once tooltips),
  and the first-WYWA welcome variant. Onboarding state is client-side (PlayerPrefs) for now; the server
  `players.onboarding_complete/step` columns exist for the alpha sync.

## Session 2026-07-31, STEP 10 zone boss Phase A (solo) + STEP 9 remainder + melee/magic fix

- **STEP 9 remainder done:** `ZoneCombatView.HasWeakPointRevealTalent` now gates on the equipped Warden
  subclass level (Sharpshot Deadeye Lv59 / Lone Wanderer Lone Wolf's Eye Lv38) instead of hardcoded
  false. The rings + arc-fill UI were already built; STEP 9 is complete.
- **Melee/magic equip double-count fixed** (`GetMeleeAttack`/`GetMagicAttack`), matching the ranged
  reconcile. `GetDefense`/`GetMaxHP` left (deliberate x3 weighting).
- **STEP 10 Phase A, SOLO zone boss (`zone-boss-implementation-brief.md`):** a boss now rolls at 5%
  after a standard kill in an **active** session (`CombatManager.SessionActive`, set by the combat
  view's foreground state), one at a time, 10-minute despawn. `CombatManager` exposes `BossActive`,
  `PendingBoss`, `BossSecondsRemaining`, `EngageBoss()`, and events `OnBossSpawned`/`OnBossRetreated`/
  `OnBossFightEnded(bool,CombatSessionTally)`. `ZoneCombatView` shows a red boss banner with a live
  mm:ss countdown (tap to engage), and a Victory/Defeated results overlay (grimoire XP, Slaying XP,
  loot) with a Return-to-Hub button. Engaging forfeits the current fight and drops into the solo boss
  at base HP (x1.0). Boss loot/XP reuse the normal kill path; results reuse a `CombatSessionTally`.
  **Deferred to Phase B/C:** the pre-boss lobby, party HP scaling (x1.6/x2.2), real-time shared-HP
  multiplayer, and the P1 boss-spawn push notification.
- **Global boss banner:** `BossBannerUI` on its own high-sort canvas floats over every page EXCEPT
  Settings and Inventory while a boss is waiting (so the 10-min timer is visible anywhere); tapping it
  opens the combat view and engages. `NavigationDrawerUI` self-installs it (exposes `ActivePanel`).
  The old in-combat banner in `ZoneCombatView` was removed (results overlay stays). Dev aid:
  `CombatManager.DevForceBossSpawn()` + a self-built "DEV: Force Boss" button on the combat hub.
- **STEP 10 Phase B foundation (`migration 027_boss_lobby.sql`):** `boss_lobby` table (host + 2 guest
  slots, per-player ready flags, `boss_current_hp`/`boss_max_hp` for the Phase C shared pool, status,
  despawn_at) with RLS (participants read; host insert/delete; participants update), `join_boss_lobby`
  / `leave_boss_lobby` SECURITY DEFINER RPCs, and realtime enabled. **Migration 027 applied** to the
  Project Grimoire Supabase project (mvyxponuacmicqlriwqq) via the Management API.
- **STEP 10 Phase B client, `BossLobbyManager` (built):** create/join/leave/ready/kick/start over the
  `boss_lobby` REST + RPCs, with poll-based sync (2s; the codebase has no websocket realtime, guild
  voting polls the same way, so the brief's "realtime" is a poll). Party helpers (`PartySize`, `IsHost`,
  `AllReady`) and `ScaledBossHP(partySize, baseHP)` (x1.0/1.6/2.2). Registered on GameManager
  (`GameManager.BossLobby`), auto-created.
- **STEP 10 Phase B, `PreBossLobbyUI` + routing (built):** self-building lobby screen (own high-sort
  canvas, self-installed by NavigationDrawerUI) driven by `BossLobbyManager.OnLobbyChanged`, boss
  title, live retreat countdown, host + 2 guest slots with ready state, host Kick, Ready/Unready,
  Leave, and START FIGHT (host-only, all-ready-gated, shows party size). The boss banner tap now
  routes here (`OpenForPendingBoss`: claim boss -> CreateLobby -> show; solo fallback if the lobby
  can't be created). Host START FIGHT flips the row to active; every client's next `OnLobbyChanged`
  runs `CombatManager.BeginBossFight(boss, boss_max_hp)` (party-scaled HP via `_enemyMaxHpOverride`)
  and opens the combat view. Solo host = party of 1 = base HP, fully testable single-account.
- **STEP 10 Phase B, guild invites + guest discovery (built):** an empty lobby slot (host) shows an
  Invite button opening a sub-panel of online guildmates (`guild_members` joined `players`, filtered to
  `last_active` within 5 min, excluding lobby members and self); tapping one adds them to the slot.
  `BossLobbyManager.DiscoverMyLobby` polls every 12s while not in a lobby, so an added guest's client
  adopts the waiting lobby and opens `PreBossLobbyUI` without a push notification.
  **Still deferred:** invite push notifications (FCM P1, nicer than the discovery poll) and cross-zone
  guest boss resolution (a guest resolves the boss from their own current zone).
- **STEP 10 Phase C, shared boss HP (built, needs multi-account to verify):** co-op boss fights share
  one server-authoritative HP pool. `migration 028_boss_shared_hp.sql` (applied) adds `boss_take_damage`
  (participant-only, atomic decrement, floors at 0, flips status to complete; amount 0 = cheap read).
  A lobby-started fight carries `_lobbyFightId`; `CombatManager` centralises damage through
  `DamageEnemy`/`CheckEnemyDead` (local HP is optimistic, kills are gated), flushes accrued damage to
  `BossLobbyManager.ReportBossDamage` every 1s, adopts the returned authoritative HP, and resolves the
  kill (per-player loot/XP via the normal `OnEnemyKilled` path) when the server pool hits 0. A network
  error returns hp = -1 and is ignored (never a false kill). Solo-via-lobby (party of 1) exercises the
  whole path single-account; 2-3 player reconciliation needs multiple accounts.
  **Push-notification blocker (noted):** the `send-notification` edge function requires the service
  role, so the anon client can't call it directly, invite pushes need a new anon-callable sender edge
  function (verify host -> service-role send) or a pg_net DB trigger. Deferred as infra; invites work
  via the discovery poll meanwhile.
  **Phase C remainder:** party HP frames and quick-comm.

## Session 2026-07-31, TaskBoard bottom-8 pass (gathering/UI/armor/WYWA fixes + 2 Chat requests)

- **Rare materials from gathering (TB#25/26):** new `TalentActivity.rareLoot` + `rareLootChance`
  channel, rolled independently of primary loot in `IdleManager` (a landed attunement nudges the odds
  ×1.5). Amber moved off Delving: it is now a rare bonus drop while **Felling** (tier tracks the tree,
  Crude..Pristine); gemstones are a rare bonus drop while **mining** in Delving. The dedicated
  "Collect Amber"/"Chip Gemstone" idle activities were removed. Re-run **Create Economy Talents**.
  Starting drop chance 0.10/cycle (flagged for playtest tuning).
- **Idle bar text (TB#28):** `ActiveIdleBarUI.LayoutBar()` re-anchors the row to the bar's right edge
  ([name][time][progress][X]); name is right-aligned and clamped so long names truncate left of the
  timer instead of sliding under it. Width-independent, runtime (no canvas rebuild). Removed the old
  runtime `-52` progress-bar shift.
- **Enemy faction ID (TB#30):** kept the enemy-category kill quests as-is; added a coloured
  `[Faction]` tag to the combat nameplate + a faction-tinted placeholder box in `ZoneCombatView`
  (Outlaw/Beast/Undead/Arcane/Void/Nature). The faction-reputation DLC hook stays empty.
- **Armor off-type penalties (TB#31):** new `EquipmentStats.ArmorOffTypePenalty` applied in
  `EquipmentManager.Recompute`. Vestments: large physical-defence penalty + minor DEX. Plate: large
  DEX + minor INT. Leather: minor INT. Quality-scaled; armour rating floored at 0. First-pass
  magnitudes, tune with the combat-balance reconcile.
- **WYWA resume refresh (TB#27):** backgrounding again while the WYWA popup is open now folds the new
  away gap into the uncollected result (`IdleManager.MergeSessionResults`) and the open panel
  re-renders (relaxed the `activeSelf` guards in `WhileYouWereAwayUI`). Was: stale, showed only the
  first gap.
- **Combat balance reconcile (TB#32, `combat-balance-reconcile.md`):** implemented Chat's v1.0.
  `PlayerData.GetRangedAttack` DEX equip no longer double-counted (out of the x1.2, added flat once).
  Weak-point/bullseye crit 2.0 -> 1.6 (`BowstringMechanic._arcMaxMultiplier`). In
  `WardenBowstringMechanic`, a charged ability ring now REPLACES the crit (no longer stacks on top),
  Armor Piercer is additive (+0.15) not multiplicative, Aimed 2.0->1.8, Long Shot 8.0->3.0, and a
  hard `Mathf.Clamp(mult, 1.0, 2.5)` caps any single active shot. Zone-1 enemy defense raised 3-10 ->
  10-18 in `CreateZoneEnemies` (both Grimwood Fringe + Saltmarsh Shore). Re-run **Create Zone Enemies**.
  Melee (`GetMeleeAttack`) and magic (`GetMagicAttack`) had the same equip double-count and were
  fixed the same way (equip out of the x multiplier, flat once) at the user's request, extending the
  Warden-scoped spec. `GetDefense`/`GetMaxHP` carry deliberate x3 milestone/equip weighting and were
  left as-is.
- **Offline combat on WYWA (TB#29, `offline-combat-wywa.md`, Option A summary-only):** new
  `CombatSessionTally` (Core) accumulates grimoire XP (via new `CombatXPManager.OnXpAwarded` choke
  point), Slaying XP, drops, consumables used, and a knockout flag during live zone combat.
  `CombatManager.FlushAndStopCombat` ends the session and returns the tally; `GameManager` persists it
  to PlayerPrefs on background/quit and shows it on return/cold-launch via
  `WhileYouWereAwayUI.ShowCombatResult` (reuses the idle WYWA panel; consumables render in a muted
  style). No offline kill simulation (Option B deferred). Idle and combat are mutually exclusive, so
  only one WYWA fires.

## Repo layout
- `Project-Grimoire` (public), this repo: design docs (`docs/`), Supabase SQL (`supabase/migrations/`), and the Unity project as a **git submodule** at `ProjectGrimoire/`.
- `ProjectGrimoire` (private), the Unity/C# game. Chat cannot read it (private → 404); design docs + SQL here are public and readable.

## Phase status
- **Phase 1:** complete (managers, ScriptableObjects, Bowstring mechanic, idle loop, Supabase + FCM).
- **Phase 2:** guild system + Guild Merchant complete (below). Exchange buy orders + auctions now functional server-side (migration 022) + client-wired. Remaining Phase 2: Vanguard combo panel into combat (verify), zone content, sprite pass, auction buyout UI control. Arcanist trio (Runeweaver, Summoner, Lifebinder), aggro, and the progression rebalance are done.

## Session 2026-07-29, quest system + Talents merge + combat progression reconcile

- **Quest system (client-first):** `QuestDefinition` SO + `QuestManager` (weighted daily/weekly
  assignment, UTC resets, zone-tier gating, progress matching, claim + reward grant, PlayerPrefs
  persistence, pool loaded from `Resources/Quests`) + `QuestProgressTracker`. Quest Board UI (windowed,
  Daily/Weekly, layout-group cards) + `GamePanel.Quests` nav. `QuestScaler` scales targets/rewards by
  tier + real talent XP curve; pool banded (`maxZoneTier`) + 5 fill quests (30 total). Tracking events
  added: `OnItemAdded`, `OnEnemyDefeated`, `OnXPAdded`. Server layer (player_quests table, assign
  Edge Function, collect RPC) is the deferred alpha swap-in. Docs: `daily-weekly-quest-system-scaling.md`.
- **Tools menu:** 67 flat entries reduced to Build/ Content/ Dev/ submenus; 6 dead one-time tools deleted.
- **Talents menu merged:** Gathering + Crafting now one combined list (`_mergeGatheringAndCrafting`),
  single "Talents" nav entry (`Build Talents Menu`).
- **Idle bar:** stop-X moved inside the bar's right edge (clear of the menu button); progress bar
  shifted left to make room. Attunement slider: bar persistent while running, green target flashes in
  per window, tap brought to front so it registers (temporary; per-talent sprite attunements later).
- **Combat progression reconcile** (`combat-progression-reconcile.md`): per-Grimoire XP was already
  wired (`CombatManager.AwardDamageXP(_grimoireId)`), and zone gating already reads
  `CombatXP.TotalCombatLevel`. Removed the redundant shared `Marksmanship` award in `BowstringMechanic`;
  added a kill bonus (25% of Slaying value to the equipped Grimoire, additive with Slaying); added a
  Slaying Mastery section to `CombatTabUI`. Marksmanship/Spellcasting/Warfare surface in no UI (retired).
  Skipped the banked-XP migration on purpose: the Grimoire already earned damage XP those sessions, so a
  transfer would double-count. Deferred cleanup: delete the retired shared-talent enums/SOs +
  `GetHighestCombatTalentLevel`. CLAUDE.md's per-Grimoire combat rule is now accurate as-built.

## Session 2026-07-25, Wayfarer's Exchange buy orders + auctions

The Exchange tables existed since migration 004 and the store side was modernised in 020, but the
**transaction RPCs for buy orders and auctions were never built**, and buy-order placement deducted
escrow client-side only (so `cancel_buy_order` refunded money never charged, an exploit).

### Server (migration 022, run AFTER 021)
Six server-authoritative SECURITY DEFINER RPCs, mirroring `purchase_store_listing` (mutate
`player_currency`/`player_inventory`, return the caller's new balance):
- `place_buy_order` (real escrow out of the wallet), `fulfill_buy_order` (0% fee, delivers the item
  to the buyer server-side, pays the seller from escrow, draws down remaining qty).
- `place_auction_bid` (escrow bid, refund previous high bidder, 5% minimum increment enforced),
  `buy_auction_buyout` (fee on sale, refund standing bidder, deliver item, complete),
  `close_ended_auctions` (hourly cron: winner delivery + seller payout, or return to seller on no bids).
- `sweep_expired_buy_orders` (daily cron: refund remaining escrow).
- Added `quality int` to auctions + buy orders (delivery is quality-aware per the migration-021
  `player_inventory` key), `expires_at` on buy orders, `ending_soon_notified` on auctions.
- **SM-only** (buy orders/auctions match the as-built single-price columns; the store side stays
  dual-currency). Item delivery uses the `(player_id, item_id, quality)` inventory key.
- **pg_cron not yet scheduled:** enable pg_cron, then schedule `close_ended_auctions` (hourly) +
  `sweep_expired_buy_orders` (daily) per the comment block in 022.

### Client (MarketManager + ExchangeUI)
- `PlaceBuyOrder` now routes through `place_buy_order` (server escrow) and adopts the returned
  balance instead of pre-deducting client-side. `CreateAuctionListing` carries item quality.
- New `PlaceAuctionBid` / `AuctionBuyout` methods (adopt balance; buyout adds the delivered item).
- `fulfill_buy_order` result adopted for the seller's balance.
- Auction rows in the item-detail view are display-only in the builder (`withButton:false`); made
  tappable at runtime → open the **bid panel**: a custom bid-amount input (pre-filled to the minimum,
  shows current + minimum bid) plus a **Buyout** button (shown only when the auction has a buyout).
  `ExchangeBidPanel` built by `BuildPlaceBid` in `Build Exchange UI` (re-run it + Ctrl+S to get the
  panel). Server errors are mapped to player-facing messages (outbid, insufficient funds, ended).
### UX pass (on-device testing feedback)
- **Cancel listing fixed:** the direct PATCH failed RLS (42501) and never returned the escrowed
  item. Now `cancel_store_listing` RPC (migration 023): verifies ownership, cancels, and hands the
  item back (text→int quality map for the inventory key). MarketManager re-adds it.
- **Notch:** the Exchange header/close now live inside a `SafeAreaFitter` built into `Build Exchange
  UI` itself (a rebuild used to wipe the wrapper Apply-Safe-Area added).
- **Item detail de-cluttered:** active-buy-order list + "Sell This" removed; store section relabeled
  "Sell Orders"; "Place Buy Order" moved to the action row.
- **Create panel:** captions sit BESIDE fields (not placeholder-in-field); shows **Total** and a
  **recent-average suggested price** (qty-weighted from sale history) alongside the fee; tighter buttons.
- **Item icons** added to browse / detail / my-listings / my-buy-order rows and the create / bid /
  buy-order panels (from `ItemData.icon`, transparent when art is missing).
### UX pass 2 (browse rework + auction cancel)
- **Auction cancel** built: `cancel_auction` RPC (migration 024) refunds the standing bidder and
  returns the item to the seller; My Listings auction rows now wire it (previously did nothing).
- **Search is now a live typeahead** over the item registry (client-side, tradeable items only via
  `isProtected`), replacing the broken server-filter search. The Store/Auction/Buy-Order filter
  buttons + sort dropdown are removed; picking a result opens that item's market.
- **Item market view = collapsible sections** (Sell Orders / Auctions / Buy Orders), each showing a
  live count and collapsed by default; buy orders re-added as one of them. "Create Buy Order" sits in
  the action row (works for items the player doesn't own, which the inventory sell flow can't).
- **Button skin hook:** `BuildExchangeUI.Button` reads optional `ButtonSprite` / `ButtonFont` (+
  `ButtonHeight`/`ButtonFontSize`) so the coming sprite-button pass re-skins every Exchange button in
  one place; null keeps the flat look.
- **Layout fix:** `HRow` now pins `flexibleHeight = 0` (its HorizontalLayoutGroup reported a positive
  flexible height, so the parent VLG stretched every button row to fill leftover space, that was the
  oversized-button bug). Button rows now honour their preferredHeight. Also: panel item icons +30%,
  number fields right-aligned (bid field centered at 60% width), Watch / Create Buy Order / Back
  compacted and centered (~25% width).
### UX pass 3 (watchlist, toggles, dual currency, guild parity)
- **Watchlist pins to top:** opening the Exchange with no search lists the player's watched items
  (from `exchange_watchlist`); typing switches to the typeahead. Makes Watch meaningful.
- **Toggle selected-state:** Store/Auction type + 1/7/15-day duration (and the new currency toggle)
  show a camel/dim tint for the active choice.
- **Dual currency (migration 025):** buy orders now escrow SM AND GM (either may be 0); auctions are
  single-currency (seller picks SM or GM at creation, bids/buyout in it, so bids stay rankable). All
  buy-order/auction RPCs rewritten with a `_wallet_credit(player, cur, amt)` helper and return both
  balances; client adopts both. Buy-order panel gains a GM offer field; auction create gains an
  SM/GM currency toggle; the bid panel shows the auction's currency.
- **Guild merchant parity:** `BuildGuildBankUI` got the same `HRow` flexibleHeight fix + a
  `LabeledInput` (captions outside + right-aligned, right-aligned number fields); the listing
  composer's qty/price(SM+GM)/note now match the Exchange styling.
### UX pass 4 (seller earnings + toasts)
- **Seller earnings surfaced:** currency is client-authoritative (`SaveCurrency` PATCHes an absolute
  value), so a seller's client showed a stale balance and could even overwrite the server-side sale
  credit. `GameManager.RefreshCurrencyFromServer` reloads `player_currency` on Exchange open and
  adopts it **upward only** (never clobbers an unsaved local gain). The top bar polls the balance, so
  it updates live.
  - **Known limitation:** if the seller's client autosaves a stale balance in the window between the
    sale and reopening the Exchange, the credit can still be lost. Proper fix = server-authoritative
    currency (client sends deltas via RPCs) or a claim-based pending-earnings row. Tracked for later.
- **Toasts:** reused `LootToastUI` (now has a static `Instance` + `ShowMessage`); Exchange toasts
  "Bought X", "Sold X".

### Pending earnings + collect-at-merchant (migration 026), the real fix
Sale proceeds no longer credit the seller's wallet directly (which the client could overwrite).
Instead a sale accrues to a **server-side pending bucket per marketplace** (`exchange_pending_earnings`,
source `exchange`|`guild`); the seller taps **Collect** at that merchant, a client-initiated
`collect_earnings(source)` that moves pending → `player_currency` and returns the amount (client adds
it, additive, never clobbers a local gain). Fixes the lost-earnings bug and makes collecting a
rewarding step (the user's idea).
- Every sale RPC redefined to route the SELLER to `_add_pending`: `purchase_store_listing`,
  `fulfill_buy_order`, `buy_auction_buyout`, `close_ended_auctions`.
- **Guild merchant fixed too:** `buy_guild_listing` now charges the buyer from `player_currency`
  (was `players.*`, the long-standing split-table bug) and routes the seller to pending('guild').
- UI: a **Collect** bar on Exchange **My Listings** and the **Guild Merchant** tab shows the total and
  collects. `RefreshCurrencyFromServer` stays for escrow refunds.
- **Deferred:** buy-order fill quantity picker (fills 1 at a time), FCM outbid/sold notifications
  (schema flag `ending_soon_notified` ready), a project-wide UITheme for the sprite-button swap,
  server-authoritative currency.

## Session 2026-07-27, Phase 3 dungeons (full system)

Dungeons were net-new (no Phase 2 foundation existed). Built the **whole system**:
- **Data:** `DungeonData` + `RoomData` SOs + `RoomType`/`DungeonHazard`/`DungeonPuzzle` enums.
  `Create Phase 3 Dungeons` authors Gravenspire + Ignarath's Maw (entrance/safe/boss + 8-room weighted
  pools, hazards, exclusive puzzle, dungeon boss) and links each host zone via `ZoneData.dungeon`.
- **Generator** (`DungeonGenerator`): entrance + min..max pool rooms (guaranteed + puzzle-by-chance +
  weighted, shuffled) + safe (2nd-last) + boss (last).
- **Crawl** (`CombatManager`): `EnterDungeon` full-heals + generates; room enemies queue and spawn one
  at a time; clearing a room awaits `AdvanceDungeonRoom`; safe rooms heal; boss room -> complete with
  first-clear XP. Hub dungeon tile launches it.
- **UI:** `DungeonRunUI` (room-progress banner + Advance/Finish + Complete/Leave). `DungeonPuzzleUI`
  (Pyre 5-brazier flash-repeat / Pressure-Valve 3-valve shown-order sequence; solve = bonus Refined
  material; wrong = reset + minor damage; optional). Both added by `Build Dungeon Run UI`.
- **Hazards:** simplified periodic tick while fighting in a hazardous room (telegraphed/avoidable
  behaviour deferred).
- **Deferred:** hazard telegraphs, room-specific loot bonuses (lootNote is reference text), enforced
  puzzle gating. Boss reconciliation flagged for Chat (used enemy-brief dungeon bosses: Archbishop-
  Gravenspire 8400 + Broodmother 7800).
- **Run:** Create Phase 3 Enemies -> Create Phase 3 Dungeons -> Build Dungeon Run UI, Ctrl+S.

## Session 2026-07-27, Tier 1 dungeons (Aldric's Warren + Crestfall Cove)

Per `docs/dungeon-room-pools-t1-brief.md`. The two T1 zones already carried placeholder dungeon tiles
(`hasDungeon` + a name) but no `DungeonData`, so the tiles dead-tapped. Now built for real:
- **Bosses:** `Aldric the Wolf` (Warren, 1800 HP, 2-phase) and `Captain Mirra Vane` (Cove, 2100 HP,
  2-phase), authored into `Enemies/Dungeons`. Silver-Mark drops (T1 is pre-Gold). Abilities are
  reference text (same deferral as every other boss). Note: the Warren zone boss is still
  `Aldric the Poacher King`; the Wolf is the dungeon variant (same split as the T3 Archbishop).
- **Dungeons** (`Create Phase 1 Dungeons`): entrance/safe/boss + 5-room weighted pools each,
  `minRooms 2 / maxRooms 3`, `firstClearXP 500`, **no puzzle**. Rooms reuse existing zone enemies
  (Grimwood Brigand, Bandit Scout, Saltmarsh Smuggler, Coastal Poacher).
- **Zone link:** matches the real `zoneId` (`zone_1a` / `zone_1b`, NOT the brief's
  `grimwood_fringe`/`saltmarsh_shore`) and sets `ZoneData.dungeon`.
- **New hazard `DungeonHazard.TidalSurge`** (Cove's Tidal Chamber): movement-penalty-only by design,
  so with no movement system yet it ticks **no damage**, just a periodic "Tidal surge" cue.
- **UI fix:** `DungeonRunUI` banner moved down (y -250) and made non-raycast so it no longer covers the
  Leave Combat button (top-right).
- **Run:** Create Phase 1 Dungeons, Ctrl+S. (No enemy tool needed; the two bosses are authored inline.)

## Session 2026-07-27, Tier 2 dungeons (Mirefall Barrow + Warden's Folly)

Per `docs/dungeon-room-pools-brief.md`, with the puzzle do-not-build flag lifted. Fills the T2 gap (we
had built T3 first, skipping T2).
- **Bosses:** `Aldrath the Sunken` (Mirefall, 4800 HP, 3-phase phylactery-pulse lich) and
  `Commander Valdris the Turncoat` (Folly, 5200 HP, 3-phase, shifting weak point). Silver-Mark drops.
  Abilities are reference text; Valdris's Chest->HEAD mask swap is deferred with the mask system.
- **Two new puzzle types** (`DungeonPuzzle.GlyphPuzzle` / `WeightPuzzle`), both live in `DungeonPuzzleUI`:
  - **GlyphPuzzle** (Mirefall): rune sequence memory, reuses the flash-repeat mechanic but full 5-length
    (harder than the T3 Pyre's 4).
  - **WeightPuzzle** (Folly): counterweight balance, tap the subset of weights that sums to the target.
    Deviation from the brief's inventory-item balance (our dungeons are linear, no bypass path), so it is
    a self-contained numeric balance, always solvable. Toggle freely, no damage on a wrong pick.
- **New hazards** (`DungeonHazard`): BogSeepage, PoisonGas, CursedSarcophagus, Tripwire, PowderKeg
  (simplified periodic tick; Falling Debris reuses CollapsingMasonry, Arcane Discharge reuses ArcaneDischarge).
- **Dungeons** (`Create Phase 2 Dungeons`): entrance/safe/boss + 8-room weighted pools each,
  `minRooms 3 / maxRooms 5`, `firstClearXP 1000`, exclusive Glyph / Weight puzzle. All room enemies are
  existing Ashfen Mire / Ironspine Reaches assets. Links `ashfen_mire` / `ironspine_reaches`, flips
  `hasDungeon`, registers the zones in the hub.
- **Run:** Create Phase 2 Dungeons, Ctrl+S.

## Session 2026-07-27, Phase 3 combat zone events + nav cleanup

- **Combat zone events** (VoidPulse / ThermalVentBurst): `ZoneData.combatEvent` (`ZoneCombatEvent` enum).
  `CombatManager` counts encounters per zone and fires the event every N (4-7 / 5-8), opening a
  damage-buff window. Idle gets the passive bonus automatically (+10% / +8%); an active tap of the cue
  gives the full bonus (+20% / +15%). `ZoneEventDamageMult` scales the strike; `TapZoneEvent` +
  `OnZoneEvent`; `ZoneCombatView` shows a tappable "<cue> (tap!)" prompt. Phase 3 tool wires VoidPulse
  -> Dreadhollow, ThermalVentBurst -> Cinderpeak (re-run the tool to set them on the zones).
- **Nav cleanup:** `RelayoutNav()` re-stacks the visible nav rows so the hidden Processing entry no
  longer leaves a gap.
- **Attunement is a real mechanic, not stubbed:** during any idle cycle with `hasAttunement`, a tap-cue
  button appears (via `AttunementUI` on `IdleManager.OnAttunementWindowOpen`); tapping within the window
  grants the yield/XP/rare bonus (idle always gets base). Per-cue-type VISUALS aren't differentiated yet
  (Smelting's HeatGauge shows the generic tap button); the mechanic works for all talents.

## Session 2026-07-27, Phase 3 attunement + locked-zone overlay

- **Tanning tiered attunement + Smelting HeatGauge** (`Add Phase 3 Attunement` tool): Tanning's 4
  leather grades get per-grade cycle lengths (12/18/25/35s) + window durations + rare bonuses + cue
  labels (Pulse cue); Smelting's 7 bars get HeatGauge attunement (window per bar, quality bonus for
  Steel+). `TalentActivity.attunementCueType` + `AttunementCueType` enum (Pulse/Crack/Shimmer/
  HeatGauge/Placement) added. The dedicated HeatGauge visual is deferred (timing runs on the existing
  cycle-window mechanic; cueType flags it for that UI). Shadow Leather grade omitted (material-economy
  keeps Shadow Pelt Alchemy-only) - flagged for Chat.
- **Locked-zone overlay** (`CombatHubUI`): locked zones/dungeons get a "???" overlay over the banner
  (assign `_lockedOverlaySprite` + `_lockedOverlayOpacity`, 0.85 default peeks the art through; dark
  placeholder until a sprite is assigned).
- **Still open in Phase 3:** combat zone events (VoidPulse / ThermalVentBurst), dungeon DungeonData
  (room pools + wire the 2 dungeon bosses), and the new T3 drop-material ItemData.

## Session 2026-07-27, Phase 3 enemies + zones

`Create Phase 3 Enemies` authors all Phase 3 EnemyData per phase3-enemy-content-brief: Dreadhollow
([Undead]/[Void]) and Cinderpeak ([Beast]/[Arcane]), 4 standard + 2 elite + 1 zone boss each (Hollow
Archbishop, Ignarath the Ashborn), plus the two dungeon bosses (Ignarath's Broodmother, Archbishop-
Gravenspire variant) as standalone assets in Enemies/Dungeons for later dungeon wiring. Creates the
2 T3 ZoneData (Dreadhollow lv51, Cinderpeak lv60, hasDungeon set), wires enemies + zone boss, and
registers them in the hub.
- `EnemyData.goldMarkDropMin/Max` added; `CombatManager` credits Gold Marks on kill (T3 primary
  currency; silver zeroed at T3). Special/boss abilities are reference text (behaviour deferred, as
  Phase 2). Sprites/masks null (sprite pass). Drop-table material names resolve once those items exist.
- **Still open in Phase 3:** dungeon DungeonData (room pools, wire the 2 dungeon bosses), Tanning
  tiered attunement, Smelting HeatGauge cue, combat zone events (VoidPulse/ThermalVentBurst),
  and authoring the new T3 drop-material ItemData.

## Session 2026-07-27, crafting panel UX: detail popup + keep-open

`CategoryTalentPanelUI`: tapping a recipe/gather tile now opens a runtime **detail popup** over the
panel instead of starting the task and closing to the main screen.
- Shows what it makes (+ gear stats via `ItemStats` for equipment), each input with held/needed and
  its SOURCE (`Gather: <talent>` / `Craft: <talent>` / drop) via `SourceOf`, and XP+cycle yield.
- **Start/Stop runs the action without closing the panel** (queue a few, then switch); Start is gated
  on the recipe's materials being held. Locked tiles stay inert. No canvas rebuild (runtime popup).
- Note: gather source names the talent (gathering isn't zone-gated in the data model), not a zone.

## Session 2026-07-27, Processing->Crafting merge + idle/recipe fixes

- **Processing merged into Crafting.** `TalentCategory.Arcane` renamed to `Crafting`; the 4 processing
  talents (Smelting/Tanning/Cookery/Alchemy) moved into it. The category split is now just Gathering
  (from the world) vs Crafting (consumes materials). The Crafting panel queries by category at runtime
  so it shows all 9 talents with no canvas rebuild; the Processing nav entry is hidden. `Processing`
  enum value kept (deprecated) to preserve Combat=2/Crafting=3 serialization.
- **Processing/crafting idle no longer vanishes offline** (inventory-load race): `InventoryManager.
  MarkLoaded/IsLoaded` + `IdleManager.WaitForInventory` gate resume + offline calc on the bag being
  loaded. Dev `Simulate 30 min Offline` ContextMenu on IdleManager for testing WYWA in-editor.
- **Recipe hygiene:** Cookery recipes made single-output (dead Broth/Energy Cake/Rare Spice byproducts
  removed); the only either/or crafting outputs were those 3. Gathering nodes still yield varied mats.

## Session 2026-07-27, Inscription rebuild + stacking buffs + recipe sweep

- **Full recipe sweep** (parsed every talent recipe, gather, drop): the ONLY self-referential /
  unsourced junk in the economy was **Inscription** (4 recipes consuming their own output + duplicating
  Gleaning's sigils). Everything else traces cleanly to gather/process/Gleaning/mob-drop. Remaining
  unsourced items are the two expected T5 drops (Drake Leather, Void Creature Part).
- **Leather -> Vellum -> Scroll pipeline** (`Build Inscription Economy` tool): Tanning gains a second
  product line (pelt -> Vellum / Fine Vellum / Runed Vellum); Inscription rebuilt to real scroll/codex
  `TimedBuff` consumables (Scroll of Precision/Warding, Codex of Insight/the Hunt, Ancient Glyph) from
  Vellum + a Gleaning sigil. Removes all Inscription junk; fixes the stale "auto-enchant" description.
- **Stacking timed buffs** (`BuffManager`): using the same buff again now EXTENDS its timer (up to 6h)
  instead of replacing it, so many short consumables bank into one long buff. Magnitude applies once;
  different buffs coexist. Scrolls use short durations by design. Regen buffs stack the same way.
- **Reagent orphans sourced:** Alchemy distils Clear/Swift/Pure; Gleaning gathers Binding Stone + Rare
  Ore (Gleaning is Artificing's supply talent). Limbs + Base Oil producers added earlier.
- **Economy cleanups (done):** deduped Shadow Essence (Trapping now drops only Shadow Pelt; Alchemy
  makes Essence) + Herb Extract (Alchemy owns it; removed from Cookery's Herb Broth). Tool crafting
  rare-material diversified off Bone Fragment (`ToolRareMat` in AddGearRecipes: metal->Gemstone,
  gather/leather/wood->Amber, arcane->Rune Shard; re-run Add Gear Crafting Recipes). The 5 dead
  buff-consumables (Clarity Tonic / Speed Draught / Power Elixir / Stone Totem / Ironbone Relic) were
  craftable no-ops; `Wire Buff Consumables` gives them stackable TimedBuff effects.

## Session 2026-07-27, material-economy audit + gap fills

Audited the material-economy batch against the code: **most of it is already built** and only a few
real gaps remained.
- **Already built:** Delving talent (17 nodes: ore/coal/gem/amber), Smelting talent (7 bar/alloy
  recipes), all bar/ore/limb/apparatus item assets (`Data/Items/Materials/`), Pine Haft recipe
  (`Shape Pine Haft`), `ItemData.materialTier` + `EquipmentStats` tier bonus arrays (match spec
  exactly), Shadow Essence + Base Oil item assets, and the leather rename (via `Reconcile Leather
  Chain`). Tailoring already consumes processed leather (Rabbit Hide/Fox/Wolf/Direwolf/Drake).
- **Fixed this session:** leather item descriptions still read the old names (corrected); **Tanning
  moved to the Processing category** (was Arcane/crafting) at the source (`Phase1DataCreator`) + asset,
  placing it between Trapping and Tailoring. New `Add Missing Producer Recipes` tool fills the two
  "consumed but never produced" gaps: **limbs** (Runesmithing forges Bronze/Iron/Steel/Mithril/Void
  Limbs from the tier bar; Timber Shaping bows consume them) and **Base Oil** (Alchemy `Render Base
  Oil` from Common Herb; Healing Salve + Inscription consume it).
- **Still open in the batch:** arcane apparatus recipes (verify producers exist), Drake Leather as a
  live enemy drop (needs Drake enemies), and the larger Phase 3 pieces: enemy/dungeon ScriptableObjects,
  Tanning/Smelting attunement cues, combat zone events, and the full quest system.
- Also (testing): Grimoire swap cooldown set to 0 (restore before release).

## Session 2026-07-26, combat rebuild hardening + Warden ability tiers

### Combat panel rebuild is now self-contained
`Build Character Combat UI` destroys + rebuilds `ZoneCombatPanel`, which used to silently drop
everything other tools layer onto it (3D scene link, Warden ring, Leave button, minimized-bar
Resume). The builder now re-applies all of them in one run: re-links the surviving `CombatScene3D`
(recreates the RawImage + wires `_sceneController`), then runs `BuildWardenAbilityUI`,
`AddCombatLeaveButton`, and `BuildMinimizedCombatBar`. Also: the combat hub (zone-choose) wraps its
header/body in its own `SafeAreaFitter` (X clears the notch, survives rebuilds); the in-combat draw
charge bar/DRAW% are hidden in the 3D scene (the trajectory arc is the feedback); `ZoneData.background`
is a dedicated in-combat backdrop sprite (falls back to `icon`).

### Warden ability stack = hold-duration tiers (warden-combat-spec)
Replaced the wrong tap-to-arm buttons. `WardenBowstringMechanic` accumulates hold time while drawing
and exposes a per-subclass tier ladder; the highest fully-charged, unlocked, off-cooldown tier fires
on release (falls back to the best lower tier when a higher one is locked/cooling).
- Rings are the subclass's UNLOCKED abilities only (no "Standard" ring; a sub-charge release is the
  standard shot). Ordered by unlock level so a new unlock slots in at the top and lower rings keep
  their timing. Windows are short (~0.5-0.8s each) so the top ring is ~2-3s of hold.
- Sharpshot (5): Full Draw (Lv1, x1.3) / Aimed (Lv18, guaranteed-WP approx x2) / Barbed (Lv31, 20%
  bleed) / Pierce (Lv55, armour-shred approx x1.5) / Long Shot (Lv86, 90s CD, x8).
- Lone Wanderer (4): Full Draw (Lv1) / Twin (Lv15, 2 arrows) / Rapid (Lv44, 8s CD, 3 shots) /
  Volley (Lv68, 12s CD, 4 arrows).
- **Single-target approximations pending multi-enemy combat:** Pierce's true line-pierce and Volley's
  AoE are single-target multi-hits for now; Aimed's guaranteed-WP and Long Shot's guaranteed-WP are
  flat multipliers. Upgrade when combat supports multiple simultaneous targets. Playtester feedback
  will tune the set (user's call).
- Row tap ability: Sharpshot Armor Piercer (primes +armour-ignore), Lone Wanderer Fade (dodge next hit).
- `WardenAbilityUI` draws a right-side stack whose rings FILL as you draw (lowest first, then the
  next), plus one bottom row button. Per the user's note the tiers visibly fill (overrides the spec's
  "no ring loader"). Ability buttons are procedural round rings (swap for authored sprites later).
- Approximations pending deeper combat plumbing: Long Shot's guaranteed-weak-point and Armor Piercer's
  true armour-ignore are flat multipliers for now; Rapid Fire fires 3 `FireAttack` calls.

## Session 2026-07-25, quality-as-flag + tier system + item stats

### Quality is now an INSTANCE FLAG, not a separate asset
Big architecture change. Quality (Crude..Masterwork) is a flag on the inventory stack, not a distinct
ItemData per quality. One asset per gear/tool item.
- `InventorySlot.quality`; stacking is quality-aware (a Crude and a Rough of the same item are
  separate stacks). No-quality `AddItem/RemoveItem/GetQuantity/HasItem` default to `item.quality`
  (so materials, which have a fixed rarity, behave as before); overloads take an explicit quality.
- Persistence: LocalSave stores per-slot quality; **Supabase migration 021** adds a `quality` column
  and widens the PK to `(player_id, item_id, quality)`; the sync reads/writes it. Materials load at
  their fixed `item.quality`, gear at the saved flag.
- The **Assembly bench** raises the flag in place (previous quality unit consumed on success, plus
  shared band components + a rare material; fail keeps the item). `AssemblyManager` is quality-flag
  based; the per-quality gear assets were collapsed to one-per-item.
- Quality **badge shows only for gear/tools**, not materials (a rarity badge on "Masterwork Leather"
  was meaningless). EquipmentManager carries each equipped piece's quality into the stat channel.

### Equipment Tier axis (equipment-tier-design.md, canonical)
Two axes: quality (flag, via bench) and **tier** (crafted item ladder, the power axis).
- `ItemData.materialTier` (1=Bronze .. 5=Void; tools always 1, default 1 keeps old items identical).
- `EquipmentStats` adds a **flat tier bonus** to weapon damage and armour rating only (additive:
  `{0,0,20,45,80,125}` weapons; per-type armour). Evasion, stat bonuses, and tool idle-time are
  quality-only. No compounding.
- Content: **105 tier gear assets** (Bronze/Iron/Steel/Mithril/Void weapons + Plate; Rabbit-Hide ->
  Drake Scale leather; Cloth -> Void vestments; Pine -> Heartwood staff/wand), one asset each, base
  Crude. Authored by `Create Equipment`.
- **Tier crafting recipes** (`Add Gear Crafting Recipes`): craft tier N from the tier-(N-1) item + a
  tier material, on the owning smith talent, gated at levels 1/21/42/65/88.
- **Material economy is NOT built:** the tier materials (Copper/Iron/Steel/Mithril Bar, Void Alloy,
  limbs, apparatus, drake scale, etc.) are authored but have **no acquisition path** (dev-grant only,
  `Grant Tier Materials`). Design pending, see `material-economy-REQUEST.md`. Also unresolved: material
  names reusing quality words (Rough/Masterwork Leather) and the Tanning leather-chain vs tier mapping.

### Item stats in inventory
Tapping a gear/tool item shows its computed stats (damage/armour/evasion/bonuses, or tool idle-time,
at its exact quality AND tier) plus a coloured "vs equipped" comparison, in a stats card in the item
context menu. `ItemStats` helper; materials/consumables show no card.

## Session 2026-07-24, equipment system + assembly + tools-as-gear

### Equipment as a stat-bearing system (gear)
Weapons and armour now carry stats, derived (not stored) from (quality, type) per
`stat-scaling-combat-formulas.md` section 2.
- `ItemData` gains `weaponType` (Bow/Sword/Dagger/Staff/Wand/Axe) and `armorType`
  (Plate/Leather/Vestments). `EquipmentStats` (Data) holds every spec table: weapon damage band,
  armour rating, armour evasion base, stat-bonus bands, favoured stats per type.
- `PlayerData` gains an equipment stat channel (`STREquip..LCKEquip`, `armorRating`,
  `armorEvasionBase`). ADDITIVE: with nothing equipped every getter matches its old value. New
  `GetMeleeAttack`/`GetMagicAttack` join `GetRangedAttack`; `GetDefense`/`GetEvasionRating`/
  `GetMaxHP`/`GetMaxMana` fold in the equipment terms.
- `EquipmentManager` (new, `GameManager.Equipment`): equip/unequip weapon+armour by slot and tools
  by talent; recomputes the channel from the spec tables; PlayerPrefs persistence, restored on boot
  after inventory load. `CharacterPanelManager.equipmentBonus` now reads this channel (was 0).
- `CombatManager.ResolveAttack` picks the attack by equipped Grimoire path (Vanguard melee/STR,
  Arcanist magic/INT, Warden ranged/DEX), so weapon damage matters for all paths.

### Tools now behave like gear (CHANGED)
Tools are no longer auto-applied from the bag. They are equipped into their talent slot (out of the
bag), and the EQUIPPED tool drives the idle-time multiplier (`IdleManager.GetToolMultiplier`). An
owned-but-unequipped tool gives no bonus.

### Assembly / quality upgrade (STEP 8)
`AssemblyManager` (`GameManager.Assembly`): `AttemptUpgrade` walks an item one quality step
(Crude->Masterwork). Base success 100/70/55/35/20 + 0.18% per assembler-talent level; XP
15/35/65/110/250 on win OR lose. Success consumes the item + components + rare material and yields
the next quality; failure returns the item, still consumes components + rare, no downgrade.
- `AssemblyView` popup (live success %, component checklist, ~0.85s cosmetic build bar).
- `AssemblyStationView` overlay lists every upgradeable item in the bag; opened from an "Assembly
  Station" button in the Crafting panel header.
- As-built simplifications: assembler talent = "Artificing" for all items (the spec's Timber
  Shaping / Runesmithing / Tailoring do not exist as talents yet); components shared by
  target-quality band, not per-item.

### Character page equip UI
- Equip from the inventory item menu (Equip action) OR from an empty slot: tapping an empty gear
  slot or tool tile opens `EquipPickerUI` listing matching inventory items.
- Tap a filled slot/tile to unequip. Quality badges show on slots and tool tiles (Crude = none).
- Tool rows use flexible-fill layout (cannot overflow horizontally); grimoire-slot icon tint fixed.

### Content authored
- `CreateEquipment`: 6 weapons + 15 armour pieces (Plate/Leather/Vestment x Helm/Chest/Legs/Boots/
  Gloves), full Crude->Masterwork ladders with upgrade chains.
- `CreateTools` extended to full ladders; `AssemblyMaterials`: 12 shared band materials.
- Editor build tools (run into a scene, save after each): `Create Equipment`, `Create Sample
  Tools`, `Build Assembly View`, `Build Assembly Station`, `Build Equip Picker`, `Build Inventory
  Context Menu`, `Add Quality Badges`.

### Still open
- Gear/tool items have no icon art yet (slots show a highlight + short name until art lands).
- **Weapon accuracy now live:** `EquipmentStats.WeaponAccuracyBonus(weaponType)` (bow +12 .. axe +3)
  flows through `PlayerData.weaponAccuracy` into the combat hit chance. **Enchanting was removed** from
  the base game (CLAUDE.md do-not-build); the `enchantBonus` stat channel + Inscription enchant gates
  were deleted. Per-craft smithing talents deferred.
- **Lifebinder shields now live:** shield spells (Holy Aegis) grant a real absorb buffer
  (`PlayerData.ShieldHP` soaks damage before HP; refresh-not-stack). Still deferred: cleanse (needs a
  debuff system), revive (needs downed-ally/party state), drag-to-ally targeting.
- **Warden ability ring built:** 3 active abilities on `WardenBowstringMechanic` with cooldowns:
  Long Shot (next shot x2.2, 6s), Barbed Shot (arms a bleed DoT via `CombatManager.ApplyEnemyDot`, 8s),
  Fade (`SetDodgeNextEnemyAttack`, dodges the next enemy strike, 12s). `WardenAbilityUI` self-populates
  a 3-button ring with cooldown fills; `Add Warden Ability UI` editor tool wires it into the combat
  view (shown only when a Warden Grimoire is engaged). Enchanting was REMOVED from the base game.

## Session 2026-07-21/22, Arcanist trio complete + quality/tier correction

### Character page rebuilt as a paper doll
Class body sprite centred with 8 equipment slots flanking it, zone-buff row, tool slots (3-3-2
centred), and collapsible Stats + Advanced sections. The class body comes from a new
`GrimoireData.bodySprite`, so each Grimoire supplies its own. The Grimoire slot taps to the equip
picker and long-presses to the Grimoire Book. (Tools auto-applied here; as of 2026-07-24 they equip
like gear, see the 2026-07-24 section above.) Built by `Tools > Grimoire > Build Character Paper Doll`.

### Arcanist path complete (all three subclasses)
- **Constellation live in combat.** `Add Constellation UI` builds the rune arch and wires
  `ZoneCombatView`; press-drag-release across nodes casts. Per-rune sprite slots (`_runeSprites`).
  A 1s cast cooldown lives in the mechanic, so throttled casts no longer waste mana.
- **Progressive rune unlock** (runic-constellation-spec v0.5): `NodeLayout(subclass, level)` returns
  only unlocked runes (2 at Lv1, all 6 by Lv13). `IsSpellAvailable` / `SpellUnlockLevel` gate on
  BOTH rune unlock and combo depth; the Grimoire Book shows the combined "unlocks Lv X".
- **Summoner Phase 1 + 2.** Constructs auto-summon at combat start (free, the baseline board), then
  single-rune draws are construct commands: summon, focus if already out, or recall on Ventus.
  Enforces the active cap (1 / 2 at Lv25 / 3 at Lv50), per-construct unlock level, a real mana cost
  (25-40), and a resummon lockout (20s on death, 12s on dismiss). Construct HP/damage scale off the
  Summoner's VIT/INT/WIL. HUD: segmented HP bar (constructs ARE the pool), construct row with
  per-construct attack-timer bars, and attack projectiles that launch from the construct.
- **Lifebinder.** HP as the casting resource with the WIL cost reduction and a hard block at 1 HP,
  x1.6 HP pool, always-on combat regen (3 + VIT*0.08 + WIL*0.05), heal-aggro (x0.4), and HOTs that
  stack additively on top of passive regen: Mending Wind +10/s 12s, Sacred Renewal +30/s 15s,
  Cleansing Flame +15/s 10s. Still deferred: shields, cleanse, revive, drag-to-ally targeting.

### Quality vs Tier corrected (breaking rename, data preserved)
Code had two parallel enums and used "tier" for what is actually quality. Now:
- One ladder: `ItemQuality { Crude, Rough, Refined, Pristine, Masterwork, Legendary }` on
  `ItemData.quality`. `EquipmentTier` and `ItemQualityTier` are gone.
- **Quality** is rarity: drives idle-action times, damage/HP bonuses, and the quality badge.
  **Tier** means level-gated progression only (zone bands, material tiers, unlock levels).
- Values are index-aligned and `FormerlySerializedAs` carries existing item data across.
  ~140 references over 19 files; `TierForLevel`, `ToolTierMultiplier`, `CanEnchantTier`,
  `hpByTier`, `damageByTier` and `Construct.tier` renamed to their quality equivalents.
- Bug the merge exposed: `CreateTools` assigned quality twice, stamping Masterwork tools as Epic.
- Quality/tier terminology pass done 2026-08-21: "quality tier" corrected to "quality" across the
  specs (23 fixes in 12 docs; meta-references in README/equipment-tier-design and the session logs
  left as-is), plus standalone old-rarity "Epic" corrected to "Masterwork" in talent-spec and the
  deferred notes. RESOLVED 2026-09-15 (commit 31169f9): the wayferers-exchange price table was
  remapped off the old 5-name ladder to the 6-name quality ladder as "Price Range by Quality"
  (Crude 10-500 SM, Rough, Refined, Pristine, Masterwork, Legendary 5M-50M SM), in
  wayferers-exchange-and-grimoire-system.md. CLAUDE.md carries the authoritative definition.

### Combat HUD
Subclass-aware resource bar (mana for Arcanist casters, stamina for Vanguard, hidden for Warden and
Lifebinder since HP is their resource). Active-effects buff bar listing HOTs and meal buffs with
countdowns, hidden when nothing is running. Enemy HP/attack-timer bars now track the base of the
enemy sprite, narrowed to 320px and floored so they cannot cover the player HUD. Quality badges on
inventory slots (distinct shapes, not colour alone, top-right of the icon). In-combat mana regen
added (3 + WIL*0.03 per sec); previously mana only regenerated out of combat, so the bar just drained.

### Fixes
- Equipped Grimoire persists across sessions on the server-auth path (LocalSave only covered local dev).
- Combat exit (X) was being swallowed by the full-screen constellation input surface; the build
  tools now re-raise the Hotbar and Back button above it.
- `CharacterPanelManager.GetStatBreakdown` / `GetMaxHP` NREs were aborting the entire Character
  refresh before tools and buffs ran.
- Inventory wipe on load and unclickable slots.

### Cleanup
Deduped the Sharpshot Grimoire (two assets shared `subclassName`, so equip/restore could match
either). Pruned superseded and one-off editor tools: the Tools menu went from ~45 items to 31.

### Editor tools added
`Build Character Paper Doll`, `Add Combat Resource Bar`, `Add Construct Bar`, `Add Combat Buff Bar`,
`Add Quality Badges`, `Reset Swap Cooldown (dev)`, `Set Grimoire Lv 13/25/50 (dev)`.

## Session 2026-07-20, active mechanics + content + fixes
This session shipped (all wired, several verified on-device):
- **Arcanist Constellation** (Step 5): full 26-spell library per subclass, seam mechanic, node-arch UI, editor build tool. Detail + reconciliations in `constellation-asbuilt.md`.
- **Vanguard combo** (Step 8): Strike/Guard/Surge library, seam mechanic (hybrid instant-fire + commit-window), cooldown UI. Then Chat's re-spec applied: staggered per-combo unlock levels (L1 starters to L93) and in-world descriptions, plus unlock-aware prefix check. Detail in `vanguard-combo-asbuilt.md`.
- **Grimoire Book UI**: tap the character portrait to open a book listing combos/spells (with unlock levels + descriptions) or the bow summary; small Change button opens the equip picker.
- **Phase 2 enemy content**: `Tools > Grimoire > Create Phase 2 Enemies` authors 18 EnemyData (Ashfen Mire + Ironspine Reaches) with weak-point tier/description, per-enemy attack cadence, combat range, slaying XP, drops; creates the two Tier-2 zones and registers them on `CombatHubUI`. `CombatManager` now honours per-enemy `attackCadence`. Enemy sprites still null (placeholder).
- **Zone backdrop**: `CombatSceneController.SetBackground` + a `ZoneBackdrop` SpriteRenderer added by the 3D scene tool; `ZoneCombatView` feeds `zone.icon`. Renders once zone art is assigned (re-run Convert Combat Scene to 3D).
- **Prestige hub backgrounds**: `PrestigeHubBackground` on PlayArea swaps per prestige stage, supports animation frames / single sprite / fallback tint; persisted via `PrestigeState`; Guild Bank publishes prestige. Add the component to PlayArea to enable.
- **Fixes:** offline While-You-Were-Away now credits and displays on resume (was inactive-panel + no lifecycle hook; driven from IdleManager, OnApplicationPause/Focus wired); mobile double-tap / X cascade (MouseInputBridge made editor-only); Android APK launcher (custom manifest was missing the GameActivity MAIN/LAUNCHER activity).
- **Docs:** committed the Chat rebalance handoff (progression-rebalance-brief, combat-xp-curve v0.2, assembly v0.5, warden v0.2, vanguard combos v0.3) at `a44b9df`. Implementation of that rebalance is NOT started (next session).

## Combat vertical slice + Warden bow, AS-BUILT (2026-07-11)
The Warden Bowstring was **redesigned in-engine from playtesting** and **diverges from
`warden-combat-spec` v0.1**. Full detail + open questions for re-spec: **`warden-archery-asbuilt.md`**.
Summary of what actually ships:
- **3D combat scene:** perspective camera (tilted ~10° down) → RenderTexture → full-screen RawImage
  backdrop on the combat panel (overlay canvas draws HUD on top). World quads: player (launch), enemy
  (SpriteRenderer + invisible MeshCollider sized to sprite), parallax bg. `CombatSceneController` owns it;
  `Tools > Grimoire > Convert Combat Scene to 3D` builds/wires it (idempotent, dedupes).
- **Bow mechanic:** aim = horizontal drag around a fixed screen-centre ref (`Aim Center X`); draw =
  vertical pull → arc **loft** (more draw = higher arch). Arrow arc is **Linecast-traced vs the enemy
  collider** → hit = arc passes through the body; **draw is effectively the vertical aim**. No draw-power
  damage, no draw-%% bar; a live trajectory line previews the arc (`_trajectoryReveal` hides the end).
- **Weak point** = hit UV vs `EnemyData.weakPointMask` (×2.0) with optional per-idle-frame `idleMasks[]`.
  A landed active shot then rolls **accuracy vs Evasion/Block** (Evaded/Blocked); no RNG miss on a good
  shot. Idle auto-attack keeps full-RNG accuracy. `AttackOutcome` = Hit/Miss/Evaded/Blocked.
- **Enemy depth:** `EnemyData.combatRange` (Close/Medium/Far/VeryFar) → fixed world Z (constant per enemy).
- **HP:** persists between fights; death = retreat to hub (no free heal); out-of-battle HP regen
  (`_hpRegenFraction`); in combat recover via food / idle auto-eat.
- **Enemy animation:** `EnemyData` idle/attack/death `Sprite[]` + `animFPS`, static `icon` fallback
  (idle loops, attack once→idle, death once→hide).
- **NOT built (Warden remainder):** the ability ring (Barbed Shot / Long Shot / Model C: Fade + Armor
  Piercer), reveal talents, per-subclass tuning, pending Chat re-spec on top of the arc mechanic.

## Persistence, Supabase wired behind login (2026-07-11)
`GameManager` routes inventory/talents/currency **load+save to Supabase when signed in** (`ServerAuthed`),
with the local JSON save as the offline fallback. Added `SupabaseManager.Upsert` (Prefer merge-duplicates)
and `PlayerDataService.LoadTalents`/`SaveAllTalents` (upsert on PK player_id,talent_id). Combat XP
self-persists server-side; **equipped Grimoire server-save is still a follow-on**. Auth session persists
in PlayerPrefs (auto-refresh) so testing doesn't re-prompt login.

## Arcanist Constellation, Phase 1 wired (2026-07-17)
Wired the Runic Constellation into the `ActiveCombatMechanic` seam (Phase 2 Step 5). Built:
`RuneType`, `ConstellationLibrary` (code-defined full 26-spell tables per subclass + counter
pairs + depth/speed/mana/HP + gating), `ArcanistConstellationMechanic` (sequence resolution
`depth×speed×counter×potency`, mana/HP cost, heal branch, idle-return grace), `ConstellationUI`
(self-populating 6-node thumb arch, drag hit-testing), `BuildConstellationUI` editor tool, and
the Arcanist branch in `ZoneCombatView.Engage`. **Reconciliations + deferred items (status effects,
HOT/shield heals, idle auto-cast, targeting visuals) + open questions: `constellation-asbuilt.md`.**
Order-DEPENDENT keys per spec v0.4 (brief's HashSet snippet was stale). Manual step to test:
`Tools > Grimoire > Add Constellation UI`, then equip a Runeweaver-path Grimoire.
Aggro (Step 4) intentionally deferred to Summoner (Step 6), inert in solo/single-enemy combat.

## Vanguard Combo, Phase 1 wired (2026-07-17)
Strike/Guard/Surge melee combo system wired into the `ActiveCombatMechanic` seam (Phase 2 Step 8).
This completes the active mechanic for all three base paths (Warden Arcanist Vanguard ). Built:
`ComboInput`+`VanguardComboLibrary` (code-defined full Warlord/Bulwark/Shadowblade tables),
`VanguardComboMechanic` (sequence resolution, per-combo cooldown, stamina cost+fallback, speed
bonus, Shadow's Edge), `VanguardComboUI` (self-populating buttons + cooldown overlays), the
`BuildVanguardComboUI` editor tool, and the Vanguard branch in `ZoneCombatView.Engage`.
**Reconciliations (hybrid instant-fire/commit-window input model, resolves a brief-vs-spec
conflict) + deferred effects (defence/taunt/DoT/streak) + open questions: `vanguard-combo-asbuilt.md`.**
Test: `Tools > Grimoire > Add Vanguard Combo UI`, equip a Vanguard Grimoire.

## Phase 2 enemy content, authored (2026-07-17)
`Tools > Grimoire > Create Phase 2 Enemies` authors **18 EnemyData** (Ashfen Mire 6 std + 2 elite +
Lich boss; Ironspine Reaches 6 std + 2 elite + Colossus boss) per `phase2-enemy-content-brief.md`:
full stats, per-enemy **attack cadence**, **combat range**, **weak-point tier + description**,
Slaying XP, silver ranges, and drop tables. Also **creates the two Tier-2 ZoneData** (Ashfen Mire
`combatTalentLevelRequired 21`, Ironspine Reaches 35), wires enemies + boss, and registers both on
`CombatHubUI._zones`. `EnemyData` gained `weakPointDescription`, `attackCadence`, `specialAbility`.
`CombatManager` now honours per-enemy `attackCadence` (fast Spore Crawler 1.2s ↔ slow Treant 3.0s).
**Deferred:** sprites/masks (null icons, enemies render as placeholders), boss/elite ability AI
(`specialAbility` is reference text), lobby HP scaling (boss HP = solo value), Tier-1 retroactive
weak-point data, and authoring the new material ItemData (drop names resolve once those exist).

## Session 2026-07-11, persistence, consumables Part A, fixes
- **Idle gathering fixed.** Root cause: category-panel Sheet background is a raycast target with no click handler, so taps on talent/activity tiles bubbled up to the full-screen panel-root Close button, the panel opened the detail view then instantly closed. Fix: new `ClickSwallow` (Assets/Scripts/UI/ClickSwallow.cs) on the Sheet consumes clicks; taps outside still close. Applies to Gathering/Processing/Crafting.
- **Inventory fixes.** Grid now populates on open (`InventoryUI.OnEnable` refreshes, nav drawer shows via SetActive, not Open()). Quality border no longer renders as a white box behind transparent icons (item backdrop inset + opaque). Enemy sprite red tint fixed earlier (ZoneCombatView resets colour to white with a real icon).
- **Inventory tabs consolidated 10 → 5:** All / Materials (Raw+Rare+Craftables) / Consumables (+Scrolls) / Equipment (+Grimoires) / Quests. Currency items surface under All only. `InventoryUI` uses a CategoryFilter group model; single width-independent row. `Tools > Grimoire > Rebuild Inventory Tabs` rebuilds in-scene without a full canvas rebuild.
- **Enemy asset cleanup:** deleted 14 orphaned root `Data/Enemies/*.asset` duplicates (zones reference the `GrimwoodFringe/` + `SaltmarshShore/` subfolder copies).
- **Local persistence (dev testing), BUILT.** `Assets/Scripts/Core/LocalSave.cs` writes JSON to `persistentDataPath/grimoire_save.json`: currency, talent progress, inventory (exact slot layout), equipped Grimoire, per-Grimoire combat XP/levels. Loaded on boot in `GameManager.InitGame` before idle resume; throttled autosave (~4s) on inventory/talent/combat change; flushed on pause/quit (synchronous write, so editor Stop persists). Milestone stat bonuses replayed on load (talents + combat). `Tools > Grimoire > Delete Local Save` resets. **At alpha:** swap for the Supabase services (`InventorySyncService`, `PlayerDataService`, needs an upsert path for talents) behind the same call sites; server saves require login.
- **Consumables Part A COMPLETE.** `BuffManager` (Assets/Scripts/Core/BuffManager.cs): `TimedBuff` meals apply buffStats/buffValues to `PlayerData.*Bonus` for `buffDurationSeconds`, reverse on expiry; one general + one Vanguard-stamina meal coexist, new meal replaces old in-category. `WeaponManager` (Assets/Scripts/Core/WeaponManager.cs): `WeaponCoating` stores charges; each landed hit spends a charge and applies a DoT (damage/tick × duration) to the enemy, ticked by `CombatManager.TickEnemyDot` (1s ticks, can land the kill, cleared on spawn). Both auto-created by GameManager (`.Buffs` / `.Weapon`); `UseConsumable` wires both branches. **Deferred:** regen-type meals need a `StatType` HP/stamina-regen member (skipped with a warning for now); manual hotbar slot assignment still pending.

## Guild system, DONE (2026-07-10)
Unity: `Assets/Scripts/UI/GuildBankUI.cs` (+ `Editor/BuildGuildBankUI.cs`). SQL: migrations 002, 010-018.
Tabs: **Home / Roster / Bank / Upgrades / Prestige / Merchant / Settings**.
- Discovery + create (`create_guild` RPC) + join (`join_guild` RPC / apply for invite-only).
- Bank: responsive tile grid, donate/withdraw, expand slots, material requests, bounties.
- Upgrades: roster-tier purchase, consumable guild buffs.
- Prestige: milestone spend, hub stages.
- Roster shows username + equipped Grimoire + combat level (PostgREST embed).
- Settings: tax vote, join-policy toggle (Open/Invite-Only), name-change vote (3-month cooldown), announcement, disband.

### Voting (as-built), differs from spec
- **2/3 approval of the full roster** (`ceil(2/3 × member_count)`), not "majority of GM + Officers".
- Applied server-side by `cast_guild_vote` RPC (migration 015); one ballot per member.
- Passes and applies **immediately** on reaching threshold (no 48-hour delay). Open until threshold / all voted / 7 days.
- **Auto-close (built, migration 019):** `close_expired_guild_votes()` SQL function, run hourly by pg_cron, closes open votes once 7 days elapse OR all members have voted.

### Guild Merchant, as-built
- Members-only listings; fee = **half the guild tax**, credited to the guild bank on sale.
- **Dual-currency price:** a listing carries both `price_sm` AND `price_gm` (either may be 0), a combined-marks price, e.g. "3 GM 500 SM". (Superseded the original single-SM design, then a brief SM/GM toggle.)
- Buying goes through the atomic `buy_guild_listing` RPC (migrations 016→018): charges the buyer both currencies, pays the seller minus the per-currency fee, credits the guild bank the fee, deletes the listing. Items escrow out of inventory on post, return on cancel.
- **Expiry sweep (built, migration 019):** `sweep_expired_merchant_listings()` SQL function, run hourly by pg_cron, returns escrowed items from listings past `expires_at` (7 days) into the seller's `player_inventory` (loaded on next session) and deletes the listing.

### Scheduled jobs (migration 019)
Implemented as SECURITY DEFINER SQL functions run by **pg_cron** (hourly), not Deno Edge Functions, both are pure DB ops. Requires enabling the `pg_cron` extension in the Supabase dashboard. Jobs: `close-expired-guild-votes`, `sweep-expired-merchant-listings`.

### Guild constants (as-built, do not re-derive from memory)
- **Create cost:** 2,000 GM. Name 3-30 chars. Join policies: `open`, `invite_only` only (no "Closed" yet). Default tax 2%.
- **Roster tiers** (cap → GM cost): 10→start, 20→5k, 30→15k, 45→35k, 60→75k, 80→150k, 100→300k (7 tiers).
- **Prestige milestones:** 1/5/10/20/35/50/75/100 → hub stages Campfire Gathering → Tent Camp → Encampment → Army Encampment → Fortress → Castle → Castle with Village → Stronghold Capital.
- **Consumable buffs** (5): Prospector's Fortune 3,000 (+15% rare, 24h) · Merchant's Window 2,000 (guild tax 0%, 24h) · Bountiful Harvest 2,500 (+20% gathering, 24h) · Hunter's Providence 3,500 (+25% SM/GM drops, 24h) · Lucky Charm 4,000 (+10% LCK, 12h).
- **Bank:** 50 slots base; Officers/GM expand +10 at a time from the bank.

### Reusable ItemListingComposer
`Assets/Scripts/UI/ItemListingComposer.cs`, a shared, domain-agnostic composer: searchable item
picker (live-filter over the ItemRegistry, held-qty per row) + quantity + optional dual SM/GM price +
optional note. Driven via `Open(title, confirmText, requireOwnership, showPrice, showNote, callback)`.
Currently backs guild merchant listings and material requests. **Intended reuse:** Wayfarer's Exchange
buy orders / sell orders / auctions (buy orders → `requireOwnership:false`, escrow currency instead of item).

## Combat progression, foundation BUILT (migration 009 + CombatXPManager)
- Tables `player_grimoire_levels` (per-Grimoire combat_level + combat_xp) and `player_stat_bonuses` (milestone-keyed permanent stat grants), both RLS-owner-only. Helper `total_combat_level(player_id)` sums per-Grimoire levels. `players.combat_level` (migration 013) caches the total for other players to read (guild roster).
- `CombatXPManager.cs`: loads both tables, creates rows for owned Grimoires, PATCHes level/XP on level-up, posts milestone stat bonuses, caches Total Combat Level, exposes `TotalCombatLevel`. `CombatTabUI` displays it.
- **Zone gating logic BUILT:** `ZoneAccess.cs` is the single source of truth for the tier→level thresholds (T1≥1 · T2≥21 · T3≥51 · T4≥91 · T5≥141), with a per-zone `combatTalentLevelRequired` override. `CombatManager.EnterZone(zone)` now returns `bool` and refuses locked zones. `ZoneData` carries `tier` + `combatTalentLevelRequired`.
- **Combat hub BUILT (`CombatHubUI.cs`):** nav → Combat shows large Zone/Dungeon **tiles**, art placeholder (`ZoneData.icon`, null → colour box), title + tier, lock state via `ZoneAccess`, and per-zone **enemy roster with spawn rate** (`EnemyData.spawnWeight` share; elites/boss tagged). Tapping an unlocked tile calls `CombatManager.EnterZone`. Raids = Phase-4 placeholder. `BuildCombatTabUI` auto-fills tiles from every `ZoneData` asset.
- **Combat loop, BUILT (real-time idle, in `CombatManager`):** `EnterZone` stops any idle gather/craft (`Idle.StopAction`, one activity at a time), then runs a real-time loop: player and enemy each attack on **independent timers** (`_playerAttackInterval` 2s, `_enemyAttackInterval` 2.8s); on kill → roll `dropTable` + Silver Marks + `CombatXP.AwardKill` to the equipped Grimoire → brief respawn delay → next enemy (weighted spawn, elite roll 6%+0.1%/level cap +9%). Exposes `PlayerAttackProgress`/`EnemyAttackProgress`, HP, and events `OnEnemyChanged`/`OnPlayerAttack`/`OnEnemyAttack`/`OnCombatLog`.
- **Combat view, BUILT (placeholder art, `ZoneCombatView.cs`):** entering a zone opens an over-the-shoulder screen, background/enemy/player **placeholder boxes**, enemy + player **HP bars**, and **attack-cadence bars** (fill = timer; idle auto-fires at full, active-play tap window later). Back stops combat → hub. `EnemyData.icon`/animations plug into the existing hooks during the sprite pass.
- **Active-play seam BUILT (`ActiveCombatMechanic`):** the abstraction each Grimoire path implements, `Configure(subclass)`, `SetEngaged(bool)`, `OnAttackFired(multiplier)`. `CombatManager.SetActiveMechanic` registers it; the player's strike is driven by the mechanic (when the attack bar is full) instead of the idle auto-fire, with a fallback auto-shot if the player idles.
- **Warden Bowstring integrated (`WardenBowstringMechanic`):** wraps the existing `BowstringMechanic`; the combat view's full-screen input surface turns press/drag/release into a bow draw, and the shot's damage multiplier (draw power × weak-point crit) scales the strike. Engaged automatically when the equipped Grimoire is Warden (Sharpshot/Lone Wanderer); other paths fall back to idle auto-attack. **Template for the remaining mechanics**, Arcanist (Constellation) and Vanguard (Combo) implement the same seam.
- **Not yet:** Constellation + Combo mechanics, zone-boss spawns (active-only), Slaying-talent elite bonus, sprites/animations (`OnPlayerAttack`/`OnEnemyAttack` hooks + weak-point glow).
- **Spawn-rate buff bonus, DECIDED: none.** Per the combat spec, no buff modifies enemy spawn rate (buffs affect drops/yield/marks/LCK only). `CombatHubUI.SpawnBonusPercent()` and the "(+X%)" slot were removed.
- `ZoneData.icon` / `EnemyData.icon` are placeholder slots for the later sprite pass.

## Zone enemy content, Tier 1 authored (Grimwood Fringe + Saltmarsh Shore)
- `Editor/CreateZoneEnemies.cs` (menu: Tools > Grimoire > Create Zone Enemies) authors `EnemyData` for both Tier-1 zones and wires `ZoneData.enemies` + `zoneBoss`. Stats from `enemy-zone-tables.md` (names/levels/drops) + `stat-scaling-combat-formulas.md` (Tier-1 damage 4-12). 6 standard/elite + 1 boss per zone; `spawnWeight` set (common high, elite=1); loot via `dropTable` + Silver Marks + Slaying XP.
- **First-pass balance, tune later.** Icons null (sprite pass). Remaining zones (Ashfen Mire, Ironspine Reaches) + dungeon randomization still to author.

## Grimoires, assets + equip UI BUILT
- `Editor/CreateGrimoires.cs` (Tools > Grimoire > Create Grimoires) authors the **7 free-starter `GrimoireData`** (Warden: Sharpshot, Lone Wanderer · Arcanist: Runeweaver, Summoner, Lifebinder · Vanguard: Warlord, Shadowblade) and wires the scene `GrimoireManager` (owned list + default equipped **Sharpshot**). `subclassName` matches the combat-progression id convention.
- `GrimoireEquipUI.cs` + `Editor/BuildGrimoireEquipUI.cs`: a **Grimoires** button on the Character page opens an equip picker listing owned Grimoires; Equip calls `GrimoireManager.EquipGrimoire` (24h swap cooldown enforced/shown). `GrimoireManager.Owned` now exposes the list. Equipped path drives combat (Warden → Bowstring active mechanic).

## Other notable as-built facts
- Inventory, gathering→live-inventory, talent tiles with live XP, Combat Tab under Character, Exchange lock gate: built.
- Auth: Supabase Auth (JWT) wired into the core loop; RLS on all tables; guild RLS recursion avoided via SECURITY DEFINER helpers `auth_guild_ids()` / `auth_officer_guild_ids()`.

## Combat feel, as-built (2026-07-11)
- Real-time loop with a **live combat view** (`ZoneCombatView`): enemy/player HP bars, dual attack-cadence bars, hit/miss marker over the enemy (`OnPlayerHit`), and the Bowstring draw visuals (charge meter, DRAW %, rotating aim arrow).
- **Idle vs active arbitration:** idle auto-attacks fire **instantly** when the cadence bar fills, but only while the player isn't drawing (or within a 1.5s grace after). Drawing hides the idle bar and takes over; active shots fire on **release**, instantly, with a 0.5s anti-spam cooldown. `CombatManager.IdleAttackActive` drives the bar's visibility.
- **Player HP persists between fights** (no heal-on-kill). Defeat (HP→0) triggers a full-heal "retreat". Recovery is meant to come from consumables (active) / idle auto-eat (idle), neither built (see below).
- 7 starter Grimoires equippable from the Character page; equipped path selects the active mechanic (Warden Bowstring live; Arcanist/Vanguard fall back to idle).

## Consumables, Part A foundation BUILT (2026-07-11)
Per `consumables-spec.md`. Done so far:
- **`ItemData`:** `ConsumableEffectType` enum (None/InstantHP/InstantMana/InstantStamina/CureDebuff/TimedBuff/WeaponCoating/ZoneMap) + effect fields (effectValue, cooldownSeconds, inventoryOnly, requiredPath, buffStats/Values, duration, curedDebuffs, coatingCharges, dot*).
- **`PlayerData` resources:** `CurrentHP/Mana/Stamina` pools with `GetMaxMana()` (50+WIL×2), `GetMaxStamina()` (30+VIT×1.5), `EnsureResourcesInit`, `RestoreHP/Mana/Stamina`, `DamageHP`, `FullHeal`. `GrimoirePath.None` added (path gate).
- **Combat HP moved to `PlayerData.CurrentHP`**, persists between fights; consumables can heal it. `CombatManager.PlayerHP` reads it.
- **`InventoryManager.UseConsumable`** now switches on `effectType`: InstantHP/Mana/Stamina (path-gated), ZoneMap; CureDebuff no-ops (no debuff system yet); TimedBuff/WeaponCoating gated + return false (pending BuffManager/WeaponManager); inventory-only items blocked during active combat.
- **Combat hotbar BUILT (`CombatHotbarUI`):** 3 slots at the bottom of the combat view, slot 1 best Healing Draught, slot 2 class resource (Mana Vial/Endurance Draught, else 2nd HP), slot 3 Antidote. Auto-fills from inventory (highest quality held), tap → `UseConsumable`, per-slot cooldown (button disables + countdown). Manual assignment + `player_settings` persistence still pending.
- **Consumable items authored (`CreateConsumables` tool):** Healing Draughts (Crude/Refined/Masterwork), Refined Mana Vial (Arcanist), Refined Endurance Draught (Vanguard), Refined Antidote, registered in the ItemRegistry. Dev **+Consumables** button on the Combat Progression panel grants a test stock.
- **Regen BUILT:** `CombatManager.TickResources`, mana 1/sec out of combat (Arcanist), stamina 2/sec in combat (Vanguard); HP has no passive regen.
- **Idle auto-eat BUILT (free tier):** at 25% HP, after a 2s delay, once per encounter, `CombatManager` auto-consumes the lowest-quality Healing Draught in stock. Royal-Merchant upgrade tiers + `player_settings.auto_eat_tier` still pending.
- **Safe area:** `Editor/ApplySafeArea.cs` (Tools > Grimoire > Apply Safe Area To Panels) wraps every panel's HUD in the existing `SafeAreaFitter` so close buttons/headers clear the notch (background stays full-bleed). Idempotent.
- **Part A COMPLETE (2026-07-11):** `BuffManager` (meals) + `WeaponManager` (poison coating + enemy DoT) built, see Session 2026-07-11 above. Still pending: regen-type meals (need StatType HP/stamina-regen member), manual hotbar slot assignment + `player_settings` persistence.

## Consumables / resources, original design notes
The combat hotbar + auto-eat the user wants are **blocked on design**:
- **Resources:** only **HP** exists in code. Game-design doc says WIL → "mana pool" (intended, unbuilt); **Lifebinder uses HP as its resource, no mana** (contradiction to resolve). **Stamina** isn't a real concept anywhere. → a combat hotbar today is HP-only.
- **`ItemData`** has only a bare `isConsumable` bool, no heal amount / buff / duration / effect-type. **`InventoryManager.UseConsumable` only routes zone maps**; food/potions/poisons have **no effect implementation**.
- Docs name the item *types* (Healing Draught, Antidote, Poison Coating, meals/stews) but not their *effects*. **Royal Merchant** (for the upgradeable auto-eat tiers) is **not built**.
- **Rules set by the user:** stat **buffs → inventory-use only, never in active combat**; **instant fills (HP) → combat hotbar**; **idle auto-eat** free at 25% HP, higher thresholds upgraded via Royal Merchant.
- **Next:** Chat writes `consumables-spec.md` (effects per item, food-vs-buff ruling, combat-hotbar list, poison model, Royal Merchant auto-eat tiers); then Code adds `ItemData` effect fields → real `UseConsumable` → combat hotbar (HP fills) → idle auto-eat.

## Do-not-build (still in force)
Raids, faction system, Bloodweaver/Warlock/Kensei/Beastbond (DLC), guild bounties (post-launch), Divination talent, Legendary tier, Black Ledger.

**Dungeon room puzzles are IN (flag lifted 2026-07-27).** T2/T3 dungeons have puzzles (Pyre / Pressure
Valve, live via `DungeonPuzzleUI`); T1 dungeons have none by design. The prior "dungeon room puzzles"
do-not-build entry was stale, the shipped T3 dungeons already used them.
