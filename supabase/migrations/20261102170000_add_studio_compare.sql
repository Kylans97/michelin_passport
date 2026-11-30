-- Studio: each headline number for this period and the period before, so
-- Studio can show "up 18% on the 30 days before". Asked for by the product
-- owner on 2026-11-30 ("Kunnen we Mantelier studio met daar hoe we de data
-- laten zien professionaliseren?"), who chose this RPC over working the
-- comparison out in the browser ("Yes, with RPC change"): only the server
-- can count distinct active members in the period before, and only the
-- server can reach back past 365 days for the 12-month comparison.
-- Written 2026-11-30 on claude/studio-polish; the number is sort order,
-- the next after 20261102160000, the highest on any branch.
--
-- admin_studio_compare(p_days) returns
--   { days, since, previous_since, current: {...}, previous: {...} }
-- where current covers [now - p_days, now) and previous the same number of
-- days just before it, [now - 2 * p_days, now - p_days). Both carry the
-- same keys, each counted exactly as the matching "_in_period" number in
-- admin_studio_report / admin_studio_features_report:
--   members_at_end   members who had joined by the end of the window
--   new_members      profiles created
--   active_members   distinct members who did anything recorded
--                    (app_usage_events, venue_page_opens, venue_link_clicks,
--                    the same "activity" as admin_studio_report)
--   visits           visits whose visited_on falls in the window (current
--                    is open-ended upwards, like visits_in_period)
--   screen_opens, searches, filter_changes
--   venue_opens, venue_visitors, venue_taps, new_follows
--   event_opens
--   wishlist_added   wishlist rows added in the window and still saved
--   trips_planned    planned trips created
--   wines_added, wine_members
--   estate_visits, journey_travels
--   friendships      friendships accepted
--   news_opens, news_readers
--
-- A new function rather than a change to the two reports, so neither of
-- them, nor the Studio that reads them today, changes at all. Additive.
--
-- Counts only, never a person. Who may call it is the same as the other
-- Studio reports: an admin whose session passed two-step sign-in, the aal
-- check first so a password-only session gets 'mfa_required'.
--
-- No new table, no new tracking: it reads what the app already records.

create function public.admin_studio_compare(p_days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_days   integer := least(greatest(coalesce(p_days, 30), 1), 365);
  v_now    timestamptz := now();
  v_since  timestamptz;
  v_prev   timestamptz;
  v_result jsonb;
begin
  if coalesce(auth.jwt() ->> 'aal', 'aal1') <> 'aal2' then
    raise exception 'mfa_required' using errcode = '42501';
  end if;
  if not public.is_admin() then
    raise exception 'not_admin' using errcode = '42501';
  end if;

  v_since := v_now - make_interval(days => v_days);
  v_prev  := v_since - make_interval(days => v_days);

  with
  windows as (
    -- "upper" is exclusive. The current window's date-based counts are
    -- open-ended upwards (visited_on >= start), like the existing reports.
    select 'current'::text as name, v_since as lo, null::timestamptz as hi
    union all
    select 'previous', v_prev, v_since
  ),
  activity as (
    select user_id, occurred_at as at from public.app_usage_events
    union all
    select user_id, opened_at from public.venue_page_opens
    union all
    select user_id, clicked_at from public.venue_link_clicks
  ),
  wines as (
    select user_id, created_at from public.visit_wines
    union all
    select user_id, created_at from public.cellar_wines
  ),
  counted as (
    select w.name, jsonb_build_object(
      'members_at_end', (select count(*) from public.profiles p
                          where p.created_at < coalesce(w.hi, v_now)),
      'new_members',    (select count(*) from public.profiles p
                          where p.created_at >= w.lo and p.created_at < coalesce(w.hi, 'infinity')),
      'active_members', (select count(distinct a.user_id) from activity a
                          where a.at >= w.lo and a.at < coalesce(w.hi, 'infinity')),
      'visits',         (select count(*) from public.visits v
                          where v.visited_on >= (w.lo at time zone 'utc')::date
                            and (w.hi is null or v.visited_on < (w.hi at time zone 'utc')::date)),
      'screen_opens',   (select count(*) from public.app_usage_events u
                          where u.event_name = 'screen_opened'
                            and u.occurred_at >= w.lo and u.occurred_at < coalesce(w.hi, 'infinity')),
      'searches',       (select count(*) from public.app_usage_events u
                          where u.event_name = 'explore_search_performed'
                            and u.occurred_at >= w.lo and u.occurred_at < coalesce(w.hi, 'infinity')),
      'filter_changes', (select count(*) from public.app_usage_events u
                          where u.event_name = 'explore_filter_applied'
                            and u.occurred_at >= w.lo and u.occurred_at < coalesce(w.hi, 'infinity')),
      'venue_opens',    (select count(*) from public.venue_page_opens o
                          where o.opened_at >= w.lo and o.opened_at < coalesce(w.hi, 'infinity')),
      'venue_visitors', (select count(distinct o.user_id) from public.venue_page_opens o
                          where o.opened_at >= w.lo and o.opened_at < coalesce(w.hi, 'infinity')),
      'venue_taps',     (select count(*) from public.venue_link_clicks c
                          where c.clicked_at >= w.lo and c.clicked_at < coalesce(w.hi, 'infinity')),
      'new_follows',    (select count(*) from public.follows_restaurants f
                          where f.created_at >= w.lo and f.created_at < coalesce(w.hi, 'infinity'))
                      + (select count(*) from public.follows_hotels f
                          where f.created_at >= w.lo and f.created_at < coalesce(w.hi, 'infinity'))
                      + (select count(*) from public.follows_private_chefs f
                          where f.created_at >= w.lo and f.created_at < coalesce(w.hi, 'infinity')),
      'event_opens',    (select count(*) from public.app_usage_events u
                          where u.event_name = 'event_opened'
                            and u.occurred_at >= w.lo and u.occurred_at < coalesce(w.hi, 'infinity')),
      'wishlist_added', (select count(*) from public.wishlist x
                          where x.added_at >= w.lo and x.added_at < coalesce(w.hi, 'infinity')),
      'trips_planned',  (select count(*) from public.planned_trips t
                          where t.created_at >= w.lo and t.created_at < coalesce(w.hi, 'infinity')),
      'wines_added',    (select count(*) from wines x
                          where x.created_at >= w.lo and x.created_at < coalesce(w.hi, 'infinity')),
      'wine_members',   (select count(distinct x.user_id) from wines x
                          where x.created_at >= w.lo and x.created_at < coalesce(w.hi, 'infinity')),
      'estate_visits',  (select count(*) from public.vineyard_visits v
                          where v.visited_on >= (w.lo at time zone 'utc')::date
                            and (w.hi is null or v.visited_on < (w.hi at time zone 'utc')::date)),
      'journey_travels',(select count(*) from public.journey_travels j
                          where j.departed_on >= (w.lo at time zone 'utc')::date
                            and (w.hi is null or j.departed_on < (w.hi at time zone 'utc')::date)),
      'friendships',    (select count(*) from public.friendships f
                          where f.status = 'accepted'
                            and f.responded_at >= w.lo and f.responded_at < coalesce(w.hi, 'infinity')),
      'news_opens',     (select count(*) from public.news_article_opens o
                          where o.opened_at >= w.lo and o.opened_at < coalesce(w.hi, 'infinity')),
      'news_readers',   (select count(distinct o.user_id) from public.news_article_opens o
                          where o.opened_at >= w.lo and o.opened_at < coalesce(w.hi, 'infinity'))
    ) as doc
    from windows w
  )
  select jsonb_build_object(
    'days',           v_days,
    'generated_at',   v_now,
    'since',          v_since,
    'previous_since', v_prev,
    'current',        (select doc from counted where name = 'current'),
    'previous',       (select doc from counted where name = 'previous')
  ) into v_result;

  return v_result;
end;
$$;

-- CLAUDE.md: every new SECURITY DEFINER function revokes from public and
-- anon in the migration that creates it. The function checks is_admin()
-- and aal2 itself; authenticated keeps execute so an admin can call it.
revoke execute on function public.admin_studio_compare(integer) from public, anon;
grant execute on function public.admin_studio_compare(integer) to authenticated;
