import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/member_list.dart';

/// Member lists (supabase/migrations/20261102100000_add_member_lists.sql).
///
/// The member's own lists and entries are written straight to the tables
/// under RLS (only their own; title, description, visibility and notes
/// are the only columns a client may write). Reading someone else's
/// list, following, copying, reordering and a new link go through
/// SECURITY DEFINER RPCs, whose `raise exception` messages are sentences
/// meant for the screen.
class MemberListRepository {
  MemberListRepository(this._client);

  final SupabaseClient _client;

  Future<List<MemberListSummary>> myLists() async {
    final rows = await _client.rpc('get_my_member_lists');
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        MemberListSummary.fromRow(row),
    ];
  }

  Future<List<MemberListSummary>> followedLists() async {
    final rows = await _client.rpc('get_followed_member_lists');
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        MemberListSummary.fromRow(row, following: true),
    ];
  }

  /// A friend's lists the member may see; empty for anyone else.
  Future<List<MemberListSummary>> listsOf(String ownerId) async {
    final rows = await _client.rpc(
      'get_member_lists_of',
      params: {'p_owner': ownerId},
    );
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        MemberListSummary.fromRow(row),
    ];
  }

  /// A list by id, or by the token in its link. Null when the member may
  /// not see it (any more).
  Future<MemberListDetail?> load({String? id, String? token}) async {
    final json = await _client.rpc(
      'get_member_list',
      params: {'p_list_id': id, 'p_token': token},
    );
    if (json is! Map) return null;
    return MemberListDetail.fromJson(json.cast<String, dynamic>());
  }

  /// Which of the member's lists already hold this venue.
  Future<Set<String>> listIdsHolding({
    required String entityType,
    required String entityId,
    required Iterable<String> listIds,
  }) async {
    if (listIds.isEmpty) return {};
    final rows = await _client
        .from('member_list_items')
        .select('list_id')
        .eq('entity_type', entityType)
        .eq('entity_id', entityId)
        .inFilter('list_id', listIds.toList());
    return {for (final r in rows as List) r['list_id'] as String};
  }

  Future<String> create({
    required String title,
    String? description,
    MemberListVisibility visibility = MemberListVisibility.private,
  }) async {
    final row = await _client
        .from('member_lists')
        .insert({
          'title': title.trim(),
          'description': _blankToNull(description),
          'visibility': visibility.wire,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> update(
    String listId, {
    required String title,
    String? description,
    required MemberListVisibility visibility,
  }) => _client
      .from('member_lists')
      .update({
        'title': title.trim(),
        'description': _blankToNull(description),
        'visibility': visibility.wire,
      })
      .eq('id', listId);

  Future<void> setVisibility(String listId, MemberListVisibility visibility) =>
      _client
          .from('member_lists')
          .update({'visibility': visibility.wire})
          .eq('id', listId);

  Future<void> delete(String listId) =>
      _client.from('member_lists').delete().eq('id', listId);

  Future<void> addEntry({
    required String listId,
    required String entityType,
    required String entityId,
    String? note,
  }) => _client.from('member_list_items').insert({
    'list_id': listId,
    'entity_type': entityType,
    'entity_id': entityId,
    'note': _blankToNull(note),
  });

  Future<void> removeEntry({
    required String listId,
    required String entityType,
    required String entityId,
  }) => _client
      .from('member_list_items')
      .delete()
      .eq('list_id', listId)
      .eq('entity_type', entityType)
      .eq('entity_id', entityId);

  Future<void> removeEntryById(String entryId) =>
      _client.from('member_list_items').delete().eq('id', entryId);

  Future<void> setNote(String entryId, String? note) => _client
      .from('member_list_items')
      .update({'note': _blankToNull(note)})
      .eq('id', entryId);

  Future<void> reorder(String listId, List<String> entryIds) => _client.rpc(
    'reorder_member_list_items',
    params: {'p_list_id': listId, 'p_item_ids': entryIds},
  );

  /// A new link; the old one stops working at once.
  Future<String> resetLink(String listId) async {
    final token = await _client.rpc(
      'reset_member_list_link',
      params: {'p_list_id': listId},
    );
    return token as String;
  }

  Future<void> follow(String listId, {String? token}) => _client.rpc(
    'follow_member_list',
    params: {'p_list_id': listId, 'p_token': token},
  );

  Future<void> unfollow(String listId) => _client
      .from('member_list_follows')
      .delete()
      .eq('list_id', listId)
      .eq('user_id', _client.auth.currentUser?.id ?? '');

  /// A private copy of the member's own; returns its id.
  Future<String> copy(String listId, {String? token}) async {
    final id = await _client.rpc(
      'copy_member_list',
      params: {'p_list_id': listId, 'p_token': token},
    );
    return id as String;
  }

  static String? _blankToNull(String? value) =>
      (value == null || value.trim().isEmpty) ? null : value.trim();
}
