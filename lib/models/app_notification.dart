import 'booking_window.dart' show monthNames, monthYear, timezoneCity;

/// The notification types this app can create today — wire values match
/// `notifications.type`'s own CHECK constraint exactly (see the
/// migration). Push (20261030130000) delivers some of these to the phone
/// as well; this enum is about what's stored, which is the same either way.
enum AppNotificationType {
  friendRequestReceived,
  friendRequestAccepted,
  missingListingAdded,
  venueInviteReceived,
  venueInviteAccepted,
  venueInviteDeclined,
  venueClaimReceived,
  venueClaimApproved,
  // Deliberately no separate "blocked" case — the database trigger fires
  // this exact same type for both a rejected and a blocked claim (that
  // distinction is information for the reviewer, not the requester; see
  // notify_venue_claim_change()'s own migration comment), so there is
  // nothing for this enum to distinguish either.
  venueClaimRejected,
  // The review loop's missing link: notify_venue_submission_review()
  // fires these on venue_about_submissions/venue_photo_submissions going
  // pending -> approved/rejected — see that trigger's own migration
  // comment for why there is no "received" counterpart to these four
  // (unlike the claim types above): the in-app confirmation shown at
  // submission time already covers that half.
  venueAboutApproved,
  venueAboutRejected,
  venuePhotoApproved,
  venuePhotoRejected,
  // A venue's own event (20261018130000): admin_approve_event /
  // admin_reject_event notify the submitter. Only get_notifications_v2
  // returns these; get_notifications() hides them from older builds.
  eventApproved,
  eventRejected,
  // Shared trips (20261022120000): invite_to_trip notifies the invitee,
  // respond_to_trip_invite the inviter when they accept. Only
  // get_notifications_v3 returns these.
  tripInviteReceived,
  tripInviteAccepted,
  // A venue the recipient follows published an event (20261030130000):
  // fanned out to the host venue's followers. Only get_notifications_v4
  // returns it.
  followedVenueEvent,

  // A happy birthday from Mantelier, on the day (20261101210000). Only
  // get_notifications_v5 returns it.
  birthday,

  // Bookings for a month the member planned open tomorrow
  // (20261101400000). Only get_notifications_v6 returns it.
  bookingWindowOpening,

  // Invite links (20261101670000). To the sender: someone accepted their
  // link; someone asks to join their trip through a group link. To the
  // person who used it: let in on the trip, or not. Only
  // get_notifications_v7 returns these.
  inviteLinkAccepted,
  inviteLinkJoinRequest,
  inviteLinkJoinApproved,
  inviteLinkJoinDeclined,

  // Visit companions (20261101850000). To the friend: you were tagged on
  // a visit. To the owner of the visit: the friend said yes. Only
  // get_notifications_v8 returns these.
  visitTagReceived,
  visitTagAccepted,

  // Chapeau (20261101860000): friends gave one on a visit, stay or event
  // stamp; one row per item while unread. Only get_notifications_v9.
  chapeauReceived,

  // Groups (20261102130000). To the invitee (pushed): a friend invited you
  // to a group. To the other members: something was shared, a list was
  // started. To the poster: members gave a Chapeau, one row per post
  // while unread. Only get_notifications_v10 returns these.
  groupInviteReceived,
  groupPostAdded,
  groupListAdded,
  groupPostChapeau,

  // We marked a new hottest place (20261102240000): to every member,
  // pushed unless they turned it off. Only get_notifications_v11.
  hottestPlaceAdded,

  // A friend suggested a restaurant or hotel for a trip you show on your
  // profile (20261102270000): pushed under the friends toggle. Only
  // get_notifications_v12.
  tripTipReceived,

  // A friend completed a challenge (20261102310000): in the app only, one
  // per challenge and period, moved to the newest friend who completed it.
  // Only get_notifications_v13.
  friendChallengeCompleted,

  // A group reached a challenge together (20261102320000): to every member
  // who has not muted the group, in the app only. groupId/groupName and
  // challengeTitle say which. Only get_notifications_v13.
  groupChallengeCompleted,

  // A friend asked you where to go (20261102500000): pushed under the
  // friends toggle. other* is the friend who asked; askId and askQuestion
  // say which question. Only get_notifications_v14.
  friendAskReceived,

