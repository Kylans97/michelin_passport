-- Every visit earns a Passport stamp again, with a setting for restaurants
-- only.
--
-- Written 2026-12-19. Product owner, 2026-12-19: "Ik wil de stempels weer
-- voor alles geven maar dat je in je instellingen dit kan aanpassen naar
-- alleen restaurants", then "every visit gets a stamp, doesn't matter if
-- it's a hotel, vineyard, train, ship, restaurant".
--
-- Replaces the rule of 20261101930000 (a restaurant visit stamped only with
-- a MICHELIN star or a World's 50 Best listing at the visit). Now:
--   * by default every restaurant visit and every hotel stay earns a stamp,
--     as do events, wine estates and journeys (those are decided in the
--     app and on the website, which read the setting below);
--   * a member who switches on "Restaurants only" keeps stamps for
--     restaurant visits only: hotel stays, events, estates and journeys
--     stay in the Passport's lists but get no stamp.
-- The setting is the owner's: friends see the member's Passport with the
-- member's own setting, so the stamp count on a profile matches.
--
-- Shipped builds (1.17.0 and older) select earns_stamp only for restaurant
-- visits and stamp every other kind themselves, so once this is applied
-- they stamp every visit again; they do not know the setting, which only
-- the next build and the website honour.

begin;

-- ============================================================
-- 1. The setting
-- ============================================================
alter table public.profiles
  add column passport_restaurants_only boolean not null default false;

comment on column public.profiles.passport_restaurants_only is
  'Passport stamps for restaurant visits only. False (default): every '
  'visit, stay, event, wine estate and journey earns a stamp. True: only '
  'restaurant visits do. 20261102490000.';

-- ============================================================
-- 2. Reading it for yourself or a friend
-- ============================================================
-- profiles_read is owner only, so a friend's booklet needs this to follow
-- the friend's setting. Anyone else gets false: the setting of a member
-- who is not your friend is never told.
create function public.passport_restaurants_only(p_owner uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select p.passport_restaurants_only
       from public.profiles p
      where p.id = p_owner
        and (p_owner = auth.uid() or public.is_friend(p_owner))),
    false
  );
$$;

comment on function public.passport_restaurants_only(uuid) is
  'The member''s "Restaurants only" Passport setting, for the member '
  'themself or an accepted friend; false for anyone else. 20261102490000.';

revoke execute on function public.passport_restaurants_only(uuid) from public, anon;
grant execute on function public.passport_restaurants_only(uuid) to authenticated;

-- ============================================================
-- 3. The stamp rule
-- ============================================================
-- Same signature, so create or replace keeps its grants (authenticated
-- only, anon revoked in 20261101930000). Still not SECURITY DEFINER.
create or replace function public.earns_stamp(v public.visits)
returns boolean
language sql
stable
set search_path = public
as $$
  select v.entity_type = 'restaurant'
      or not public.passport_restaurants_only(v.user_id);
$$;

comment on function public.earns_stamp(public.visits) is
  'True when this visit earns a Passport stamp: every restaurant visit, and '
  'every hotel stay unless its member chose "Restaurants only". '
  '20261102490000 (was: stars or World''s 50 Best, 20261101930000).';

revoke execute on function public.earns_stamp(public.visits) from public, anon;

commit;
