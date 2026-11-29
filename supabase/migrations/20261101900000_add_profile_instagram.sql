-- A member's own Instagram handle on their profile.
--
-- Written 2026-11-29. Feedback the product owner passed on, 2026-11-29:
-- "Laat mensen een connectie maken met instagram / een Instagram link
-- plaatsen naar eigen profiel om sneller community te bouwen en op ander
-- platform sneller te connecten"; asked who may see it: "Every member".
--
--   * Optional. A member sets or clears it on their own profile; empty
--     shows nothing anywhere.
--   * Stored as the bare handle, lower case, Instagram's own characters
--     (letters, digits, dot, underscore), at most 30.
--   * Readable by every member who may see the profile at all, by the same
--     rule as get_profile_identity: discoverable members, friends and
--     pending requests, never across a block. profiles itself stays
--     own-row only; others read the handle through get_member_instagram.
--
-- Nothing a shipped build reads changes: get_profile_identity is left as
-- it is.

begin;

alter table public.profiles
  add column instagram_handle text
    constraint profiles_instagram_handle_format
    check (instagram_handle is null or instagram_handle ~ '^[a-z0-9._]{1,30}$');

-- profiles carries column-level grants (20260918130000): a new column has
-- none until it is given one. The member reads and writes their own row's
-- handle; RLS (profiles_read, profiles_update) keeps that to their own row.
grant select (instagram_handle), update (instagram_handle) on public.profiles to authenticated;

-- The handles of the given members, for those the caller may see.
create function public.get_member_instagram(p_user_ids uuid[])
returns table (user_id uuid, instagram_handle text)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.instagram_handle
    from public.profiles p
    left join public.friendships f
      on (f.requester_id = auth.uid() and f.addressee_id = p.id)
      or (f.addressee_id = auth.uid() and f.requester_id = p.id)
   where auth.uid() is not null
     and p.id = any (coalesce(p_user_ids, '{}'))
     and p.instagram_handle is not null
     and (p.id = auth.uid()
          or ((f.status is null or f.status <> 'blocked')
              and (p.is_discoverable or f.status in ('accepted', 'pending'))));
$$;

revoke execute on function public.get_member_instagram(uuid[]) from public, anon;
grant execute on function public.get_member_instagram(uuid[]) to authenticated;

commit;
