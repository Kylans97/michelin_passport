-- CONCIERGE FOUNDATION: venue features, moods, and the suggestions function
--
-- Written 2026-12-04. The filename is a sequence number, the next after
-- 20261102380000. NOT APPLIED: needs the product owner's go-ahead.
-- Plans: docs/Architecture/CONCIERGE_PLAN.md and
-- docs/Architecture/MOOD_SEARCH_PLAN.md.
--
-- Product owner, 2026-12-04: "I want to do all the prep work for the
-- concierge service ... a full screen discover just asking a few
-- questions with tappable options with different moods they can press,
-- like different kitchens they can select + location and that we give a
-- few restaurant options", and "then we have to make an algorithm, use
-- reviews of people in the app, what their friends recommended, and
-- more". No booking on the member's behalf and no availability yet.
--
-- 1. concierge_moods: the eight moods, their labels and order.
-- 2. venue_feature_kinds and venue_features: checkable features of a
--    venue (a fireplace, a sommelier, a bar open after dinner), one row
--    per venue and feature, each with its source, URL, date and who set
--    it. A trigger checks the value against the feature's kind. World
--    readable like the catalogue; written only with service_role (no
--    client write policy), until a reviewed venue path exists.
-- 3. venue_mood_overrides: an editor adds or removes a mood by hand, with
--    a reason. Same access.
-- 4. restaurant_moods: the moods each open restaurant fits, from the rules
--    in MOOD_SEARCH_PLAN.md plus the overrides. A view, so a rule can
--    change without touching data. Unknown features never make a match.
-- 5. member_dietary_preferences: a member's own dietary preference
--    (vegetarian or vegan for now, the two the catalogue can honour).
--    Readable and writable only by the member: not on the profile, which
--    friends can read. Product owner, 2026-12-04: "it should also use
--    where the user already dined and what interest they have in cuisines
--    and the dietary restrictions they have".
-- 6. get_concierge_suggestions(...): filters (mood, cuisine families,
--    place, vegetarian or vegan, by default from the member's own
--    preference), then ranks by friends, members, fit (where the member
--    already dined and loved it, their usual level, their cuisine families
--    and interests), guides, readiness and freshness, and returns a few
--    places with one reason each. SECURITY DEFINER because members' totals span rows the
--    caller cannot read; it returns places, scores and a reason, never
--    another member's rows. Private visits are never read. A non-friend
--    count is never below 3. Execute revoked from public and anon here,
--    granted to authenticated.

begin;

-- ── 1. concierge_moods ───────────────────────────────────────────────

create table public.concierge_moods (
  slug     text primary key,
  label    text not null,
  position smallint not null unique
);

insert into public.concierge_moods (slug, label, position) values
  ('celebrate',          'Celebrate',          1),
  ('date_night',         'Date night',         2),
  ('cosy_night',         'Cosy night',         3),
  ('wine_first',         'Wine first',         4),
  ('something_new',      'Something new',      5),
  ('easy_weeknight',     'Easy weeknight',     6),
  ('worth_the_journey',  'Worth the journey',  7),
  ('cocktails_dance',    'Cocktails & dance',  8);

alter table public.concierge_moods enable row level security;
create policy concierge_moods_read on public.concierge_moods
  for select to anon, authenticated using (true);
revoke all on table public.concierge_moods from public, anon, authenticated;
grant select on public.concierge_moods to anon, authenticated;

-- ── 2. venue_feature_kinds and venue_features ────────────────────────

create table public.venue_feature_kinds (
  feature    text primary key,
  value_kind text not null check (value_kind in ('yes_no', 'choice', 'number', 'days', 'text')),
  choices    text[]
);