  // Friends answered your question: one per question while unread, moved
  // up by each new answer. other* is the friend who answered last and
  // askAnswerCount counts every answer. Only get_notifications_v14.
  friendAskAnswered;

  static AppNotificationType fromWire(String value) => switch (value) {
    'friend_request_received' => AppNotificationType.friendRequestReceived,
    'friend_request_accepted' => AppNotificationType.friendRequestAccepted,
    'missing_listing_added' => AppNotificationType.missingListingAdded,
    'venue_invite_received' => AppNotificationType.venueInviteReceived,
    'venue_invite_accepted' => AppNotificationType.venueInviteAccepted,
    'venue_invite_declined' => AppNotificationType.venueInviteDeclined,
    'venue_claim_received' => AppNotificationType.venueClaimReceived,
    'venue_claim_approved' => AppNotificationType.venueClaimApproved,
    'venue_claim_rejected' => AppNotificationType.venueClaimRejected,
    'venue_about_approved' => AppNotificationType.venueAboutApproved,
    'venue_about_rejected' => AppNotificationType.venueAboutRejected,
    'venue_photo_approved' => AppNotificationType.venuePhotoApproved,
    'venue_photo_rejected' => AppNotificationType.venuePhotoRejected,
    'event_approved' => AppNotificationType.eventApproved,
    'event_rejected' => AppNotificationType.eventRejected,
    'trip_invite_received' => AppNotificationType.tripInviteReceived,
    'trip_invite_accepted' => AppNotificationType.tripInviteAccepted,
    'followed_venue_event' => AppNotificationType.followedVenueEvent,
    'birthday' => AppNotificationType.birthday,
    'booking_window_opening' => AppNotificationType.bookingWindowOpening,
    'invite_link_accepted' => AppNotificationType.inviteLinkAccepted,
    'invite_link_join_request' => AppNotificationType.inviteLinkJoinRequest,
    'invite_link_join_approved' => AppNotificationType.inviteLinkJoinApproved,
    'invite_link_join_declined' => AppNotificationType.inviteLinkJoinDeclined,
    'visit_tag_received' => AppNotificationType.visitTagReceived,
    'visit_tag_accepted' => AppNotificationType.visitTagAccepted,
    'chapeau_received' => AppNotificationType.chapeauReceived,
    'group_invite_received' => AppNotificationType.groupInviteReceived,
    'group_post_added' => AppNotificationType.groupPostAdded,
    'group_list_added' => AppNotificationType.groupListAdded,
    'group_post_chapeau' => AppNotificationType.groupPostChapeau,
    'hottest_place_added' => AppNotificationType.hottestPlaceAdded,
    'trip_tip_received' => AppNotificationType.tripTipReceived,
    'friend_challenge_completed' =>
      AppNotificationType.friendChallengeCompleted,
    'group_challenge_completed' => AppNotificationType.groupChallengeCompleted,
    'friend_ask_received' => AppNotificationType.friendAskReceived,
    'friend_ask_answered' => AppNotificationType.friendAskAnswered,
    _ => throw ArgumentError('Unknown notification type: $value'),
  };

  /// [fromWire], but null for a type this build doesn't know — a newer
  /// server's — so the list skips that one row instead of failing whole.
  static AppNotificationType? tryFromWire(String value) {
    try {
      return fromWire(value);
    } on ArgumentError {
      return null;
    }
  }
}

/// One row from `get_notifications()` — already joined with per-type
/// display context server-side (see the RPC's own comment for why a
/// plain client-side join can't do this: `profiles_read` is fully
/// owner-only, so a friend-request notification's "other person" is only
/// reachable through this security-definer function, same as
/// FriendRequest/Friendship elsewhere in this app).
///
/// Only the fields relevant to [type] are ever non-null — a
/// [friendRequestReceived]/[friendRequestAccepted] notification carries
/// the `other*` fields, a [missingListingAdded] one carries the
/// `listing*` fields, a [venueInviteReceived]/[venueInviteAccepted]/
/// [venueInviteDeclined] one carries both `other*` (the invite's other
/// participant) and `invite*`, a [venueClaimReceived]/
/// [venueClaimApproved]/[venueClaimRejected] one carries only `claim*` —
/// there is no "other person" on a claim, it's a status update about the
/// claimant's own request — and a [venueAboutApproved]/
/// [venueAboutRejected]/[venuePhotoApproved]/[venuePhotoRejected] one
/// carries only `submission*`, same reasoning as claims.
class AppNotification {
  final String id;
  final AppNotificationType type;
  final String subjectType;
  final String subjectId;
  final bool isRead;
  final DateTime createdAt;

