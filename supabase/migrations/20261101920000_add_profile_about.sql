-- "About you" on a member's profile: a short bio, an occupation, why
-- they're here and their interests.
--
-- Written 2026-11-29. Feedback the product owner passed on, 2026-11-29:
-- "Profiel - Waar kan ik jouw profiel zien? Stukje over wie jij bent?
-- Waarom je op deze app zit, wat zoek je op de app? Evt functie/beroep?
-- … Interesses?". Decided by the product owner the same day: all four
-- fields ("Short bio, Occupation, Why I'm here, Interests"), visible to
-- "Every member", which is the Instagram handle's rule
-- (20261101900000): every member who may see the profile at all,
-- discoverable members, friends and pending requests, never across a
-- block.
--
--   * All optional; an empty field shows nothing anywhere.
--   * bio: free text, at most 160 characters. occupation: free text, at
--     most 60.
--   * here_for and interests: keys from fixed lists, so the app can
--     translate and style them; an unknown key is refused. The app owns
--     the labels.
--   * profiles stays own-row only; others read these through
--     get_member_about. get_profile_identity is left as it is.

begin;

alter table public.profiles
  add column bio text
    constraint profiles_bio_length
    check (bio is null or char_length(bio) between 1 and 160),
  add column occupation text
    constraint profiles_occupation_length
    check (occupation is null or char_length(occupation) between 1 and 60),
  add column here_for text[] not null default '{}'
    constraint profiles_here_for_keys
    check (here_for <@ array['discover_restaurants', 'events', 'meet_diners',
                             'keep_record', 'plan_travel']::text[]),
  add column interests text[] not null default '{}'
    constraint profiles_interests_keys
    check (interests <@ array['wine', 'natural_wine', 'fine_dining', 'events',
                              'chefs', 'travel', 'hotels', 'cocktails']::text[]);

-- profiles carries column-level grants (20260918130000); RLS keeps these
-- to the member's own row.
grant select (bio, occupation, here_for, interests),
      update (bio, occupation, here_for, interests)
   on public.profiles to authenticated;

-- A member's about fields, for anyone who may see that profile.
create function public.get_member_about(p_user_id uuid)
returns table (
  user_id uuid,
  bio text,
  occupation text,
  here_for text[],
  interests text[]
)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.bio, p.occupation, p.here_for, p.interests
    from public.profiles p
    left join public.friendships f
      on (f.requester_id = auth.uid() and f.addressee_id = p.id)
      or (f.addressee_id = auth.uid() and f.requester_id = p.id)
   where auth.uid() is not null
     and p.id = p_user_id
     and (p.id = auth.uid()
          or ((f.status is null or f.status <> 'blocked')
              and (p.is_discoverable or f.status in ('accepted', 'pending'))));
$$;

revoke execute on function public.get_member_about(uuid) from public, anon;
grant execute on function public.get_member_about(uuid) to authenticated;

commit;