insert into public.venue_feature_kinds (feature, value_kind, choices) values
  ('room_size',            'choice', array['intimate', 'medium', 'large']),
  ('candlelit',            'yes_no', null),
  ('fireplace',            'yes_no', null),
  ('warm_interior',        'yes_no', null),
  ('terrace',              'yes_no', null),
  ('noise',                'choice', array['quiet', 'lively']),
  ('bar_seating',          'yes_no', null),
  ('chefs_table',          'yes_no', null),
  ('private_room',         'yes_no', null),
  ('max_group',            'number', null),
  ('sommelier',            'yes_no', null),
  ('wine_list_size',       'choice', array['small', 'medium', 'large']),
  ('natural_wine_focus',   'yes_no', null),
  ('cocktail_bar',         'yes_no', null),
  ('bar_after_dinner',     'yes_no', null),
  ('music_nights',         'days',   null),
  ('dj',                   'yes_no', null),
  ('a_la_carte',           'yes_no', null),
  ('short_menu',           'yes_no', null),
  ('walk_ins',             'yes_no', null),
  ('celebrations_welcome', 'yes_no', null),
  ('celebration_touch',    'text',   null),
  ('worth_the_journey',    'yes_no', null),
  ('fully_vegetarian',     'yes_no', null),
  ('fully_vegan',          'yes_no', null),
  ('vegetarian_menu',      'yes_no', null),
  ('vegan_menu',           'yes_no', null),
  ('vegetarian_on_request', 'yes_no', null);

alter table public.venue_feature_kinds enable row level security;
create policy venue_feature_kinds_read on public.venue_feature_kinds
  for select to anon, authenticated using (true);
revoke all on table public.venue_feature_kinds from public, anon, authenticated;
grant select on public.venue_feature_kinds to anon, authenticated;

create table public.venue_features (
  venue_type text not null check (venue_type in ('restaurant', 'hotel', 'event', 'vineyard', 'private_chef')),
  venue_id   uuid not null,
  feature    text not null references public.venue_feature_kinds (feature),
  value      text not null check (length(btrim(value)) > 0),
  source     text not null check (source in ('site', 'editorial', 'venue', 'member', 'guide')),
  source_url text,
  checked_on date not null,
  set_by     text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (venue_type, venue_id, feature)
);

create index venue_features_feature_idx on public.venue_features (feature, value);

create or replace function public.check_venue_feature_value()
returns trigger
language plpgsql
set search_path to ''
as $$
declare
  k public.venue_feature_kinds%rowtype;
begin
  select * into k from public.venue_feature_kinds where feature = new.feature;
  if k.value_kind = 'yes_no' and new.value not in ('yes', 'no') then
    raise exception 'venue feature %: % is not yes or no', new.feature, new.value;
  elsif k.value_kind = 'choice' and not (new.value = any (k.choices)) then
    raise exception 'venue feature %: % is not one of %', new.feature, new.value, k.choices;
  elsif k.value_kind = 'number' and new.value !~ '^[1-9][0-9]{0,3}$' then
    raise exception 'venue feature %: % is not a number', new.feature, new.value;
  elsif k.value_kind = 'days'
        and new.value !~ '^(Mon|Tue|Wed|Thu|Fri|Sat|Sun)(,(Mon|Tue|Wed|Thu|Fri|Sat|Sun))*$' then
    raise exception 'venue feature %: % is not a list of days', new.feature, new.value;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke execute on function public.check_venue_feature_value() from public, anon;

create trigger venue_features_check_value
  before insert or update on public.venue_features
  for each row execute function public.check_venue_feature_value();

alter table public.venue_features enable row level security;
create policy venue_features_read on public.venue_features
  for select to anon, authenticated using (true);
revoke all on table public.venue_features from public, anon, authenticated;
grant select on public.venue_features to anon, authenticated;

-- ── 3. venue_mood_overrides ──────────────────────────────────────────

create table public.venue_mood_overrides (
  venue_type text not null check (venue_type in ('restaurant', 'hotel', 'event', 'vineyard', 'private_chef')),
  venue_id   uuid not null,
  mood       text not null references public.concierge_moods (slug),
  action     text not null check (action in ('add', 'remove')),
  reason     text not null check (length(btrim(reason)) > 0),
  set_by     text not null,
  set_on     date not null default current_date,
  primary key (venue_type, venue_id, mood)
);

alter table public.venue_mood_overrides enable row level security;
create policy venue_mood_overrides_read on public.venue_mood_overrides
  for select to anon, authenticated using (true);
revoke all on table public.venue_mood_overrides from public, anon, authenticated;
grant select on public.venue_mood_overrides to anon, authenticated;

