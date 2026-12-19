---
title: Starter Quest Chain and Unlock Gate
project: Project Grimoire
folder: games/project-grimoire
version: 1.3
date: 2026-12-19
supersedes: starter-chain-and-unlock-gate-spec.md v1.2
amends: docs/onboarding-unlock-ladder.md (resolves its three open questions)
responds-to: docs/starter-chain-spec-corrections-REQUEST.md v1.0
---

# Starter Quest Chain and Unlock Gate

## Revision notice (v1.2 to v1.3)

Schema verification of the new `commit_grimoire_choice` RPC (section 12.1), which v1.2 introduced and which had never been checked against the migrations, turned up three breakages. All are fixed in section 12.1; nothing else in the document changed.

| Issue | Fix |
|---|---|
| `player_grimoire_levels` has no `level` column, it is `combat_level` (migration 009). The RPC's `select ... level` and `insert (..., level)` both failed. | Both now use `combat_level`. |
| `player_grimoire_levels.path` is `not null` with no default (migration 009). The insert omitted it, so it raised a not-null violation. The path cannot be derived from `grimoire_id` inside the DB (no catalog table). | The RPC gains a `p_path` argument; the client passes the chosen GrimoireData's path. The section 9 acceptance line names the two-argument form. |
| The swap left `players.grimoire_equipped` pointing at the deleted Sharpshot, and reset `peak_level` (migration 067) to 0 while `combat_level` carried across. | The RPC now repoints `grimoire_equipped` to the chosen Grimoire and carries `peak_level` with `combat_level`. |

`player_grimoires` (ownership) and `player_grimoire_levels` (level) are confirmed as two separate tables (migrations 002 and 009), so v1.2's split-table model was correct. The 7-to-1 ownership change at account creation (section 12) is not seeded by any migration; it lives in the creation code path, so that build item is a code change, not SQL.

## Revision notice (v1.1 to v1.2)

Dustin settled all three reserved items on review: **11 Option A, 12 Option A, 13 Option A.** Sections 11 to 13 now read as decisions rather than options, and the deltas for the rejected alternatives are removed.

Section 12 carries one added constraint from that review: the step 6 commit is an **actual swap**, not an additional grant. A player who gains a second Grimoire instead of exchanging the first would sit at TCL 2 coming out of the funnel, which reintroduces the inflation Option A exists to remove. Section 12.1 specifies the swap, what happens to the level Sharpshot earned during the funnel, and the equipped-weapon mismatch the swap creates.

## Revision notice (v1.0 to v1.1)

v1.0 was wrong against the shipped schema in three places and contradicted itself in two more. This revision applies the corrections from the brief and marks the three items that are Dustin's call.

| Item | Status in v1.1 |
|---|---|
| A1, `grant_unlock` used a `user_id` column that does not exist | Corrected. `players.id` is `auth.users(id)`; the RPC filters on `id = auth.uid()`. Section 1.2. |
| A2, cadence constraint was lowercase and assumed a reserved `'bounty'` | Corrected. Stored case kept: `'Daily','Weekly','Bounty','Story'`. The lowercase alternative is called out in section 5.1. |
| A3, backfill keyed on `combat_level > 1` | Corrected. Backfill keys on `players.onboarding_complete = true`. `combat_level` defaults to 0 and is denormalized; `total_combat_level()` is authoritative. Section 1.3. |
| B4, a second onboarding state machine already exists on `players` | Settled, Option A. Section 11. |
| B5, every account already owns all seven Grimoires | Settled, Option A plus the swap constraint. Section 12. |
| C6, grant schedule written three different ways | Corrected. Section 8 is canonical; section 6.1 and section 5.2 rewritten to match. |
| C7, Felling and Timber Shaping were in three states at once | Corrected. Both are gated, granted at step 2 hand-in. Sections 3.2 and 9. |
| D8, "The Hollow Verge" is not the starter zone | Settled, Option A. Grimwood Fringe throughout. Section 13. |

Section 8's copy is verbatim from v1.0 except for the zone name and the two lines that named a wrong grant.

