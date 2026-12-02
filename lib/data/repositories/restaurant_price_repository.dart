import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/restaurant_price.dart';

/// Restaurant prices and their category (restaurant_prices,
/// restaurant_price_bands, 20261102340000). Anyone reads them; the band is
/// derived on the server, never stored or computed here.
class RestaurantPriceRepository {
  RestaurantPriceRepository(this._client);

  final SupabaseClient _client;

  /// The restaurant's category, or null when it has no current confirmed
  /// per-person price.
  Future<RestaurantPriceBand?> loadBand(String restaurantId) async {
    final row = await _client
        .from('restaurant_price_bands')
        .select('band, from_amount, currency, basis_kind, checked_on')
        .eq('restaurant_id', restaurantId)
        .maybeSingle();
    return row == null ? null : RestaurantPriceBand.fromJson(row);
  }

  /// Every confirmed price the restaurant publishes, dinner first, for the
  /// price sheet. Only the columns anyone may read (not the source URL).
  Future<List<RestaurantMenuPrice>> loadMenus(String restaurantId) async {
    final rows = await _client
        .from('restaurant_prices')
        .select('kind, menu_name, amount, currency, courses')
        .eq('restaurant_id', restaurantId)
        .eq('certainty', 'confirmed');
    return [
      for (final r in rows as List)
        RestaurantMenuPrice.fromJson(r as Map<String, dynamic>),
    ]..sort(RestaurantMenuPrice.compare);
  }

  /// The ids of every restaurant in any of [bands], for the Price filter.
  /// One query; the list stays small (only priced restaurants have a band).
  Future<List<String>> restaurantIdsInBands(Set<int> bands) async {
    if (bands.isEmpty) return const [];
    final rows = await _client
        .from('restaurant_price_bands')
        .select('restaurant_id')
        .inFilter('band', bands.toList()..sort());
    return [for (final r in rows as List) r['restaurant_id'] as String];
  }
}
