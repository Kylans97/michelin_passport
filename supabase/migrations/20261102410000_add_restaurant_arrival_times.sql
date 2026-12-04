-- Arrival times: when a restaurant receives its guests (2026-12-04)
--
-- Written 2026-12-04 by Claude Code, asked by the product owner ("can we do
-- something with the arrival times only? That shouldn't have to be an
-- issue right?" ... "Yes, build it").
--
-- Many restaurants, most of all tasting-menu ones, publish when guests
-- arrive ("aankomst tussen 18:30 en 20:00", "arrivée dès 19h") or only when
-- a service starts ("diner vanaf 18:00"), never a closing time.
-- restaurant_opening_hours cannot hold that: every row there means "open
-- from X until Y", and a last arrival stored as a closing time would be a
-- made-up fact (CLAUDE.md, Events: unknown times are never fabricated; the
-- same rule holds here). Research for the Benelux restaurants found this
-- for about 120 of them.
--
-- 1. restaurant_arrival_times: per weekday and service (slot 1 lunch,
--    slot 2 dinner) a first time and, when the venue gives one, a last
--    time (equal to the first for one fixed arrival time), with how the
--    venue words it: 'arrival' (it says arrival,
--    entry or welcome) or 'start' (only a start, "from 18:00"; no last
--    time). The source page, its words and the date read are kept.
--    A separate table, not a new kind of row in restaurant_opening_hours,
--    on purpose: shipped builds read that table directly and expect a
--    closing time on every row (CLAUDE.md, three steps for a shape a
--    shipped build reads). Old builds never see these rows; new builds
--    show them only for a restaurant without opening hours, so a venue's
--    own hours always win. Catalogue data: readable by everyone, written
--    by service_role only (prepared imports).
-- 2. restaurant_moods: weeknight_evenings (Easy weeknight) also counts a
--    Monday to Thursday dinner that starts at 17:00 or later. Production's
--    definition, read back with pg_get_viewdef on 2026-12-04; only that
--    expression changes.
-- 3. get_concierge_suggestions: has_hours (the small "ready to go" bonus)
--    is also true with arrival times. Production's definition, read back
--    with pg_get_functiondef on 2026-12-04; only that line changes. Its
--    grants are restated.

begin;

-- ── 1. restaurant_arrival_times ──────────────────────────────────────

create table public.restaurant_arrival_times (
  restaurant_id uuid not null references public.restaurants (id) on delete cascade,
  weekday       smallint not null check (weekday between 1 and 7),
  slot          smallint not null check (slot in (1, 2)),
  wording       text not null check (wording in ('arrival', 'start')),
  first_time    time not null,
  last_time     time,
  quote         text check (quote is null or length(quote) between 1 and 300),
  source_url    text not null check (source_url ~ '^https?://'),
  checked_on    date not null,
  set_by        text not null default 'claude-research',
  created_at    timestamptz not null default now(),
  primary key (restaurant_id, weekday, slot),
  -- A start has no last time. An arrival whose last time equals its first
  -- is one fixed time ("vast aankomstuur 19u"), shown as "Arrival at 19:00".
  check (wording = 'arrival' or last_time is null)
);

comment on table public.restaurant_arrival_times is
  'When a restaurant receives its guests, as the venue words it: an arrival '
  'window or a start time, never a closing time. Shown only for a restaurant '
  'without restaurant_opening_hours. Written by service_role only.';

alter table public.restaurant_arrival_times enable row level security;
create policy restaurant_arrival_times_read on public.restaurant_arrival_times
  for select to anon, authenticated using (true);
revoke all on table public.restaurant_arrival_times from public, anon, authenticated;
grant select on public.restaurant_arrival_times to anon, authenticated;

-- ── 2. restaurant_moods ──────────────────────────────────────────────

create or replace view public.restaurant_moods
with (security_invoker = true) as
 WITH f AS (
         SELECT venue_features.venue_id AS restaurant_id,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'room_size'::text) AS room_size,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'candlelit'::text) AS candlelit,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'fireplace'::text) AS fireplace,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'warm_interior'::text) AS warm_interior,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'noise'::text) AS noise,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'private_room'::text) AS private_room,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'sommelier'::text) AS sommelier,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'wine_list_size'::text) AS wine_list_size,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'natural_wine_focus'::text) AS natural_wine_focus,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'cocktail_bar'::text) AS cocktail_bar,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'bar_after_dinner'::text) AS bar_after_dinner,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'music_nights'::text) AS music_nights,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'dj'::text) AS dj,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'a_la_carte'::text) AS a_la_carte,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'short_menu'::text) AS short_menu,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'walk_ins'::text) AS walk_ins,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'celebrations_welcome'::text) AS celebrations_welcome,
            max(venue_features.value) FILTER (WHERE venue_features.feature = 'worth_the_journey'::text) AS worth_the_journey
           FROM venue_features
          WHERE venue_features.venue_type = 'restaurant'::text
          GROUP BY venue_features.venue_id
        ), b AS (
         SELECT r.id,
            COALESCE(r.michelin_stars::integer, 0) AS stars,
            r.opened_on,
            r.opened_on_precision,
            (EXISTS ( SELECT 1
                   FROM editorial_selections s
                  WHERE s.restaurant_id = r.id AND s.removed_on IS NULL)) AS in_selection,
            r.property_name IS NOT NULL OR (EXISTS ( SELECT 1
                   FROM hotel_restaurants hr
                  WHERE hr.restaurant_id = r.id)) AS in_hotel,
            ( SELECT min(pb.band) AS min
                   FROM restaurant_price_bands pb
                  WHERE pb.restaurant_id = r.id) AS band,
            (EXISTS ( SELECT 1
                   FROM restaurant_prices p
                  WHERE p.restaurant_id = r.id AND p.kind = 'dinner_menu'::text AND p.courses >= 6)) AS tasting_menu,
            (EXISTS ( SELECT 1
                   FROM restaurant_prices p
                  WHERE p.restaurant_id = r.id AND p.kind = 'pairing'::text)) AS pairing,
            (EXISTS ( SELECT 1
                   FROM worlds_50_best w
                  WHERE w.restaurant_id = r.id AND (w.list_type = ANY (ARRAY['top_50'::text, 'extended_51_100'::text])) AND w.year = (( SELECT max(w2.year) AS max
                           FROM worlds_50_best w2
                          WHERE w2.list_type = 'top_50'::text)))) AS on_50_best,
            ( SELECT count(DISTINCT e.weekday) AS count
                   FROM ( SELECT h.weekday
                           FROM public.restaurant_opening_hours h
                          WHERE h.restaurant_id = r.id AND h.weekday >= 1 AND h.weekday <= 4 AND (h.closes_at >= '19:00:00'::time without time zone OR h.closes_at < '05:00:00'::time without time zone)
                        UNION
                         SELECT a.weekday
                           FROM public.restaurant_arrival_times a
                          WHERE a.restaurant_id = r.id AND a.weekday >= 1 AND a.weekday <= 4 AND a.slot = 2 AND a.first_time >= '17:00:00'::time without time zone) e) AS weeknight_evenings,
            (EXISTS ( SELECT 1
                   FROM restaurant_booking_windows bw
                  WHERE bw.restaurant_id = r.id AND bw.kind = 'rolling'::text AND bw.rolling_unit = 'day'::text AND bw.rolling_amount <= 14)) AS books_within_two_weeks
           FROM restaurants r
          WHERE COALESCE(r.status, 'open'::venue_status) = 'open'::venue_status AND (r.starts_on IS NULL OR r.starts_on <= CURRENT_DATE)
        ), rules AS (
         SELECT b.id AS restaurant_id,
            m.mood
           FROM b
             LEFT JOIN f ON f.restaurant_id = b.id
             CROSS JOIN LATERAL ( VALUES ('celebrate'::text,b.tasting_menu AND (b.stars >= 1 OR b.in_selection) AND (f.private_room = 'yes'::text OR f.celebrations_welcome = 'yes'::text OR b.band >= 3)), ('date_night'::text,(f.room_size = 'intimate'::text OR f.noise = 'quiet'::text) AND (f.candlelit = 'yes'::text OR b.in_hotel) AND NOT (COALESCE(f.room_size, ''::text) = 'large'::text AND COALESCE(f.noise, ''::text) = 'lively'::text)), ('cosy_night'::text,f.warm_interior = 'yes'::text AND (f.fireplace = 'yes'::text OR f.candlelit = 'yes'::text) AND COALESCE(f.room_size, ''::text) <> 'large'::text), ('wine_first'::text,f.sommelier = 'yes'::text AND (b.pairing OR f.wine_list_size = 'large'::text OR f.natural_wine_focus = 'yes'::text)), ('something_new'::text,b.opened_on >= (CURRENT_DATE - '1 year'::interval) AND (b.opened_on_precision = ANY (ARRAY['day'::text, 'month'::text]))), ('easy_weeknight'::text,b.weeknight_evenings >= 2 AND (f.a_la_carte = 'yes'::text OR f.short_menu = 'yes'::text) AND (f.walk_ins = 'yes'::text OR b.books_within_two_weeks) AND b.band >= 1 AND b.band <= 3), ('worth_the_journey'::text,b.stars = 3 OR b.on_50_best OR f.worth_the_journey = 'yes'::text), ('cocktails_dance'::text,f.cocktail_bar = 'yes'::text AND (f.bar_after_dinner = 'yes'::text OR f.music_nights IS NOT NULL OR f.dj = 'yes'::text))) m(mood, fits)
          WHERE COALESCE(m.fits, false)
        )
 SELECT r.restaurant_id,
    r.mood,
    'rule'::text AS source
   FROM rules r
  WHERE NOT (EXISTS ( SELECT 1
           FROM venue_mood_overrides o
          WHERE o.venue_type = 'restaurant'::text AND o.venue_id = r.restaurant_id AND o.mood = r.mood AND o.action = 'remove'::text))
