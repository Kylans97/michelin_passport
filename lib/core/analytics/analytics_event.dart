/// Events V2 Step 2 — the one canonical analytics event vocabulary for this
/// app. See `docs/Architecture/EVENTS_V2_ANALYTICS_CONTRACT.md` for the full
/// contract (when to fire each event, which properties are required/
/// optional/prohibited, attribution, privacy). This file exists so no
/// feature ever hand-types an event name as a raw string — every call site
/// picks a value from this enum, and [wireName] is the single place that
/// name is spelled out.
///
/// Adding a new value here never requires a [analyticsSchemaVersion] bump.
/// Changing what an existing value *means* always does — see that
/// constant's own doc comment.
enum AnalyticsEvent {
  // ── Discovery ──────────────────────────────────────────────────────────
  /// Fired once when a user explicitly navigates to and lands on Event
  /// Detail — never on card render, prefetch, or route construction. See
  /// the contract doc's "Event open" section for the precise boundary.
  eventOpened,
  eventSearchPerformed,
  eventFilterApplied,

  // ── Host / place ───────────────────────────────────────────────────────
  hostProfileOpened,
  followAdded,
  followRemoved,

  // ── Event intent (Interested / Going) ─────────────────────────────────
  /// Fired only after the corresponding `event_attendance` write succeeds
  /// — never as the write itself, never on failure. See the contract doc's
  /// "Successful-write rule".
  eventInterestedAdded,
  eventInterestedRemoved,
  eventGoingAdded,
  eventGoingRemoved,

  // ── Ticketing ──────────────────────────────────────────────────────────
  /// Means only "the user opened the external ticket/booking destination
  /// from Mantelier." Never implies purchase, booking, or revenue. Scoped
  /// to Events only — an Event's own ticket/booking link, never a
  /// Restaurant/Hotel's own website or booking_url. See
  /// [venueBookingLinkOpened] for the Venue-scoped sibling.
  ticketLinkOpened,

  /// Fired after an event's own website (`official_url`) actually opened
  /// from Event Detail — the sibling of [ticketLinkOpened], same boundary.
  /// Carries [AnalyticsProperties.entityId] (the event), REQUIRED. Written
  /// to `app_usage_events`.
  eventWebsiteOpened,

  /// The narrow venue-link-click-tracking path (see
  /// docs/Architecture/EVENTS_V2_ANALYTICS_CONTRACT.md's "Venue link
  /// clicks" section) — fired after a Restaurant/Hotel's own website or
  /// `booking_url` link is opened from that venue's own Detail screen.
  /// Deliberately a separate event from [ticketLinkOpened], which stays
  /// scoped to Events only. Carries [AnalyticsProperties.entityType]/
  /// [AnalyticsProperties.entityId] (the venue), [AnalyticsProperties.
  /// linkDestination] (website vs. booking) and [AnalyticsProperties.
  /// sourceScreen] — all three REQUIRED; see `SupabaseAnalyticsService`.
  venueBookingLinkOpened,

  /// Fired after a venue's Call action actually launched the dialler
  /// (`launchUrl` returned true) — same boundary as
  /// [venueBookingLinkOpened]. Written to `venue_link_clicks` with
  /// destination `phone`. Carries [AnalyticsProperties.entityType]/
  /// [AnalyticsProperties.entityId] and [AnalyticsProperties.sourceScreen],
  /// all REQUIRED. A separate event rather than a new
  /// [AnalyticsLinkDestination] value, so [venueBookingLinkOpened] keeps
  /// meaning "website or booking link" (§19: no silent reinterpretation).
  venuePhoneTapped,

  /// Fired after a venue's Directions action actually opened Maps — same
  /// boundary and required properties as [venuePhoneTapped]; written with
  /// destination `directions`.
  venueDirectionsOpened,

  /// Fired once when a visitor opens a Restaurant, Hotel or Private Chef
  /// Detail screen — never in a manager's "Preview my page". Carries
  /// [AnalyticsProperties.entityType]/[AnalyticsProperties.entityId], both
  /// REQUIRED. Written to `venue_page_opens`.
  venueDetailOpened,

  // ── Attendance ─────────────────────────────────────────────────────────
  eventAttendancePrompted,
  eventAttendanceConfirmed,
  eventAttendanceDenied,

  // ── Content (on confirmed attendance) ─────────────────────────────────
  eventRatingAdded,
  eventPhotoAdded,
  eventCommentAdded,