The open question v1.0 ended on (Foraging granted at offer rather than hand-in) is resolved in section 5.2 without adding a step: step 1 is auto-inserted and auto-accepted on session load, so the first frame the player sees already has Foraging.

---

## 0. What this spec decides

`onboarding-unlock-ladder.md` v1.0 locked the narrative shape and flagged three open questions plus four net-new systems. This spec closes all of it: the unlock flag and gate, the `Unlock` quest-reward type, the sequential starter chain with full copy, and the talent reveal order. It is self-contained; a fresh Claude Code session can build from this document alone.

Three answers up front, because they change the data shape:

1. **The four un-themed NPCs** get archetypes in section 7.
2. **Talent reveal order** is fixed in section 6, and it follows one hard rule: no crafting talent is revealed before the talent that feeds it.
3. **The mentor portrait is per-dialogue-beat, not persistent.** Garrick's portrait appears only in dialogue panels (quest offer, quest hand-in). The hub carries a text-only objective strip instead. Reason: a persistent portrait is a second permanent HUD element competing with the chat dock and the combat strip, and it reads as a tutorial overlay the player cannot dismiss. The strip retires permanently when the chain completes, so there is no lingering onboarding furniture.

### 0.1 The Almanac contradiction, resolved

The ladder's golden rule is "a system is not in the UI until its bounty reveals it," but the ladder's final phase hands the player to the Almanac, which already ships showing every ladder. Those two facts collide: the Almanac would reveal the whole trellis before any bounty does.

Resolution: the Almanac's `UnlockLadderSection` is itself gated behind `feature_almanac`, granted at step 3 hand-in. Within the Almanac, each ladder row renders only when its own unlock key is granted. The Almanac is therefore a record of what the player has opened, not a catalogue of what exists. This keeps the golden rule intact and makes the Almanac a reward rather than a spoiler.

---

## 1. Data shape: the unlock flag

### 1.1 Column

Follow the proven `players.merchant_purchases text[]` pattern.

```sql
-- migration: 0xx_player_unlocks.sql
alter table public.players
  add column if not exists unlocks text[] not null default '{}'::text[];

create index if not exists players_unlocks_gin
  on public.players using gin (unlocks);
```

One flat array of string keys on `players`. No join table. Unlocks are append-only, never revoked, and are read as a set on session load; a GIN index covers the only query shape that matters (`unlocks @> array['x']`).

### 1.2 Grant RPC

`players.id` is `auth.users(id)` (migration 002). There is no `user_id` column on `players`, and the same identity model means `player_talents.player_id` and `player_quests.player_id` already equal `auth.uid()`.

```sql
-- migration: 0xx_grant_unlock.sql
create or replace function public.grant_unlock(p_key text)
returns text[]
language plpgsql
security definer
set search_path = public
as $$
declare
  v_unlocks text[];
begin
  if p_key is null or length(trim(p_key)) = 0 then
    raise exception 'grant_unlock: key required';
  end if;

  update public.players
     set unlocks = case
           when unlocks @> array[p_key] then unlocks
           else unlocks || p_key
         end
   where id = auth.uid()
  returning unlocks into v_unlocks;

  if v_unlocks is null then
    raise exception 'grant_unlock: no player row for caller';
  end if;

  return v_unlocks;
end;
$$;

revoke all on function public.grant_unlock(text) from public;
grant execute on function public.grant_unlock(text) to authenticated;
```

Idempotent by construction. Returns the full post-grant array so the client can reconcile its local set in one round trip rather than guessing. Callers never write `players.unlocks` directly; RLS keeps the column read-only to the client.

### 1.3 Backfill

Existing accounts have already opened systems that no bounty granted them. Grant everything to anyone who is demonstrably past onboarding.

The predicate is `onboarding_complete = true`, not `combat_level`. `players.combat_level` defaults to 0 (migration 013) and is denormalized; the authoritative value is `total_combat_level()` summed from `player_grimoire_levels` (migration 009). A `combat_level`-based predicate sweeps established players into the fresh bucket.

