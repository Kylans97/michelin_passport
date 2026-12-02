-- EXPLORE FOR YOU WITHIN REACH: taste counts only where the member can go,
-- and "alike" compares level as well as cuisine.
--
-- Written 2026-12-02. The filename is a sequence number, the next after
-- 20261102350000. Plan: docs/Architecture/FOR_YOU_RANKING_PLAN.md.
-- Product owner, 2026-12-02: "bij mij zie je nu Caprice een 3 sterren
-- restaurant omdat ik Tacite loved. Maar Tacite heeft helemaal geen ster en
-- zit in Amsterdam. Caprice in Hong Kong, dus ik zie die link niet. Net
-- zoals Evvai uit Sao Paulo", then "Yes, build it". The plan's three open
-- choices were taken at their defaults: the 40 / 120 / 300 km distances,
-- no "Worth the journey" card in this version, and no new copy (the
-- reason kinds are unchanged, so every shipped build shows its usual line).
--
-- What was wrong (production's definition, as 20261102290000 left it,
-- read back with pg_get_functiondef before writing this): every taste
-- signal ('loved', 'cuisine', 'favourite_cuisine', 'interest') matched
-- restaurants worldwide by cuisine family, and stars were added on top, so
-- among thousands of equal matches the far-away 3-stars won. Level was
-- never compared.
--
-- What changes, for restaurants:
--   * reach, 0 to 1, from the member's own places (saved and followed
--     restaurants and hotels anywhere; visits at home and in countries
--     they return to, since a one-off visit abroad is a past trip, not a
--     place in reach): within 40 km 1,
--     to 120 km 0.6, to 300 km 0.3; a trip city 1, a trip country 0.5, a
--     country they returned to 0.4, the home country 0.3 (0.5 when it is
--     the stated one, for a member with fewer than three visits). Every
--     taste signal and the quality tie-break are multiplied by it, so a
--     place out of reach gets nothing from taste.
--   * 'loved' compares a place the member rated 8.5 or more with the
--     candidate: the same cuisine 1, only the same family 0.5; the same
--     level (unstarred or Selection / 1 star / 2 or 3 stars) 1, one step
--     apart 0.5, two 0.1; price bands two or more apart halve it. The
--     'loved' line only for the same cuisine at most one level apart.
--     Saved and followed places count half, without the line.
--   * the member's usual level, the median of their visits (one step up
--     with the fine-dining interest), scales the cuisine signals: the same
--     level 1, one step 0.6, two 0.25.
--   * quality (stars, World's 50 Best, Selection) is capped at 6 and
--     multiplied by reach (at least 0.1, so a reordered rail of places
--     out of reach still keeps a sensible order).
--   * variety: after scoring, a place loses a little for each better
--     place of the same main cuisine family, and for each beyond three in
--     the same city (not for a trip city).
-- Hotels get the same reach, the stated home country, and Keys capped
-- the same way.
--
-- Unchanged: signatures, columns, reason kinds, the trip tip and trip
-- city first, visited and saved places never recommended, closed places
-- never shown, SECURITY INVOKER (RLS decides every row; only the caller's
-- own rows are read), execute revoked from public and anon.

begin;

CREATE OR REPLACE FUNCTION public.get_explore_for_you_restaurants(p_limit integer DEFAULT 8, p_candidates uuid[] DEFAULT NULL::uuid[])
 RETURNS TABLE(restaurant_id uuid, score numeric, reason text, reason_ref text, reason_date date)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with me as (
    select auth.uid() as id
  ),
  my_visits as (
    select v.entity_type, v.entity_id, v.rating,
           coalesce(r.country_code, h.country_code) as country_code,
           coalesce(r.location, h.location) as location,
           r.michelin_stars
    from public.visits v
    left join public.restaurants r on v.entity_type = 'restaurant' and r.id = v.entity_id
    left join public.hotels h on v.entity_type = 'hotel' and h.id = v.entity_id
    where v.user_id = (select id from me)
  ),
  home as (
    select country_code, n, sum(n) over () as total
    from (
      select country_code, count(*) as n
      from my_visits where country_code is not null
      group by country_code
    ) c
    order by n desc, country_code
    limit 1
  ),
  stated as (
    select p.home_country_code as code
    from public.profiles p where p.id = (select id from me)
  ),
  habit as (
    select case when h.total >= 3 or s.code is null then h.country_code
                else s.code end as home_country,
           case when h.total >= 3 then (h.total - h.n)::numeric / h.total < 0.25
                else s.code is not null end as stays_home,
           coalesce(h.total, 0) < 3 and s.code is not null as stated_home
    from (select 1) one
    left join home h on true
    left join stated s on true
    where h.country_code is not null or s.code is not null
  ),
  return_countries as (
    select mv.country_code
    from my_visits mv, habit
    where mv.country_code <> habit.home_country and not habit.stays_home
    group by mv.country_code
    having count(*) >= 2
  ),
  saved as (
    select w.entity_id from public.wishlist w
    where w.user_id = (select id from me) and w.entity_type = 'restaurant'
  ),
  followed as (
    select f.restaurant_id as entity_id from public.follows_restaurants f
    where f.user_id = (select id from me)
  ),
  -- Where the member goes: every place of theirs with a location.
  anchors as (
    select distinct location from (
      -- A visit counts where the member lives or keeps going back to; a
      -- one-off visit abroad is a trip they made, not a place in reach.
      -- Saved and followed places count anywhere: they say where the
      -- member wants to go.
      select mv.location from my_visits mv
       where not exists (select 1 from habit)
          or mv.country_code = (select home_country from habit)
          or mv.country_code in (select country_code from return_countries)
      union all
      select r.location from public.wishlist w
        join public.restaurants r on w.entity_type = 'restaurant' and r.id = w.entity_id
       where w.user_id = (select id from me)
      union all
      select h.location from public.wishlist w
        join public.hotels h on w.entity_type = 'hotel' and h.id = w.entity_id
       where w.user_id = (select id from me)
      union all
      select r.location from followed f join public.restaurants r on r.id = f.entity_id
      union all
      select h.location from public.follows_hotels f join public.hotels h on h.id = f.hotel_id
       where f.user_id = (select id from me)
    ) a
    where location is not null
  ),
  nearby as (
    select r.id, min(public.st_distance(r.location, a.location)) as metres
    from anchors a
    join public.restaurants r on public.st_dwithin(r.location, a.location, 300000)
    group by r.id
  ),
  families as (
    select e.restaurant_id,
           array_agg(distinct f.slug) as slugs,
           array_agg(distinct e.cuisine_id) as cuisine_ids,
           (array_agg(f.slug order by e.position, f.slug))[1] as main_slug
    from public.restaurant_cuisines_effective e
    join public.cuisines c on c.id = e.cuisine_id
    join public.cuisine_families f on f.id = c.family_id
    group by e.restaurant_id
  ),
  taste as (
    select slug, sum(w) as weight
    from (
      select unnest(fa.slugs) as slug,
             case when mv.rating >= 8.5 then 2 else 1 end as w
      from my_visits mv
      join families fa on fa.restaurant_id = mv.entity_id
      where mv.entity_type = 'restaurant'
      union all
      select unnest(fa.slugs), 1
      from families fa
      where fa.restaurant_id in (select entity_id from saved union select entity_id from followed)
    ) s
    group by slug
    having sum(w) >= 2
  ),
  -- The places to compare with: loved visits in full, saved and followed
  -- at half weight.
  liked as (
    select r.id, r.name, fa.slugs, fa.cuisine_ids,
           case when coalesce(r.michelin_stars, 0) >= 2 then 2
                when r.michelin_stars = 1 then 1 else 0 end as tier,
           pb.band, l.loved
    from (
      select entity_id, bool_or(loved) as loved from (
        select mv.entity_id, true as loved from my_visits mv
         where mv.entity_type = 'restaurant' and mv.rating >= 8.5
        union all
        select entity_id, false from saved
        union all
        select entity_id, false from followed
      ) x group by entity_id
    ) l
    join public.restaurants r on r.id = l.entity_id
    join families fa on fa.restaurant_id = r.id
    left join public.restaurant_price_bands pb on pb.restaurant_id = r.id
  ),
  member_level as (
    select case
             when t.tier is null then case when i.fine_dining then 2 end
             else least(2, t.tier + case when i.fine_dining then 1 else 0 end)
           end as tier
    from (
      select percentile_disc(0.5) within group (
               order by case when coalesce(mv.michelin_stars, 0) >= 2 then 2
                             when mv.michelin_stars = 1 then 1 else 0 end) as tier
      from my_visits mv where mv.entity_type = 'restaurant'
    ) t,
    (select coalesce(bool_or('fine_dining' = any (p.interests)), false) as fine_dining
       from public.profiles p where p.id = (select id from me)) i
  ),
  trips as (
    select t.id, t.country_code as trip_country, t.start_date, t.end_date
    from public.planned_trips t
    where t.end_date >= current_date
      and t.start_date <= current_date + 365
      and (
        t.user_id = (select id from me)
        or exists (
          select 1 from public.planned_trip_members m
          where m.trip_id = t.id and m.user_id = (select id from me)
            and m.status = 'accepted'
        )
      )
  ),
  trip_places as (
    select coalesce(d.country_code, t.trip_country) as country_code,
           d.city_id,
           coalesce(d.start_date, t.start_date) as start_date
    from trips t
    left join public.planned_trip_destinations d on d.trip_id = t.id
    where coalesce(d.end_date, t.end_date) >= current_date
  ),
  trip_cities as (
    select city_id, min(start_date) as start_date
    from trip_places where city_id is not null group by city_id
  ),
  trip_countries as (
    select country_code, min(start_date) as start_date
    from trip_places group by country_code
  ),
  tips as (
    select t.entity_id, min(t.author_name) as author_name, min(t.start_date) as start_date
    from public.my_upcoming_trip_tips() t
    where t.entity_type = 'restaurant'
    group by t.entity_id
  ),
  interest_families as (
    select distinct m.slug
    from public.profiles p
    cross join lateral unnest(p.interests) as i(key)
    join (values ('creative', 'modern-creative'),
                 ('farm_to_table', 'seasonal-farm'),
                 ('organic_food', 'seasonal-farm')) as m(key, slug)
      on m.key = i.key
    where p.id = (select id from me)
  ),
  favourite_families as (
    select distinct fam.slug
    from public.profiles p
    cross join lateral unnest(p.cuisine_families) as fam(slug)
    where p.id = (select id from me)
  ),
  w50b as (
    select w.restaurant_id, w.rank
    from public.worlds_50_best w
    where w.year = (select max(year) from public.worlds_50_best where rank is not null)
  ),
  candidates as (
    select r.id, r.name, r.city_id, r.country_code,
           coalesce(fa.slugs, '{}') as slugs,
           coalesce(fa.cuisine_ids, '{}') as cuisine_ids,
           fa.main_slug,
           coalesce(r.michelin_stars, 0) as stars,
           case when coalesce(r.michelin_stars, 0) >= 2 then 2
                when r.michelin_stars = 1 then 1 else 0 end as tier,
           pb.band,
           wb.rank as worlds_50_best_rank,
           exists (select 1 from public.editorial_selections es
                    where es.restaurant_id = r.id and es.removed_on is null) as selection,
           nb.metres
    from public.restaurants r
    left join families fa on fa.restaurant_id = r.id
    left join w50b wb on wb.restaurant_id = r.id
    left join nearby nb on nb.id = r.id
    left join public.restaurant_price_bands pb on pb.restaurant_id = r.id
    where r.status = 'open'
      and not (r.ends_on is not null and r.ends_on < current_date)
      and (p_candidates is null or r.id = any (p_candidates))
      and (
        p_candidates is not null
        or (
          r.id not in (select entity_id from my_visits where entity_type = 'restaurant')
          and r.id not in (select entity_id from saved)
        )
      )
  ),
  reached as (
    select c.*,
           tp.author_name as tip_author,
           tp.start_date as tip_date,
           tci.start_date as trip_city_date,
           tco.start_date as trip_country_date,
           coalesce((select h.stays_home and c.country_code = h.home_country from habit h), false) as at_home,
           (c.country_code in (select country_code from return_countries)) as return_country,
           greatest(
             case when tci.start_date is not null then 1 else 0 end,
             case when c.metres <= 40000 then 1
                  when c.metres <= 120000 then 0.6
                  when c.metres <= 300000 then 0.3 else 0 end,
             case when tco.start_date is not null then 0.5 else 0 end,
             case when c.country_code in (select country_code from return_countries) then 0.4 else 0 end,
             coalesce((select case when c.country_code = h.home_country
                                    then case when h.stated_home then 0.5 else 0.3 end
                                    else 0 end
                         from habit h), 0)
           )::numeric as reach
    from candidates c
    left join tips tp on tp.entity_id = c.id
    left join trip_cities tci on tci.city_id = c.city_id
    left join trip_countries tco on tco.country_code = c.country_code
  ),
  scored as (
    select
      c.*,
      lk.name as like_name,
      coalesce(lk.likeness, 0) as likeness,
      coalesce(lk.loved and lk.close_match, false) as like_loved,
      ts.slug as taste_slug,
      ts.weight as taste_weight,
      itf.slug as interest_slug,
      fvf.slug as favourite_slug,
      case
        when (select tier from member_level) is null then 1
        when abs(c.tier - (select tier from member_level)) = 0 then 1
        when abs(c.tier - (select tier from member_level)) = 1 then 0.6
        else 0.25
      end::numeric as level_fit
    from reached c
    left join lateral (
      select l.name, l.loved,
             l.cuisine_ids && c.cuisine_ids and abs(l.tier - c.tier) <= 1 as close_match,
             (case when l.cuisine_ids && c.cuisine_ids then 1
                   when l.slugs && c.slugs then 0.5 else 0 end)
             * (case abs(l.tier - c.tier) when 0 then 1 when 1 then 0.5 else 0.1 end)
             * (case when l.band is not null and c.band is not null
                          and abs(l.band - c.band) >= 2 then 0.5 else 1 end)
             * (case when l.loved then 1 else 0.5 end) as likeness
      from liked l
      where c.reach > 0 and l.id <> c.id
      order by 4 desc, l.loved desc, l.name
      limit 1
    ) lk on true
    left join lateral (
      select t.slug, t.weight from taste t
      where t.slug = any (c.slugs)
      order by t.weight desc, t.slug limit 1
    ) ts on true
    left join lateral (
      select f.slug from interest_families f
      where f.slug = any (c.slugs)
      order by f.slug limit 1
    ) itf on true
    left join lateral (
      select f.slug from favourite_families f
      where f.slug = any (c.slugs)
      order by f.slug limit 1
    ) fvf on true
  ),
  ranked as (
    select
      s.id, s.name, s.city_id, s.main_slug, s.trip_city_date,
      (case when s.tip_author is not null then 200 else 0 end
       + case when s.trip_city_date is not null then 100
              when s.trip_country_date is not null then 40 else 0 end
       + 30 * s.likeness * s.reach
       + s.reach * s.level_fit * (
           8 * least(coalesce(s.taste_weight, 0), 3)
           + case when s.interest_slug is not null then 12 else 0 end
           + case when s.favourite_slug is not null then 16 else 0 end)
       + case when s.at_home then 20 * s.reach else 0 end
       + case when s.return_country then 12 * s.reach else 0 end
      )::numeric as personal,
      (least(6, 1.5 * s.stars
                + case when s.worlds_50_best_rank is not null then 2 else 0 end
                + case when s.selection then 1 else 0 end)
       * greatest(s.reach, 0.1))::numeric as quality,
      case
        when s.tip_author is not null then 'trip_tip'
        when s.trip_city_date is not null then 'trip_city'
        when s.trip_country_date is not null then 'trip_country'
        when s.like_loved and s.likeness >= 0.5 and s.reach > 0 then 'loved'
        when s.taste_slug is not null and s.reach > 0 then 'cuisine'
        when s.favourite_slug is not null and s.reach > 0 then 'favourite_cuisine'
        when s.interest_slug is not null and s.reach > 0 then 'interest'
        when s.at_home then 'home'
        when s.return_country then 'country'
      end as reason,
      case
        when s.tip_author is not null then s.tip_author
        when s.trip_city_date is not null then (
          select ci.name from public.cities ci where ci.id = s.city_id)
        when s.trip_country_date is not null then s.country_code
        when s.like_loved and s.likeness >= 0.5 and s.reach > 0 then s.like_name
        when s.taste_slug is not null and s.reach > 0 then (
          select cf.name from public.cuisine_families cf where cf.slug = s.taste_slug)
        when s.favourite_slug is not null and s.reach > 0 then (
          select cf.name from public.cuisine_families cf where cf.slug = s.favourite_slug)
        when s.interest_slug is not null and s.reach > 0 then (
          select cf.name from public.cuisine_families cf where cf.slug = s.interest_slug)
        when s.at_home or s.return_country then s.country_code
      end as reason_ref,
      coalesce(s.tip_date, s.trip_city_date, s.trip_country_date) as reason_date
    from scored s
  ),
  -- Variety: a little less for every better place of the same main
  -- cuisine family, and for every one beyond three in the same city
  -- unless the member is travelling there.
  varied as (
    select r.*,
           r.personal + r.quality
           - 4 * least(row_number() over (partition by r.main_slug
                                          order by r.personal + r.quality desc, r.name, r.id) - 1, 5)
           - case when r.trip_city_date is null
                  then 5 * greatest(row_number() over (partition by r.city_id
                                                     order by r.personal + r.quality desc, r.name, r.id) - 3, 0)
                  else 0 end as adjusted
    from ranked r
  )
  select v.id, greatest(v.adjusted, 0), v.reason, v.reason_ref, v.reason_date
  from varied v
  where (select id from me) is not null
    and (p_candidates is not null or v.personal > 0)
  order by v.adjusted desc, v.name, v.id
  limit case when p_candidates is null
             then greatest(0, least(coalesce(p_limit, 8), 24))
             else 50 end
$function$;

revoke execute on function public.get_explore_for_you_restaurants(integer, uuid[]) from public, anon;
grant execute on function public.get_explore_for_you_restaurants(integer, uuid[]) to authenticated;

CREATE OR REPLACE FUNCTION public.get_explore_for_you_hotels(p_limit integer DEFAULT 8, p_candidates uuid[] DEFAULT NULL::uuid[])
 RETURNS TABLE(hotel_id uuid, score numeric, reason text, reason_ref text, reason_date date)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with me as (
    select auth.uid() as id
  ),
  my_visits as (
    select v.entity_type, v.entity_id,
           coalesce(r.country_code, h.country_code) as country_code,
           coalesce(r.location, h.location) as location
    from public.visits v
    left join public.restaurants r on v.entity_type = 'restaurant' and r.id = v.entity_id
    left join public.hotels h on v.entity_type = 'hotel' and h.id = v.entity_id
    where v.user_id = (select id from me)
  ),
  home as (
    select country_code, n, sum(n) over () as total
    from (
      select country_code, count(*) as n
      from my_visits where country_code is not null
      group by country_code
    ) c
    order by n desc, country_code
    limit 1
  ),
  stated as (
    select p.home_country_code as code
    from public.profiles p where p.id = (select id from me)
  ),
  habit as (
    select case when h.total >= 3 or s.code is null then h.country_code
                else s.code end as home_country,
           case when h.total >= 3 then (h.total - h.n)::numeric / h.total < 0.25
                else s.code is not null end as stays_home,
           coalesce(h.total, 0) < 3 and s.code is not null as stated_home
    from (select 1) one
    left join home h on true
    left join stated s on true
    where h.country_code is not null or s.code is not null
  ),
  return_countries as (
    select mv.country_code
    from my_visits mv, habit
    where mv.country_code <> habit.home_country and not habit.stays_home
    group by mv.country_code
    having count(*) >= 2
  ),
  saved as (
    select w.entity_id from public.wishlist w
    where w.user_id = (select id from me) and w.entity_type = 'hotel'
  ),
  anchors as (
    select distinct location from (
      -- A visit counts where the member lives or keeps going back to; a
      -- one-off visit abroad is a trip they made, not a place in reach.
      -- Saved and followed places count anywhere: they say where the
      -- member wants to go.
      select mv.location from my_visits mv
       where not exists (select 1 from habit)
          or mv.country_code = (select home_country from habit)
          or mv.country_code in (select country_code from return_countries)
      union all
      select r.location from public.wishlist w
        join public.restaurants r on w.entity_type = 'restaurant' and r.id = w.entity_id
       where w.user_id = (select id from me)
      union all
      select h.location from public.wishlist w
        join public.hotels h on w.entity_type = 'hotel' and h.id = w.entity_id
       where w.user_id = (select id from me)
      union all
      select r.location from public.follows_restaurants f
        join public.restaurants r on r.id = f.restaurant_id
       where f.user_id = (select id from me)
      union all
      select h.location from public.follows_hotels f join public.hotels h on h.id = f.hotel_id
       where f.user_id = (select id from me)
    ) a
    where location is not null
  ),
  nearby as (
    select h.id, min(public.st_distance(h.location, a.location)) as metres
    from anchors a
    join public.hotels h on public.st_dwithin(h.location, a.location, 300000)
    group by h.id
  ),
  trips as (
    select t.id, t.country_code as trip_country, t.start_date, t.end_date
    from public.planned_trips t
    where t.end_date >= current_date
      and t.start_date <= current_date + 365
      and (
        t.user_id = (select id from me)
        or exists (
          select 1 from public.planned_trip_members m
          where m.trip_id = t.id and m.user_id = (select id from me)
            and m.status = 'accepted'
        )
      )
  ),
  trip_places as (
    select coalesce(d.country_code, t.trip_country) as country_code,
           d.city_id,
           coalesce(d.start_date, t.start_date) as start_date
    from trips t
    left join public.planned_trip_destinations d on d.trip_id = t.id
    where coalesce(d.end_date, t.end_date) >= current_date
  ),
  tips as (
    select t.entity_id, min(t.author_name) as author_name, min(t.start_date) as start_date
    from public.my_upcoming_trip_tips() t
    where t.entity_type = 'hotel'
    group by t.entity_id
  ),
  candidates as (
    select hf.id, hf.name, hf.city_id, hf.country_code, coalesce(hf.michelin_keys, 0) as keys,
           nb.metres
    from public.hotels_full hf
    left join nearby nb on nb.id = hf.id
    where hf.status = 'open'
      and not coalesce(hf.is_expired, false)
      and (p_candidates is null or hf.id = any (p_candidates))
      and (
        p_candidates is not null
        or (
          hf.id not in (select entity_id from my_visits where entity_type = 'hotel')
          and hf.id not in (select entity_id from saved)
        )
      )
  ),
  scored as (
    select
      c.id, c.name, c.city_id, c.country_code, c.keys,
      (select tp.author_name from tips tp where tp.entity_id = c.id) as tip_author,
      (select tp.start_date from tips tp where tp.entity_id = c.id) as tip_date,
      (select min(tp.start_date) from trip_places tp where tp.city_id = c.city_id) as trip_city_date,
      (select min(tp.start_date) from trip_places tp
        where tp.country_code = c.country_code) as trip_country_date,
      coalesce((select h.stays_home and c.country_code = h.home_country from habit h), false) as at_home,
      (c.country_code in (select country_code from return_countries)) as return_country,
      c.metres,
      coalesce((select case when c.country_code = h.home_country
                             then case when h.stated_home then 0.5 else 0.3 end
                             else 0 end
                  from habit h), 0) as home_reach
    from candidates c
  ),
  reached as (
    select s.*,
           greatest(
             case when s.trip_city_date is not null then 1 else 0 end,
             case when s.metres <= 40000 then 1
                  when s.metres <= 120000 then 0.6
                  when s.metres <= 300000 then 0.3 else 0 end,
             case when s.trip_country_date is not null then 0.5 else 0 end,
             case when s.return_country then 0.4 else 0 end,
             s.home_reach
           )::numeric as reach
    from scored s
  ),
  ranked as (
    select
      s.id, s.name,
      (case when s.tip_author is not null then 200 else 0 end
       + case when s.trip_city_date is not null then 100
              when s.trip_country_date is not null then 40 else 0 end
       + case when s.at_home then 20 * s.reach else 0 end
       + case when s.return_country then 12 * s.reach else 0 end)::numeric as personal,
      (least(6, 2 * s.keys) * greatest(s.reach, 0.1))::numeric as quality,
      case
        when s.tip_author is not null then 'trip_tip'
        when s.trip_city_date is not null then 'trip_city'
        when s.trip_country_date is not null then 'trip_country'
        when s.at_home then 'home'
        when s.return_country then 'country'
      end as reason,
      case
        when s.tip_author is not null then s.tip_author
        when s.trip_city_date is not null then (
          select ci.name from public.cities ci where ci.id = s.city_id)
        when s.trip_country_date is not null or s.at_home or s.return_country
          then s.country_code
      end as reason_ref,
      coalesce(s.tip_date, s.trip_city_date, s.trip_country_date) as reason_date
    from reached s
  )
  select r.id, r.personal + r.quality, r.reason, r.reason_ref, r.reason_date
  from ranked r
  where (select id from me) is not null
    and (p_candidates is not null or r.personal > 0)
  order by r.personal + r.quality desc, r.name, r.id
  limit case when p_candidates is null
             then greatest(0, least(coalesce(p_limit, 8), 24))
             else 50 end
$function$;

revoke execute on function public.get_explore_for_you_hotels(integer, uuid[]) from public, anon;
grant execute on function public.get_explore_for_you_hotels(integer, uuid[]) to authenticated;

commit;
