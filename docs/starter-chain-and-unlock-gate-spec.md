---
title: Starter Quest Chain and Unlock Gate
project: Project Grimoire
folder: games/project-grimoire
version: 1.0
date: 2026-12-19
supersedes: none
amends: docs/onboarding-unlock-ladder.md (resolves its three open questions)
---

# Starter Quest Chain and Unlock Gate

## 0. What this spec decides

`onboarding-unlock-ladder.md` v1.0 locked the narrative shape and flagged three open questions plus four net-new systems. This spec closes all of it: the unlock flag and gate, the `UnlockReward` quest-reward type, the sequential starter chain with full copy, and the talent reveal order. It is self-contained; a fresh Claude Code session can build from this document alone.

Three answers up front, because they change the data shape:

1. **The four un-themed NPCs** get archetypes in section 7.
2. **Talent reveal order** is fixed in section 6, and it follows one hard rule: no crafting talent is revealed before the talent that feeds it.
3. **The mentor portrait is per-dialogue-beat, not persistent.** Garrick's portrait appears only in dialogue panels (quest offer, quest hand-in). The hub carries a text-only objective strip instead. Reason: a persistent portrait is a second permanent HUD element competing with the chat dock and the combat strip, and it reads as a tutorial overlay the player cannot dismiss. The strip retires permanently when the chain completes, so there is no lingering onboarding furniture.

### 0.1 The Almanac contradiction, resolved

The ladder's golden rule is "a system is not in the UI until its bounty reveals it," but Phase 5 hands the player to the Almanac, which already ships showing every ladder. Those two facts collide: the Almanac would reveal the whole trellis before any bounty does.

Resolution: the Almanac's `UnlockLadderSection` is itself gated behind `feature_almanac`, granted at Phase 4 (First Hunt complete). Within the Almanac, each ladder row renders only when its own unlock key is granted. The Almanac is therefore a record of what the player has opened, not a catalogue of what exists. This keeps the golden rule intact and makes the Almanac a reward rather than a spoiler.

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
   where user_id = auth.uid()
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
 where p.combat_level > 1
    or exists (select 1 from public.player_talents t where t.player_id = p.id);

-- Guild was never gated, so anyone in a guild keeps access regardless.
update public.players p
   set unlocks = case
         when p.unlocks @> array['feature_guild'] then p.unlocks
         else p.unlocks || 'feature_guild'
       end
 where exists (
   select 1 from public.guild_members gm where gm.player_id = p.id
 );
```

The second statement is separate and unconditional on purpose: there is no skill or level gate before guild unlock in the shipped build, so a level-1 account can legitimately already be in a guild. Taking that away would be a live regression.

Accounts with `combat_level = 1` and no talent rows are treated as fresh and enter the chain.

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

Empty default so existing assets keep working untouched. Only Felling and Timber Shaping stay empty, since the ladder locks universal early crafting; every other talent asset gets its key set per section 6.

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

A single quest may grant several unlocks (Phase 5 grants `feature_grimoire_choice` plus a zone). Model that as multiple reward entries, not a comma-joined key.

---

## 5. The chain

### 5.1 Cadence

`player_quests.cadence` already reserves `'bounty'`. Add `'story'`:

```sql
alter table public.player_quests
  drop constraint if exists player_quests_cadence_check;
alter table public.player_quests
  add constraint player_quests_cadence_check
  check (cadence in ('daily','weekly','bounty','story'));

alter table public.player_quests
  add column if not exists chain_id   text,
  add column if not exists chain_step integer;