```sql
-- migration: 0xx_backfill_unlocks.sql
-- Grant the full key set to accounts that predate the unlock gate.
with all_keys as (
  select array[
    'talent_felling','talent_timber_shaping','talent_foraging','talent_cookery',
    'talent_trapping','talent_tanning','talent_dredging','talent_tailoring',
    'talent_gleaning','talent_delving','talent_smelting','talent_runesmithing',
    'talent_alchemy','talent_slaying','talent_assembly',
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

-- Guild was never gated, so anyone in a guild keeps access regardless.
update public.players p
   set unlocks = case
         when p.unlocks @> array['feature_guild'] then p.unlocks
         else p.unlocks || 'feature_guild'
       end
 where exists (
   select 1 from public.guild_members gm where gm.player_id = p.id
 );

-- Exchange already has a dedicated boolean; carry it into the array.
-- (See section 11: the array becomes the source of truth.)
update public.players p
   set unlocks = case
         when p.unlocks @> array['feature_exchange'] then p.unlocks
         else p.unlocks || 'feature_exchange'
       end
 where p.exchange_unlocked = true;
```

The guild statement is separate and unconditional on purpose: there is no skill or level gate before guild unlock in the shipped build, so an account that never completed onboarding can legitimately already be in a guild. Taking that away would be a live regression.

Accounts with `onboarding_complete = false` and no `starter` chain row are treated as fresh and enter the chain at step 1.

---

## 2. Key constants

One C# static class so keys are never string literals at call sites. Keep the names in sync with the backfill migration above; a mismatch is silent.

```csharp
// Assets/Scripts/Progression/UnlockKeys.cs
public static class UnlockKeys
{
    // Talents (15)
    public const string Felling        = "talent_felling";
    public const string TimberShaping  = "talent_timber_shaping";
    public const string Foraging       = "talent_foraging";
    public const string Cookery        = "talent_cookery";
    public const string Trapping       = "talent_trapping";
    public const string Tanning        = "talent_tanning";
    public const string Dredging       = "talent_dredging";
    public const string Tailoring      = "talent_tailoring";
    public const string Gleaning       = "talent_gleaning";
    public const string Delving        = "talent_delving";
    public const string Smelting       = "talent_smelting";
    public const string Runesmithing   = "talent_runesmithing";
    public const string Alchemy        = "talent_alchemy";
    public const string Slaying        = "talent_slaying";
    public const string Assembly       = "talent_assembly";

    // Features (12)
    public const string Combat         = "feature_combat";
    public const string Dungeons       = "feature_dungeons";
    public const string GrimoireChoice = "feature_grimoire_choice";
    public const string Almanac        = "feature_almanac";
    public const string Bestiary       = "feature_bestiary";
    public const string QuestBoard     = "feature_quest_board";
    public const string Exchange       = "feature_exchange";
    public const string Merchant       = "feature_merchant";
    public const string Guild          = "feature_guild";
    public const string Expeditions    = "feature_expeditions";
    public const string Ascension      = "feature_ascension";
    public const string Chat           = "feature_chat";
}
```

---

## 3. The gate

```csharp
// Assets/Scripts/Progression/UnlockGate.cs
public static class UnlockGate
{
    static readonly HashSet<string> _granted = new HashSet<string>();

    public static event Action<string> OnUnlocked;

    public static bool IsUnlocked(string key) => _granted.Contains(key);

    /// Replaces the local set from a server payload (session load, RPC return).
    public static void Reconcile(IEnumerable<string> keys)
    {
        var incoming = new HashSet<string>(keys ?? Array.Empty<string>());
        var added = incoming.Except(_granted).ToList();
        _granted.Clear();
        foreach (var k in incoming) _granted.Add(k);
        foreach (var k in added) OnUnlocked?.Invoke(k);
    }

    /// Optimistic local grant; the server RPC is authoritative and reconciles after.
    public static void GrantLocal(string key)
    {
        if (string.IsNullOrEmpty(key)) return;
        if (_granted.Add(key)) OnUnlocked?.Invoke(key);
    }
}
```

### 3.1 UI rule: do not instantiate

Hide means absent, not disabled. Any list that builds rows from data filters by unlock key before instantiating:

```csharp
foreach (var talent in allTalents)
{
    if (!string.IsNullOrEmpty(talent.unlockKey) && !UnlockGate.IsUnlocked(talent.unlockKey))
        continue;
    Instantiate(rowTemplate, container).GetComponent<TalentRow>().Bind(talent);
}
```

Reasons to filter at instantiation rather than `SetActive(false)`: layout groups size to live children, so disabled rows leave gaps or shift spacing; a disabled row is still in the hierarchy and still readable by a curious player; and the populate-only UI contract forbids runtime spacing fixes, which is what hiding-in-place would require.

Screens subscribe to `UnlockGate.OnUnlocked` and rebuild their list when a key they care about arrives. Rebuild, do not patch.

### 3.2 Authoring hook

`TalentData` gains one field:

```csharp
[Tooltip("Unlock key required to show this talent. Empty = always visible.")]
public string unlockKey = "";
```

Empty default so existing assets keep working untouched during the migration. **Every one of the fifteen talents gets its key set**, Felling and Timber Shaping included. v1.0 called those two ungated; that was wrong and contradicted both section 8's copy (Garrick hands over the axe at step 2) and the acceptance list. There are no permanently ungated talents. After the authoring pass, an empty `unlockKey` means a new asset someone forgot to key, and the talent list logs a warning rather than silently showing it.

Features use the same keys through `UnlockGate.IsUnlocked` at the nav button and screen-entry level. A nav button for a locked feature is not instantiated.

---

## 4. Quest reward type

```csharp
public enum QuestRewardType
{
    TalentXP,
    CombatXP,
    Item,
    SilverMarks,
    GoldMarks,
    Unlock      // appended last: existing serialized values keep their indices
}
```

Append-only. Inserting `Unlock` anywhere but the end would renumber every serialized `QuestDefinition` reward in the project.

Reward payload: `rewardKey` (string) carries the unlock key when `rewardType == Unlock`; `rewardAmount` is ignored. On hand-in the client calls `grant_unlock(p_key)`, reconciles from the return value, and plays the reveal.

A single quest may grant several unlocks (step 5 grants `feature_grimoire_choice`, `talent_assembly`, `feature_quest_board`, plus Saltmarsh Shore access). Model that as multiple reward entries, not a comma-joined key.

---

## 5. The chain

### 5.1 Cadence

`player_quests.cadence` stores capitalized values, commented `'Daily' | 'Weekly'` (migration 029). There is no `'bounty'` value in the shipped schema; v1.0 assumed one. Use the stored case.

```sql
-- migration: 0xx_story_cadence.sql
alter table public.player_quests
  drop constraint if exists player_quests_cadence_check;
alter table public.player_quests
  add constraint player_quests_cadence_check
  check (cadence in ('Daily','Weekly','Bounty','Story'));

alter table public.player_quests
  add column if not exists chain_id   text,
  add column if not exists chain_step integer;
```

`'Bounty'` is added here because the ladder's post-funnel trellis needs it; nothing writes it yet.

**Alternative, if standardizing on lowercase is wanted:** the migration must run `update public.player_quests set cadence = lower(cadence);` before the new constraint, and every reader that compares against `'Daily'` or `'Weekly'` must change in the same release. That touches the live quest board, so it is a deliberate choice rather than a cleanup. Recommendation: keep the stored case. The casing is cosmetic and the lowercase pass buys nothing but risk on a shipped surface.

Story quests are sequential, never expire, never roll over, and do not count against the daily or weekly quest caps. `chain_id` is `'starter'` for this chain; `chain_step` is 1-6.

### 5.2 Sequencing

Exactly one story quest is active at a time. On hand-in of step N, the server grants that step's unlocks and inserts step N+1 in the same transaction. The client never selects the next step. Section 8 is the canonical grant schedule; nothing else in this document overrides it.

Step 1 is inserted **and auto-accepted** on session load for any account with `onboarding_complete = false` and no `starter` row, and its `talent_foraging` grant lands at that moment. The player's first frame therefore already shows Foraging, with no "accept quest" tap in front of it. That is the only automatic accept in the game and the only entry point to the chain.

Step 6's hand-in inserts no further step and writes the chain-complete flag, which retires the objective strip. `feature_almanac` is granted at **step 3's** hand-in, not step 6; v1.0 said step 6 in this section and step 3 in its copy.

