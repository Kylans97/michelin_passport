-- CONCIERGE: MEASUREMENT, VENUE-SET FEATURES AND VISIT MOODS
--
-- Written 2026-12-04. The filename is a sequence number, the next after
-- 20261102390000. NOT APPLIED: needs the product owner's go-ahead.
-- Plan: docs/Architecture/CONCIERGE_PLAN.md ("What I'd do first" and the
-- measurements). Product owner, 2026-12-04: "let's start with your four
-- points on how to make it work + set the measurements in place."
--
-- 1. set_venue_features(venue_type, venue_id, features jsonb): a venue's
--    active manager states its own features (a fireplace, a sommelier, a
--    bar after dinner). Live at once, like a venue's opening hours: the
--    venue's own word is the source (CLAUDE.md, venue-supplied content),
--    so it replaces what our research or editors wrote for that feature.
--    Every change is logged in venue_feature_changes. worth_the_journey
--    stays editorial and cannot be set by a venue. SECURITY DEFINER, since
--    venue_features has no client write; it checks
--    is_active_venue_manager() itself. Execute revoked from public and anon.
-- 2. visit_moods: after a visit, a member may say what the evening was
--    like, in the mood words. Readable and writable only by the member;
--    counted later only as anonymous totals.
-- 3. concierge_requests and concierge_outcomes: what a member asked the
--    concierge (mood, cuisine families, place, diet), what came back (the
--    venues in order) and what they did with it (opened, saved, booking
--    opened, shared). The member's own rows only; nothing typed is stored.
--    Pruned with the rest of usage after 24 months (prune_usage_records
--    below gains two sections; its body is otherwise production's, read
--    back with pg_get_functiondef on 2026-12-04).
-- 4. admin_get_concierge_metrics(days): the numbers to steer by, for
--    admins only (is_admin, so two-step sign-in): requests, answered and
--    empty rates, moods asked, open, save, booking and share rates, visits
--    within 30 days of a suggestion, new members' first-week activation,
--    weekly active members and week-over-week return. Totals only.

begin;

-- ── 1. Features set by the venue ──────────────────────────────────────

create table public.venue_feature_changes (
  id          uuid primary key default gen_random_uuid(),
  venue_type  text not null,
  venue_id    uuid not null,
  feature     text not null,
  old_value   text,
  new_value   text,
  old_source  text,
  changed_by  uuid references public.profiles (id) on delete set null,
  changed_at  timestamptz not null default now()
);

create index venue_feature_changes_venue_idx on public.venue_feature_changes (venue_type, venue_id, changed_at desc);

alter table public.venue_feature_changes enable row level security;
create policy venue_feature_changes_admin_read on public.venue_feature_changes
  for select to authenticated using (public.is_admin());
revoke all on table public.venue_feature_changes from public, anon, authenticated;
grant select on public.venue_feature_changes to authenticated;

create or replace function public.set_venue_features(
  p_venue_type text,
  p_venue_id   uuid,
  p_features   jsonb
)
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_user    uuid := auth.uid();
  v_key     text;
  v_value   text;
  v_old     public.venue_features%rowtype;
  v_changed integer := 0;
begin
  if v_user is null then
    raise exception 'not signed in';
  end if;
  if p_venue_type not in ('restaurant', 'hotel', 'private_chef') then
    raise exception 'unknown venue type %', p_venue_type;
  end if;
  if not public.is_active_venue_manager(p_venue_type, p_venue_id) then
    raise exception 'not a manager of this venue';
  end if;
  if jsonb_typeof(p_features) <> 'object' then
    raise exception 'features must be an object of feature: value';
  end if;

  for v_key, v_value in select key, value #>> '{}' from jsonb_each(p_features) loop
    if not exists (select 1 from public.venue_feature_kinds k where k.feature = v_key)
       or v_key = 'worth_the_journey' then
      raise exception 'feature % cannot be set by a venue', v_key;
    end if;

    select * into v_old from public.venue_features f
     where f.venue_type = p_venue_type and f.venue_id = p_venue_id and f.feature = v_key;

    if v_value is null or btrim(v_value) = '' then
      -- "I'd rather not say" or "unknown": the venue's word removes ours too.
      if found then
        delete from public.venue_features f
         where f.venue_type = p_venue_type and f.venue_id = p_venue_id and f.feature = v_key;
        insert into public.venue_feature_changes (venue_type, venue_id, feature, old_value, new_value, old_source, changed_by)
        values (p_venue_type, p_venue_id, v_key, v_old.value, null, v_old.source, v_user);
        v_changed := v_changed + 1;
      end if;
      continue;
    end if;

    if found and v_old.value = btrim(v_value) and v_old.source = 'venue' then
      continue;
    end if;

    -- The trigger on venue_features checks the value against its kind.
    insert into public.venue_features (venue_type, venue_id, feature, value, source, source_url, checked_on, set_by)
    values (p_venue_type, p_venue_id, v_key, btrim(v_value), 'venue', null, current_date, v_user::text)
    on conflict (venue_type, venue_id, feature) do update
      set value = excluded.value, source = 'venue', source_url = null,
          checked_on = current_date, set_by = excluded.set_by;

    insert into public.venue_feature_changes (venue_type, venue_id, feature, old_value, new_value, old_source, changed_by)
    values (p_venue_type, p_venue_id, v_key, v_old.value, btrim(v_value), v_old.source, v_user);
    v_changed := v_changed + 1;
  end loop;

  return v_changed;