  /// Events V2 Step 4.1. Fired on every save that results in a definite
  /// Yes/No `would_recommend` value — first answer AND changing an
  /// existing answer both fire this one event, mirroring
  /// [eventRatingAdded]'s own "no separate updated event" convention.
  /// Never fired for a save that leaves the value at null — see
  /// [eventRecommendationRemoved] for the distinct "cleared an existing
  /// answer" case.
  eventRecommendationAdded,

  /// Events V2 Step 4.1. Fired only when a save changes `would_recommend`
  /// from a definite Yes/No back to null — i.e. an existing answer was
  /// deliberately cleared. Never fired when the value was already null
  /// (nothing to remove) — see EVENTS_V2_ANALYTICS_CONTRACT.md's Content
  /// section for the full decision not to silently report a null update
  /// as "added".
  eventRecommendationRemoved,

  // ── Trips ──────────────────────────────────────────────────────────────
  tripEventAdded,
  tripRestaurantAdded,
  tripHotelAdded,
  tripReviewOpened,
  tripItemConfirmed,
  tripItemRejected,

  // ── Passport ───────────────────────────────────────────────────────────
  passportItemCreated,
  passportItemRemoved,

  // ── Friends ────────────────────────────────────────────────────────────
  friendsSignalOpened,

  // ── News V1 ────────────────────────────────────────────────────────────
  /// Fired once when a user opens a News article's detail screen — not
  /// on card render/prefetch, and not on the article's own optional
  /// outbound link (that's a separate, unmeasured action; News V1 only
  /// measures opens, not read time or scroll depth). Carries
  /// [AnalyticsProperties.entityType] (`newsArticle`) and
  /// [AnalyticsProperties.entityId] (the article id), both REQUIRED —
  /// see `SupabaseAnalyticsService`, which writes this to
  /// `news_article_opens`
  /// (20260918140000_add_news_v1.sql).
  newsArticleOpened,

  // ── Venue invites ("suggest going together") ───────────────────────────
  /// Fired only after `send_venue_invite` succeeds. Carries
  /// [AnalyticsProperties.inviteId], [AnalyticsProperties.entityType]
  /// (`restaurant`/`hotel`) and [AnalyticsProperties.entityId] (the
  /// venue) — all three REQUIRED. See `SupabaseAnalyticsService`, which
  /// writes this to `venue_invite_events`
  /// (20260925150000_add_venue_invite_event_tracking.sql).
  venueInviteSent,

  /// Fired only after `accept_venue_invite` succeeds — the recipient's
  /// own action, same required properties as [venueInviteSent].
  venueInviteAccepted,

  /// Fired only after `decline_venue_invite` succeeds — same required
  /// properties as [venueInviteSent].
  venueInviteDeclined,

  // ── App usage ──────────────────────────────────────────────────────────
  /// A tab or pushed screen became visible. Carries
  /// [AnalyticsProperties.screen], REQUIRED. Written to `app_usage_events`.
  screenOpened,

  /// An Explore search ran with a non-empty query. Never carries the
  /// query text — only the fact that a search happened.
  exploreSearchPerformed,

  /// An Explore search filter (type, country, stars, Keys) changed. Never
  /// carries the chosen value.
  exploreFilterApplied,

  // ── Features added 2026-11-29 (20261102120000) ─────────────────────────
  // Each written to app_usage_events by name only, after the action
  // succeeded; no ids, no typed text.
  /// A friend's visit opened from Explore's "From your friends" section.
  exploreFriendsVisitOpened,

  /// A venue opened from Explore's "Your friends' favourites" section.
  exploreFriendsFavouriteOpened,

  /// A friend's profile opened from Explore's "Friends with your taste" section.
  exploreTasteFriendOpened,

  /// A venue opened from Explore's "Popular with members" section.
  explorePopularOpened,

  /// A venue opened from Explore's "Most saved" section.
  exploreMostSavedOpened,

  /// A friend's visit photo opened from a venue page.
  friendPhotoOpened,

  /// A friend request sent from "People you may know", after the request succeeded.
  friendSuggestionAdded,

  /// Another member's Instagram link opened.
  memberInstagramOpened,

  /// The member saved changed About you fields.
  profileAboutSaved,

  /// The member saved a changed Instagram handle.
  profileInstagramSaved,

  /// A visit saved that earns no stamp (20261101930000); the member saw the Visited note.
  visitSavedWithoutStamp,

