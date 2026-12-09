-- The concierge for visitors who are not signed in (2026-12-09)
--
-- Written 2026-12-09 by Claude Code, asked by the product owner, who chose
-- "Publieke variant" for the website concierge
-- (docs/Architecture/CONCIERGE_WEBSITE_AVAILABILITY_PLAN.md, "The public
-- variant").
--
-- Three things, in one transaction:
--
-- 1. public._concierge_candidates: the concierge's filters (open, closures
--    on the day, service that day and moment, the largest table, mood,
--    cuisine, place, vegetarian and vegan), moved out of
--    get_concierge_suggestions word for word so the member's and the
--    visitor's concierge can never filter differently. The only edit is
--    parameter names for $n, and stars cast to integer, the type
--    coalesce(smallint, 0) already had. Not SECURITY DEFINER; it reads
--    only catalogue tables. Execute revoked from public, anon and
--    authenticated: only the two functions below call it, running as
--    their owner.
--
-- 2. public.get_concierge_suggestions: production's definition, read back
--    with pg_get_functiondef on 2026-12-09 (identical to 20261102430000),
--    with its candidate step replaced by a call to (1). Same parameters,
--    same output, same results; proven by comparing the old and new
--    candidate queries on production, read-only, and both functions on a
--    local replay (see docs/Plannnig/CHANGELOG.md).
--
-- 3. public.get_concierge_suggestions_public: the same questions without a
--    caller. No friends, no fit, no stored dietary preference, no "you
--    visited it recently". Ranks on guides 0.40, members 0.30, ready to go
--    0.20, fresh 0.10. Members' ratings come from visits shared with
--    friends, so they are used for ranking only and never returned: no
--    counts, no averages, no "members rate it" reason. Radius at most
--    100 km, a day within the coming year, at most 10 rows.
--    SECURITY DEFINER because members' totals read visits a visitor
--    cannot. Execute revoked from public and anon, then granted to anon
--    and authenticated on purpose.

begin;

create function public._concierge_candidates(
  p_mood             text,
  p_cuisine_families text[],
  p_city_id          uuid,
  p_country_code     text,
  p_lat              double precision,
  p_lng              double precision,
  p_radius_km        numeric,
  p_vegetarian       boolean,
  p_vegan            boolean,
  p_day              date,
  p_slot             text,
  p_party_size       integer,
  p_check_day        boolean)
returns table (
  id                  uuid,
  stars               integer,
  opened_on           date,
  opened_on_precision text,
  booking_url         text,
  cuisine_id          smallint,
  main_family         text)
