-- EXPLORE FOR YOU: restaurant ranking on base tables
--
-- Written 2026-11-29 on branch claude/infallible-greider-074ae0, right
-- after 20261101950000 was applied to production. First named
-- 20261101960000, renumbered before any apply because
-- claude/nl-restaurant-bios already holds 20261101960000
-- (add_venue_about_starting_values).
--
-- Why: timed on production after the apply (EXPLAIN ANALYZE as a made-up
-- member with no data, so no member's data was read),
-- get_explore_for_you_restaurants(8) took 54.8 s; the hotel function
-- 0.14 s. The restaurant version read public.restaurants_full, a view
-- that builds photos, hotel links, awards and cuisines for every row,
-- across the whole catalogue and again inside per-row subqueries. No
-- build calls it yet (the app code is unmerged), so nothing was slowed
-- for members.
--
-- This replaces the body only: same signature, same arguments, same
-- columns, same scoring, same reasons, same order. It reads
-- public.restaurants, public.restaurant_cuisines_effective,
-- public.cuisines, public.cuisine_families, public.worlds_50_best and
-- public.cities directly (all world-readable catalogue tables), works out
-- each restaurant's cuisine families once, and joins the member's
-- signals instead of looking them up per row. is_expired and
-- worlds_50_best_rank are computed exactly as restaurants_full computes
-- them (ends_on before today; rank in the latest ranked year).
--
-- Still SECURITY INVOKER, still only the caller's own rows through RLS.
-- create or replace keeps the existing grants; the revoke is restated as
-- CLAUDE.md asks for every function a migration writes.

create or replace function public.get_explore_for_you_restaurants(
  p_limit integer default 8,
  p_candidates uuid[] default null
)
returns table (
  restaurant_id uuid,
  score numeric,
  reason text,
  reason_ref text,
  reason_date date
)
language sql
stable
security invoker
set search_path = ''
as $$
  with me as (
    select auth.uid() as id
  ),
  families as (
    select e.restaurant_id, array_agg(distinct f.slug) as slugs
    from public.restaurant_cuisines_effective e
    join public.cuisines c on c.id = e.cuisine_id
    join public.cuisine_families f on f.id = c.family_id
    group by e.restaurant_id
  ),
  my_visits as (
    select v.entity_type, v.entity_id, v.rating, coalesce(r.country_code, h.country_code) as country_code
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
  habit as (
    select h.country_code as home_country,
           (h.total >= 3 and (h.total - h.n)::numeric / h.total < 0.25) as stays_home
    from home h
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
  loved as (
    select distinct on (slug) slug, name
    from (
      select unnest(fa.slugs) as slug, r.name, mv.rating
      from my_visits mv
      join public.restaurants r on r.id = mv.entity_id
      join families fa on fa.restaurant_id = mv.entity_id
      where mv.entity_type = 'restaurant' and mv.rating >= 8.5
    ) l
    order by slug, rating desc, name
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
  interests as (
    select coalesce('fine_dining' = any (p.interests), false) as fine_dining
    from public.profiles p where p.id = (select id from me)
  ),
  w50b as (
    select w.restaurant_id, w.rank
    from public.worlds_50_best w
    where w.year = (select max(year) from public.worlds_50_best where rank is not null)
  ),
  candidates as (
    select r.id, r.name, r.city_id, r.country_code,
           coalesce(fa.slugs, '{}') as slugs,
           coalesce(r.michelin_stars, 0) as stars,
           wb.rank as worlds_50_best_rank
    from public.restaurants r
    left join families fa on fa.restaurant_id = r.id
    left join w50b wb on wb.restaurant_id = r.id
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
  scored as (
    select
      c.id, c.name, c.city_id, c.country_code, c.stars, c.worlds_50_best_rank,
      tci.start_date as trip_city_date,
      tco.start_date as trip_country_date,
      lv.name as loved_name,
      ts.slug as taste_slug,
      ts.weight as taste_weight,
      coalesce((select h.stays_home and c.country_code = h.home_country from habit h), false) as at_home,
      (c.country_code in (select country_code from return_countries)) as return_country
    from candidates c
    left join trip_cities tci on tci.city_id = c.city_id
    left join trip_countries tco on tco.country_code = c.country_code
    left join lateral (
      select l.name from loved l
      where l.slug = any (c.slugs) and l.name <> c.name
      order by l.name limit 1
    ) lv on true
    left join lateral (
      select t.slug, t.weight from taste t
      where t.slug = any (c.slugs)
      order by t.weight desc, t.slug limit 1
    ) ts on true
  ),
  ranked as (
    select
      s.id,
      (case when s.trip_city_date is not null then 100
            when s.trip_country_date is not null then 40 else 0 end
       + case when s.loved_name is not null then 15 else 0 end
       + 8 * least(coalesce(s.taste_weight, 0), 3)
       + case when s.at_home then 20 else 0 end
       + case when s.return_country then 12 else 0 end
      )::numeric as personal,
      (s.stars * (case when (select fine_dining from interests) then 5 else 3 end)
       + case when s.worlds_50_best_rank is not null then 4 else 0 end)::numeric as quality,
      case
        when s.trip_city_date is not null then 'trip_city'
        when s.trip_country_date is not null then 'trip_country'
        when s.loved_name is not null then 'loved'
        when s.taste_slug is not null then 'cuisine'
        when s.at_home then 'home'
        when s.return_country then 'country'
      end as reason,
      case
        when s.trip_city_date is not null then (
          select ci.name from public.cities ci where ci.id = s.city_id)
        when s.trip_country_date is not null then s.country_code
        when s.loved_name is not null then s.loved_name
        when s.taste_slug is not null then (
          select cf.name from public.cuisine_families cf where cf.slug = s.taste_slug)
        when s.at_home or s.return_country then s.country_code
      end as reason_ref,
      coalesce(s.trip_city_date, s.trip_country_date) as reason_date,
      s.name
    from scored s
  )
  select r.id, r.personal + r.quality, r.reason, r.reason_ref, r.reason_date
  from ranked r
  where (select id from me) is not null
    and (p_candidates is not null or r.personal > 0)
  order by r.personal + r.quality desc, r.name, r.id
  limit case when p_candidates is null
             then greatest(0, least(coalesce(p_limit, 8), 24))
             else 50 end
$$;

revoke execute on function public.get_explore_for_you_restaurants(integer, uuid[]) from public, anon;
grant execute on function public.get_explore_for_you_restaurants(integer, uuid[]) to authenticated;