  final String? otherUserId;
  final String? otherUsername;
  final String? otherDisplayName;
  final String? otherAvatarUrl;

  final String? listingSubjectType;
  final String? listingName;
  final String? listingCity;

  // subjectId doubles as the invite id when subjectType == 'venue_invite'
  // (same convention `_accept`/`_decline` already use for friendship rows
  // in NotificationsScreen) — no separate inviteId field needed.
  final String? inviteVenueType;
  final String? inviteVenueId;
  final String? inviteVenueName;
  final String? inviteVenueCity;
  final String? inviteNote;
  final String? inviteStatus;
  final DateTime? inviteExpiresAt;

  // subjectId doubles as the claim id when subjectType == 'venue_claim' —
  // same convention as inviteVenueId above. claimReviewNote mirrors
  // submissionReviewNote's own rule below — only ever non-null on a
  // rejected (or blocked) claim, written by reject_venue_claim.
  final String? claimVenueType;
  final String? claimVenueId;
  final String? claimVenueName;
  final String? claimVenueCity;
  final String? claimReviewNote;

  // subjectId doubles as the submission id when subjectType ==
  // 'venue_about_submission'/'venue_photo_submission' — same convention
  // as inviteVenueId/claimVenueId above. submissionReviewNote is only
  // ever non-null on a rejected submission (approve_venue_about/
  // approve_venue_photo never write one) — how the rejection
  // notification carries the reviewer's note.
  final String? submissionVenueType;
  final String? submissionVenueId;
  final String? submissionVenueName;
  final String? submissionVenueCity;
  final String? submissionReviewNote;

  // The friendship's CURRENT status when subjectType == 'friendship'
  // (20261012120000): 'pending'/'accepted'/'declined'/'blocked', or null
  // once the friendship row is gone (cancelled by the sender, or
  // removed). [hasFriendshipStatus] is false when the server predates
  // that column — the only way to tell "no such column" from "row gone".
  final String? friendshipStatus;
  final bool hasFriendshipStatus;

  // subjectId doubles as the event id when subjectType == 'event'
  // (get_notifications_v2). eventReviewNote is only ever set on a
  // rejected event — the note admin_reject_event requires.
  final String? eventName;
  final DateTime? eventStartDate;
  final String? eventReviewNote;
  final String? eventVenueName;

  // subjectId doubles as the planned_trip_members id when subjectType ==
  // 'planned_trip_member' (get_notifications_v3) — what
  // respond_to_trip_invite takes. tripMemberStatus is the membership's
  // CURRENT status ('pending'/'accepted'/'declined'), or null once it's
  // gone (withdrawn, removed, trip deleted).
  final String? tripId;
  final String? tripTitle;
  final DateTime? tripStartDate;
  final DateTime? tripEndDate;
  final String? tripMemberStatus;

  // subjectId is the booking_reminders id when subjectType ==
  // 'booking_reminder' (get_notifications_v6). What the reminder said, as
  // fixed when it was sent: dates and time local to bookingTimezone,
  // bookingOpensTime null when the time is not known.
  final String? bookingRestaurantId;
  final String? bookingRestaurantName;
  final DateTime? bookingPlannedMonth;
  final DateTime? bookingOpensOn;
  final String? bookingOpensTime;
  final String? bookingTimezone;

  // subjectId is the invite_link_redemptions id when subjectType ==
  // 'invite_link_redemption' (get_notifications_v7): what
  // decide_invite_link_join takes. linkRedemptionStatus is its CURRENT
  // status ('approved'/'awaiting_approval'/'declined'/'removed').
  // linkVisitId is the visit copied into the other person's Passport, null
  // when they left it out.
  final String? linkKind;
  final String? linkVenueName;
  final DateTime? linkVisitedOn;
  final String? linkTripId;
  final String? linkTripTitle;
  final String? linkRedemptionStatus;
  final bool? linkBecameFriends;
  final String? linkVisitId;

