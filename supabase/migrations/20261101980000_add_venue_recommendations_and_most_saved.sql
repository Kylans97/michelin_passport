-- VENUE RECOMMENDATIONS AND MOST SAVED: social proof
--
-- Written 2026-11-29 on branch claude/infallible-greider-074ae0. Not
-- applied to production; needs the product owner's go-ahead.
--
-- Why: testers, 2026-11-29: "ik wil ook weten waarom een plek bijzonder
-- is volgens andere mensen (daarvoor is deze app toch?) Bijvoorbeeld:
-- Aanbevolen door iemand die ik volg, met een persoonlijke boodschap
-- daaronder. … Meest opgeslagen restaurants binnen de community… en
-- waarom?". Product owner, same day: a member's recommendation is seen
-- by friends by name, and by everyone else only as a count ("Friends,
-- plus a count"); it shows on the venue page and in Explore; a "Most
-- saved by members" total with a why line. Earlier the same day: members
-- who are not your friends appear only as anonymous totals.
--
-- 1. venue_recommendations: one short note per member per restaurant or
--    hotel, written only for a place the member has a visit to. Readable
--    by its writer and by their accepted friends (is_friend, so never
--    across a block and never once the friendship ends). Writes are the
--    writer's own.
-- 2. get_venue_recommendation_count(text, uuid): how many members other
--    than the caller recommend a venue; NULL below 3, so a count never
--    points at one person. SECURITY DEFINER, since it counts rows RLS
--    hides; returns the number only.
-- 3. get_most_saved_by_members(integer): open venues at least 3 other
--    members currently have on their wishlist, with the count only.
--    SECURITY DEFINER for the same reason. The wishlist has no
--    visibility setting; friends can read it whole, and this exposes
--    less than that: a number, never who.
--
-- Both SECURITY DEFINER functions revoke execute from public and anon in
-- this same migration (CLAUDE.md).

-- ── 1. venue_recommendations ─────────────────────────────────────────

create table public.venue_recommendations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  entity_type text not null check (entity_type in ('restaurant', 'hotel')),
  entity_id uuid not null,
  note text not null
    check (note = btrim(note) and char_length(note) between 1 and 200),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, entity_type, entity_id)
);

create index venue_recommendations_entity_idx
  on public.venue_recommendations (entity_type, entity_id);

comment on table public.venue_recommendations is
  'A member''s short recommendation of a restaurant or hotel they have '
  'visited. Friends read it by name; everyone else only ever sees a '
  'count through get_venue_recommendation_count.';

alter table public.venue_recommendations enable row level security;

create policy venue_recommendations_read on public.venue_recommendations
  for select to authenticated
  using (user_id = auth.uid() or public.is_friend(user_id));

-- Only for a place the writer has actually been to.
create policy venue_recommendations_insert on public.venue_recommendations
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.visits v
      where v.user_id = auth.uid()
        and v.entity_type = venue_recommendations.entity_type
        and v.entity_id = venue_recommendations.entity_id
    )
  );

create policy venue_recommendations_update on public.venue_recommendations
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy venue_recommendations_delete on public.venue_recommendations
  for delete to authenticated
  using (user_id = auth.uid());

revoke all on public.venue_recommendations from anon;
grant select, insert, update, delete on public.venue_recommendations to authenticated;

create or replace function public.touch_venue_recommendation()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

revoke execute on function public.touch_venue_recommendation() from public, anon;

create trigger venue_recommendations_touch
  before update on public.venue_recommendations
  for each row execute function public.touch_venue_recommendation();

-- ── 2. get_venue_recommendation_count ────────────────────────────────

create or replace function public.get_venue_recommendation_count(
  p_entity_type text,
  p_entity_id uuid
)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select case when count(*) >= 3 then count(*)::integer end
  from public.venue_recommendations r
  where auth.uid() is not null
    and r.entity_type = p_entity_type
    and r.entity_id = p_entity_id
    and r.user_id <> auth.uid()
$$;

revoke execute on function public.get_venue_recommendation_count(text, uuid) from public, anon;
grant execute on function public.get_venue_recommendation_count(text, uuid) to authenticated;

-- ── 3. get_most_saved_by_members ─────────────────────────────────────

create or replace function public.get_most_saved_by_members(p_limit integer default 12)
returns table (entity_type text, entity_id uuid, member_count integer)
language sql
stable
security definer
set search_path = ''
as $$
  with counted as (
    select w.entity_type, w.entity_id,
           count(distinct w.user_id)::integer as member_count,
           max(w.added_at) as latest
    from public.wishlist w
    where auth.uid() is not null
      and w.entity_type in ('restaurant', 'hotel')
      and w.user_id <> auth.uid()
    group by w.entity_type, w.entity_id
    having count(distinct w.user_id) >= 3
  )
  select c.entity_type, c.entity_id, c.member_count
  from counted c
  where (
      c.entity_type = 'restaurant'
      and exists (
        select 1 from public.restaurants r
        where r.id = c.entity_id and r.status = 'open'
          and not (r.ends_on is not null and r.ends_on < current_date)
      )
    )
    or (
      c.entity_type = 'hotel'
      and exists (
        select 1 from public.hotels h
        where h.id = c.entity_id and h.status = 'open'
      )
    )
  order by c.member_count desc, c.latest desc, c.entity_id
  limit greatest(0, least(coalesce(p_limit, 12), 24))
$$;

revoke execute on function public.get_most_saved_by_members(integer) from public, anon;
grant execute on function public.get_most_saved_by_members(integer) to authenticated;
