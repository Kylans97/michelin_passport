import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/explore/social_selectors.dart';
import '../../features/friends/friends_together_data.dart' show venueKey;
import '../../models/hotel.dart';
import '../../models/passport_venue.dart';
import '../../models/restaurant.dart';
import 'friendship_repository.dart';
import 'photo_repository.dart';
import 'venue_recommendation_repository.dart';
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

    var favourites = selectFriendsFavourites(
      friends: friends,
      visitsByFriend: visitsByFriend,
      viewerVisitedKeys: visitedKeys,
    );
    // Friends' own recommendations (20261101980000), best-effort: without
    // them the section is the scored favourites alone.
    try {
      final notes = await VenueRecommendationRepository(
        _client,
      ).recentFriendsNotes(friends: friends);
      if (notes.isNotEmpty) {
        final (restaurants, hotels) = await _visits.loadVenuesByIds(
          restaurantIds: [
            for (final n in notes)
              if (n.entityType == 'restaurant') n.entityId,
          ],
          hotelIds: [
            for (final n in notes)
              if (n.entityType == 'hotel') n.entityId,
          ],
        );
        favourites = attachFriendNotes(
          favourites: favourites,
          notes: [
            for (final n in notes)
              (
                venueKey:
                    '${n.entityType == 'hotel' ? 'h' : 'r'}:${n.entityId}',
                by: n.rec.friend,
                note: n.rec.note,
              ),
          ],
          venuesByKey: {
            for (final r in restaurants.values) 'r:${r.id}': RestaurantVenue(r),
            for (final h in hotels.values) 'h:${h.id}': HotelVenue(h),
          },
          viewerVisitedKeys: visitedKeys,
        );
      }
    } catch (_) {}

    return ExploreFriendsFeed(
      recent: recent,
      favourites: favourites,
      tasteMatches: selectFriendsWithYourTaste(
        friends: friends,
        visitsByFriend: visitsByFriend,
        viewerVisitedKeys: visitedKeys,
      ),
    );
  }

  /// "Most saved by members": anonymous totals from
  /// get_most_saved_by_members (20261101980000), each with a why line: a
  /// friend's own note when there is one, else the first sentence of the
  /// venue's own approved about text, else none. Empty before the
  /// migration is applied (PGRST202).
  Future<List<PopularVenue>> loadMostSaved({int limit = 12}) async {
    if (_client.auth.currentUser == null) return const [];
    final totals = await _venueTotals('get_most_saved_by_members', {
      'p_limit': limit,
    });
    if (totals.isEmpty) return const [];
    final restaurantIds = [
      for (final t in totals)
        if (t.venue is RestaurantVenue)
          (t.venue as RestaurantVenue).restaurant.id,
    ];
    final hotelIds = [
      for (final t in totals)
        if (t.venue is HotelVenue) (t.venue as HotelVenue).hotel.id,
    ];
    final notesFuture = _friends
        .getFriends()
        .then(
          (friends) => VenueRecommendationRepository(_client).friendsNotesFor(
            friends: friends,
            restaurantIds: restaurantIds,
            hotelIds: hotelIds,
          ),
        )
        .catchError((Object _) => <String, List<FriendRecommendation>>{});
    final aboutFuture = _client
        .from('venue_about_current')
        .select('venue_type, venue_id, about_text')
        .inFilter('venue_id', [...restaurantIds, ...hotelIds])
        .then(
          (rows) => {
            for (final row in (rows as List).cast<Map<String, dynamic>>())
              '${row['venue_type'] == 'hotel' ? 'h' : 'r'}:${row['venue_id']}':
                  row['about_text'] as String?,
          },
        )
        .catchError((Object _) => <String, String?>{});
    final (notes, about) = await (notesFuture, aboutFuture).wait;
    return [
      for (final t in totals)
        PopularVenue(
          venue: t.venue,
          memberCount: t.memberCount,
          why: switch (notes[venueKey(t.venue)]) {
            final list? when list.isNotEmpty => friendNoteLabel(
              list.first.note,
              list.first.friend,
            ),
            _ => firstSentence(about[venueKey(t.venue)]),
          },
        ),
    ];
  }

  /// "Popular with members": anonymous totals from
  /// get_popular_with_members (20261101940000). Empty, never an error,
  /// until that migration is applied (PGRST202).
  Future<List<PopularVenue>> loadPopularWithMembers({int limit = 12}) async {
    if (_client.auth.currentUser == null) return const [];
    return _venueTotals('get_popular_with_members', {'p_limit': limit});
  }

  /// An anonymous totals function's rows (entity_type, entity_id,
  /// member_count) as venues, in the server's order. Empty when the
  /// function isn't there yet (PGRST202).
  Future<List<PopularVenue>> _venueTotals(
    String function,
    Map<String, dynamic> params,
  ) async {
    List rows;
    try {
      rows = await _client.rpc(function, params: params) as List;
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
