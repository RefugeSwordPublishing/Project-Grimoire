-- Project Grimoire, Merchant's Window guild buff: 0% Guild Exchange tax (Migration 078)
--
-- The Merchant's Window guild buff ("Guild Exchange tax 0%") had no server effect; the Exchange fee paths
-- charged the guild's tax_rate regardless. This zeroes the GUILD tax on Exchange sales while the buff is live.
-- Only the Exchange fee paths are touched: purchase_store_listing (store listings, migration 026) and
-- _exchange_sale_fee (auction buyouts, migration 022). Buy orders are already 0% (CLAUDE.md) and the Guild
-- Merchant is a different marketplace, so neither is affected. Solo sellers (no guild) keep the 3% system tax.
--
-- Both functions are reproduced verbatim from their latest definitions (026 / 022, confirmed current) with a
-- single injected line each; create-or-replace is reversible by re-applying those migrations' bodies.

-- Is a guild's Merchant's Window buff currently active? (buff_name is the shop display name.)
create or replace function _guild_has_tax_free_buff(p_guild_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
    select exists (
        select 1 from guild_active_buffs
         where guild_id = p_guild_id and buff_name = 'Merchant''s Window' and expires_at > now()
    );
$$;

create or replace function purchase_store_listing(p_listing_id uuid, p_quantity bigint)
returns json language plpgsql security definer set search_path = public as $$
declare
    v_listing exchange_store_listings%rowtype; v_buyer uuid := auth.uid();
    v_total_sm bigint; v_total_gm bigint; v_fee_sm bigint := 0; v_fee_gm bigint := 0;
    v_guild_id uuid; v_rate float; v_bsilver bigint; v_bgold bigint;
begin
    if p_quantity is null or p_quantity <= 0 then raise exception 'bad_quantity'; end if;
    select * into v_listing from exchange_store_listings where id = p_listing_id for update;
    if not found then raise exception 'listing_not_found'; end if;
    if v_listing.cancelled_at is not null then raise exception 'listing_inactive'; end if;
    if v_listing.expires_at is not null and v_listing.expires_at < now() then raise exception 'listing_expired'; end if;
    if v_listing.seller_id = v_buyer then raise exception 'cannot_buy_own'; end if;
    if v_listing.quantity < p_quantity then raise exception 'insufficient_quantity'; end if;

    v_total_sm := v_listing.price_per_unit * p_quantity;
    v_total_gm := v_listing.price_gm       * p_quantity;

    select guild_id into v_guild_id from guild_members where player_id = v_listing.seller_id limit 1;
    if v_guild_id is not null then
        select tax_rate into v_rate from guilds where id = v_guild_id;
        if _guild_has_tax_free_buff(v_guild_id) then v_rate := 0; end if;   -- Merchant's Window guild buff
        v_fee_sm := floor(v_total_sm * coalesce(v_rate,0) / 100.0);
        v_fee_gm := floor(v_total_gm * coalesce(v_rate,0) / 100.0);
    else
        v_fee_sm := floor(v_total_sm * 3.0 / 100.0);
        v_fee_gm := floor(v_total_gm * 3.0 / 100.0);
    end if;

    select silver_marks, gold_marks into v_bsilver, v_bgold from player_currency where player_id = v_buyer for update;
    if not found then raise exception 'buyer_no_wallet'; end if;
    if v_bsilver < v_total_sm or v_bgold < v_total_gm then raise exception 'insufficient_funds'; end if;

    update player_currency set silver_marks = silver_marks - v_total_sm, gold_marks = gold_marks - v_total_gm,
                               updated_at = now() where player_id = v_buyer;

    -- Seller proceeds accrue to pending (collected at the Exchange), not straight to the wallet.
    perform _add_pending(v_listing.seller_id, 'exchange', v_total_sm - v_fee_sm, v_total_gm - v_fee_gm);
    if v_guild_id is not null and (v_fee_sm > 0 or v_fee_gm > 0) then
        update guilds set bank_silver = bank_silver + v_fee_sm, bank_gold = bank_gold + v_fee_gm where id = v_guild_id;
    end if;

    if v_listing.quantity - p_quantity <= 0 then delete from exchange_store_listings where id = p_listing_id;
    else update exchange_store_listings set quantity = quantity - p_quantity where id = p_listing_id; end if;

    insert into exchange_sale_history (item_id, price, quantity) values (v_listing.item_id, v_listing.price_per_unit, p_quantity);
    return json_build_object('item_id', v_listing.item_id, 'quantity', p_quantity, 'quality', v_listing.quality,
        'buyer_silver', v_bsilver - v_total_sm, 'buyer_gold', v_bgold - v_total_gm);
end; $$;

create or replace function _exchange_sale_fee(p_seller uuid, p_total bigint)
returns bigint language plpgsql security definer set search_path = public as $$
declare v_guild uuid; v_rate float; v_fee bigint;
begin
    select guild_id into v_guild from guild_members where player_id = p_seller limit 1;
    if v_guild is not null then
        select tax_rate into v_rate from guilds where id = v_guild;
        if _guild_has_tax_free_buff(v_guild) then v_rate := 0; end if;   -- Merchant's Window guild buff
        v_fee := floor(p_total * coalesce(v_rate, 0) / 100.0);
        if v_fee > 0 then
            update guilds set bank_silver = bank_silver + v_fee where id = v_guild;
        end if;
    else
        v_fee := floor(p_total * 3.0 / 100.0);  -- solo system sink (credited nowhere)
    end if;
    return v_fee;
end; $$;