end;
$$;

revoke execute on function public.set_venue_features(text, uuid, jsonb) from public, anon;
grant execute on function public.set_venue_features(text, uuid, jsonb) to authenticated;

-- ── 2. visit_moods ────────────────────────────────────────────────────

create table public.visit_moods (
  visit_id   uuid not null references public.visits (id) on delete cascade,
  mood       text not null references public.concierge_moods (slug),
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (visit_id, mood)
);

create index visit_moods_user_idx on public.visit_moods (user_id);

alter table public.visit_moods enable row level security;
create policy visit_moods_own on public.visit_moods
  for all to authenticated
  using (user_id = auth.uid())
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.visits v where v.id = visit_id and v.user_id = auth.uid())
  );
revoke all on table public.visit_moods from public, anon, authenticated;
grant select, insert, delete on public.visit_moods to authenticated;

-- ── 3. concierge_requests and concierge_outcomes ─────────────────────

create table public.concierge_requests (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  asked_at        timestamptz not null default now(),
  mood            text references public.concierge_moods (slug),
  cuisine_families text[] not null default '{}' check (cardinality(cuisine_families) <= 25),
  place_kind      text not null check (place_kind in ('near', 'city', 'trip', 'country', 'anywhere')),
  city_id         uuid,
  country_code    text check (country_code ~ '^[A-Z]{2}$'),
  vegetarian      boolean not null default false,
  vegan           boolean not null default false,
  result_ids      uuid[] not null default '{}' check (cardinality(result_ids) <= 10),
  result_count    smallint generated always as (cardinality(result_ids)) stored
);

create index concierge_requests_asked_idx on public.concierge_requests (asked_at desc);
create index concierge_requests_user_idx on public.concierge_requests (user_id, asked_at desc);

alter table public.concierge_requests enable row level security;
create policy concierge_requests_own_read on public.concierge_requests
  for select to authenticated using (user_id = auth.uid());
create policy concierge_requests_own_insert on public.concierge_requests
  for insert to authenticated with check (user_id = auth.uid());
revoke all on table public.concierge_requests from public, anon, authenticated;
grant select, insert on public.concierge_requests to authenticated;

create table public.concierge_outcomes (
  id          uuid primary key default gen_random_uuid(),
  request_id  uuid not null references public.concierge_requests (id) on delete cascade,
  user_id     uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  venue_type  text not null check (venue_type in ('restaurant', 'hotel', 'event', 'vineyard', 'private_chef')),
  venue_id    uuid not null,
  rank        smallint check (rank between 1 and 10),
  action      text not null check (action in ('opened', 'saved', 'booking_opened', 'shared')),
  occurred_at timestamptz not null default now()
);

create index concierge_outcomes_request_idx on public.concierge_outcomes (request_id);
create index concierge_outcomes_occurred_idx on public.concierge_outcomes (occurred_at desc);

alter table public.concierge_outcomes enable row level security;
create policy concierge_outcomes_own_read on public.concierge_outcomes
  for select to authenticated using (user_id = auth.uid());
create policy concierge_outcomes_own_insert on public.concierge_outcomes
  for insert to authenticated with check (
    user_id = auth.uid()
    and exists (select 1 from public.concierge_requests r where r.id = request_id and r.user_id = auth.uid())
  );
revoke all on table public.concierge_outcomes from public, anon, authenticated;
grant select, insert on public.concierge_outcomes to authenticated;

-- ── Pruning: production's prune_usage_records plus two sections ──────

