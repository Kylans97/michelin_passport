import 'package:supabase_flutter/supabase_flutter.dart';

/// Fresh find (NEW_OPENINGS_PLAN.md): a restaurant that opened in the last
/// twelve months, as restaurants_new_openings derives it from its verified
/// opening date (20261102350000). Nothing is stored here; a restaurant
/// stops being a Fresh find by itself when it turns one.
class FreshFind {
  final DateTime openedOn;

  /// 'day' or 'month'; the view only lists those two.
  final String precision;

  const FreshFind({required this.openedOn, required this.precision});

  factory FreshFind.fromJson(Map<String, dynamic> json) => FreshFind(
    openedOn: DateTime.parse(json['opened_on'] as String),
    precision: json['opened_on_precision'] as String,
  );

  /// "Opened November 2026". Month and year only, whatever the precision:
  /// the day adds nothing a guest needs.
  String get openedLabel =>
      'Opened ${_months[openedOn.month - 1]} ${openedOn.year}';
}

class FreshFindRepository {
  FreshFindRepository(this._client);

  final SupabaseClient _client;

  /// The restaurant's Fresh find, or null when it isn't one.
  Future<FreshFind?> load(String restaurantId) async {
    final row = await _client
        .from('restaurants_new_openings')
        .select('opened_on, opened_on_precision')
        .eq('restaurant_id', restaurantId)
        .maybeSingle();
    return row == null ? null : FreshFind.fromJson(row);
  }
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
