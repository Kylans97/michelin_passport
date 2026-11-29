import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/event_time.dart';
import '../../features/community/friends_activity.dart';
import '../../features/community/friends_plans.dart';
import '../../models/planned_trip.dart';
import '../../models/event.dart';
import '../../models/event_attendance.dart';
import '../../models/friend_venue_photo.dart';
import '../../models/friendship.dart';
import 'events_repository.dart' show publishedEventsOnly;
import 'event_attendance_repository.dart';
import 'friendship_repository.dart';
import 'photo_repository.dart';
import 'planned_trips_repository.dart';
import 'venue_invite_repository.dart';
import 'visit_wine_repository.dart';
import 'visit_companion_repository.dart';
import 'visited_repository.dart';

/// Loads Friends' Activity ([buildFriendActivity]) for the signed-in user.
///
/// No RPC and no migration: every query is a plain table read filtered to
/// the caller's accepted friends, so RLS decides what comes back exactly as
/// it does on a friend's profile — visits, Interested/Going and confirmed
/// attendance only where the friend chose `friends`, nothing once the
/// friendship ends or is blocked. Five queries regardless of how many
/// friends: friends, visits (+ one restaurants and one hotels lookup),
/// intents, stamps, and one events lookup shared by both.
class FriendActivityRepository {
  final SupabaseClient _client;
  final FriendshipRepository _friends;
  final VisitedRepository _visits;

  FriendActivityRepository(this._client)
    : _friends = FriendshipRepository(_client),
      _visits = VisitedRepository(_client);

  Future<List<FriendActivity>> load({List<Friendship>? friends}) async {
    final friendList = friends ?? await _friends.getFriends();
    final ids = [for (final f in friendList) f.friendId];
    if (ids.isEmpty) return const [];

    final (visitsByFriend, intentResult, stampResult) = await (
      _visits.loadPassportVenuesForUsers(ids),
      _client
          .from('event_attendance')
          .select('event_id, user_id, status, created_at')
          .inFilter('user_id', ids),
      _client
          .from('event_confirmed_attendance')
          .select('id, event_id, user_id, confirmed_at, rating')
          .inFilter('user_id', ids),
    ).wait;
    final intentRows = (intentResult as List).cast<Map<String, dynamic>>();
    final stampRows = (stampResult as List).cast<Map<String, dynamic>>();
    final eventsById = await _eventsById({
      for (final row in [...intentRows, ...stampRows])
        row['event_id'] as String,
    });

    final now = DateTime.now().toUtc();
    final intents = [
      for (final row in intentRows)
        if (eventsById[row['event_id'] as String] case final event?)
          if (event.cancelledAt == null &&
              !eventHasEnded(
                endAt: event.endAt,
                endDate: event.endDate,
                timezone: event.timezone,
                now: now,
              ))
            FriendEventIntent(
              userId: row['user_id'] as String,
              event: event,
              status: EventIntentStatus.fromDbValue(row['status'] as String?),
              createdAt: DateTime.parse(row['created_at'] as String),
            ),
    ];
    final stamps = [
      for (final row in stampRows)
        if (eventsById[row['event_id'] as String] case final event?)
          FriendEventStamp(
            id: row['id'] as String?,
            userId: row['user_id'] as String,
            event: event,
            confirmedAt: DateTime.parse(row['confirmed_at'] as String),
            rating: (row['rating'] as num?)?.toInt(),
          ),
    ];

    // Who was there (20261101850000): one call for every visible visit.
    // Best-effort: without it the feed is the same, one row per visit.
    var companions = const <String, List<VisitCompanion>>{};
    try {
      companions = await VisitCompanionRepository(_client).forVisits([
        for (final entries in visitsByFriend.values)
          for (final entry in entries)
            for (final visit in entry.visits) visit.id,
      ]);
    } catch (_) {}

    return buildFriendActivity(
      friends: friendList,
      visitsByFriend: visitsByFriend,
      intents: intents,
      stamps: stamps,
      companionsByVisit: companions,
      viewerId: _client.auth.currentUser?.id,
    );
  }

