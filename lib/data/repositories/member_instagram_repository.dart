import 'package:supabase_flutter/supabase_flutter.dart';
import 'venue_instagram_repository.dart' show normalizeInstagramHandle;

/// A member's own Instagram handle (20261101900000), lower case, or null
/// when [input] isn't one. Accepts "@name", "name" and a profile link.
String? normalizeMemberInstagram(String input) =>
    normalizeInstagramHandle(input)?.toLowerCase();

/// Members' Instagram handles. A member reads and writes their own on
/// `profiles`; everyone else's comes through get_member_instagram, which
/// shows a handle to every member who may see that profile.
class MemberInstagramRepository {
  MemberInstagramRepository(this._client);

  final SupabaseClient _client;

  /// The handles of these members that the caller may see. Empty on a
  /// server without 20261101900000.
  Future<Map<String, String>> forUsers(Iterable<String> userIds) async {
    final ids = userIds.toSet().toList();
    if (ids.isEmpty) return const {};
    try {
      final rows = await _client.rpc(
        'get_member_instagram',
        params: {'p_user_ids': ids},
      );
      return {
        for (final r in (rows as List).cast<Map<String, dynamic>>())
          r['user_id'] as String: r['instagram_handle'] as String,
      };
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return const {};
      rethrow;
    }
  }

  Future<String?> forUser(String userId) async =>
      (await forUsers([userId]))[userId];

  /// The member's own handle, null when unset or before the migration.
  Future<String?> mine(String userId) async {
    try {
      final row = await _client
          .from('profiles')
          .select('instagram_handle')
          .eq('id', userId)
          .maybeSingle();
      return row?['instagram_handle'] as String?;
    } on PostgrestException {
      return null;
    }
  }

  /// Sets or clears the member's own handle.
  Future<void> setMine(String userId, String? handle) => _client
      .from('profiles')
      .update({'instagram_handle': handle})
      .eq('id', userId);
}