language sql
stable
set search_path to ''
as $function$
  select r.id, coalesce(r.michelin_stars, 0)::integer as stars, r.opened_on, r.opened_on_precision,
         r.booking_url, r.cuisine_id,
         (select f.slug from public.cuisines c join public.cuisine_families f on f.id = c.family_id
           where c.id = r.cuisine_id) as main_family
    from public.restaurants r
   where coalesce(r.status, 'open') = 'open'
     and (r.starts_on is null or r.starts_on <= current_date)
     and not exists (select 1 from public.restaurant_closures cl
                      where cl.restaurant_id = r.id and p_day between cl.starts_on and cl.ends_on)
     -- The chosen day and moment: a restaurant whose own hours or
     -- arrival times are known and show no service then is left out;
     -- one without either stays, marked unknown (never guessed open).
     and (p_check_day is false
          or not (exists (select 1 from public.restaurant_opening_hours h where h.restaurant_id = r.id)
                  or exists (select 1 from public.restaurant_arrival_times a where a.restaurant_id = r.id))
          or exists (select 1 from public.restaurant_opening_hours h
                      where h.restaurant_id = r.id and h.weekday = extract(isodow from p_day)::smallint
                        and (p_slot is null
                             or (p_slot = 'lunch' and h.opens_at < time '15:00')
                             or (p_slot = 'dinner' and (h.opens_at >= time '15:00' or h.closes_at >= time '18:00' or h.closes_at < time '05:00'))))
          or exists (select 1 from public.restaurant_arrival_times a
                      where a.restaurant_id = r.id and a.weekday = extract(isodow from p_day)::smallint
                        and (p_slot is null or (p_slot = 'lunch' and a.slot = 1) or (p_slot = 'dinner' and a.slot = 2))))
     -- A party larger than the largest table the venue states.
     and (p_party_size is null or not exists (
           select 1 from public.venue_features vf
            where vf.venue_type = 'restaurant' and vf.venue_id = r.id and vf.feature = 'max_group'
              and vf.value ~ '^[0-9]{1,4}$' and vf.value::integer < p_party_size))
     and (p_mood is null or exists (select 1 from public.restaurant_moods m
                                 where m.restaurant_id = r.id and m.mood = p_mood))
     and (p_cuisine_families is null or cardinality(p_cuisine_families) = 0 or exists (
           select 1 from public.restaurant_cuisines rc
             join public.cuisines c on c.id = rc.cuisine_id
             join public.cuisine_families f on f.id = c.family_id
            where rc.restaurant_id = r.id and f.slug = any (p_cuisine_families)))
     and (p_city_id is null or r.city_id = p_city_id)
     and (p_country_code is null or r.country_code = p_country_code)
     and (p_lat is null or public.st_dwithin(
           r.location, public.st_setsrid(public.st_makepoint(p_lng, p_lat), 4326)::public.geography,
           (p_radius_km * 1000)::double precision))
     and (not p_vegetarian or exists (select 1 from public.venue_features vf
                             where vf.venue_type = 'restaurant' and vf.venue_id = r.id
                               and vf.feature in ('vegetarian_menu', 'fully_vegetarian', 'vegan_menu',
                                                  'fully_vegan', 'vegetarian_on_request')
                               and vf.value = 'yes')
                   or exists (select 1 from public.restaurant_cuisines rc join public.cuisines c on c.id = rc.cuisine_id
                               where rc.restaurant_id = r.id and c.name in ('Vegetarian', 'Vegan')))
     and (not p_vegan or exists (select 1 from public.venue_features vf
                             where vf.venue_type = 'restaurant' and vf.venue_id = r.id
                               and vf.feature in ('vegan_menu', 'fully_vegan') and vf.value = 'yes')
                   or exists (select 1 from public.restaurant_cuisines rc join public.cuisines c on c.id = rc.cuisine_id
                               where rc.restaurant_id = r.id and c.name = 'Vegan'))
$function$;

revoke execute on function public._concierge_candidates(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, date, text, integer, boolean) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_concierge_suggestions(p_mood text DEFAULT NULL::text, p_cuisine_families text[] DEFAULT NULL::text[], p_city_id uuid DEFAULT NULL::uuid, p_country_code text DEFAULT NULL::text, p_lat double precision DEFAULT NULL::double precision, p_lng double precision DEFAULT NULL::double precision, p_radius_km numeric DEFAULT 40, p_vegetarian boolean DEFAULT NULL::boolean, p_vegan boolean DEFAULT NULL::boolean, p_limit integer DEFAULT 5, p_date date DEFAULT NULL::date, p_slot text DEFAULT NULL::text, p_party_size integer DEFAULT NULL::integer)
 RETURNS TABLE(venue_type text, venue_id uuid, score numeric, reason_kind text, reason_ref text, reason_value numeric, reason_date date, open_state text, times_kind text, times_from time without time zone, times_until time without time zone, friend_count integer, friend_avg numeric, member_count integer, member_avg numeric)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_caller uuid := auth.uid();
  v_prior  numeric;
  v_diet   text;
  v_veg    boolean;
  v_vegan  boolean;
  v_day    date := coalesce(p_date, current_date);
