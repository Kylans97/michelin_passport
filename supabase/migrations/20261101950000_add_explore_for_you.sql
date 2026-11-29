-- EXPLORE FOR YOU: personal ordering of Explore's venue rails
--
-- Written 2026-11-29 on branch claude/infallible-greider-074ae0. Not
-- applied to production; needs the product owner's go-ahead.
--
-- Why: testers, 2026-11-29: "Op dit moment voelt Explore vrij algemeen.
-- Iedereen krijgt dezelfde soort presentatie te zien. Ik zou het
-- interessant vinden wanneer de app steeds persoonlijker wordt op basis
-- van: Restaurants die je opslaat. Keuken/zaken die je interessant vindt.
-- Mensen die je volgt… Bestemmingen waar je naartoe reist… Restaurants
-- die je eerder hebt bezocht... blijft deze persoon enkel in NL of reist
-- deze persoon wekelijks/maandelijks…". Product owner, same day: reorder
-- the existing feed (no separate section), rank on the server, one quiet
-- reason per card, upcoming trips first and then habits.
--
-- Privacy: both functions are SECURITY INVOKER. They run as the caller,
-- so RLS decides every row they read, and they read only the caller's
-- own rows (visits, wishlist, follows, trips the caller owns or accepted)
-- plus the world-readable catalogue. Nothing about any other member is
-- read. Execute is still revoked from public and anon.
--
-- Signals, all the caller's own:
--   trip      upcoming trips (owned, or accepted as a member) within a
--             year: a destination city (by city_id, never by name) or,
--             failing that, its country. Strongest signal.
--   loved     a restaurant the caller scored 8.5 or more shares a cuisine
--             family with the candidate.
--   cuisine   cuisine families the caller keeps choosing: visited (twice
--             when loved), saved and followed restaurants.
--   home      the country of most of the caller's visits, for members
--             who mostly stay there (3+ visits, under a quarter abroad).
--   country   for members who travel: other countries they went back to
--             (2+ visits there).
--   fine_dining in About you interests: a small extra weight on stars.
-- Never recommended: venues the caller has been to or already saved.
--
-- Two modes. Without p_candidates: the caller's top p_limit venues that
-- match at least one personal signal (empty for a member with no
-- signals, so the app keeps its editorial pick). With p_candidates: every
-- one of those ids that is open, scored and ordered, reason NULL where
-- nothing personal matched, so the app can reorder a rail it already has.
--
-- Reasons are structured (kind, ref, date); the app writes the copy.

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
  my_visits as (
    select v.entity_type, v.entity_id, v.rating, coalesce(r.country_code, h.country_code) as country_code
    from public.visits v
    left join public.restaurants r on v.entity_type = 'restaurant' and r.id = v.entity_id
    left join public.hotels h on v.entity_type = 'hotel' and h.id = v.entity_id
    where v.user_id = (select id from me)
  ),
  home as (
    select country_code, n,
           sum(n) over () as total
    from (
      select country_code, count(*) as n
      from my_visits where country_code is not null
      group by country_code
    ) c
    order by n desc, country_code
    limit 1
  ),
  habit as (
    select
      h.country_code as home_country,
      (h.total >= 3 and (h.total - h.n)::numeric / h.total < 0.25) as stays_home
    from home h
  ),
  return_countries as (
    select mv.country_code
    from my_visits mv, habit
    where mv.country_code <> habit.home_country
      and not habit.stays_home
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
    -- weight per cuisine family across visited, saved and followed
    select slug, sum(w) as weight
    from (
      select unnest(rf.cuisine_family_slugs) as slug,
             case when mv.rating >= 8.5 then 2 else 1 end as w
      from my_visits mv
      join public.restaurants_full rf on rf.id = mv.entity_id
      where mv.entity_type = 'restaurant'
      union all
      select unnest(rf.cuisine_family_slugs), 1
      from public.restaurants_full rf
      where rf.id in (select entity_id from saved union select entity_id from followed)
    ) s
    where slug is not null
    group by slug
    having sum(w) >= 2
  ),
  loved as (
    select distinct on (slug) slug, name
    from (
      select unnest(rf.cuisine_family_slugs) as slug, rf.name, mv.rating
      from my_visits mv
      join public.restaurants_full rf on rf.id = mv.entity_id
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
  interests as (
    select coalesce('fine_dining' = any (p.interests), false) as fine_dining
    from public.profiles p where p.id = (select id from me)
  ),
  candidates as (
    select rf.id, rf.name, rf.city_id, rf.country_code, rf.cuisine_family_slugs,
           coalesce(rf.michelin_stars, 0) as stars, rf.worlds_50_best_rank
    from public.restaurants_full rf
    where rf.status = 'open'
      and not coalesce(rf.is_expired, false)
      and (p_candidates is null or rf.id = any (p_candidates))
      and (
        p_candidates is not null
        or (
          rf.id not in (select entity_id from my_visits where entity_type = 'restaurant')
          and rf.id not in (select entity_id from saved)
        )
      )
  ),
  scored as (
    select
      c.id,
      c.name,
      (select min(tp.start_date) from trip_places tp where tp.city_id = c.city_id) as trip_city_date,
      (select min(tp.start_date) from trip_places tp
        where tp.country_code = c.country_code) as trip_country_date,
      (select l.name from loved l
        where l.slug = any (c.cuisine_family_slugs) and l.name <> c.name
        order by l.name limit 1) as loved_name,
      (select t.slug from taste t
        where t.slug = any (c.cuisine_family_slugs)
        order by t.weight desc, t.slug limit 1) as taste_slug,
      (select max(t.weight) from taste t where t.slug = any (c.cuisine_family_slugs)) as taste_weight,
      (select h.stays_home and c.country_code = h.home_country from habit h) as at_home,
      (c.country_code in (select country_code from return_countries)) as return_country,
      c.country_code,
      c.stars,
      c.worlds_50_best_rank
    from candidates c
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
          select ci.name from public.restaurants r join public.cities ci on ci.id = r.city_id
          where r.id = s.id)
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

create or replace function public.get_explore_for_you_hotels(
  p_limit integer default 8,
  p_candidates uuid[] default null
)
returns table (
  hotel_id uuid,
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
  my_visits as (
    select v.entity_type, v.entity_id, coalesce(r.country_code, h.country_code) as country_code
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
    where w.user_id = (select id from me) and w.entity_type = 'hotel'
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
  candidates as (
    select hf.id, hf.name, hf.city_id, hf.country_code, coalesce(hf.michelin_keys, 0) as keys
    from public.hotels_full hf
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
      c.id, c.name, c.country_code, c.keys,
      (select min(tp.start_date) from trip_places tp where tp.city_id = c.city_id) as trip_city_date,
      (select min(tp.start_date) from trip_places tp
        where tp.country_code = c.country_code) as trip_country_date,
      (select h.stays_home and c.country_code = h.home_country from habit h) as at_home,
      (c.country_code in (select country_code from return_countries)) as return_country
    from candidates c
  ),
  ranked as (
    select
      s.id, s.name,
      (case when s.trip_city_date is not null then 100
            when s.trip_country_date is not null then 40 else 0 end
       + case when s.at_home then 20 else 0 end
       + case when s.return_country then 12 else 0 end)::numeric as personal,
      (s.keys * 4)::numeric as quality,
      case
        when s.trip_city_date is not null then 'trip_city'
        when s.trip_country_date is not null then 'trip_country'
        when s.at_home then 'home'
        when s.return_country then 'country'
      end as reason,
      case
        when s.trip_city_date is not null then (
          select ci.name from public.hotels h join public.cities ci on ci.id = h.city_id
          where h.id = s.id)
        when s.trip_country_date is not null or s.at_home or s.return_country
          then s.country_code
      end as reason_ref,
      coalesce(s.trip_city_date, s.trip_country_date) as reason_date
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
revoke execute on function public.get_explore_for_you_hotels(integer, uuid[]) from public, anon;
grant execute on function public.get_explore_for_you_hotels(integer, uuid[]) to authenticated;