UNION
 SELECT o.venue_id AS restaurant_id,
    o.mood,
    'editorial'::text AS source
   FROM venue_mood_overrides o
     JOIN restaurants r ON r.id = o.venue_id
  WHERE o.venue_type = 'restaurant'::text AND o.action = 'add'::text AND COALESCE(r.status, 'open'::venue_status) = 'open'::venue_status;

revoke all on table public.restaurant_moods from public, anon, authenticated;
grant select on public.restaurant_moods to anon, authenticated;

-- ── 3. get_concierge_suggestions ─────────────────────────────────────

CREATE OR REPLACE FUNCTION public.get_concierge_suggestions(p_mood text DEFAULT NULL::text, p_cuisine_families text[] DEFAULT NULL::text[], p_city_id uuid DEFAULT NULL::uuid, p_country_code text DEFAULT NULL::text, p_lat double precision DEFAULT NULL::double precision, p_lng double precision DEFAULT NULL::double precision, p_radius_km numeric DEFAULT 40, p_vegetarian boolean DEFAULT NULL::boolean, p_vegan boolean DEFAULT NULL::boolean, p_limit integer DEFAULT 5)
 RETURNS TABLE(venue_type text, venue_id uuid, score numeric, reason_kind text, reason_ref text, reason_value numeric)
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
    select r.id, coalesce(r.michelin_stars, 0) as stars, r.opened_on, r.opened_on_precision,
           r.booking_url, r.cuisine_id,
           (select f.slug from public.cuisines c join public.cuisine_families f on f.id = c.family_id
             where c.id = r.cuisine_id) as main_family
      from public.restaurants r
     where coalesce(r.status, 'open') = 'open'
       and (r.starts_on is null or r.starts_on <= current_date)
       and not exists (select 1 from public.restaurant_closures cl
                        where cl.restaurant_id = r.id and current_date between cl.starts_on and cl.ends_on)
       and ($1 is null or exists (select 1 from public.restaurant_moods m
                                   where m.restaurant_id = r.id and m.mood = $1))
       and ($2 is null or cardinality($2) = 0 or exists (
             select 1 from public.restaurant_cuisines rc
               join public.cuisines c on c.id = rc.cuisine_id
               join public.cuisine_families f on f.id = c.family_id
              where rc.restaurant_id = r.id and f.slug = any ($2)))
       and ($3 is null or r.city_id = $3)
       and ($4 is null or r.country_code = $4)
       and ($5 is null or public.st_dwithin(
             r.location, public.st_setsrid(public.st_makepoint($6, $5), 4326)::public.geography,
             ($7 * 1000)::double precision))
       and (not $8 or exists (select 1 from public.venue_features vf
                               where vf.venue_type = 'restaurant' and vf.venue_id = r.id
                                 and vf.feature in ('vegetarian_menu', 'fully_vegetarian', 'vegan_menu',
                                                    'fully_vegan', 'vegetarian_on_request')
                                 and vf.value = 'yes')
                     or exists (select 1 from public.restaurant_cuisines rc join public.cuisines c on c.id = rc.cuisine_id
                                 where rc.restaurant_id = r.id and c.name in ('Vegetarian', 'Vegan')))
       and (not $9 or exists (select 1 from public.venue_features vf
                               where vf.venue_type = 'restaurant' and vf.venue_id = r.id
                                 and vf.feature in ('vegan_menu', 'fully_vegan') and vf.value = 'yes')
                     or exists (select 1 from public.restaurant_cuisines rc join public.cuisines c on c.id = rc.cuisine_id
                                 where rc.restaurant_id = r.id and c.name = 'Vegan'))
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
                 and v.visited_on >= current_date - interval '12 months') as visited_recently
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
         end
    from varied v
   where v.in_family <= 2
   order by v.total desc, v.id
   limit greatest(1, least($12, 10))
  $q$
  using p_mood, p_cuisine_families, p_city_id, p_country_code, p_lat, p_lng,
        p_radius_km, v_veg, v_vegan,
        v_prior, v_caller, coalesce(p_limit, 5);
end;
$function$;

revoke execute on function public.get_concierge_suggestions(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer) from public, anon;
grant execute on function public.get_concierge_suggestions(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer) to authenticated;

commit;
