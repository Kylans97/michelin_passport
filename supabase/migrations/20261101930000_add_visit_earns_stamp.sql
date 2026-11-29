-- Which visits earn a Passport stamp.
--
-- Written 2026-11-29. Product owner, 2026-11-29: "Voor restaurants die
-- niet in de world 50 best zitten en of geen michelin ster hebben krijg je
-- geen stempel in je paspoort. We moeten wel een manier vinden om
-- makkelijk alle restaurants die iemand bezocht heeft terug te vinden."
-- Decided the same day: judged "At the visit"; hotels, events, journeys and
-- wine estates "Keep as they are".
--
-- A restaurant visit earns a stamp when, at the visit:
--   * it held a MICHELIN star: stars_at_visit >= 1 (frozen per visit by
--     20261101450000), or
--   * it was on World's 50 Best (1 to 100) in the visit's year or the year
--     before: each list is published mid-year, so a visit early in a year
--     still falls under the previous year's list, or
--   * it was in the World's 50 Best hall of fame ("Best of the Best") by
--     the visit's year.
-- Every hotel stay keeps its stamp. Gault&Millau and the Mantelier
-- Selection alone do not earn one; the visit itself is kept and shown in
-- the Visited list.
--
-- earns_stamp(visits) is a computed column: the app and the website select
-- `earns_stamp` with the visit, so they share this one rule. Not SECURITY
-- DEFINER: it runs with the caller's own rights, reading only the visit
-- the caller already has and the world-readable worlds_50_best. Nothing is
-- stored and no row changes; a shipped build that doesn't select it keeps
-- stamping every visit, exactly as before.

begin;

create function public.earns_stamp(v public.visits)
returns boolean
language sql
stable
set search_path = public
as $$
  select v.entity_type <> 'restaurant'
      or coalesce(v.stars_at_visit, 0) >= 1
      or exists (
        select 1
          from public.worlds_50_best w
         where w.restaurant_id = v.entity_id
           and (
             (w.list_type in ('top_50', 'extended_51_100')
               and w.year between extract(year from v.visited_on)::int - 1
                              and extract(year from v.visited_on)::int)
             or (w.list_type = 'hall_of_fame'
               and w.year <= extract(year from v.visited_on)::int)
           )
      );
$$;

comment on function public.earns_stamp(public.visits) is
  'True when this visit earns a Passport stamp: every hotel stay; a restaurant '
  'visit with a MICHELIN star at the visit, or on World''s 50 Best (1 to 100) '
  'in the visit''s year or the year before, or in its hall of fame by then. '
  '20261101930000.';

revoke execute on function public.earns_stamp(public.visits) from public, anon;
grant execute on function public.earns_stamp(public.visits) to authenticated;

commit;
