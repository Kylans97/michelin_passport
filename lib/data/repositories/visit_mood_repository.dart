import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

/// What a member says an evening was like, in the concierge's mood words
/// (visit_moods, 20261102400000). Their own rows only; the concierge reads
/// them later as anonymous totals.
class VisitMoodRepository {
  VisitMoodRepository(SupabaseClient client) : _maybeClient = client;

  @visibleForTesting
  VisitMoodRepository.forTesting() : _maybeClient = null;

  final SupabaseClient? _maybeClient;
  SupabaseClient get _client => _maybeClient!;

  /// Records the moods for a visit. Best effort: a member who answered
  /// should never see an error for an optional question, so failures
  /// (including a database without the table yet) are swallowed.
  Future<void> save({
    required String visitId,
    required Set<String> moods,
  }) async {
    if (moods.isEmpty) return;
    try {
      await _client.from('visit_moods').upsert(
        [
          for (final m in moods) {'visit_id': visitId, 'mood': m},
        ],
        onConflict: 'visit_id,mood',
        ignoreDuplicates: true,
      );
    } catch (_) {}
  }
}