  /// A member created a list, after the write succeeded.
  memberListCreated,

  /// A venue added to one of the member's lists, after the write succeeded.
  memberListEntryAdded,

  /// A list's share sheet opened with its link.
  memberListShared,

  /// A member saved a recommendation of a venue for friends.
  venueRecommendationSaved,

  /// The My wines layer chosen on the globe.
  myWinesGlobeOpened,

  // ── Groups (20261102130000) ────────────────────────────────────────────
  // Each written to app_usage_events by name only, after the action
  // succeeded; no ids, no typed text.
  /// A member started a group.
  groupCreated,

  /// A member invited friends to a group (one event per send).
  groupInviteSent,

  /// A member accepted a group invitation.
  groupInviteAccepted,

  /// A venue, event, visit or wine shared into a group.
  groupPostShared,

  /// A list started in a group.
  groupListCreated,

  /// A place added to a group's list.
  groupListEntryAdded,

  // ── Profile favourites (20261102160000) ────────────────────────────────

  /// A member saved a changed favourite restaurant, hotel or wine.
  profileFavouritesSaved,

  /// A favourite restaurant or hotel opened from a member's profile.
  memberFavouriteOpened,

  /// A member saved a changed YouTube or TikTok handle.
  profileChannelsSaved,

  /// A member's YouTube or TikTok opened from their profile.
  memberChannelOpened,

  // ── Community (20261102190000) ─────────────────────────────────────────
  // Name only, like the groups events: no ids, no text.

  /// The Hottest Places block shown on Community, once per visit to the
  /// screen, when it has at least one place to show.
  hottestPlacesSeen,

  /// A place in the Hottest Places block tapped, before its page opens.
  hottestPlaceOpened,

  /// The Challenges screen opened, from either of Community's entries.
  challengesOpened,

  // ── Ask your friends (20261102500000) ──────────────────────────────────
  // Name only: no ids, no question text.

  /// A member sent a question to friends.
  friendAskCreated,

  /// A friend suggested a place for a question.
  friendAskAnswered,

  /// A friend chose "No idea" on a question.
  friendAskPassed,

  /// The asker saved a suggested place to their wishlist.
  friendAskAnswerSaved;