```

Story quests are sequential, never expire, never roll over, and do not count against the daily or weekly quest caps. `chain_id` is `'starter'` for this chain; `chain_step` is 1-6.

### 5.2 Sequencing

Exactly one story quest is active at a time. On hand-in of step N, the server grants its unlocks and inserts step N+1 in the same transaction. The client never selects the next step. Step 6's hand-in inserts nothing and writes `feature_almanac` plus the chain-complete flag, which retires the objective strip.

If a player's `players.unlocks` is empty and no `starter` row exists, the session-load path inserts step 1. That is the only entry point.

### 5.3 The objective strip

A single text line docked under the hub header: the active step's objective, with its count when the step has one. No portrait, no icon, no dismiss control. It is populated from the active story quest and is not instantiated when `chain_id='starter'` has completed. Garrick's portrait appears only in the quest offer and hand-in dialogue panels.

---

## 6. Talent reveal order

Hard rule: no crafting talent is revealed before the talent that feeds it. A player who opens Tanning with no hide source sees a bench that cannot run, which reads as a bug.

### 6.1 Chain-granted (Phases 1-5)

| Step | Grants | Feeder already open |
|---|---|---|
| 1 | `talent_foraging` | none needed |
| 2 | `talent_cookery` | Foraging |
| 3 | `talent_felling`, `talent_timber_shaping` | none needed |
| 4 | `feature_combat`, `feature_almanac`, `feature_chat` | gear from step 3 |
| 5 | `feature_dungeons` | combat from step 4 |
| 6 | `feature_grimoire_choice`, `talent_assembly`, `feature_quest_board` | combat, dungeon clear |

Assembly lands at step 6 because quality upgrades only matter once the player owns gear worth upgrading and has a material stream to spend.

### 6.2 Tier 1 band (post-funnel, bounty-revealed)

Order, each gated behind the one before it:

1. **Trapping** (hide source)
2. **Tanning** (consumes hide)
3. **Dredging** (fibre and silt source)
4. **Tailoring** (consumes Spun Thread)
5. **Gleaning** (botanical and rare-material source)
6. **Exchange** (`feature_exchange`, needs surplus to list)
7. **Quest Board** already open from step 6; **Merchant** (`feature_merchant`) lands here, after Exchange, so the player meets player-to-player pricing before the fixed-rate buyer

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

### Step 1, "Something to eat"

**Offer.** "You came in on the cart with nothing, which is the usual way. There is no stores ration for people who are not yet earning. Go past the gate and pull whatever is growing. Bring me six of it."

**Objective strip.** Forage 6 raw ingredients.

**Hand-in.** "That will do. You know how to look at the ground, at least, which puts you ahead of half the people who come through here."

**Grants.** `talent_foraging` (granted at offer, so the bench exists to use), `talent_cookery` on hand-in.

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

**Reveal line.** "The Hollow Verge is close and it is thin. Go and find out what you can hold. The Almanac in the refuge tracks what you have opened; it fills in as you earn it. There is a channel open to the others out there, too. Use it or do not."

### Step 4, "First hunt"

**Offer.** "Go to the Verge and clear twelve of whatever finds you. You do not need to stand there and watch. Set yourself to it, eat when you drop, and come back when it is done."

**Objective strip.** Defeat 12 enemies in the Hollow Verge.

**Hand-in.** "Twelve, and you walked back. That is more than the last three who tried."

**Grants.** `feature_dungeons`.

**Reveal line.** "There is a door in the Verge that is not open ground. Aldric's Warren. It is worse inside than out, and it is where you find out whether you are actually doing this."

### Step 5, "The first door"

**Offer.** "Aldric's Warren. Go in, go down, and put an end to whatever is holding the bottom of it. Take food. Take more than you think."

**Objective strip.** Clear Aldric's Warren.

**Hand-in.** "You handled yourself out there. But I feel like you might be gifted in other ways."

**Grants.** `feature_grimoire_choice`, Saltmarsh zone access, `talent_assembly`, `feature_quest_board`.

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

- [ ] A fresh account lands in the refuge with exactly two talents visible (Felling, Timber Shaping are hidden until step 2's hand-in; Foraging appears on step 1's offer) and no nav buttons for Combat, Dungeons, Almanac, Bestiary, Quest Board, Exchange, Merchant, Guild, Expeditions, Ascension, or Chat.
- [ ] Each story step grants its keys on the correct trigger (offer vs hand-in per section 8) and the next step is inserted server-side in the same transaction.
- [ ] `grant_unlock` called twice with the same key produces one array entry.
- [ ] A locked talent is absent from the talent list hierarchy, not present-and-disabled. Verify by inspecting the instantiated children, not the screenshot.
- [ ] The Almanac's `UnlockLadderSection` renders only rows whose unlock key is granted, and the Almanac nav button does not exist before step 3's hand-in.
- [ ] An account with `combat_level > 1` loads post-migration with every system present and no story quest inserted.
- [ ] An account at `combat_level = 1` with a `guild_members` row keeps guild access and still enters the chain at step 1.
- [ ] Granting a key while the relevant screen is open rebuilds that screen's list without a reload.
- [ ] No talent in the Tier 1 or Tier 2 reveal order is granted before its feeder.
- [ ] Garrick's portrait appears in quest offer and hand-in panels only; the hub shows a text objective strip and nothing else, and the strip is gone after step 6.
- [ ] Every string in section 8 ships verbatim, free of em dashes, en dashes, and emoji.

---

## 10. The thing most likely to be skipped

The backfill's second statement. It is easy to read the first `update` as covering everyone and drop the guild clause as redundant. It is not redundant: guild unlock was never gated, so there are live level-1 accounts sitting in guilds that the `combat_level > 1` predicate does not catch. Shipping without it silently removes a guild from those players, and the symptom (a guild that stopped existing) will not point back at an onboarding migration.
