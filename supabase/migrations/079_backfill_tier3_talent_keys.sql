-- Project Grimoire — Backfill the two net-new Tier-3 talent keys (Migration 079)
-- Spec: docs/talent-reveal-bounty-ladder.md, section 5.
--
-- talent_artificing and talent_inscription did not exist when 073/074 were authored,
-- so any account whose unlocks were already populated (by the 074 backfill, by the
-- client-side mirror persisting, or by story-chain / bounty grants) is missing them.
-- Without this, an established player opens the Talents page and finds Artificing and
-- Inscription suddenly greyed and LOCKED, two crafts they have used for months.
--
-- Idempotent: distinct unnest means re-running grants nothing new. Granting to every
-- onboarding_complete account is safe because both talents are legal by the end of the
-- reveal ladder; an account past onboarding is entitled to them.
--
-- HOLD WITH 074: do not apply until the reveal-bounty grant path is live and Dustin
-- gives the go. Applying 074 (now also lists these two keys) makes this migration a
-- no-op, which is fine; keep both so either order is correct.

update public.players p
   set unlocks = (
     select array(select distinct unnest(
       coalesce(p.unlocks, array[]::text[])
       || array['talent_artificing','talent_inscription']::text[]
     ))
   )
 where p.onboarding_complete = true;