  /// The canonical `snake_case` wire name — the only place any of these
  /// strings is spelled out. A future provider adapter (or the debug
  /// implementation) reads this, never `.name` (Dart's own camelCase
  /// enum-member name), so a Dart-side rename never silently changes what
  /// ships on the wire.
  String get wireName => switch (this) {
    AnalyticsEvent.eventOpened => 'event_opened',
    AnalyticsEvent.eventSearchPerformed => 'event_search_performed',
    AnalyticsEvent.eventFilterApplied => 'event_filter_applied',
    AnalyticsEvent.hostProfileOpened => 'host_profile_opened',
    AnalyticsEvent.followAdded => 'follow_added',
    AnalyticsEvent.followRemoved => 'follow_removed',
    AnalyticsEvent.eventInterestedAdded => 'event_interested_added',
    AnalyticsEvent.eventInterestedRemoved => 'event_interested_removed',
    AnalyticsEvent.eventGoingAdded => 'event_going_added',
    AnalyticsEvent.eventGoingRemoved => 'event_going_removed',
    AnalyticsEvent.ticketLinkOpened => 'ticket_link_opened',
    AnalyticsEvent.eventWebsiteOpened => 'event_website_opened',
    AnalyticsEvent.venueBookingLinkOpened => 'venue_booking_link_opened',
    AnalyticsEvent.venuePhoneTapped => 'venue_phone_tapped',
    AnalyticsEvent.venueDirectionsOpened => 'venue_directions_opened',
    AnalyticsEvent.venueDetailOpened => 'venue_detail_opened',
    AnalyticsEvent.eventAttendancePrompted => 'event_attendance_prompted',
    AnalyticsEvent.eventAttendanceConfirmed => 'event_attendance_confirmed',
    AnalyticsEvent.eventAttendanceDenied => 'event_attendance_denied',
    AnalyticsEvent.eventRatingAdded => 'event_rating_added',
    AnalyticsEvent.eventPhotoAdded => 'event_photo_added',
    AnalyticsEvent.eventCommentAdded => 'event_comment_added',
    AnalyticsEvent.eventRecommendationAdded => 'event_recommendation_added',
    AnalyticsEvent.eventRecommendationRemoved => 'event_recommendation_removed',
    AnalyticsEvent.tripEventAdded => 'trip_event_added',
    AnalyticsEvent.tripRestaurantAdded => 'trip_restaurant_added',
    AnalyticsEvent.tripHotelAdded => 'trip_hotel_added',
    AnalyticsEvent.tripReviewOpened => 'trip_review_opened',
    AnalyticsEvent.tripItemConfirmed => 'trip_item_confirmed',
    AnalyticsEvent.tripItemRejected => 'trip_item_rejected',
    AnalyticsEvent.passportItemCreated => 'passport_item_created',
    AnalyticsEvent.passportItemRemoved => 'passport_item_removed',
    AnalyticsEvent.friendsSignalOpened => 'friends_signal_opened',
    AnalyticsEvent.newsArticleOpened => 'news_article_opened',
    AnalyticsEvent.venueInviteSent => 'venue_invite_sent',
    AnalyticsEvent.venueInviteAccepted => 'venue_invite_accepted',
    AnalyticsEvent.venueInviteDeclined => 'venue_invite_declined',
    AnalyticsEvent.screenOpened => 'screen_opened',
    AnalyticsEvent.exploreSearchPerformed => 'explore_search_performed',
    AnalyticsEvent.exploreFilterApplied => 'explore_filter_applied',
    AnalyticsEvent.exploreFriendsVisitOpened => 'explore_friends_visit_opened',
    AnalyticsEvent.exploreFriendsFavouriteOpened =>
      'explore_friends_favourite_opened',
    AnalyticsEvent.exploreTasteFriendOpened => 'explore_taste_friend_opened',
    AnalyticsEvent.explorePopularOpened => 'explore_popular_opened',
    AnalyticsEvent.exploreMostSavedOpened => 'explore_most_saved_opened',
    AnalyticsEvent.friendPhotoOpened => 'friend_photo_opened',
    AnalyticsEvent.friendSuggestionAdded => 'friend_suggestion_added',
    AnalyticsEvent.memberInstagramOpened => 'member_instagram_opened',
    AnalyticsEvent.profileAboutSaved => 'profile_about_saved',
    AnalyticsEvent.profileInstagramSaved => 'profile_instagram_saved',
    AnalyticsEvent.visitSavedWithoutStamp => 'visit_saved_without_stamp',
    AnalyticsEvent.memberListCreated => 'member_list_created',
    AnalyticsEvent.memberListEntryAdded => 'member_list_entry_added',
    AnalyticsEvent.memberListShared => 'member_list_shared',
    AnalyticsEvent.venueRecommendationSaved => 'venue_recommendation_saved',
    AnalyticsEvent.myWinesGlobeOpened => 'my_wines_globe_opened',
    AnalyticsEvent.groupCreated => 'group_created',
    AnalyticsEvent.groupInviteSent => 'group_invite_sent',
    AnalyticsEvent.groupInviteAccepted => 'group_invite_accepted',
    AnalyticsEvent.groupPostShared => 'group_post_shared',
    AnalyticsEvent.groupListCreated => 'group_list_created',
    AnalyticsEvent.groupListEntryAdded => 'group_list_entry_added',
    AnalyticsEvent.profileFavouritesSaved => 'profile_favourites_saved',
    AnalyticsEvent.memberFavouriteOpened => 'member_favourite_opened',
    AnalyticsEvent.profileChannelsSaved => 'profile_channels_saved',
    AnalyticsEvent.memberChannelOpened => 'member_channel_opened',
    AnalyticsEvent.hottestPlacesSeen => 'hottest_places_seen',
    AnalyticsEvent.hottestPlaceOpened => 'hottest_place_opened',
    AnalyticsEvent.challengesOpened => 'challenges_opened',
    AnalyticsEvent.friendAskCreated => 'friend_ask_created',
    AnalyticsEvent.friendAskAnswered => 'friend_ask_answered',
    AnalyticsEvent.friendAskPassed => 'friend_ask_passed',
    AnalyticsEvent.friendAskAnswerSaved => 'friend_ask_answer_saved',
  };
}

/// Bumped only when an *existing* event or property's meaning changes
/// materially — never when a new event/property is merely added. The old
/// meaning is retired under a new name wherever feasible instead of being
/// silently reinterpreted under the same name at a new version.
const int analyticsSchemaVersion = 1;