### 5.3 The objective strip

A single text line docked under the hub header: the active step's objective, with its count when the step has one. No portrait, no icon, no dismiss control. It is populated from the active story quest and is not instantiated when the `starter` chain has completed. Garrick's portrait appears only in the quest offer and hand-in dialogue panels.

---

## 6. Talent reveal order

Hard rule: no crafting talent is revealed before the talent that feeds it. A player who opens Tanning with no hide source sees a bench that cannot run, which reads as a bug.

### 6.1 Chain-granted

This table is derived from section 8 and matches it step for step. v1.0's version of this table was shifted one step later and should be ignored wherever it survives in a working copy.

| Step | Title | Grants (on hand-in unless noted) | Feeder already open |
|---|---|---|---|
| 1 | Something to eat | `talent_foraging` (on auto-accept), `talent_cookery` | none needed |
| 2 | A warm meal | `talent_felling`, `talent_timber_shaping` | Foraging, Cookery |
| 3 | A proper weapon | `feature_combat`, `feature_almanac`, `feature_chat` | gear from step 2's talents |
| 4 | First hunt | `feature_dungeons` | combat from step 3 |
| 5 | The first door | `feature_grimoire_choice`, Saltmarsh Shore access, `talent_assembly`, `feature_quest_board` | combat, dungeon clear |
| 6 | Open up | chain-complete flag, Grimoire pick committed | all of the above |

Assembly lands at step 5 because quality upgrades only matter once the player owns gear worth upgrading and has a material stream to spend.

### 6.2 Tier 1 band (post-funnel, bounty-revealed)

Order, each gated behind the one before it:

1. **Trapping** (hide source)
2. **Tanning** (consumes hide)
3. **Dredging** (fibre and silt source)
4. **Tailoring** (consumes Spun Thread)
5. **Gleaning** (botanical and rare-material source)
6. **Exchange** (`feature_exchange`, needs surplus to list)
7. **Merchant** (`feature_merchant`), after Exchange, so the player meets player-to-player pricing before the fixed-rate buyer

Quest Board is already open from step 5 and is not part of this band.

### 6.3 Tier 2 band

1. **Delving** (ore source)
2. **Smelting** (consumes ore)
3. **Runesmithing** (consumes bar plus Gleaning output)
4. **Alchemy** (consumes botanical plus Dredging output)
5. **Slaying** (combat-fed, needs a stocked kitchen behind it)
6. **Guild** (`feature_guild`)
7. **Expeditions** (`feature_expeditions`)

### 6.4 Tier 3+

`feature_bestiary` and `feature_ascension` sit above Tier 2 and are granted by their own ladder bounties, not by this chain.

---

## 7. NPC archetypes

The ladder lists fourteen talking NPCs and leaves four to define. Each needs a distinct ask so the quest pool does not read as one voice.

**Corwin Ash, the ledger-keeper.** Refuge quartermaster. Asks for counts and completeness: full sets, matched pairs, a quota of one material class. Dry, precise, slightly disappointed by partial deliveries. Owns Exchange and Merchant quests.

**Nessa Fen, the forager.** Lives outside the walls more than in. Asks for things gathered rather than made: botanicals, specific tiers of raw material, anything from a named zone. Warm, talks about places rather than items. Owns Foraging, Gleaning, and Dredging quests.

**Sera Thorne, the field surgeon.** Treats what comes back from the zones. Asks for consumables and for proof of survival: cooked meals in bulk, alchemical reagents, kills at a given tier without dying. Blunt, unimpressed by heroics. Owns Cookery, Alchemy, and Slaying quests.

**Dune Marrow, the salvager.** Works the dungeon spoil pile. Asks for trophies, odd components, and anything recovered rather than produced: boss drops, Fittings, Apparatus, Binding Sigils. Speaks in trade-value terms about everything, including people. Owns dungeon, trophy, and upgrade-component quests.

---

## 8. Copy: the six story steps

Garrick Stone, mentor. Voice: a man who has done this work for thirty years and has stopped performing competence. Short declaratives, no encouragement he does not mean.