  // subjectId is the visit_companions id when subjectType ==
  // 'visit_companion' (get_notifications_v8): what respond_to_visit_tag
  // takes. tagStatus is its CURRENT status ('pending', 'accepted',
  // 'declined'), null once the tag was removed. tagVisitId is the owner's
  // visit; tagCopyVisitId the friend's own copy, when they added it.
  final String? tagStatus;
  final String? tagVisitId;
  final String? tagEntityType;
  final String? tagEntityId;
  final String? tagVenueName;
  final DateTime? tagVisitedOn;
  final String? tagCopyVisitId;

  // Chapeau: how many there are now, the item's name (restaurant, hotel
  // or event) and, for a visit, 'restaurant' or 'hotel'. subjectType is
  // 'visit' or 'event_stamp'; otherUser* is the latest to give one.
  final int? chapeauCount;
  final String? chapeauSubjectName;
  final String? chapeauEntityType;

  // Groups (get_notifications_v10). subjectType is 'group_member' (an
  // invite: groupMemberStatus is the invite's CURRENT status, 'invited',
  // 'member' or 'declined', null once withdrawn or the group is gone),
  // 'group_post' (groupPostKind and groupSubjectName name what was
  // shared) or 'member_list' (groupListTitle). otherUser* is whoever
  // invited, shared, started the list or gave the latest Chapeau.
  final String? groupId;
  final String? groupName;
  final String? groupMemberStatus;
  final String? groupPostKind;
  final String? groupSubjectName;
  final String? groupListTitle;

  // A new hottest place (get_notifications_v11): the restaurant it names.
  // subjectId is the hottest_places row, not the restaurant.
  final String? hottestRestaurantId;
  final String? hottestRestaurantName;
  final String? hottestRestaurantCity;

  // A trip tip (get_notifications_v12): the venue suggested and the trip.
  // subjectId is the trip_tips row. other* is the friend who gave it.
  final String? tipVenueName;
  final String? tipVenueCity;
  final String? tipTripId;
  final String? tipTripTitle;

  // A friend's completed challenge (get_notifications_v13). other* is the
  // newest friend who completed it; challengeFriendCount counts every
  // friend who has, in the same period, that friend included.
  final String? challengeId;
  final String? challengeTitle;
  final int? challengeFriendCount;

  // A question to friends (get_notifications_v14). subjectId is the
  // friend_asks row, the same as askId.
  final String? askId;
  final String? askQuestion;
  final int? askAnswerCount;

  const AppNotification({
    required this.id,
    required this.type,
    required this.subjectType,
    required this.subjectId,
    required this.isRead,
    required this.createdAt,
    this.otherUserId,
    this.otherUsername,
    this.otherDisplayName,
    this.otherAvatarUrl,
    this.listingSubjectType,
    this.listingName,
    this.listingCity,
    this.inviteVenueType,
    this.inviteVenueId,
    this.inviteVenueName,
    this.inviteVenueCity,
    this.inviteNote,
    this.inviteStatus,
    this.inviteExpiresAt,
    this.claimVenueType,
    this.claimVenueId,
    this.claimVenueName,
    this.claimVenueCity,
    this.claimReviewNote,
    this.submissionVenueType,
    this.submissionVenueId,
    this.submissionVenueName,
    this.submissionVenueCity,
    this.submissionReviewNote,
    this.friendshipStatus,
    this.hasFriendshipStatus = false,
    this.eventName,
    this.eventStartDate,
    this.eventReviewNote,
    this.eventVenueName,
    this.tripId,
    this.tripTitle,
    this.tripStartDate,
    this.tripEndDate,
    this.tripMemberStatus,
    this.bookingRestaurantId,
    this.bookingRestaurantName,
    this.bookingPlannedMonth,
    this.bookingOpensOn,
    this.bookingOpensTime,
    this.bookingTimezone,
    this.linkKind,
    this.linkVenueName,
    this.linkVisitedOn,
    this.linkTripId,
    this.linkTripTitle,
    this.linkRedemptionStatus,
    this.linkBecameFriends,
    this.linkVisitId,
    this.tagStatus,
    this.tagVisitId,
    this.tagEntityType,
    this.tagEntityId,
    this.tagVenueName,
    this.tagVisitedOn,
    this.tagCopyVisitId,
    this.chapeauCount,
    this.chapeauSubjectName,
    this.chapeauEntityType,
    this.groupId,
    this.groupName,
    this.groupMemberStatus,
    this.groupPostKind,
    this.groupSubjectName,
    this.groupListTitle,
    this.hottestRestaurantId,
    this.hottestRestaurantName,
    this.hottestRestaurantCity,
    this.tipVenueName,
    this.tipVenueCity,
    this.tipTripId,
    this.tipTripTitle,
    this.challengeId,
    this.challengeTitle,
    this.challengeFriendCount,
    this.askId,
    this.askQuestion,
    this.askAnswerCount,
  });

