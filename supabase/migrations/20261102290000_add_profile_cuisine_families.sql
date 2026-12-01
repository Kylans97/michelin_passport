-- Favourite cuisines on a member's profile, and Explore's For you using them.
--
-- Written 2026-12-01. Product owner, the same day: "laten we mensen ook nog
-- keukens kiezen op hun profiel waar hun interesse naar uit gaat? Want dan
-- kunnen we ook dat weer linken aan wat we ze laten zien in de app." Part of
-- the profile step after sign-up (same day: only the country, asked at
-- sign-up, was filled in by most members; 6 of 64 had a photo).
--
--   * profiles.cuisine_families: slugs of public.cuisine_families (the 25
--     groups Explore and the guides already filter on), at most 25, checked
--     by a trigger since a check constraint cannot read another table.
--   * get_member_cuisine_families(uuid): the same visibility rule as
--     get_member_about / get_member_origin (every member who may see the
--     profile; never across a block).
--   * get_explore_for_you_restaurants: production's definition (as
--     20261102270000 left it, read back before writing this) with one
--     addition: a restaurant in one of the member's cuisines gets +16 and,
--     when nothing stronger applies, the new reason 'favourite_cuisine'
--     (shipped builds show no line for a reason they don't know). Same
--     signature, columns and order rules.
--
-- Every new function revokes execute from public, anon here (CLAUDE.md).

begin;

alter table public.profiles
  add column cuisine_families text[] not null default '{}'
    constraint profiles_cuisine_families_count
    check (cardinality(cuisine_families) <= 25);

grant select (cuisine_families), update (cuisine_families)
   on public.profiles to authenticated;

create function public.profiles_check_cuisine_families()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if exists (
    select 1 from unnest(new.cuisine_families) as s(slug)
    where not exists (select 1 from public.cuisine_families f where f.slug = s.slug)
  ) then
    raise exception 'unknown cuisine family in %', new.cuisine_families
      using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke execute on function public.profiles_check_cuisine_families() from public, anon;

create trigger profiles_check_cuisine_families
  before insert or update of cuisine_families on public.profiles
  for each row execute function public.profiles_check_cuisine_families();

create function public.get_member_cuisine_families(p_user_id uuid)
returns table (user_id uuid, cuisine_families text[])
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.cuisine_families
    from public.profiles p
    left join public.friendships f
      on (f.requester_id = auth.uid() and f.addressee_id = p.id)
      or (f.addressee_id = auth.uid() and f.requester_id = p.id)
   where auth.uid() is not null
     and p.id = p_user_id
     and (p.id = auth.uid()
          or ((f.status is null or f.status <> 'blocked')
              and (p.is_discoverable
                   or f.status = 'accepted'
                   or (f.status = 'pending' and f.requester_id = p.id))));
$$;

revoke execute on function public.get_member_cuisine_families(uuid) from public, anon;
grant execute on function public.get_member_cuisine_families(uuid) to authenticated;

-- Production's definition with the favourite cuisines added.
CREATE OR REPLACE FUNCTION public.get_explore_for_you_restaurants(p_limit integer DEFAULT 8, p_candidates uuid[] DEFAULT NULL::uuid[])
 RETURNS TABLE(restaurant_id uuid, score numeric, reason text, reason_ref text, reason_date date)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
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
  -- The home country the member gave in Edit profile (private, never
  -- shown): with fewer than three visits it stands in for the one their
  -- visits would show, so a new member sees places close to home.
  stated as (
    select p.home_country_code as code
    from public.profiles p where p.id = (select id from me)
  ),
  habit as (
    select case when h.total >= 3 or s.code is null then h.country_code
                else s.code end as home_country,
           case when h.total >= 3 then (h.total - h.n)::numeric / h.total < 0.25
                else s.code is not null end as stays_home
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
  -- Places friends suggested for the member's upcoming trips
  -- (20261102270000): first of all, with the friend's name.
  tips as (
    select t.entity_id, min(t.author_name) as author_name, min(t.start_date) as start_date
    from public.my_upcoming_trip_tips() t
    where t.entity_type = 'restaurant'
    group by t.entity_id
  ),
  interests as (
    select coalesce('fine_dining' = any (p.interests), false) as fine_dining
    from public.profiles p where p.id = (select id from me)
  ),
  -- About you interests that name a kind of cooking (20261102210000).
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
  -- The cuisines the member picked on their profile (20261102290000).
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
      tp.author_name as tip_author,
      tp.start_date as tip_date,
      tci.start_date as trip_city_date,
      tco.start_date as trip_country_date,
      lv.name as loved_name,
      ts.slug as taste_slug,
      ts.weight as taste_weight,
      itf.slug as interest_slug,
      fvf.slug as favourite_slug,
      coalesce((select h.stays_home and c.country_code = h.home_country from habit h), false) as at_home,
      (c.country_code in (select country_code from return_countries)) as return_country
    from candidates c
    left join tips tp on tp.entity_id = c.id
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
      s.id,
      (case when s.tip_author is not null then 200 else 0 end
       + case when s.trip_city_date is not null then 100
            when s.trip_country_date is not null then 40 else 0 end
       + case when s.loved_name is not null then 15 else 0 end
       + 8 * least(coalesce(s.taste_weight, 0), 3)
       + case when s.interest_slug is not null then 12 else 0 end
       + case when s.favourite_slug is not null then 16 else 0 end
       + case when s.at_home then 20 else 0 end
       + case when s.return_country then 12 else 0 end
      )::numeric as personal,
      (s.stars * (case when (select fine_dining from interests) then 5 else 3 end)
       + case when s.worlds_50_best_rank is not null then 4 else 0 end)::numeric as quality,
      case
        when s.tip_author is not null then 'trip_tip'
        when s.trip_city_date is not null then 'trip_city'
        when s.trip_country_date is not null then 'trip_country'
        when s.loved_name is not null then 'loved'
        when s.taste_slug is not null then 'cuisine'
        when s.favourite_slug is not null then 'favourite_cuisine'
        when s.interest_slug is not null then 'interest'
        when s.at_home then 'home'
        when s.return_country then 'country'
      end as reason,
      case
        when s.tip_author is not null then s.tip_author
        when s.trip_city_date is not null then (
          select ci.name from public.cities ci where ci.id = s.city_id)
        when s.trip_country_date is not null then s.country_code
        when s.loved_name is not null then s.loved_name
        when s.taste_slug is not null then (
          select cf.name from public.cuisine_families cf where cf.slug = s.taste_slug)
        when s.favourite_slug is not null then (
          select cf.name from public.cuisine_families cf where cf.slug = s.favourite_slug)
        when s.interest_slug is not null then (
          select cf.name from public.cuisine_families cf where cf.slug = s.interest_slug)
        when s.at_home or s.return_country then s.country_code
      end as reason_ref,
      coalesce(s.tip_date, s.trip_city_date, s.trip_country_date) as reason_date,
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
$function$;

revoke execute on function public.get_explore_for_you_restaurants(integer, uuid[]) from public, anon;
grant execute on function public.get_explore_for_you_restaurants(integer, uuid[]) to authenticated;

commit;
