import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/friend_ask.dart';

/// Ask your friends (20261102500000). Every write is a function call; the
/// tables are read-only to members.
///
/// Before that migration is applied the functions do not exist: reads come
/// back empty and [isAvailable] is false, so the feature stays out of
/// sight instead of failing.
class FriendAsksRepository {
  final SupabaseClient _client;
  FriendAsksRepository(this._client);

  static bool _missing(PostgrestException e) =>
      e.code == 'PGRST202' || e.code == '42883' || e.code == '42P01';

  /// Whether the server has the feature. Probed once per run.
  static bool? _available;

  Future<bool> isAvailable() async {
    final known = _available;
    if (known != null) return known;
    try {
      await _client.rpc('get_friend_asks').limit(1);
      return _available = true;
    } on PostgrestException catch (e) {
      if (_missing(e)) return _available = false;
      return true;
    } catch (_) {
      return true;
    }
  }

  /// Your questions and the ones sent to you, newest first.
  Future<List<FriendAsk>> list() async {
    try {
      final rows = await _client.rpc('get_friend_asks');
      return [
        for (final r in (rows as List).cast<Map<String, dynamic>>())
          FriendAsk.fromRow(r),
      ];
    } on PostgrestException catch (e) {
      if (_missing(e)) return const [];
      rethrow;
    }
  }

  /// One question, if the caller can still see it.
  Future<FriendAsk?> byId(String askId) async {
    final all = await list();
    for (final a in all) {
      if (a.id == askId) return a;
    }
    return null;
  }

  Future<List<FriendAskAnswer>> answers(String askId) async {
    try {
      final rows = await _client.rpc(
        'get_friend_ask_answers',
        params: {'p_ask_id': askId},
      );
      return [
        for (final r in (rows as List).cast<Map<String, dynamic>>())
          FriendAskAnswer.fromRow(r),
      ];
    } on PostgrestException catch (e) {
      if (_missing(e)) return const [];
      rethrow;
    }
  }

  /// Sends a question. [recipientIds] is ignored when [allFriends] is true.
  Future<String> create({
    required String question,
    String? cityId,
    String? countryCode,
    String wants = 'restaurant',
    List<String> recipientIds = const [],
    bool allFriends = false,
  }) async {
    final id = await _client.rpc(
      'create_friend_ask',
      params: {
        'p_question': question.trim(),
        'p_city_id': cityId,
        'p_country_code': countryCode,
        'p_wants': wants,
        'p_recipient_ids': allFriends ? null : recipientIds,
        'p_all_friends': allFriends,
      },
    );
    return id as String;
  }

  Future<void> answer({
    required String askId,
    required bool hotel,
    required String venueId,
    String? note,
  }) => _client.rpc(
    'answer_friend_ask',
    params: {
      'p_ask_id': askId,
      'p_entity_type': hotel ? 'hotel' : 'restaurant',
      'p_entity_id': venueId,
      'p_note': (note == null || note.trim().isEmpty) ? null : note.trim(),
    },
  );

  Future<void> pass(String askId) =>
      _client.rpc('pass_friend_ask', params: {'p_ask_id': askId});

  Future<void> removeAnswer(String answerId) => _client.rpc(
    'remove_friend_ask_answer',
    params: {'p_answer_id': answerId},
  );

  Future<void> close(String askId) =>
      _client.rpc('close_friend_ask', params: {'p_ask_id': askId});

  Future<void> delete(String askId) =>
      _client.rpc('delete_friend_ask', params: {'p_ask_id': askId});
}

/// The message for a failed write, from the function's own error.
String friendAskErrorMessage(Object e, {required String fallback}) {
  if (e is PostgrestException) {
    switch (e.code) {
      case '54000':
      case '22023':
      case '55000':
      case 'P0002':
        return e.message;
    }
  }
  return fallback;
}
