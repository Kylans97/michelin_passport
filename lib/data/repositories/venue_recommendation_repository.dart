import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/friendship.dart';
import 'friendship_repository.dart';

/// Longest recommendation note, matching the database check.
const venueRecommendationMaxLength = 200;

/// One friend's recommendation of a venue, with who wrote it.
class FriendRecommendation {
  final Friendship friend;
  final String note;
  final DateTime updatedAt;

  const FriendRecommendation({
    required this.friend,
    required this.note,
    required this.updatedAt,
  });
}

/// What a venue page shows: friends' notes by name, the member's own
/// note, and how many other members recommend it (null under 3).
class VenueRecommendations {
  final List<FriendRecommendation> friends;
  final String? mine;
  final int? memberCount;

  const VenueRecommendations({
    this.friends = const [],
    this.mine,
    this.memberCount,
  });

  static const empty = VenueRecommendations();
}

/// Members' recommendations of restaurants and hotels
/// (20261101980000). Friends read a note by name through RLS
/// (`venue_recommendations_read`: the writer or an accepted friend);
/// everyone else gets only a count from get_venue_recommendation_count.
/// Before the migration is applied every read returns nothing.
class VenueRecommendationRepository {
  VenueRecommendationRepository(this._client)
    : _friends = FriendshipRepository(_client);

  final SupabaseClient _client;
  final FriendshipRepository _friends;

  static bool _missing(PostgrestException e) =>
      e.code == 'PGRST202' || e.code == 'PGRST205' || e.code == '42P01';

  /// Friends' notes (newest first), the viewer's own, and the count.
  Future<VenueRecommendations> forVenue({
    required String entityType,
    required String entityId,
  }) async {
    final viewerId = _client.auth.currentUser?.id;
    if (viewerId == null) return VenueRecommendations.empty;
    try {
      final (friends, rows, count) = await (
        _friends.getFriends(),
        _client
            .from('venue_recommendations')
            .select('user_id, note, updated_at')
            .eq('entity_type', entityType)
            .eq('entity_id', entityId)
            .order('updated_at', ascending: false),
        _client.rpc(
          'get_venue_recommendation_count',
          params: {'p_entity_type': entityType, 'p_entity_id': entityId},
        ),
      ).wait;
      final byId = {for (final f in friends) f.friendId: f};
      String? mine;
      final fromFriends = <FriendRecommendation>[];
      for (final row in (rows as List).cast<Map<String, dynamic>>()) {
        final userId = row['user_id'] as String;
        if (userId == viewerId) {
          mine = row['note'] as String;
        } else if (byId[userId] case final friend?) {
          fromFriends.add(
            FriendRecommendation(
              friend: friend,
              note: row['note'] as String,
              updatedAt: DateTime.parse(row['updated_at'] as String),
            ),
          );
        }
      }
      return VenueRecommendations(
        friends: fromFriends,
        mine: mine,
        memberCount: (count as num?)?.toInt(),
      );
    } on PostgrestException catch (e) {
      if (_missing(e)) return VenueRecommendations.empty;
      rethrow;
    }
  }

  /// Friends' notes for many venues at once, keyed `r:<id>` / `h:<id>`,
  /// newest first: Explore's "Your friends' favourites" and the why line
  /// under "Most saved by members". One request.
  Future<Map<String, List<FriendRecommendation>>> friendsNotesFor({
    required List<Friendship> friends,
    Iterable<String> restaurantIds = const [],
    Iterable<String> hotelIds = const [],
  }) async {
    if (friends.isEmpty) return const {};
    final ids = {...restaurantIds, ...hotelIds}.toList();
    if (ids.isEmpty) return const {};
    final byId = {for (final f in friends) f.friendId: f};
    try {
      final rows = await _client
          .from('venue_recommendations')
          .select('user_id, entity_type, entity_id, note, updated_at')
          .inFilter('entity_id', ids)
          .inFilter('user_id', byId.keys.toList())
          .order('updated_at', ascending: false);
      final out = <String, List<FriendRecommendation>>{};
      for (final row in (rows as List).cast<Map<String, dynamic>>()) {
        final friend = byId[row['user_id']];
        if (friend == null) continue;
        final key =
            '${row['entity_type'] == 'hotel' ? 'h' : 'r'}:${row['entity_id']}';
        out
            .putIfAbsent(key, () => [])
            .add(
              FriendRecommendation(
                friend: friend,
                note: row['note'] as String,
                updatedAt: DateTime.parse(row['updated_at'] as String),
              ),
            );
      }
      return out;
    } on PostgrestException catch (e) {
      if (_missing(e)) return const {};
      rethrow;
    }
  }

  /// Friends' newest notes across all venues, at most [limit], each with
  /// its venue: `(entityType, entityId, recommendation)`.
  Future<List<({String entityType, String entityId, FriendRecommendation rec})>>
  recentFriendsNotes({
    required List<Friendship> friends,
    int limit = 30,
  }) async {
    if (friends.isEmpty) return const [];
    final byId = {for (final f in friends) f.friendId: f};
    try {
      final rows = await _client
          .from('venue_recommendations')
          .select('user_id, entity_type, entity_id, note, updated_at')
          .inFilter('user_id', byId.keys.toList())
          .order('updated_at', ascending: false)
          .limit(limit);
      return [
        for (final row in (rows as List).cast<Map<String, dynamic>>())
          if (byId[row['user_id']] case final friend?)
            (
              entityType: row['entity_type'] as String,
              entityId: row['entity_id'] as String,
              rec: FriendRecommendation(
                friend: friend,
                note: row['note'] as String,
                updatedAt: DateTime.parse(row['updated_at'] as String),
              ),
            ),
      ];
    } on PostgrestException catch (e) {
      if (_missing(e)) return const [];
      rethrow;
    }
  }

  /// Saves the viewer's note (trimmed). The database refuses it for a
  /// place the viewer has no visit to.
  Future<void> save({
    required String entityType,
    required String entityId,
    required String note,
  }) async {
    final userId = _client.auth.currentUser!.id;
    await _client.from('venue_recommendations').upsert({
      'user_id': userId,
      'entity_type': entityType,
      'entity_id': entityId,
      'note': note.trim(),
    }, onConflict: 'user_id,entity_type,entity_id');
  }

  Future<void> remove({
    required String entityType,
    required String entityId,
  }) async {
    final userId = _client.auth.currentUser!.id;
    await _client
        .from('venue_recommendations')
        .delete()
        .eq('user_id', userId)
        .eq('entity_type', entityType)
        .eq('entity_id', entityId);
  }
}
