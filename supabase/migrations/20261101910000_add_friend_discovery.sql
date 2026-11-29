-- Friend discovery: a friend's friend list, friends in common, and
-- people you may know.
--
-- Written 2026-11-29. Feedback the product owner passed on, 2026-11-29:
-- "Vrienden zoeken… waar kan ik bijvoorbeeld jouw vrienden bekijken?
-- Gemeenschappelijke vrienden bekijken/ mochten die er zijn? Of een tabje
-- met misschien ken je deze persoon?" and "Waar zie ik jouw vrienden? …
-- En waar kan ik bv zoeken tussen jouw vrienden?". Decided by the product
-- owner the same day:
--
--   * A member's full friend list: "Only their friends". Visible to the
--     member themselves and to their accepted friends, nobody else.
--   * Members who turned off being findable (is_discoverable = false):
--     "Never shown". They never appear in someone else's friend list, in
--     friends in common or in suggestions for anyone who isn't already
--     their own friend.
--   * Friends in common: shown to anyone who may see the profile at all
--     (the get_profile_identity rule). They are the caller's own friends,
--     so nothing about a stranger is revealed beyond the overlap.
--   * Never across a block, in any direction, anywhere.
--
-- relationship_status uses the search_profiles vocabulary so the app reads
-- every row with ProfileIdentity.fromRow. Nothing a shipped build reads
-- changes.

begin;

-- The friend list of p_user_id, for the member themselves or an accepted
-- friend. The caller is left out of their friend's list. Caller's own
-- friends come first.
create function public.get_member_friends(p_user_id uuid)
returns table (
  id uuid,
  username text,
  display_name text,
  avatar_url text,
  relationship_status text
)
language sql
stable
security definer
set search_path = public
as $$
  with their as (
    select case when t.requester_id = p_user_id then t.addressee_id else t.requester_id end as fid
      from public.friendships t
     where t.status = 'accepted'
       and (t.requester_id = p_user_id or t.addressee_id = p_user_id)
  )
  select
    p.id,
    p.username,
    p.display_name,
    p.avatar_url,
    case
      when f.status is null then null
      when f.status = 'accepted' then 'accepted'
      when f.status = 'pending' and f.requester_id = auth.uid() then 'pending_sent'
      when f.status = 'pending' and f.addressee_id = auth.uid() then 'pending_received'
      when f.status = 'declined' then 'declined'
      else null
    end
  from their
  join public.profiles p on p.id = their.fid
  left join public.friendships f
    on (f.requester_id = auth.uid() and f.addressee_id = p.id)
    or (f.addressee_id = auth.uid() and f.requester_id = p.id)
  where auth.uid() is not null
    and p.id <> auth.uid()
    and (
      p_user_id = auth.uid()
      or exists (
        select 1 from public.friendships c
         where c.status = 'accepted'
           and ((c.requester_id = auth.uid() and c.addressee_id = p_user_id)
             or (c.addressee_id = auth.uid() and c.requester_id = p_user_id))
      )
    )
    and (f.status is null or f.status <> 'blocked')
    and (p.is_discoverable or f.status = 'accepted')
  order by coalesce(f.status = 'accepted', false) desc,
           lower(coalesce(p.display_name, p.username))
$$;

revoke execute on function public.get_member_friends(uuid) from public, anon;
grant execute on function public.get_member_friends(uuid) to authenticated;

-- The caller's own friends who are also friends of p_user_id, when the
-- caller may see p_user_id's profile at all.
create function public.get_mutual_friends(p_user_id uuid)
returns table (
  id uuid,
  username text,
  display_name text,
  avatar_url text,
  relationship_status text
)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.username, p.display_name, p.avatar_url, 'accepted'::text
    from public.profiles p
   where auth.uid() is not null
     and p_user_id <> auth.uid()
     -- p is the caller's friend
     and exists (
       select 1 from public.friendships a
        where a.status = 'accepted'
          and ((a.requester_id = auth.uid() and a.addressee_id = p.id)
            or (a.addressee_id = auth.uid() and a.requester_id = p.id))
     )
     -- and p_user_id's friend
     and exists (
       select 1 from public.friendships b
        where b.status = 'accepted'
          and ((b.requester_id = p_user_id and b.addressee_id = p.id)
            or (b.addressee_id = p_user_id and b.requester_id = p.id))
     )
     -- and the caller may see p_user_id (get_profile_identity's rule)
     and exists (
       select 1 from public.profiles t
         left join public.friendships g
           on (g.requester_id = auth.uid() and g.addressee_id = t.id)
           or (g.addressee_id = auth.uid() and g.requester_id = t.id)
        where t.id = p_user_id
          and (g.status is null or g.status <> 'blocked')
          and (t.is_discoverable or g.status in ('accepted', 'pending'))
     )
   order by lower(coalesce(p.display_name, p.username))
$$;

revoke execute on function public.get_mutual_friends(uuid) from public, anon;
grant execute on function public.get_mutual_friends(uuid) to authenticated;

-- People you may know: friends of the caller's friends, findable, with no
-- friendship row of any status with the caller yet, most friends in common
-- first.
create function public.get_friend_suggestions(p_limit integer default 20)
returns table (
  id uuid,
  username text,
  display_name text,
  avatar_url text,
  relationship_status text,
  mutual_count integer
)
language sql
stable
security definer
set search_path = public
as $$
  with mine as (
    select case when a.requester_id = auth.uid() then a.addressee_id else a.requester_id end as fid
      from public.friendships a
     where a.status = 'accepted'
       and (a.requester_id = auth.uid() or a.addressee_id = auth.uid())
  ),
  fof as (
    select case when b.requester_id = mine.fid then b.addressee_id else b.requester_id end as sid,
           count(distinct mine.fid)::integer as mutual_count
      from mine
      join public.friendships b
        on b.status = 'accepted'
       and (b.requester_id = mine.fid or b.addressee_id = mine.fid)
     group by 1
  )
  select p.id, p.username, p.display_name, p.avatar_url, null::text, fof.mutual_count
    from fof
    join public.profiles p on p.id = fof.sid
   where auth.uid() is not null
     and p.id <> auth.uid()
     and p.is_discoverable
     and p.username is not null
     and not exists (
       select 1 from public.friendships x
        where (x.requester_id = auth.uid() and x.addressee_id = p.id)
           or (x.addressee_id = auth.uid() and x.requester_id = p.id)
     )
   order by fof.mutual_count desc, lower(coalesce(p.display_name, p.username))
   limit least(greatest(coalesce(p_limit, 20), 1), 50)
$$;

revoke execute on function public.get_friend_suggestions(integer) from public, anon;
grant execute on function public.get_friend_suggestions(integer) to authenticated;

commit;
