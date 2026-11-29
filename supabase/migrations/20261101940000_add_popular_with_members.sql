-- POPULAR WITH MEMBERS: anonymous totals for Explore
--
-- Written 2026-11-29 on branch claude/infallible-greider-074ae0. Not
-- applied to production; needs the product owner's go-ahead.
--
-- Why: testers asked for a human factor in Explore (2026-11-29). The
-- product owner decided the same day that members who are not your
-- friends appear ONLY as anonymous totals, never by name, and that the
-- social part sits as sections inside the existing Explore feed, hidden
-- when empty.
--
-- Friends' sections ("From your friends", "Your friends' favourites")
-- need nothing new: visits_read already lets an accepted friend read a
-- visit marked 'friends'. A total across members who are not your
-- friends cannot be read through RLS, so it is counted here, on the
-- server, and only the total leaves the function.
--
-- What counts, and what never does:
--   * Only visits a member marked visibility = 'friends'. A private visit
--     (the default) never counts, not even as a number.
--   * The caller's own visits never count, so a total is always about
--     other people.
--   * One member counts once per venue, however many visits.
--   * A venue appears only when at least 3 distinct other members have
--     been in the last 365 days, so a total can never point at one
--     person.
--   * Only open restaurants and hotels in the catalogue.
--   * Nothing about any member is returned: no id, no name, no date, no
--     rating. Only venue type, venue id and the count.
--
-- SECURITY DEFINER because it must count rows RLS hides from the caller;
-- every condition above is in the function body, and execute is revoked
-- from public and anon in this same migration (CLAUDE.md rule: this
-- instance auto-grants execute on new functions to anon via PUBLIC).

create or replace function public.get_popular_with_members(p_limit integer default 12)
returns table (entity_type text, entity_id uuid, member_count integer)
language sql
stable
security definer
set search_path = ''
as $$
  with counted as (
    select
      v.entity_type,
      v.entity_id,
      count(distinct v.user_id)::integer as member_count,
      max(v.visited_on) as latest
    from public.visits v
    where auth.uid() is not null
      and v.visibility = 'friends'
      and v.user_id <> auth.uid()
      and v.visited_on >= current_date - 365
      and v.visited_on <= current_date
    group by v.entity_type, v.entity_id
    having count(distinct v.user_id) >= 3
  )
  select c.entity_type, c.entity_id, c.member_count
  from counted c
  where (
      c.entity_type = 'restaurant'
      and exists (
        select 1 from public.restaurants r
        where r.id = c.entity_id and r.status = 'open'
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

revoke execute on function public.get_popular_with_members(integer) from public, anon;
grant execute on function public.get_popular_with_members(integer) to authenticated;

comment on function public.get_popular_with_members(integer) is
  'Explore "Popular with members": venues at least 3 distinct other '
  'members visited in the last 365 days, counted only from visits marked '
  'friends, never private ones and never the caller''s own. Returns venue '
  'type, venue id and the anonymous count only.';