Copy is unchanged from v1.0 except that "the Hollow Verge" and "the Verge" are now "Grimwood Fringe" and "the Fringe" (section 13), and step 3's grant list is corrected.

### Step 1, "Something to eat"

**Offer.** "You came in on the cart with nothing, which is the usual way. There is no stores ration for people who are not yet earning. Go past the gate and pull whatever is growing. Bring me six of it."

**Objective strip.** Forage 6 raw ingredients.

**Hand-in.** "That will do. You know how to look at the ground, at least, which puts you ahead of half the people who come through here."

**Grants.** `talent_foraging` on auto-accept, `talent_cookery` on hand-in.

**Reveal line.** "The kitchen is open to you now. Raw is survivable. Cooked is better."

### Step 2, "A warm meal"

**Offer.** "Cook what you brought. Eat one and keep the rest. Out there you will take damage faster than you expect, and food is the only thing standing between you and the walk back."

**Objective strip.** Cook 4 meals.

**Hand-in.** "Good. Keep that stock up. The day you go out without food is the day you learn why I keep saying it."

**Grants.** `talent_felling`, `talent_timber_shaping`.

**Reveal line.** "Take the axe from the rack. The wood out past the treeline is yours to cut, and a haft is the start of every weapon anyone here carries."

### Step 3, "A proper weapon"

**Offer.** "You are carrying something that was a bow before it was handed down four times. Fell timber, shape a haft, and build yourself a bow that will not come apart in your hands."

**Objective strip.** Craft 1 bow.

**Hand-in.** "That is your work, not someone else's leavings. It will matter more than you think when something is coming at you."

**Grants.** `feature_combat`, `feature_almanac`, `feature_chat`.

**Reveal line.** "Grimwood Fringe is close and it is thin. Go and find out what you can hold. The Almanac in the refuge tracks what you have opened; it fills in as you earn it. There is a channel open to the others out there, too. Use it or do not."

### Step 4, "First hunt"

**Offer.** "Go to the Fringe and clear twelve of whatever finds you. You do not need to stand there and watch. Set yourself to it, eat when you drop, and come back when it is done."

**Objective strip.** Defeat 12 enemies in Grimwood Fringe.

**Hand-in.** "Twelve, and you walked back. That is more than the last three who tried."

**Grants.** `feature_dungeons`.

**Reveal line.** "There is a door in the Fringe that is not open ground. Aldric's Warren. It is worse inside than out, and it is where you find out whether you are actually doing this."

### Step 5, "The first door"

**Offer.** "Aldric's Warren. Go in, go down, and put an end to whatever is holding the bottom of it. Take food. Take more than you think."

**Objective strip.** Clear Aldric's Warren.

**Hand-in.** "You handled yourself out there. But I feel like you might be gifted in other ways."

**Grants.** `feature_grimoire_choice`, Saltmarsh Shore access, `talent_assembly`, `feature_quest_board`.

**Reveal line.** "There are seven books in the vault under this building and none of them belong to anybody. Go and see which one will have you. After that, the Saltmarsh road is open, the assembly bench will take your gear and make it better than it is, and Corwin has work on the board for anyone who wants paying."

### Step 6, "Open up"

**Offer.** "Pick your book. Then come back and tell me what it chose to be."

**Objective strip.** Choose a Grimoire.

**Hand-in.** "Then that is what you are. I have nothing else to teach you that you will not learn faster by being wrong about it once."

**Grants.** chain-complete flag. No feature keys; this step closes the funnel.

**Reveal line.** "The board stays up. Corwin, Nessa, Sera and Marrow all keep their own lists. Work them and the refuge opens the rest to you a piece at a time."

The objective strip is not instantiated after this hand-in.

---

## 9. Acceptance criteria