CREATE OR REPLACE FUNCTION public.prune_usage_records()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cut_24 timestamptz := date_trunc('month', now()) - interval '24 months';
  v_cut_13 date := (date_trunc('month', now()) - interval '13 months')::date;
  v_deleted jsonb := '{}'::jsonb;
  v_n bigint;
begin
  -- venue_page_opens
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'venue_page_open', venue_type, venue_id, source,
         date_trunc('month', opened_at)::date, count(*), count(distinct user_id)
  from public.venue_page_opens where opened_at < v_cut_24
  group by 2, 3, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.venue_page_opens where opened_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('venue_page_opens', v_n);

  -- venue_link_clicks
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'venue_link_click', venue_type, venue_id, destination,
         date_trunc('month', clicked_at)::date, count(*), count(distinct user_id)
  from public.venue_link_clicks where clicked_at < v_cut_24
  group by 2, 3, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.venue_link_clicks where clicked_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('venue_link_clicks', v_n);

  -- app_usage_events: the event, per screen or source, per event
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select event_name, case when event_id is not null then 'event' end, event_id,
         coalesce(screen, source),
         date_trunc('month', occurred_at)::date, count(*), count(distinct user_id)
  from public.app_usage_events where occurred_at < v_cut_24
  group by 1, 2, 3, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.app_usage_events where occurred_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('app_usage_events', v_n);

  -- news_article_opens
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'news_article_open', 'news_article', article_id, null,
         date_trunc('month', opened_at)::date, count(*), count(distinct user_id)
  from public.news_article_opens where opened_at < v_cut_24
  group by 3, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.news_article_opens where opened_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('news_article_opens', v_n);

  -- explore_signals: dimension:value, never anything typed (its CHECK)
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'explore_' || signal, null, null,
         case when dimension is null then null else dimension || ':' || value end,
         date_trunc('month', occurred_at)::date, count(*), count(distinct user_id)
  from public.explore_signals where occurred_at < v_cut_24
  group by 1, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.explore_signals where occurred_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('explore_signals', v_n);

  -- event_intent_changes: from>to, plus whether a friend had marked it
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'intent_change', 'event', event_id,
         coalesce(from_status, 'none') || '>' || coalesce(to_status, 'none')
           || case when friend_signal then ':friend' else '' end,
         date_trunc('month', changed_at)::date, count(*), count(distinct user_id)
  from public.event_intent_changes where changed_at < v_cut_24
  group by 3, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.event_intent_changes where changed_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('event_intent_changes', v_n);

  -- venue_photo_views: per photo
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'photo_view', venue_type, venue_id, photo_id::text,
         date_trunc('month', viewed_at)::date, count(*), count(distinct user_id)
  from public.venue_photo_views where viewed_at < v_cut_24
  group by 2, 3, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.venue_photo_views where viewed_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('venue_photo_views', v_n);

  -- entity_impressions: 13 months; total is the summed seen_count
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'impression', entity_type, entity_id, surface,
         date_trunc('month', seen_on)::date, sum(seen_count), count(distinct user_id)
  from public.entity_impressions where seen_on < v_cut_13
  group by 2, 3, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.entity_impressions where seen_on < v_cut_13;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('entity_impressions', v_n);

  -- concierge_outcomes (2026-12-04): per venue and action
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'concierge_outcome', venue_type, venue_id, action,
         date_trunc('month', occurred_at)::date, count(*), count(distinct user_id)
  from public.concierge_outcomes where occurred_at < v_cut_24
  group by 2, 3, 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.concierge_outcomes where occurred_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('concierge_outcomes', v_n);

  -- concierge_requests (2026-12-04): per mood, with how many came back
  insert into public.usage_monthly_totals (metric, entity_type, entity_id, detail, month, total, people)
  select 'concierge_request', null, null,
         coalesce(mood, 'any') || ':' || case when result_count = 0 then 'empty'
                                              when result_count < 3 then 'thin' else 'answered' end,
         date_trunc('month', asked_at)::date, count(*), count(distinct user_id)
  from public.concierge_requests where asked_at < v_cut_24
  group by 4, 5
  on conflict on constraint usage_monthly_totals_key do nothing;
  delete from public.concierge_requests where asked_at < v_cut_24;
  get diagnostics v_n = row_count;
  v_deleted := v_deleted || jsonb_build_object('concierge_requests', v_n);

  return v_deleted;
end;
$function$;

-- ── 4. admin_get_concierge_metrics ───────────────────────────────────