  /// A booking reminder's line: "Bookings for March 2027 at Le Pré
  /// Catelan open on 1 January at 10:00 (Paris time)." Read any time
  /// after it was sent, so it names the date rather than "tomorrow".
  String get bookingReminderDescription {
    final name = bookingRestaurantName ?? 'a restaurant on your wishlist';
    final month = bookingPlannedMonth == null
        ? 'your month'
        : monthYear(bookingPlannedMonth!);
    final on = bookingOpensOn;
    if (on == null) return 'Bookings for $month at $name open soon.';
    final time = bookingOpensTime == null
        ? ''
        : ' at ${bookingOpensTime!.substring(0, 5)} '
              '(${timezoneCity(bookingTimezone ?? '')} time)';
    return 'Bookings for $month at $name open on '
        '${on.day} ${monthNames[on.month - 1]} ${on.year}$time.';
  }

  /// A completed challenge's title line: "Cleo", or "Cleo and 2 others"
  /// when more friends completed it in the same period.
  String get challengeHeadline {
    final others = (challengeFriendCount ?? 1) - 1;
    if (others <= 0) return otherLabel;
    return '$otherLabel and $others ${others == 1 ? 'other' : 'others'}';
  }

  /// [fromRow], but null for a notification type this build doesn't know.
  static AppNotification? tryFromRow(Map<String, dynamic> row) {
    if (AppNotificationType.tryFromWire(row['type'] as String) == null) {
      return null;
    }
    return AppNotification.fromRow(row);
  }