begin
  if v_caller is null then
    raise exception 'not signed in';
  end if;
  if p_mood is not null and not exists (select 1 from public.concierge_moods where slug = p_mood) then
    raise exception 'unknown mood %', p_mood;
  end if;
  if p_lat is not null and p_lng is null or p_lat is null and p_lng is not null then
    raise exception 'a point needs both latitude and longitude';
  end if;
  if p_slot is not null and p_slot not in ('lunch', 'dinner') then
    raise exception 'a slot is lunch or dinner';
  end if;
  if p_party_size is not null and (p_party_size < 1 or p_party_size > 50) then
    raise exception 'a party is 1 to 50 people';
  end if;

  -- Dietary: an explicit answer wins; otherwise the member's own
  -- preference. Vegan implies a vegan route, vegetarian a vegetarian one.
  select d.diet into v_diet from public.member_dietary_preferences d where d.user_id = v_caller;
  v_vegan := coalesce(p_vegan, v_diet = 'vegan', false);
  v_veg   := coalesce(p_vegetarian, v_diet = 'vegetarian', false) and not v_vegan;

  -- The overall rating of visits shared with friends, the value a place
  -- with few visits is pulled towards. Private visits are never read.
  select coalesce(avg(v.rating), 8.0) into v_prior
    from public.visits v
   where v.entity_type = 'restaurant' and v.visibility = 'friends' and v.rating is not null;

  return query execute $q$
  with cand as (
    -- The filters, shared with get_concierge_suggestions_public
    -- (20261102460000): moved, not changed.
    select * from public._concierge_candidates($1, $2, $3, $4, $5, $6, $7, $8, $9, $13, $14, $15, $16)
  ),
  me as (
    select coalesce(p.cuisine_families, '{}') as families,
           coalesce(p.interests, '{}') as interests,
           (select percentile_disc(0.5) within group (order by
                     case when coalesce(r2.michelin_stars, 0) >= 2 then 2
                          when coalesce(r2.michelin_stars, 0) = 1 then 1 else 0 end)
              from public.visits v join public.restaurants r2 on r2.id = v.entity_id
             where v.user_id = $11 and v.entity_type = 'restaurant') as usual_tier,
           array(select distinct f.slug
                   from public.visits v join public.restaurants r2 on r2.id = v.entity_id
                   join public.cuisines c on c.id = r2.cuisine_id
                   join public.cuisine_families f on f.id = c.family_id
                  where v.user_id = $11 and v.entity_type = 'restaurant' and v.rating >= 8.5) as loved_families,
           array(select distinct r2.cuisine_id
                   from public.visits v join public.restaurants r2 on r2.id = v.entity_id
                  where v.user_id = $11 and v.entity_type = 'restaurant' and v.rating >= 8.5
                    and r2.cuisine_id is not null) as loved_cuisines
      from public.profiles p where p.id = $11
  ),
  sig as (
    select c.*,
      -- Friends: what they already show to friends.
      (select vr.user_id from public.venue_recommendations vr
        where vr.entity_type = 'restaurant' and vr.entity_id = c.id
          and vr.user_id <> $11 and public.is_friend(vr.user_id)
        order by vr.created_at desc limit 1) as rec_friend,
      (select count(distinct v.user_id) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id and v.visibility = 'friends'
          and v.rating >= 8.5 and v.user_id <> $11 and public.is_friend(v.user_id)) as friends_loved,
      (select v.user_id from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id and v.visibility = 'friends'
          and v.rating >= 8.5 and v.user_id <> $11 and public.is_friend(v.user_id)
        order by v.visited_on desc nulls last limit 1) as loved_friend,
      exists (select 1 from public.wishlist w
               where w.entity_type = 'restaurant' and w.entity_id = c.id
                 and w.user_id <> $11 and public.is_friend(w.user_id)) as friend_saved,
      -- Members: never private visits; counts only from 3.
      (select count(*) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id
          and v.visibility = 'friends' and v.rating is not null and v.user_id <> $11) as m_n,
      (select avg(v.rating) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id
          and v.visibility = 'friends' and v.rating is not null and v.user_id <> $11) as m_avg,
      (select count(*) from public.venue_recommendations vr
        where vr.entity_type = 'restaurant' and vr.entity_id = c.id and vr.user_id <> $11) as m_recs,
      (select count(*) from public.wishlist w
        where w.entity_type = 'restaurant' and w.entity_id = c.id and w.user_id <> $11) as m_saved,
      -- Guides and editors.
      exists (select 1 from public.editorial_selections s
               where s.restaurant_id = c.id and s.removed_on is null) as in_selection,
      exists (select 1 from public.worlds_50_best w
               where w.restaurant_id = c.id and w.list_type in ('top_50', 'extended_51_100')
                 and w.year = (select max(w2.year) from public.worlds_50_best w2 where w2.list_type = 'top_50')) as on_50_best,
      exists (select 1 from public.gault_millau_awards g where g.restaurant_id = c.id) as gault_millau,
      exists (select 1 from public.editor_notes n
               where n.venue_type = 'restaurant' and n.venue_id = c.id and n.published_at is not null) as editor_note,
      -- Ready to go.
      (exists (select 1 from public.restaurant_opening_hours h where h.restaurant_id = c.id)
        or exists (select 1 from public.restaurant_arrival_times a where a.restaurant_id = c.id)) as has_hours,
      exists (select 1 from public.restaurant_price_bands pb where pb.restaurant_id = c.id) as has_band,
      -- For the member's interests.
      exists (select 1 from public.venue_features vf where vf.venue_type = 'restaurant' and vf.venue_id = c.id
               and vf.feature in ('sommelier', 'natural_wine_focus') and vf.value = 'yes') as wine_led,
      exists (select 1 from public.venue_features vf where vf.venue_type = 'restaurant' and vf.venue_id = c.id
               and vf.feature = 'natural_wine_focus' and vf.value = 'yes') as natural_wine,
      exists (select 1 from public.venue_features vf where vf.venue_type = 'restaurant' and vf.venue_id = c.id
               and vf.feature = 'cocktail_bar' and vf.value = 'yes') as cocktails,
      exists (select 1 from public.venue_features vf where vf.venue_type = 'restaurant' and vf.venue_id = c.id
               and vf.feature = 'private_room' and vf.value = 'yes') as private_room,
      exists (select 1 from public.venue_features vf where vf.venue_type = 'restaurant' and vf.venue_id = c.id
               and vf.feature = 'chefs_table' and vf.value = 'yes') as chefs_table,
      exists (select 1 from public.restaurant_prices p where p.restaurant_id = c.id and p.kind = 'pairing') as pairing,
      -- A place the member rated 8.5 or more with the same cuisine, for the
      -- reason line ("Like X, which you loved").
      (select v.entity_id from public.visits v join public.restaurants r2 on r2.id = v.entity_id
        where v.user_id = $11 and v.entity_type = 'restaurant' and v.rating >= 8.5
          and r2.cuisine_id = c.cuisine_id and r2.id <> c.id
        order by v.rating desc, v.visited_on desc nulls last limit 1) as like_loved,
      -- The caller's own recent visit.
      exists (select 1 from public.visits v
               where v.user_id = $11 and v.entity_type = 'restaurant' and v.entity_id = c.id
                 and v.visited_on >= current_date - interval '12 months') as visited_recently,
      -- Friends' and members' ratings, shown apart. Friends: what they
      -- already share with friends. Members: only with three or more
      -- ratings from people who are not the caller's friends.
      (select count(distinct v.user_id) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id and v.visibility = 'friends'
          and v.rating is not null and v.user_id <> $11 and public.is_friend(v.user_id)) as f_n,
      (select avg(v.rating) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id and v.visibility = 'friends'
          and v.rating is not null and v.user_id <> $11 and public.is_friend(v.user_id)) as f_avg,
      (select count(*) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id and v.visibility = 'friends'
          and v.rating is not null and v.user_id <> $11 and not public.is_friend(v.user_id)) as nf_n,
      (select v.visited_on from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id and v.visibility = 'friends'
          and v.rating >= 8.5 and v.user_id <> $11 and public.is_friend(v.user_id)
        order by v.visited_on desc nulls last limit 1) as loved_on,
      -- The day's service, from the venue's own hours, else its arrival times.
      (select min(h.opens_at) from public.restaurant_opening_hours h
        where h.restaurant_id = c.id and h.weekday = extract(isodow from $13)::smallint
          and ($14 is null
               or ($14 = 'lunch' and h.opens_at < time '15:00')
               or ($14 = 'dinner' and (h.opens_at >= time '15:00' or h.closes_at >= time '18:00' or h.closes_at < time '05:00')))) as h_from,
      (select h.closes_at from public.restaurant_opening_hours h
        where h.restaurant_id = c.id and h.weekday = extract(isodow from $13)::smallint
          and ($14 is null
               or ($14 = 'lunch' and h.opens_at < time '15:00')
               or ($14 = 'dinner' and (h.opens_at >= time '15:00' or h.closes_at >= time '18:00' or h.closes_at < time '05:00')))
        order by h.slot desc limit 1) as h_until,
      (select a.wording || '|' || a.first_time::text || '|' || coalesce(a.last_time::text, '')
         from public.restaurant_arrival_times a
        where a.restaurant_id = c.id and a.weekday = extract(isodow from $13)::smallint
          and ($14 is null or ($14 = 'lunch' and a.slot = 1) or ($14 = 'dinner' and a.slot = 2))
        order by a.slot desc limit 1) as arrival_row,
      exists (select 1 from public.restaurant_opening_hours h where h.restaurant_id = c.id)
        or exists (select 1 from public.restaurant_arrival_times a where a.restaurant_id = c.id) as times_known
    from cand c
  ),
  scored as (
    select s.*,
      least(1.0, (case when s.rec_friend is not null then 1.0 else 0 end)
               + least(s.friends_loved, 2) * 0.35
               + (case when s.friend_saved then 0.3 else 0 end)) as friends_part,
      (s.m_n * coalesce(s.m_avg, 0) + 5 * $10) / (s.m_n + 5) as m_shrunk,
      (case when s.stars >= 2 then 2 when s.stars = 1 then 1 else 0 end) as tier
    from sig s
  ),
  ranked as (
    select sc.*,
      ( 0.30 * sc.friends_part
      + 0.20 * least(1.0,
                 0.7 * greatest(0, least(1, (sc.m_shrunk - 7.0) / 3.0))
               + (case when sc.m_recs >= 3 then 0.15 else 0 end)
               + (case when sc.m_saved >= 3 then 0.15 else 0 end))
      -- Fit: where the member already dined (their usual level, one step
      -- up with the fine dining interest; the cuisines of places they
      -- loved), their cuisine families, and their interests.
      + 0.20 * (0.4 * (case when me.usual_tier is null then 0.6
                            when abs(least(2, me.usual_tier + (case when 'fine_dining' = any (me.interests) then 1 else 0 end)) - sc.tier) = 0 then 1.0
                            when abs(least(2, me.usual_tier + (case when 'fine_dining' = any (me.interests) then 1 else 0 end)) - sc.tier) = 1 then 0.6
                            else 0.25 end)
              + 0.4 * (case when sc.cuisine_id = any (me.loved_cuisines) then 1.0
                            when sc.main_family = any (me.loved_families) then 0.8
                            when sc.main_family = any (me.families) then 0.7 else 0.3 end)
              + 0.2 * least(1.0, 0.5 * (
                    (case when me.interests && array['wine', 'wine_fanatic'] and (sc.wine_led or sc.pairing) then 1 else 0 end)
                  + (case when 'natural_wine' = any (me.interests) and sc.natural_wine then 1 else 0 end)
                  + (case when 'cocktails' = any (me.interests) and sc.cocktails then 1 else 0 end)
                  + (case when 'private_dining' = any (me.interests) and sc.private_room then 1 else 0 end)
                  + (case when 'chefs' = any (me.interests) and sc.chefs_table then 1 else 0 end)
                  + (case when me.interests && array['farm_to_table', 'organic_food'] and sc.main_family = 'seasonal-farm' then 1 else 0 end)
                  + (case when 'fine_dining' = any (me.interests) and sc.stars >= 1 then 1 else 0 end))))
      + 0.15 * least(1.0, (sc.stars * 2
                         + (case when sc.on_50_best then 2 else 0 end)
                         + (case when sc.in_selection then 1.5 else 0 end)
                         + (case when sc.gault_millau then 1 else 0 end)
                         + (case when sc.editor_note then 0.5 else 0 end)) / 6.0)
      + 0.10 * ((case when sc.has_hours then 1 else 0 end)
              + (case when sc.has_band then 1 else 0 end)
              + (case when sc.booking_url is not null then 1 else 0 end)) / 3.0
      + 0.05 * (case when sc.opened_on >= current_date - interval '12 months'
                      and sc.opened_on_precision in ('day', 'month') then 1 else 0 end)
      ) * (case when sc.visited_recently then 0.33 else 1 end) as total
    from scored sc
    left join me on true
  ),
  varied as (
    select rk.*,
           row_number() over (partition by coalesce(rk.main_family, rk.id::text) order by rk.total desc, rk.id) as in_family
      from ranked rk
  )
  select 'restaurant'::text,
         v.id,
         round(v.total::numeric, 4),
         case when v.rec_friend is not null then 'friend_recommended'
              when v.friends_loved > 0 then 'friends_loved'
              when v.m_n >= 3 and v.m_avg >= 8.5 then 'members_rate'
              when v.like_loved is not null then 'like_loved'
              when $1 is not null then 'mood'
              when v.stars >= 1 then 'stars'
              when v.on_50_best then 'worlds_50_best'
              when v.in_selection then 'selection'
              when v.opened_on >= current_date - interval '12 months'
                   and v.opened_on_precision in ('day', 'month') then 'opened'
         end,
         case when v.rec_friend is not null then v.rec_friend::text
              when v.friends_loved > 0 then v.loved_friend::text
              when v.m_n >= 3 and v.m_avg >= 8.5 then null
              when v.like_loved is not null then v.like_loved::text
              when $1 is not null then $1
              when v.stars >= 1 then null
              when v.on_50_best then null
              when v.in_selection then null
              when v.opened_on >= current_date - interval '12 months'
                   and v.opened_on_precision in ('day', 'month') then v.opened_on::text
         end,
         case when v.rec_friend is not null then null
              when v.friends_loved > 0 then v.friends_loved::numeric
              when v.m_n >= 3 and v.m_avg >= 8.5 then round(v.m_avg::numeric, 1)
              when v.like_loved is not null then null
              when $1 is not null then null
              when v.stars >= 1 then v.stars::numeric
         end,
         case when v.rec_friend is null and v.friends_loved > 0 then v.loved_on end,
         case when not $16 then null
              when v.h_from is not null or v.arrival_row is not null then 'open'
              when v.times_known then 'open'
              else 'unknown' end,
         case when v.h_from is not null then 'hours'
              when v.arrival_row is not null then split_part(v.arrival_row, '|', 1) end,
         coalesce(v.h_from, nullif(split_part(v.arrival_row, '|', 2), '')::time),
         case when v.h_from is not null then v.h_until
              else nullif(split_part(v.arrival_row, '|', 3), '')::time end,
         v.f_n::integer,
         case when v.f_n > 0 then round(v.f_avg::numeric, 1) end,
         case when v.nf_n >= 3 then v.m_n::integer end,
         case when v.nf_n >= 3 then round(v.m_avg::numeric, 1) end
    from varied v
   where v.in_family <= 2
   order by v.total desc, v.id
   limit greatest(1, least($12, 10))
  $q$
  using p_mood, p_cuisine_families, p_city_id, p_country_code, p_lat, p_lng,
        p_radius_km, v_veg, v_vegan,
        v_prior, v_caller, coalesce(p_limit, 5),
        v_day, p_slot, p_party_size, p_date is not null;
