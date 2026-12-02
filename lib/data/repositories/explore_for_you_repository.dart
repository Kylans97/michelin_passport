import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/explore/personal_ranking.dart';
import '../../models/hotel.dart';
import '../../models/restaurant.dart';
import 'visited_repository.dart';

/// A member's personal picks for one rail: the venues, best first, and
/// the reason line for each venue id that has one.
class PersonalRail<T> {
  final List<T> venues;
  final Map<String, String> reasons;

  const PersonalRail(this.venues, this.reasons);

  static PersonalRail<T> empty<T>() => PersonalRail<T>(const [], const {});
}

/// Explore's personal ordering, from get_explore_for_you_restaurants and
/// get_explore_for_you_hotels (20261101950000). Both run as the member
/// and read only their own data. Every method returns empty, never an
/// error, before that migration is applied (PGRST202) or when signed out,
/// so the feed falls back to its editorial order.
class ExploreForYouRepository {
  ExploreForYouRepository(this._client) : _visits = VisitedRepository(_client);

  final SupabaseClient _client;
  final VisitedRepository _visits;

  Future<List<PersonalPick>> _picks(
    String function,
    String idColumn, {
    int? limit,
    List<String>? candidates,
  }) async {
    if (_client.auth.currentUser == null) return const [];
    try {
      final rows =
          await _client.rpc(
                function,
                params: {'p_limit': ?limit, 'p_candidates': ?candidates},
              )
              as List;
      return [
        for (final row in rows.cast<Map<String, dynamic>>())
          PersonalPick.fromRow(row, idColumn),
      ];
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return const [];
      rethrow;
    }
  }

  /// The member's top restaurants, each matching at least one personal
  /// signal; never one they have been to or saved.
  Future<PersonalRail<Restaurant>> forYouRestaurants({int limit = 8}) async {
    final picks = await _picks(
      'get_explore_for_you_restaurants',
      'restaurant_id',
      limit: limit,
    );
    if (picks.isEmpty) return PersonalRail.empty();
    final (restaurants, _) = await _visits.loadVenuesByIds(
      restaurantIds: [for (final p in picks) p.venueId],
    );
    return _rail(picks, restaurants, (r) => r.countryName);
  }

  /// The member's top hotels; never one they stayed at or saved.
  Future<PersonalRail<Hotel>> forYouHotels({int limit = 8}) async {
    final picks = await _picks(
      'get_explore_for_you_hotels',
      'hotel_id',
      limit: limit,
    );
    if (picks.isEmpty) return PersonalRail.empty();
    final (_, hotels) = await _visits.loadVenuesByIds(
      hotelIds: [for (final p in picks) p.venueId],
    );
    return _rail(picks, hotels, (h) => h.countryName);
  }

  /// [restaurants], an existing rail, in this member's order. Only a trip
  /// reason gets a line: the rail is there for its own reason (New at
  /// Mantelier: the place is new), so "You loved …" would misstate it.
  /// Unchanged when there is nothing personal.
  Future<PersonalRail<Restaurant>> reorderRestaurants(
    List<Restaurant> restaurants,
  ) async {
    if (restaurants.isEmpty) return PersonalRail(restaurants, const {});
    final picks = await _picks(
      'get_explore_for_you_restaurants',
      'restaurant_id',
      candidates: [for (final r in restaurants) r.id],
    );
    return PersonalRail(
      orderByPicks(restaurants, picks, (r) => r.id),
      _reasons(
        [
          for (final p in picks)
            if (isTripReason(p.reason)) p,
        ],
        {for (final r in restaurants) r.id: r},
        (r) => r.countryName,
      ),
    );
  }

  PersonalRail<T> _rail<T>(
    List<PersonalPick> picks,
    Map<String, T> byId,
    String Function(T) countryName,
  ) => PersonalRail([
    for (final p in picks) ?byId[p.venueId],
  ], _reasons(picks, byId, countryName));

  Map<String, String> _reasons<T>(
    List<PersonalPick> picks,
    Map<String, T> byId,
    String Function(T) countryName,
  ) => {
    for (final p in picks)
      if (byId[p.venueId] case final venue?)
        p.venueId: ?personalReasonLabel(p, countryName: countryName(venue)),
  };
}