-- ── 4. restaurant_moods ──────────────────────────────────────────────
--
-- The rules of MOOD_SEARCH_PLAN.md, as written there. A feature counts
-- only when it is 'yes' (or the named choice); unknown never matches. A
-- "not" condition (Date night: not large and lively; Cosy night: not
-- large) passes when the feature is unknown, since it only rules out.

create view public.restaurant_moods
with (security_invoker = true) as
with f as (
  select venue_id as restaurant_id,
         max(value) filter (where feature = 'room_size')            as room_size,
         max(value) filter (where feature = 'candlelit')            as candlelit,
         max(value) filter (where feature = 'fireplace')            as fireplace,
         max(value) filter (where feature = 'warm_interior')        as warm_interior,
         max(value) filter (where feature = 'noise')                as noise,
         max(value) filter (where feature = 'private_room')         as private_room,
         max(value) filter (where feature = 'sommelier')            as sommelier,
         max(value) filter (where feature = 'wine_list_size')       as wine_list_size,
         max(value) filter (where feature = 'natural_wine_focus')   as natural_wine_focus,
         max(value) filter (where feature = 'cocktail_bar')         as cocktail_bar,
         max(value) filter (where feature = 'bar_after_dinner')     as bar_after_dinner,
         max(value) filter (where feature = 'music_nights')         as music_nights,
         max(value) filter (where feature = 'dj')                   as dj,
         max(value) filter (where feature = 'a_la_carte')           as a_la_carte,
         max(value) filter (where feature = 'short_menu')           as short_menu,
         max(value) filter (where feature = 'walk_ins')             as walk_ins,
         max(value) filter (where feature = 'celebrations_welcome') as celebrations_welcome,
         max(value) filter (where feature = 'worth_the_journey')    as worth_the_journey
    from public.venue_features
   where venue_type = 'restaurant'
   group by venue_id
),
b as (
  select r.id,
         coalesce(r.michelin_stars, 0) as stars,
         r.opened_on,
         r.opened_on_precision,
         exists (select 1 from public.editorial_selections s
                  where s.restaurant_id = r.id and s.removed_on is null) as in_selection,
         (r.property_name is not null
          or exists (select 1 from public.hotel_restaurants hr where hr.restaurant_id = r.id)) as in_hotel,
         (select min(pb.band) from public.restaurant_price_bands pb where pb.restaurant_id = r.id) as band,
         exists (select 1 from public.restaurant_prices p
                  where p.restaurant_id = r.id and p.kind = 'dinner_menu' and p.courses >= 6) as tasting_menu,
         exists (select 1 from public.restaurant_prices p
                  where p.restaurant_id = r.id and p.kind = 'pairing') as pairing,
         exists (select 1 from public.worlds_50_best w
                  where w.restaurant_id = r.id
                    and w.list_type in ('top_50', 'extended_51_100')
                    and w.year = (select max(w2.year) from public.worlds_50_best w2
                                   where w2.list_type = 'top_50')) as on_50_best,
         (select count(distinct h.weekday) from public.restaurant_opening_hours h
           where h.restaurant_id = r.id and h.weekday between 1 and 4
             and (h.closes_at >= time '19:00' or h.closes_at < time '05:00')) as weeknight_evenings,
         exists (select 1 from public.restaurant_booking_windows bw
                  where bw.restaurant_id = r.id and bw.kind = 'rolling'
                    and bw.rolling_unit = 'day' and bw.rolling_amount <= 14) as books_within_two_weeks
    from public.restaurants r
   where coalesce(r.status, 'open') = 'open'
     and (r.starts_on is null or r.starts_on <= current_date)
),
rules as (
  select b.id as restaurant_id, m.mood
    from b
    left join f on f.restaurant_id = b.id
   cross join lateral (values
     ('celebrate',
        b.tasting_menu and (b.stars >= 1 or b.in_selection)
        and (f.private_room = 'yes' or f.celebrations_welcome = 'yes' or b.band >= 3)),
     ('date_night',
        (f.room_size = 'intimate' or f.noise = 'quiet')
        and (f.candlelit = 'yes' or b.in_hotel)
        and not (coalesce(f.room_size, '') = 'large' and coalesce(f.noise, '') = 'lively')),
     ('cosy_night',
        f.warm_interior = 'yes' and (f.fireplace = 'yes' or f.candlelit = 'yes')
        and coalesce(f.room_size, '') <> 'large'),
     ('wine_first',
        f.sommelier = 'yes'
        and (b.pairing or f.wine_list_size = 'large' or f.natural_wine_focus = 'yes')),
     ('something_new',
        b.opened_on >= current_date - interval '12 months'
        and b.opened_on_precision in ('day', 'month')),
     ('easy_weeknight',
        b.weeknight_evenings >= 2
        and (f.a_la_carte = 'yes' or f.short_menu = 'yes')
        and (f.walk_ins = 'yes' or b.books_within_two_weeks)
        and b.band between 1 and 3),
     ('worth_the_journey',
        b.stars = 3 or b.on_50_best or f.worth_the_journey = 'yes'),
     ('cocktails_dance',
        f.cocktail_bar = 'yes'
        and (f.bar_after_dinner = 'yes' or f.music_nights is not null or f.dj = 'yes'))
   ) as m(mood, fits)
   where coalesce(m.fits, false)
)
select r.restaurant_id, r.mood, 'rule'::text as source
  from rules r
 where not exists (select 1 from public.venue_mood_overrides o
                    where o.venue_type = 'restaurant' and o.venue_id = r.restaurant_id
                      and o.mood = r.mood and o.action = 'remove')