end;
$function$;

revoke execute on function public.get_concierge_suggestions(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer, date, text, integer) from public, anon;
grant execute on function public.get_concierge_suggestions(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer, date, text, integer) to authenticated;

create function public.get_concierge_suggestions_public(
  p_mood             text    default null,
  p_cuisine_families text[]  default null,
  p_city_id          uuid    default null,
  p_country_code     text    default null,
  p_lat              double precision default null,
  p_lng              double precision default null,
  p_radius_km        numeric default 40,
  p_vegetarian       boolean default false,
  p_vegan            boolean default false,
  p_limit            integer default 5,
  p_date             date    default null,
  p_slot             text    default null,
  p_party_size       integer default null)
returns table (
  venue_type   text,
  venue_id     uuid,
  reason_kind  text,
  reason_ref   text,
  reason_value numeric,
  open_state   text,
  times_kind   text,
  times_from   time without time zone,
  times_until  time without time zone)
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_prior numeric;
  v_vegan boolean := coalesce(p_vegan, false);
  v_veg   boolean := coalesce(p_vegetarian, false) and not coalesce(p_vegan, false);
  v_day   date    := coalesce(p_date, current_date);
begin
  if p_mood is not null and not exists (select 1 from public.concierge_moods where slug = p_mood) then
    raise exception 'unknown mood %', p_mood;
  end if;
  if p_lat is not null and p_lng is null or p_lat is null and p_lng is not null then
    raise exception 'a point needs both latitude and longitude';
  end if;
  if p_radius_km is not null and (p_radius_km <= 0 or p_radius_km > 100) then
    raise exception 'a radius is up to 100 km';
  end if;
  if p_slot is not null and p_slot not in ('lunch', 'dinner') then
    raise exception 'a slot is lunch or dinner';
  end if;
  if p_party_size is not null and (p_party_size < 1 or p_party_size > 50) then
    raise exception 'a party is 1 to 50 people';
  end if;
  if p_date is not null and (p_date < current_date - 1 or p_date > current_date + 366) then
    raise exception 'a day is within the coming year';
  end if;

  -- The overall rating of visits shared with friends, the value a place
  -- with few visits is pulled towards. Private visits are never read.
  select coalesce(avg(v.rating), 8.0) into v_prior
    from public.visits v
   where v.entity_type = 'restaurant' and v.visibility = 'friends' and v.rating is not null;

  return query execute $q$
  with cand as (
    select * from public._concierge_candidates($1, $2, $3, $4, $5, $6, $7, $8, $9, $11, $12, $13, $14)
  ),
  sig as (
    select c.*,
      -- Members: never private visits; used for ranking only, never
      -- returned (they are shared with friends, not with the world).
      (select count(*) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id
          and v.visibility = 'friends' and v.rating is not null) as m_n,
      (select avg(v.rating) from public.visits v
        where v.entity_type = 'restaurant' and v.entity_id = c.id
          and v.visibility = 'friends' and v.rating is not null) as m_avg,
      (select count(*) from public.venue_recommendations vr
        where vr.entity_type = 'restaurant' and vr.entity_id = c.id) as m_recs,
      (select count(*) from public.wishlist w
        where w.entity_type = 'restaurant' and w.entity_id = c.id) as m_saved,
      -- Guides and editors.
      exists (select 1 from public.editorial_selections s
               where s.restaurant_id = c.id and s.removed_on is null) as in_selection,
      exists (select 1 from public.worlds_50_best w
               where w.restaurant_id = c.id and w.list_type in ('top_50', 'extended_51_100')
                 and w.year = (select max(w2.year) from public.worlds_50_best w2 where w2.list_type = 'top_50')) as on_50_best,
      exists (select 1 from public.gault_millau_awards g where g.restaurant_id = c.id) as gault_millau,
      exists (select 1 from public.editor_notes n
               where n.venue_type = 'restaurant' and n.venue_id = c.id and n.published_at is not null) as editor_note,
      -- Ready to go.
      (exists (select 1 from public.restaurant_opening_hours h where h.restaurant_id = c.id)
        or exists (select 1 from public.restaurant_arrival_times a where a.restaurant_id = c.id)) as has_hours,
      exists (select 1 from public.restaurant_price_bands pb where pb.restaurant_id = c.id) as has_band,
      -- The day's service, from the venue's own hours, else its arrival times.
      (select min(h.opens_at) from public.restaurant_opening_hours h
        where h.restaurant_id = c.id and h.weekday = extract(isodow from $11)::smallint
          and ($12 is null
               or ($12 = 'lunch' and h.opens_at < time '15:00')
               or ($12 = 'dinner' and (h.opens_at >= time '15:00' or h.closes_at >= time '18:00' or h.closes_at < time '05:00')))) as h_from,
      (select h.closes_at from public.restaurant_opening_hours h
        where h.restaurant_id = c.id and h.weekday = extract(isodow from $11)::smallint
          and ($12 is null
               or ($12 = 'lunch' and h.opens_at < time '15:00')
               or ($12 = 'dinner' and (h.opens_at >= time '15:00' or h.closes_at >= time '18:00' or h.closes_at < time '05:00')))
        order by h.slot desc limit 1) as h_until,
      (select a.wording || '|' || a.first_time::text || '|' || coalesce(a.last_time::text, '')
         from public.restaurant_arrival_times a
        where a.restaurant_id = c.id and a.weekday = extract(isodow from $11)::smallint
          and ($12 is null or ($12 = 'lunch' and a.slot = 1) or ($12 = 'dinner' and a.slot = 2))
        order by a.slot desc limit 1) as arrival_row,
      exists (select 1 from public.restaurant_opening_hours h where h.restaurant_id = c.id)
        or exists (select 1 from public.restaurant_arrival_times a where a.restaurant_id = c.id) as times_known
    from cand c
  ),
  ranked as (
    select s.*,
      -- No friends and no fit for a visitor: guides 0.40, members 0.30,
      -- ready to go 0.20, fresh 0.10 (the full function's 0.15, 0.20,
      -- 0.10 and 0.05, with guides given more because members' ratings
      -- are still thin).
      ( 0.30 * least(1.0,
                 0.7 * greatest(0, least(1, ((s.m_n * coalesce(s.m_avg, 0) + 5 * $10) / (s.m_n + 5) - 7.0) / 3.0))
               + (case when s.m_recs >= 3 then 0.15 else 0 end)
               + (case when s.m_saved >= 3 then 0.15 else 0 end))
      + 0.40 * least(1.0, (s.stars * 2
                         + (case when s.on_50_best then 2 else 0 end)
                         + (case when s.in_selection then 1.5 else 0 end)
                         + (case when s.gault_millau then 1 else 0 end)
                         + (case when s.editor_note then 0.5 else 0 end)) / 6.0)
      + 0.20 * ((case when s.has_hours then 1 else 0 end)
              + (case when s.has_band then 1 else 0 end)
              + (case when s.booking_url is not null then 1 else 0 end)) / 3.0
      + 0.10 * (case when s.opened_on >= current_date - interval '12 months'
                      and s.opened_on_precision in ('day', 'month') then 1 else 0 end)
      ) as total
    from sig s
  ),
  varied as (
    select rk.*,
           row_number() over (partition by coalesce(rk.main_family, rk.id::text) order by rk.total desc, rk.id) as in_family
      from ranked rk
  )
  select 'restaurant'::text,
         v.id,
         case when $1 is not null then 'mood'
              when v.stars >= 1 then 'stars'
              when v.on_50_best then 'worlds_50_best'
              when v.in_selection then 'selection'
              when v.opened_on >= current_date - interval '12 months'
                   and v.opened_on_precision in ('day', 'month') then 'opened'
         end,
         case when $1 is not null then $1
              when v.stars >= 1 or v.on_50_best or v.in_selection then null
              when v.opened_on >= current_date - interval '12 months'
                   and v.opened_on_precision in ('day', 'month') then v.opened_on::text
         end,
         case when $1 is null and v.stars >= 1 then v.stars::numeric end,
         case when not $14 then null
              when v.h_from is not null or v.arrival_row is not null then 'open'
              when v.times_known then 'open'
              else 'unknown' end,
         case when v.h_from is not null then 'hours'
              when v.arrival_row is not null then split_part(v.arrival_row, '|', 1) end,
         coalesce(v.h_from, nullif(split_part(v.arrival_row, '|', 2), '')::time),
         case when v.h_from is not null then v.h_until
              else nullif(split_part(v.arrival_row, '|', 3), '')::time end
    from varied v
   where v.in_family <= 2
   order by v.total desc, v.id
   limit greatest(1, least($15, 10))
  $q$
  using p_mood, p_cuisine_families, p_city_id, p_country_code, p_lat, p_lng,
        coalesce(p_radius_km, 40), v_veg, v_vegan,
        v_prior, v_day, p_slot, p_party_size, p_date is not null,
        coalesce(p_limit, 5);
end;
$function$;

revoke execute on function public.get_concierge_suggestions_public(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer, date, text, integer) from public, anon;
grant execute on function public.get_concierge_suggestions_public(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer, date, text, integer) to anon, authenticated;

commit;