- [ ] A fresh account's first frame shows **Foraging only** (granted on step 1's auto-accept). Felling and Timber Shaping appear on step 2's hand-in. No other talent is in the hierarchy.
- [ ] A fresh account has no nav buttons for Combat, Dungeons, Almanac, Bestiary, Quest Board, Exchange, Merchant, Guild, Expeditions, Ascension, or Chat.
- [ ] Each story step grants exactly the keys listed in section 8, and section 6.1's table matches section 8 row for row.
- [ ] `feature_almanac` is granted at step 3's hand-in and nowhere else.
- [ ] The next step is inserted server-side in the same transaction as the hand-in grant.
- [ ] `grant_unlock` is created without error against the live schema and, called twice with the same key, produces one array entry.
- [ ] The cadence constraint accepts the four stored-case values and validates against existing `player_quests` rows without failure.
- [ ] A locked talent is absent from the talent list hierarchy, not present-and-disabled. Verify by inspecting the instantiated children, not the screenshot.
- [ ] Every one of the fifteen talent assets has a non-empty `unlockKey`.
- [ ] The Almanac's `UnlockLadderSection` renders only rows whose unlock key is granted, and the Almanac nav button does not exist before step 3's hand-in.
- [ ] An account with `onboarding_complete = true` loads post-migration with every system present and no story quest inserted.
- [ ] An account with `onboarding_complete = false` and a `guild_members` row keeps guild access and still enters the chain at step 1.
- [ ] An account with `exchange_unlocked = true` loads with `feature_exchange` in `unlocks`.
- [ ] Granting a key while the relevant screen is open rebuilds that screen's list without a reload.
- [ ] No talent in the Tier 1 or Tier 2 reveal order is granted before its feeder.
- [ ] Garrick's portrait appears in quest offer and hand-in panels only; the hub shows a text objective strip and nothing else, and the strip is gone after step 6.
- [ ] A fresh account owns exactly one Grimoire (Sharpshot) and starts at TCL 1.
- [ ] After step 6's commit the player still owns exactly **one** Grimoire, and TCL has not increased because of the swap.
- [ ] The chosen Grimoire carries the level Sharpshot reached during the funnel; no zone the player had unlocked re-locks.
- [ ] Re-picking Sharpshot at step 6 completes the chain and reports a confirmed pick, with no error and no duplicate row.
- [ ] Swapping to Arcanist or Vanguard unequips the crafted bow, leaves it in inventory, and grants one Crude starter weapon of the chosen path's default type.
- [ ] `commit_grimoire_choice(p_grimoire_id, p_path)` is created without error against the live schema, refuses to run without `feature_grimoire_choice` granted, and on a swap writes `path`, carries `combat_level` and `peak_level`, and repoints `players.grimoire_equipped` to the chosen Grimoire.
- [ ] No string in the build names "The Hollow Verge".
- [ ] Every string in section 8 ships verbatim, free of em dashes, en dashes, and emoji.

---

## 10. The thing most likely to be skipped

The backfill's guild statement. It is easy to read the first `update` as covering everyone and drop the guild clause as redundant. It is not redundant: guild unlock was never gated, so there are live accounts sitting in guilds that `onboarding_complete = true` does not catch. Shipping without it silently removes a guild from those players, and the symptom (a guild that stopped existing) will not point back at an onboarding migration.

---

# Settled decisions

Sections 11 to 13 were reserved for Dustin in v1.1 and settled on review. All three took Option A. They are stated here as decisions; the rejected alternatives are not carried forward.

## 11. The existing onboarding columns

Migration 002 already ships `onboarding_complete boolean`, `onboarding_step integer`, and `exchange_unlocked boolean` on `players`. The chain adds `unlocks text[]` plus `player_quests.chain_step`. There will be exactly one step counter and one unlock store.

