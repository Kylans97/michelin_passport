-- Usage tracking for the features added on 2026-11-29.
--
-- Written 2026-11-29. Product owner, 2026-11-29: "can you make sure we also
-- track the data on all the new things added to the app?"
--
-- app_usage_events accepts only listed event names and screens, so the new
-- ones are added here; nothing else changes. Each new event is a name only:
-- no id, no detail, no typed text, the same shape as explore_search_performed.
-- A detail that matters (which Explore section) is part of the name rather
-- than a new column, because prune_usage_records() (20261101260000) keeps
-- only event_name and coalesce(screen, source) in usage_monthly_totals; a
-- new column would lose its value after 24 months.
--
-- New events, each fired by the app after the action succeeded:
--   explore_friends_visit_opened, explore_friends_favourite_opened,
--   explore_taste_friend_opened, explore_popular_opened,
--   explore_most_saved_opened   a card opened from that Explore section
--   friend_photo_opened         a friend's visit photo on a venue page
--   friend_suggestion_added     a request sent from People you may know
--   member_instagram_opened     another member's Instagram link opened
--   profile_about_saved         About you changed and saved
--   profile_instagram_saved     own Instagram handle changed and saved
--   visit_saved_without_stamp   a visit that earns no stamp (20261101930000)
--   member_list_created, member_list_entry_added, member_list_shared
--   venue_recommendation_saved  a recommendation for friends saved
--   my_wines_globe_opened       the My wines layer chosen on the globe
-- New screens (screen_opened): visited, member_friends, find_friends,
-- member_lists, member_list.
--
-- Builds before this one never send these values, so the wider lists
-- change nothing for them. A build sending them before this migration is
-- applied gets its inserts refused by the check, which the app swallows
-- (SupabaseAnalyticsService never throws): nothing breaks, those rows are
-- simply not recorded. No function, so no SECURITY DEFINER revoke.

begin;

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
    'my_wines_globe_opened'
  ));

alter table public.app_usage_events
  drop constraint app_usage_events_screen_check,
  add constraint app_usage_events_screen_check check (screen in (
    'explore', 'passport', 'news', 'community', 'profile', 'events',
    'guides', 'map', 'friends', 'friend_profile', 'notifications',
    'trip_detail',
    'visited', 'member_friends', 'find_friends', 'member_lists', 'member_list'
  ));

commit;