create or replace function public.admin_get_concierge_metrics(p_days integer default 30)
returns table (metric text, detail text, value numeric)
language plpgsql
stable
security definer
set search_path to ''
as $$
declare
  v_from timestamptz := now() - make_interval(days => greatest(1, least(coalesce(p_days, 30), 730)));
begin
  if not public.is_admin() then
    raise exception 'Not an admin';
  end if;

  return query
  with req as (
    select * from public.concierge_requests r where r.asked_at >= v_from
  ),
  outc as (
    select o.* from public.concierge_outcomes o join req on req.id = o.request_id
  ),
  conv as (
    -- A visit to one of the suggested places within 30 days of asking.
    select distinct req.id
      from req
      join public.visits v on v.user_id = req.user_id and v.entity_type = 'restaurant'
                          and v.entity_id = any (req.result_ids)
                          and v.visited_on between req.asked_at::date and req.asked_at::date + 30
  ),
  newm as (
    select p.id, p.created_at from public.profiles p where p.created_at >= v_from
  ),
  activated as (
    -- Within a week of joining: saved a place, followed a restaurant,
    -- marked an event or asked the concierge. (Visits carry no creation
    -- time, so a visit cannot be placed in that week.)
    select n.id from newm n
     where exists (select 1 from public.wishlist w where w.user_id = n.id
                     and w.added_at < n.created_at + interval '7 days')
        or exists (select 1 from public.follows_restaurants f where f.user_id = n.id
                     and f.created_at < n.created_at + interval '7 days')
        or exists (select 1 from public.event_attendance a where a.user_id = n.id
                     and a.created_at < n.created_at + interval '7 days')
        or exists (select 1 from public.concierge_requests c where c.user_id = n.id
                     and c.asked_at < n.created_at + interval '7 days')
  ),
  active as (
    select distinct e.user_id,
           case when e.occurred_at >= now() - interval '7 days' then 'this_week'
                when e.occurred_at >= now() - interval '14 days' then 'last_week' end as wk
      from public.app_usage_events e
     where e.occurred_at >= now() - interval '14 days'
  )
  select 'concierge_requests', null::text, count(*)::numeric from req
  union all select 'concierge_members_asking', null, count(distinct user_id)::numeric from req
  union all select 'concierge_answered_rate', '3 or more places', round(avg(case when result_count >= 3 then 1 else 0 end)::numeric, 3) from req
  union all select 'concierge_empty_rate', 'no place', round(avg(case when result_count = 0 then 1 else 0 end)::numeric, 3) from req
  union all select 'concierge_requests_by_mood', coalesce(mood, 'any'), count(*)::numeric from req group by mood
  union all select 'concierge_open_rate', 'a suggestion opened', round((count(distinct o.request_id) filter (where o.action = 'opened'))::numeric / nullif((select count(*) from req), 0), 3) from outc o
  union all select 'concierge_save_rate', 'a suggestion saved', round((count(distinct o.request_id) filter (where o.action = 'saved'))::numeric / nullif((select count(*) from req), 0), 3) from outc o
  union all select 'concierge_booking_rate', 'a booking link opened', round((count(distinct o.request_id) filter (where o.action = 'booking_opened'))::numeric / nullif((select count(*) from req), 0), 3) from outc o
  union all select 'concierge_share_rate', 'results shared', round((count(distinct o.request_id) filter (where o.action = 'shared'))::numeric / nullif((select count(*) from req), 0), 3) from outc o
  union all select 'concierge_visit_rate', 'visited a suggestion within 30 days', round((select count(*) from conv)::numeric / nullif((select count(*) from req), 0), 3)
  union all select 'new_members', null, count(*)::numeric from newm
  union all select 'new_members_activated_rate', 'saved, followed, marked an event or asked the concierge in week one',
                   round((select count(*) from activated)::numeric / nullif((select count(*) from newm), 0), 3)
  union all select 'weekly_active_members', 'used the app in the last 7 days', count(*)::numeric from active where wk = 'this_week'
  union all select 'weekly_return_rate', 'active last week and again this week',
                   round((select count(*) from active a1 where a1.wk = 'last_week'
                            and exists (select 1 from active a2 where a2.user_id = a1.user_id and a2.wk = 'this_week'))::numeric
                         / nullif((select count(*) from active where wk = 'last_week'), 0), 3);
end;
$$;

revoke execute on function public.admin_get_concierge_metrics(integer) from public, anon;
grant execute on function public.admin_get_concierge_metrics(integer) to authenticated;

commit;