union
select o.venue_id, o.mood, 'editorial'::text
  from public.venue_mood_overrides o
  join public.restaurants r on r.id = o.venue_id
 where o.venue_type = 'restaurant' and o.action = 'add'
   and coalesce(r.status, 'open') = 'open';

revoke all on table public.restaurant_moods from public, anon, authenticated;
grant select on public.restaurant_moods to anon, authenticated;

-- ── 5. member_dietary_preferences ─────────────────────────────────────

create table public.member_dietary_preferences (
  user_id    uuid primary key references public.profiles (id) on delete cascade,
  diet       text not null check (diet in ('vegetarian', 'vegan')),
  updated_at timestamptz not null default now()
);

alter table public.member_dietary_preferences enable row level security;
create policy member_dietary_preferences_own on public.member_dietary_preferences
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
revoke all on table public.member_dietary_preferences from public, anon, authenticated;
grant select, insert, update, delete on public.member_dietary_preferences to authenticated;

-- ── 6. get_concierge_suggestions ─────────────────────────────────────
--
-- Weights (CONCIERGE_PLAN.md, a starting point): friends 0.30, members
-- 0.20, fit 0.20, guides 0.15, ready 0.10, fresh 0.05, availability 0
-- (no source yet). Then: places the caller visited in the last twelve
-- months count a third, and at most two per main cuisine family.
--
-- reason_kind, strongest first: friend_recommended (reason_ref = the
-- friend's user id), friends_loved (ref = one friend, value = how many),
-- members_rate (value = the members' rating, from 3 visits), like_loved
-- (ref = the member's own loved restaurant of the same cuisine), mood (ref =
-- the mood), stars (value), worlds_50_best, selection, opened (ref = the
-- opening date). The app turns these into one short line.

create or replace function public.get_concierge_suggestions(
  p_mood            text    default null,
  p_cuisine_families text[] default null,
  p_city_id         uuid    default null,
  p_country_code    text    default null,
  p_lat             double precision default null,
  p_lng             double precision default null,
  p_radius_km       numeric default 40,
  p_vegetarian      boolean default null,
  p_vegan           boolean default null,
  p_limit           integer default 5
)
returns table (
  venue_type   text,
  venue_id     uuid,
  score        numeric,
  reason_kind  text,
  reason_ref   text,
  reason_value numeric
)
language plpgsql
stable
security definer
set search_path to ''
as $$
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
      exists (select 1 from public.restaurant_opening_hours h where h.restaurant_id = c.id) as has_hours,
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
$$;

revoke execute on function public.get_concierge_suggestions(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer) from public, anon;
grant execute on function public.get_concierge_suggestions(text, text[], uuid, text, double precision, double precision, numeric, boolean, boolean, integer) to authenticated;

commit;
