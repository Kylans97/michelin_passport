import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/member_travel_plan.dart';

/// A tip a friend gave for one of your trips (20261102270000).
class TripTip {
  final String id;
  final String entityType; // 'restaurant' | 'hotel'
  final String entityId;
  final String? note;
  final DateTime createdAt;
  final String authorId;
  final String authorName;

  const TripTip({
    required this.id,
    required this.entityType,
    required this.entityId,
    this.note,
    required this.createdAt,
    required this.authorId,
    required this.authorName,
  });

  bool get isHotel => entityType == 'hotel';

  factory TripTip.fromRow(Map<String, dynamic> row) {
    String? clean(Object? v) {
      final s = (v as String?)?.trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    final username = clean(row['author_username']);
    return TripTip(
      id: row['id'] as String,
      entityType: row['entity_type'] as String,
      entityId: row['entity_id'] as String,
      note: clean(row['note']),
      createdAt: DateTime.parse(row['created_at'] as String),
      authorId: row['author_id'] as String,
      authorName:
          clean(row['author_display_name']) ??
          (username == null ? 'A friend' : '@$username'),
    );
  }
}

/// Travel plans on member profiles and the tips friends give for them
/// (20261102270000). Every read is empty, never an error, on a server
/// without that migration (PGRST202 / 42P01 / 42703).
class TravelPlansRepository {
  final SupabaseClient _client;
  TravelPlansRepository(this._client);

  static bool _missing(PostgrestException e) =>
      e.code == 'PGRST202' ||
      e.code == 'PGRST205' ||
      e.code == '42P01' ||
      e.code == '42703';

  /// A member's shown trips that haven't ended on [today], soonest first.
  /// Friends only (and yourself); the server returns nothing otherwise.
  Future<List<MemberTravelPlan>> memberPlans(
    String userId, {
    DateTime? today,
  }) async {
    try {
      final rows = await _client.rpc(
        'get_member_travel_plans',
        params: {'p_user_id': userId},
      );
      final now = today ?? DateTime.now();
      return [
        for (final r in (rows as List).cast<Map<String, dynamic>>())
          MemberTravelPlan.fromRow(r),
      ].where((p) => p.isCurrentOn(now)).toList();
    } on PostgrestException catch (e) {
      if (_missing(e)) return const [];
      rethrow;
    }
  }

  /// The on/off in Edit profile; null on a server without
  /// 20261102270000 (no column to read or write).
  Future<bool?> myShowTravelPlans(String userId) async {
    try {
      final row = await _client
          .from('profiles')
          .select('show_travel_plans')
          .eq('id', userId)
          .maybeSingle();
      return (row?['show_travel_plans'] as bool?) ?? true;
    } on PostgrestException catch (e) {
      if (_missing(e)) return null;
      rethrow;
    }
  }

  Future<void> setMyShowTravelPlans(String userId, bool show) => _client
      .from('profiles')
      .update({'show_travel_plans': show})
      .eq('id', userId);

  /// Whether you show [tripId] on your profile; null on a server without
  /// 20261102270000, where there is nothing to switch.
  Future<bool?> isTripOnMyProfile(String userId, String tripId) async {
    try {
      final row = await _client
          .from('planned_trip_profile_shares')
          .select('trip_id')
          .eq('trip_id', tripId)
          .eq('user_id', userId)
          .maybeSingle();
      return row != null;
    } on PostgrestException catch (e) {
      if (_missing(e)) return null;
      rethrow;
    }
  }

  Future<void> setTripOnProfile(String tripId, bool show) => _client.rpc(
    'set_trip_on_profile',
    params: {'p_trip_id': tripId, 'p_show': show},
  );

  /// Suggest a restaurant or hotel for a friend's shown trip.
  Future<void> suggest({
    required String tripId,
    required String memberId,
    required bool hotel,
    required String venueId,
    String? note,
  }) => _client.rpc(
    'suggest_trip_tip',
    params: {
      'p_trip_id': tripId,
      'p_member_id': memberId,
      'p_entity_type': hotel ? 'hotel' : 'restaurant',
      'p_entity_id': venueId,
      'p_note': (note == null || note.trim().isEmpty) ? null : note.trim(),
    },
  );

  /// The tips you were given for one of your trips, newest first.
  Future<List<TripTip>> tipsForMyTrip(String tripId) async {
    try {
      final rows = await _client.rpc(
        'get_trip_tips',
        params: {'p_trip_id': tripId},
      );
      return [
        for (final r in (rows as List).cast<Map<String, dynamic>>())
          TripTip.fromRow(r),
      ];
    } on PostgrestException catch (e) {
      if (_missing(e)) return const [];
      rethrow;
    }
  }

  Future<void> removeTip(String tipId) =>
      _client.from('trip_tips').delete().eq('id', tipId);
}
