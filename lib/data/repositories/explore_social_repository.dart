import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/explore/social_selectors.dart';
import '../../models/hotel.dart';
import '../../models/passport_venue.dart';
import '../../models/restaurant.dart';
import 'friendship_repository.dart';
import 'photo_repository.dart';
import 'visited_repository.dart';

/// What Explore's two friends' sections show, already selected.
class ExploreFriendsFeed {
  final List<FriendVisitItem> recent;
  final List<FriendFavourite> favourites;
  final List<TasteMatch> tasteMatches;

  const ExploreFriendsFeed({
    required this.recent,
    required this.favourites,
    this.tasteMatches = const [],
  });

  static const empty = ExploreFriendsFeed(recent: [], favourites: []);
}

/// Loads Explore's social sections. Friends' sections are plain table
/// reads through RLS (a friend's visit only when they marked it
/// `friends`); "Popular with members" is the one server aggregate, since
/// it counts visits RLS hides from the viewer, and it returns totals only.
class ExploreSocialRepository {
  ExploreSocialRepository(this._client)
    : _friends = FriendshipRepository(_client),
      _visits = VisitedRepository(_client),
      _photos = PhotoRepository(_client);

  final SupabaseClient _client;
  final FriendshipRepository _friends;
  final VisitedRepository _visits;
  final PhotoRepository _photos;

  /// "From your friends", "Your friends' favourites" and "Friends with
  /// your taste". Five requests at
  /// most: friends, their visible visits (+ one restaurants and one hotels
  /// lookup, in VisitedRepository), the viewer's own visited venues, and
  /// the cover photos of the cards that will actually show.
  Future<ExploreFriendsFeed> loadFriendsFeed({DateTime? today}) async {
    final viewerId = _client.auth.currentUser?.id;
    if (viewerId == null) return ExploreFriendsFeed.empty;
    final friends = await _friends.getFriends();
    if (friends.isEmpty) return ExploreFriendsFeed.empty;

    final (visitsByFriend, visitedKeys) = await (
      _visits.loadPassportVenuesForUsers([for (final f in friends) f.friendId]),
      _visits
          .loadVisitedVenueKeys(viewerId)
          .catchError((Object _) => <String>{}),
    ).wait;

    var recent = selectFromYourFriends(
      friends: friends,
      visitsByFriend: visitsByFriend,
      today: today ?? DateTime.now(),
    );
    // Covers are best-effort: without them every card shows the venue's
    // own card photo.
    try {
      final covers = await _photos.loadCoverPhotoUrlsForVisits([
        for (final item in recent) item.visit.id,
      ]);
      recent = [
        for (final item in recent) item.withPhoto(covers[item.visit.id]),
      ];
    } catch (_) {}

    return ExploreFriendsFeed(
      recent: recent,
      favourites: selectFriendsFavourites(
        friends: friends,
        visitsByFriend: visitsByFriend,
        viewerVisitedKeys: visitedKeys,
      ),
      tasteMatches: selectFriendsWithYourTaste(
        friends: friends,
        visitsByFriend: visitsByFriend,
        viewerVisitedKeys: visitedKeys,
      ),
    );
  }

  /// "Popular with members": anonymous totals from
  /// get_popular_with_members (20261101940000). Empty, never an error,
  /// until that migration is applied (PGRST202).
  Future<List<PopularVenue>> loadPopularWithMembers({int limit = 12}) async {
    if (_client.auth.currentUser == null) return const [];
    List rows;
    try {
      rows =
          await _client.rpc(
                'get_popular_with_members',
                params: {'p_limit': limit},
              )
              as List;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return const [];
      rethrow;
    }
    final totals = [
      for (final row in rows.cast<Map<String, dynamic>>())
        (
          type: row['entity_type'] as String,
          id: row['entity_id'] as String,
          count: (row['member_count'] as num).toInt(),
        ),
    ];
    if (totals.isEmpty) return const [];
    final (
      Map<String, Restaurant> restaurants,
      Map<String, Hotel> hotels,
    ) = await _visits.loadVenuesByIds(
      restaurantIds: [
        for (final t in totals)
          if (t.type == 'restaurant') t.id,
      ],
      hotelIds: [
        for (final t in totals)
          if (t.type == 'hotel') t.id,
      ],
    );
    return [
      for (final t in totals)
        if (switch (t.type) {
              'restaurant' => switch (restaurants[t.id]) {
                final r? => RestaurantVenue(r),
                null => null,
              },
              'hotel' => switch (hotels[t.id]) {
                final h? => HotelVenue(h),
                null => null,
              },
              _ => null,
            }
            case final PassportVenue venue)
          PopularVenue(venue: venue, memberCount: t.count),
    ];
  }
}
