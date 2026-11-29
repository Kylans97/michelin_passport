import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/venue_signature_dish.dart';

/// A venue's signature dish (20261101990000): submitted by an active
/// venue manager, reviewed in the app like the team, shown once
/// approved. Before the migration is applied the reads return nothing.
class VenueSignatureDishRepository {
  VenueSignatureDishRepository(this._client);

  final SupabaseClient _client;

  static bool _missing(PostgrestException e) =>
      e.code == 'PGRST205' || e.code == 'PGRST202' || e.code == '42P01';

  /// The approved dish for a restaurant or hotel, or null.
  Future<SignatureDish?> loadCurrent({
    required String venueType,
    required String venueId,
  }) async {
    try {
      final row = await _client
          .from('venue_signature_dish_current')
          .select('dish_name, story, home_version')
          .eq('venue_type', venueType)
          .eq('venue_id', venueId)
          .maybeSingle();
      return row == null ? null : SignatureDish.fromJson(row);
    } on PostgrestException catch (e) {
      if (_missing(e)) return null;
      rethrow;
    }
  }

  /// The signed-in manager's own latest submission for this venue that
  /// hasn't been taken down, or null.
  Future<SignatureDishSubmission?> loadMyLatest({
    required String venueType,
    required String venueId,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;
    try {
      final row = await _client
          .from('venue_signature_dish_submissions')
          .select(
            'id, dish_name, story, home_version, status, submitted_at, '
            'review_note',
          )
          .eq('user_id', userId)
          .eq('venue_type', venueType)
          .eq('venue_id', venueId)
          .isFilter('removed_at', null)
          .order('submitted_at', ascending: false)
          .limit(1)
          .maybeSingle();
      return row == null ? null : SignatureDishSubmission.fromJson(row);
    } on PostgrestException catch (e) {
      if (_missing(e)) return null;
      rethrow;
    }
  }

  Future<void> submit({
    required String venueType,
    required String venueId,
    required SignatureDish dish,
  }) => _client.from('venue_signature_dish_submissions').insert({
    'user_id': _client.auth.currentUser!.id,
    'venue_type': venueType,
    'venue_id': venueId,
    'dish_name': dish.dishName.trim(),
    'story': dish.story.trim(),
    'home_version': ?dish.homeVersion?.trim(),
  });

  /// Takes the dish off the venue page, approved or still pending.
  Future<void> remove({required String venueType, required String venueId}) =>
      _client.rpc(
        'remove_venue_signature_dish',
        params: {'p_venue_type': venueType, 'p_venue_id': venueId},
      );
}
