-- Project Grimoire, activate a guild buff from the Guild Buffs shop (Migration 077)
--
-- The shop's "Activate" previously POSTed to guild_buff_activations, a table with no processor behind it, so no
-- Gold Marks were spent and no buff was activated (guild-buffs-not-wired). This RPC does it atomically:
-- officer-gated, deducts guilds.bank_gold (Gold Marks) by the buff cost, and inserts a guild_active_buffs row
-- with the buff's duration. SECURITY DEFINER to write guilds/guild_active_buffs past RLS; the officer check is
-- the gate. Re-activating a buff that is still live REFRESHES it (replaces the row) rather than stacking.
--
-- NOT YET APPLIED. Applying this is inert until the Guild Buffs shop is re-enabled (GuildBankUI.BuffShopEnabled)
-- and the shop's buy button is pointed at this RPC; both are held pending a live-guild test. The client effect
-- layer (GuildBuffManager) is already live and reads guild_active_buffs, so a row written here takes effect at
-- once for the five shop buffs.
create or replace function activate_guild_buff(p_guild_id uuid, p_buff_name text, p_cost_gm bigint, p_hours int)
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid       uuid := auth.uid();
    v_bank_gold bigint;
    v_expires   timestamptz;
begin
    if p_buff_name is null or p_buff_name = '' then raise exception 'buff_required'; end if;
    if p_cost_gm is null or p_cost_gm < 0      then raise exception 'bad_cost';     end if;
    if p_hours is null or p_hours <= 0         then raise exception 'bad_hours';    end if;

    -- Caller must be an officer / guild master of the named guild.
    if not exists (
        select 1 from guild_members
         where guild_id = p_guild_id and player_id = v_uid and role in ('officer','guild_master')
    ) then raise exception 'not_officer'; end if;

    -- Lock the treasury row and check the balance.
    select bank_gold into v_bank_gold from guilds where id = p_guild_id for update;
    if v_bank_gold is null      then raise exception 'no_guild';          end if;
    if v_bank_gold < p_cost_gm  then raise exception 'insufficient_gold'; end if;

    v_expires := now() + make_interval(hours => p_hours);

    update guilds set bank_gold = bank_gold - p_cost_gm where id = p_guild_id
      returning bank_gold into v_bank_gold;

    -- Refresh (do not stack) a buff of the same name.
    delete from guild_active_buffs where guild_id = p_guild_id and buff_name = p_buff_name;
    insert into guild_active_buffs(guild_id, buff_name, cost_gm, activated_by, expires_at)
    values (p_guild_id, p_buff_name, p_cost_gm, v_uid, v_expires);

    return json_build_object(
        'success',    true,
        'buff_name',  p_buff_name,
        'expires_at', v_expires,
        'bank_gold',  v_bank_gold);
end;
$$;

revoke all on function activate_guild_buff(uuid, text, bigint, int) from public;
grant execute on function activate_guild_buff(uuid, text, bigint, int) to authenticated;