- `onboarding_step` is **retired**. `player_quests.chain_step` is the only step counter. The column is dropped one release after its last reader moves, so a rollback does not lose the value.
- `onboarding_complete` is **kept** and becomes the chain-complete flag, written by step 6's hand-in. No new boolean is added. Keeping it matters because the backfill predicate in section 1.3 depends on it, `OnboardingUI.cs` already reads it, and a fresh flag would need its own backfill with the same semantics.
- `exchange_unlocked` is **migrated into the array** (section 1.3's third statement) and `unlocks` becomes the source of truth. Readers move to `UnlockGate.IsUnlocked(UnlockKeys.Exchange)`. The column is dropped in a follow-up migration after a release, same reasoning as `onboarding_step`.

Both deferred drops land in their own migration, not in the release that changes behavior. Nothing in this change is destructive on the day it ships.

## 12. Grimoire ownership

Every account currently owns all seven starter Grimoires at creation and auto-equips Sharpshot. As v1.0 was written, step 6's "pick your book" granted a feature flag and changed nothing about ownership, so the choice was theatre. The ladder's locked decision is "the player does not pick from 7 Grimoires cold," and the payoff beat is "you might be gifted in other ways." Neither lands if the player has had all seven the whole time.

**Decision: withhold ownership of the other six until step 5.**

- Account creation grants **Sharpshot only**. The other six are absent from `player_grimoires` and `player_grimoire_levels`.
- Step 5's hand-in grants `feature_grimoire_choice`, which opens the selection surface.
- Step 6's hand-in commits the pick as a **swap** (section 12.1). The remaining five stay unowned and are acquired later through normal progression.

This also fixes a balance problem the ladder already flagged. Total Combat Level is the sum of owned Grimoire levels, so an account owning all seven at level 1 starts at TCL 7, not 1. Every TCL floor in the zone table is therefore compared against an inflated number from the first minute, which is why the ladder notes the gate has to key on capstone clears "or the floors will behave oddly." Owning one Grimoire makes TCL start at 1, which is what the zone table assumes, and lets the floors do the work they were written to do.

Build list:

- a migration making the creation path grant one Grimoire instead of seven,
- existing accounts are **left alone**: they keep all seven. Clawing back owned content is worse than an inconsistent cohort, and the backfill in section 1.3 already marks them as past the funnel,
- `feature_grimoire_choice` gates the selection surface, and the surface writes ownership rather than only equipping.

### 12.1 The step 6 commit is a swap, not a second grant

Granting the chosen Grimoire while leaving Sharpshot owned would put the player at two owned Grimoires and TCL 2 coming out of the funnel, which reintroduces exactly the inflation section 12 exists to remove. The commit therefore exchanges, and the owned count stays at one.

```sql
-- migration: 0xx_commit_grimoire_choice.sql
-- Two arguments: the chosen Grimoire's stable id and its path. Path is passed
-- in because player_grimoire_levels.path is NOT NULL and there is no grimoire
-- catalog table in the DB to look it up from.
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
```

`combat_xp` is left at its default of 0 on the swap: the carried `combat_level` holds, but progress toward the next level restarts. That is intentional and cheap; the player keeps every earned level, only the partial bar resets.

Three things that fall out of the swap and need to be right:

**The funnel's earned level carries across.** By step 6 the player has cleared twelve encounters and a dungeon, so Sharpshot is several levels in. Deleting that would drop TCL at the exact moment the player makes the game's first real choice, which reads as a penalty for choosing. The XP was earned by the player, not by the book. Carrying the level across keeps TCL monotonic, so no zone the player has already unlocked can re-lock itself. When Sharpshot is later re-acquired through normal progression it starts at level 1 like any other Grimoire; the carried level does not come back with it.

**Re-picking Sharpshot is a no-op, not an error.** The player may well choose the book they already have. The RPC returns early, the chain still completes, and the UI says the pick is confirmed rather than reporting nothing happened.

**The equipped weapon will mismatch.** The bow crafted at step 3 is a Warden weapon. A player who swaps to Arcanist or Vanguard is holding a weapon their new path cannot use its active mechanic with. On commit, if the equipped weapon's type is not valid for the chosen path, unequip it (it stays in inventory) and grant one Crude starter weapon of the chosen path's default type: Wand for Arcanist, Arming Sword for Vanguard. The player is never left unarmed, and the crafted bow is still theirs for when Sharpshot comes back. Without this the player's first act after the payoff beat is finding out their gear stopped working.

## 13. The starter zone name

v1.0's section 8 named the opening zone "The Hollow Verge," which was invented copy matching nothing in the build. The as-built starter zone is **Grimwood Fringe** (`zone_1a`), and Aldric's Warren, which this spec keeps, sits inside Grimwood.

**Decision: keep Grimwood Fringe.** Section 8's copy uses it throughout. No rename.
