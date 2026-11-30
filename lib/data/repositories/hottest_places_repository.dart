import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/photo_framing.dart';

/// One of our hottest places as Community's hero shows it.
class HottestPlace {
  final String restaurantId;
  final String name;
  final String city;
  final String countryFlag;
  final int michelinStars;
  final String? imageUrl;
  final PhotoFraming imageFraming;

  /// The venue's logo from its own website (20261102180000), a starting
  /// value shown only while [imageUrl] is null.
  final String? logoUrl;

  const HottestPlace({
    required this.restaurantId,
    required this.name,
    required this.city,
    required this.countryFlag,
    required this.michelinStars,
    this.imageUrl,
    this.imageFraming = PhotoFraming.center,
    this.logoUrl,
  });

  factory HottestPlace.fromJson(Map<String, dynamic> json) => HottestPlace(
    restaurantId: json['restaurant_id'].toString(),
    name: (json['name'] as String?) ?? '',
    city: (json['city'] as String?) ?? '',
    countryFlag: (json['country_flag'] as String?) ?? '',
    michelinStars: (json['michelin_stars'] as int?) ?? 0,
    imageUrl: json['card_photo_url'] as String?,
    imageFraming: PhotoFraming.fromJson(json, prefix: 'card_'),
    logoUrl: json['logo_url'] as String?,
  );
}

/// Our own editorial pick of hottest places (20261102150000): admins mark
/// and unmark a restaurant, Community's hero shows the current picks.
/// Editorial judgement, not an award.
class HottestPlacesRepository {
  final SupabaseClient _client;
  HottestPlacesRepository(this._client);

  /// Current picks of open restaurants, the latest first.
  Future<List<HottestPlace>> loadCurrent() async {
    const columns =
        'restaurant_id, name, city, country_flag, michelin_stars, '
        'card_photo_url, card_focus_x, card_focus_y, card_zoom';
    List<dynamic> rows;
    try {
      rows = await _client
          .from('hottest_places_current')
          .select('$columns, logo_url');
    } on PostgrestException catch (e) {
      // Before 20261102180000 the view has no logo_url (42703): read it
      // without, so the picks still show.
      if (e.code != '42703') rethrow;
      rows = await _client.from('hottest_places_current').select(columns);
    }
    return [
      for (final row in rows)
        HottestPlace.fromJson(row as Map<String, dynamic>),
    ];
  }

  /// Whether the restaurant is a current hottest place.
  Future<bool> isHottest(String restaurantId) async {
    final row = await _client
        .from('hottest_places')
        .select('id')
        .eq('restaurant_id', restaurantId)
        .isFilter('removed_on', null)
        .maybeSingle();
    return row != null;
  }

  /// Marks or unmarks. Admins only; the RPC refuses anyone else.
  Future<void> setHottest(String restaurantId, {required bool hottest}) =>
      _client.rpc(
        'set_hottest_place',
        params: {'p_restaurant_id': restaurantId, 'p_hottest': hottest},
      );
}
