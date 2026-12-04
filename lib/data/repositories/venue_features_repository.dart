import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

/// One feature as stored: its value and where it came from ('site',
/// 'editorial', 'venue', 'member', 'guide').
typedef VenueFeatureValue = ({String value, String source});

/// A venue's checkable features (venue_features, 20261102390000) and the
/// manager's own way to set them (set_venue_features, 20261102400000).
class VenueFeaturesRepository {
  VenueFeaturesRepository(SupabaseClient client) : _maybeClient = client;

  @visibleForTesting
  VenueFeaturesRepository.forTesting() : _maybeClient = null;

  final SupabaseClient? _maybeClient;
  SupabaseClient get _client => _maybeClient!;

  Future<Map<String, VenueFeatureValue>> load({
    required String venueType,
    required String venueId,
  }) async {
    final rows = await _client
        .from('venue_features')
        .select('feature, value, source')
        .eq('venue_type', venueType)
        .eq('venue_id', venueId);
    return {
      for (final row in rows)
        row['feature'] as String: (
          value: row['value'] as String,
          source: row['source'] as String,
        ),
    };
  }

  /// Saves the manager's answers. A null value means "not sure", which
  /// removes the feature. Returns how many changed.
  Future<int> save({
    required String venueType,
    required String venueId,
    required Map<String, String?> answers,
  }) async {
    final changed = await _client.rpc(
      'set_venue_features',
      params: {
        'p_venue_type': venueType,
        'p_venue_id': venueId,
        'p_features': answers,
      },
    );
    return (changed as num?)?.toInt() ?? 0;
  }
}