  /// The friends who have been to one restaurant or hotel, most recent
  /// visit first — Restaurant/Hotel Detail's "friends who've been" row.
  /// Same RLS as [load]: a friend counts only through a visit they marked
  /// `friends`, so this never reveals a private visit, and never a score
  /// (only `user_id` and the date are read).
  /// Friends round one (2026-11-22): the viewer's own intents and visited
  /// venues (to say "You're going too" and to leave out what they know),
  /// their plans with friends, and wines friends would drink again. Each
  /// part falls back to empty on its own; the tab never fails on it.
  Future<FriendsTabExtras> loadExtras(List<Friendship> friends) async {
    final viewerId = _client.auth.currentUser?.id;
    if (viewerId == null) return FriendsTabExtras.empty;
    Future<T> orElse<T>(Future<T> future, T fallback) =>
        future.catchError((Object _) => fallback);

    final trips = PlannedTripsRepository(_client);
    final (myIntents, myVisited, invites, myTrips, wines) = await (
      orElse(
        EventAttendanceRepository(_client).getMyIntents(viewerId),
        const <String, EventIntentStatus>{},
      ),
      orElse(_visits.loadVisitedVenueKeys(viewerId), const <String>{}),
      orElse(
        VenueInviteRepository(_client).loadPlansInMotion(viewerId),
        const <VenueInvitePlan>[],
      ),
      orElse(trips.loadTrips(viewerId), const <PlannedTrip>[]),
      orElse(
        VisitWineRepository(
          _client,
        ).loadAgainWinesFor([for (final f in friends) f.friendId]),
        const <({String userId, CellarWine wine})>[],
      ),
    ).wait;
    final members = await orElse(
      trips.loadAcceptedMemberIds([for (final t in myTrips) t.id]),
      const <String, Set<String>>{},
    );
    return FriendsTabExtras(
      myIntents: myIntents,
      myVisitedKeys: myVisited,
      plans: plansInMotion(
        invites: invites,
        trips: myTrips,
        membersByTrip: members,
        friends: friends,
        viewerId: viewerId,
        today: DateTime.now(),
      ),
      wines: friendAgainWines(wines: wines, friends: friends),
    );
  }

  Future<List<Friendship>> loadFriendsWhoVisited({
    required String entityType,
    required String entityId,
  }) async {
    final friends = await _friends.getFriends();
    if (friends.isEmpty) return const [];
    final byId = {for (final f in friends) f.friendId: f};
    final rows = await _client
        .from('visits')
        .select('user_id')
        .eq('entity_type', entityType)
        .eq('entity_id', entityId)
        .inFilter('user_id', byId.keys.toList())
        .order('visited_on', ascending: false);
    final seen = <String>{};
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        if (seen.add(row['user_id'] as String)) ?byId[row['user_id']],
    ];
  }

  /// Friends' photos of one restaurant or hotel, newest taken first —
  /// "From your friends" on Restaurant/Hotel Detail. Only visits a friend
  /// marked `friends` count (visits_read and photos_read already enforce
  /// that; [VisitedRepository.loadSharedVisitsAt] filters on it too), so
  /// a private visit's photos never appear. Four requests regardless of
  /// how many friends: friends, their visits here, those visits' photos,
  /// one batch of signed URLs (plus thumbnails when transforms are on).
  Future<FriendVenuePhotos> loadFriendPhotosAtVenue({
    required String entityType,
    required String entityId,
    int limit = 24,
  }) async {
    final friends = await _friends.getFriends();
    if (friends.isEmpty) return FriendVenuePhotos.empty;
    final byId = {for (final f in friends) f.friendId: f};
    final visits = await _visits.loadSharedVisitsAt(
      entityType: entityType,
      entityId: entityId,
      userIds: byId.keys.toList(),
    );
    if (visits.isEmpty) return FriendVenuePhotos.empty;
    final visitById = {for (final v in visits) v.id: v};

    final photoRepo = PhotoRepository(_client);
    final photos = await photoRepo.loadPhotosForVisits(
      visitById.keys.toList(),
      limit: limit,
    );
    final items = [
      for (final photo in photos)
        if (visitById[photo.visitId] case final visit?)
          if (byId[visit.userId] case final friend?)
            FriendVenuePhoto(friend: friend, visit: visit, photo: photo),
    ];
    if (items.isEmpty) return FriendVenuePhotos.empty;

    final paths = [for (final item in items) item.photo.storagePath];
    final (urls, thumbnails) = await (
      photoRepo.resolveDisplayUrls(paths),
      photoRepo.resolveThumbnailUrls(paths),
    ).wait;
    return FriendVenuePhotos(
      items: items,
      urls: urls,
      thumbnails: {...urls, ...thumbnails},
    );
  }

  Future<Map<String, Event>> _eventsById(Set<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await _client
        .from('events')
        .select()
        .eq('moderation_status', publishedEventsOnly)
        .inFilter('id', ids.toList());
    return {
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        row['id'].toString(): Event.fromJson(row),
    };
  }
}
