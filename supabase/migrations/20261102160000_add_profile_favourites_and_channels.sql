-- Favourites on a member's profile (a favourite restaurant, hotel and
-- wine), and YouTube and TikTok handles beside Instagram.
--
-- Written 2026-11-30. The product owner, 2026-11-30, with a new profile
-- layout (a large photo at the top): "Wat wel een leuke toevoeging is:
-- Favoriete restaurant, hotel, en wijn als opties om in te vullen bij
-- profiel." Decided the same day ("Yes all sound good"):
--   * restaurant and hotel are picked from the catalogue, so the profile
--     shows the venue's card photo and awards and opens its page;
--   * the wine is short free text, which the app can fill from a wine in
--     the member's own Cellar;
--   * visible to "Every member", the About fields' rule (20261101920000):
--     every member who may see the profile at all: discoverable members,
--     friends, and a member whose pending request is from the profile's
--     owner, never across a block. That is get_member_about as
--     20261102140000 left it (a pending request unlocks a hidden
--     member's profile only when that member sent it), not as
--     20261101920000 first wrote it.
--
--
-- The same day: "laten we ook mensen de optie geven om naast hun
-- instagram ook een handle neer te zetten voor hun youtube en of tiktok.
-- Dat maakt het voor creators interessanter om een account aan te
-- maken." Same visibility as the favourites and Instagram.
--
--   * All optional; an empty favourite or handle shows nothing anywhere.
--   * Handles lower case, like instagram_handle (20261101900000).
--     YouTube: the @handle, 3 to 30 of a-z 0-9 . _ - (YouTube's own
--     handle rules; the app takes "@name" or a youtube.com/@name link).
--     TikTok: 2 to 24 of a-z 0-9 . _ (TikTok's username rules).
--   * A venue leaving the catalogue clears the favourite (on delete set
--     null) rather than blocking the delete.
--   * profiles stays own-row only; others read these through
--     get_member_profile_extras. get_member_about and
--     get_member_instagram are left as they are, since 1.11.0 reads them.
--   * The ids point at world-readable catalogue tables, so the app
--     loads the venue itself the usual way.

begin;

alter table public.profiles
  add column favourite_restaurant_id uuid
    references public.restaurants(id) on delete set null,
  add column favourite_hotel_id uuid
    references public.hotels(id) on delete set null,
  add column favourite_wine text
    constraint profiles_favourite_wine_length
    check (favourite_wine is null or char_length(favourite_wine) between 1 and 120),
  add column youtube_handle text
    constraint profiles_youtube_handle_format
    check (youtube_handle is null or youtube_handle ~ '^[a-z0-9._-]{3,30}$'),
  add column tiktok_handle text
    constraint profiles_tiktok_handle_format
    check (tiktok_handle is null or tiktok_handle ~ '^[a-z0-9._]{2,24}$');

-- profiles carries column-level grants (20260918130000); RLS keeps these
-- to the member's own row.
grant select (favourite_restaurant_id, favourite_hotel_id, favourite_wine,
              youtube_handle, tiktok_handle),
      update (favourite_restaurant_id, favourite_hotel_id, favourite_wine,
              youtube_handle, tiktok_handle)
   on public.profiles to authenticated;

-- A member's favourites and YouTube and TikTok, for anyone who may see
-- that profile. The same
-- visibility test as get_member_about since 20261102140000.
create function public.get_member_profile_extras(p_user_id uuid)
returns table (
  user_id uuid,
  favourite_restaurant_id uuid,
  favourite_hotel_id uuid,
  favourite_wine text,
  youtube_handle text,
  tiktok_handle text
)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.favourite_restaurant_id, p.favourite_hotel_id,
         p.favourite_wine, p.youtube_handle, p.tiktok_handle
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

revoke execute on function public.get_member_profile_extras(uuid) from public, anon;
grant execute on function public.get_member_profile_extras(uuid) to authenticated;

-- Usage tracking: every name 20261102130000 allows, plus four. Names
-- only, sent after the action succeeded: no ids, no text.
alter table public.app_usage_events
  drop constraint app_usage_events_event_name_check,
  add constraint app_usage_events_event_name_check check (event_name in (
    'screen_opened',
    'explore_search_performed',
    'explore_filter_applied',
    'event_opened',
    'ticket_link_opened',
    'event_website_opened',
    'explore_friends_visit_opened',
    'explore_friends_favourite_opened',
    'explore_taste_friend_opened',
    'explore_popular_opened',
    'explore_most_saved_opened',
    'friend_photo_opened',
    'friend_suggestion_added',
    'member_instagram_opened',
    'profile_about_saved',
    'profile_instagram_saved',
    'visit_saved_without_stamp',
    'member_list_created',
    'member_list_entry_added',
    'member_list_shared',
    'venue_recommendation_saved',
    'my_wines_globe_opened',
    'group_created',
    'group_invite_sent',
    'group_invite_accepted',
    'group_post_shared',
    'group_list_created',
    'group_list_entry_added',
    'profile_favourites_saved',
    'member_favourite_opened',
    'profile_channels_saved',
    'member_channel_opened'
  ));

commit;