  factory AppNotification.fromRow(Map<String, dynamic> row) => AppNotification(
    id: row['id'] as String,
    type: AppNotificationType.fromWire(row['type'] as String),
    subjectType: row['subject_type'] as String,
    subjectId: row['subject_id'] as String,
    isRead: row['is_read'] as bool,
    createdAt: DateTime.parse(row['created_at'] as String),
    otherUserId: row['other_user_id'] as String?,
    otherUsername: row['other_username'] as String?,
    otherDisplayName: row['other_display_name'] as String?,
    otherAvatarUrl: row['other_avatar_url'] as String?,
    listingSubjectType: row['listing_subject_type'] as String?,
    listingName: row['listing_name'] as String?,
    listingCity: row['listing_city'] as String?,
    inviteVenueType: row['invite_venue_type'] as String?,
    inviteVenueId: row['invite_venue_id'] as String?,
    inviteVenueName: row['invite_venue_name'] as String?,
    inviteVenueCity: row['invite_venue_city'] as String?,
    inviteNote: row['invite_note'] as String?,
    inviteStatus: row['invite_status'] as String?,
    inviteExpiresAt: row['invite_expires_at'] == null
        ? null
        : DateTime.parse(row['invite_expires_at'] as String),
    claimVenueType: row['claim_venue_type'] as String?,
    claimVenueId: row['claim_venue_id'] as String?,
    claimVenueName: row['claim_venue_name'] as String?,
    claimVenueCity: row['claim_venue_city'] as String?,
    claimReviewNote: row['claim_review_note'] as String?,
    submissionVenueType: row['submission_venue_type'] as String?,
    submissionVenueId: row['submission_venue_id'] as String?,
    submissionVenueName: row['submission_venue_name'] as String?,
    submissionVenueCity: row['submission_venue_city'] as String?,
    submissionReviewNote: row['submission_review_note'] as String?,
    friendshipStatus: row['friendship_status'] as String?,
    hasFriendshipStatus: row.containsKey('friendship_status'),
    eventName: row['event_name'] as String?,
    eventStartDate: row['event_start_date'] == null
        ? null
        : DateTime.parse('${row['event_start_date']}T00:00:00Z'),
    eventReviewNote: row['event_review_note'] as String?,
    eventVenueName: row['event_venue_name'] as String?,
    tripId: row['trip_id'] as String?,
    tripTitle: row['trip_title'] as String?,
    tripStartDate: row['trip_start_date'] == null
        ? null
        : DateTime.parse(row['trip_start_date'] as String),
    tripEndDate: row['trip_end_date'] == null
        ? null
        : DateTime.parse(row['trip_end_date'] as String),
    tripMemberStatus: row['trip_member_status'] as String?,
    bookingRestaurantId: row['booking_restaurant_id'] as String?,
    bookingRestaurantName: row['booking_restaurant_name'] as String?,
    bookingPlannedMonth: row['booking_planned_month'] == null
        ? null
        : DateTime.parse(row['booking_planned_month'] as String),
    bookingOpensOn: row['booking_opens_on'] == null
        ? null
        : DateTime.parse(row['booking_opens_on'] as String),
    bookingOpensTime: row['booking_opens_time'] as String?,
    bookingTimezone: row['booking_timezone'] as String?,
    linkKind: row['link_kind'] as String?,
    linkVenueName: row['link_venue_name'] as String?,
    linkVisitedOn: row['link_visited_on'] == null
        ? null
        : DateTime.parse(row['link_visited_on'] as String),
    linkTripId: row['link_trip_id'] as String?,
    linkTripTitle: row['link_trip_title'] as String?,
    linkRedemptionStatus: row['link_redemption_status'] as String?,
    linkBecameFriends: row['link_became_friends'] as bool?,
    linkVisitId: row['link_visit_id'] as String?,
    tagStatus: row['tag_status'] as String?,
    tagVisitId: row['tag_visit_id'] as String?,
    tagEntityType: row['tag_entity_type'] as String?,
    tagEntityId: row['tag_entity_id'] as String?,
    tagVenueName: row['tag_venue_name'] as String?,
    tagVisitedOn: row['tag_visited_on'] == null
        ? null
        : DateTime.parse(row['tag_visited_on'] as String),
    tagCopyVisitId: row['tag_copy_visit_id'] as String?,
    chapeauCount: (row['chapeau_count'] as num?)?.toInt(),
    chapeauSubjectName: row['chapeau_subject_name'] as String?,
    chapeauEntityType: row['chapeau_entity_type'] as String?,
    groupId: row['group_id'] as String?,
    groupName: row['group_name'] as String?,
    groupMemberStatus: row['group_member_status'] as String?,
    groupPostKind: row['group_post_kind'] as String?,
    groupSubjectName: row['group_subject_name'] as String?,
    groupListTitle: row['group_list_title'] as String?,
    hottestRestaurantId: row['hottest_restaurant_id'] as String?,
    hottestRestaurantName: row['hottest_restaurant_name'] as String?,
    hottestRestaurantCity: row['hottest_restaurant_city'] as String?,
    tipVenueName: row['tip_venue_name'] as String?,
    tipVenueCity: row['tip_venue_city'] as String?,
    tipTripId: row['tip_trip_id'] as String?,
    tipTripTitle: row['tip_trip_title'] as String?,
    challengeId: row['challenge_id'] as String?,
    challengeTitle: row['challenge_title'] as String?,
    challengeFriendCount: (row['challenge_friend_count'] as num?)?.toInt(),
    askId: row['ask_id'] as String?,
    askQuestion: row['ask_question'] as String?,
    askAnswerCount: (row['ask_answer_count'] as num?)?.toInt(),
  );

  /// Whether a friend_request_received row should still offer
  /// Accept/Decline. Against a server that predates friendship_status it
  /// keeps the old always-offer behaviour, so this build and that
  /// migration can ship in either order.
  bool get friendRequestIsPending =>
      !hasFriendshipStatus || friendshipStatus == 'pending';

  /// True only for a still-`pending` invite whose [inviteExpiresAt] has
  /// passed — never a stored status, computed at read time (see
  /// send_venue_invite's own migration comment for why). The recipient's
  /// row for it must stay visible and marked "Expired", never disappear —
  /// confirmed as an explicit product requirement, not a default guess.
  bool get inviteIsExpired =>
      inviteStatus == 'pending' &&
      inviteExpiresAt != null &&
      inviteExpiresAt!.isBefore(DateTime.now());

  /// Same fallback order as Friendship/FriendRequest.label elsewhere in
  /// this app: a real name, then "@username", then a neutral default —
  /// never a blank row.
  String get otherLabel {
    final name = otherDisplayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final username = otherUsername?.trim();
    if (username != null && username.isNotEmpty) return '@$username';
    return 'Mantelier member';
  }
}
