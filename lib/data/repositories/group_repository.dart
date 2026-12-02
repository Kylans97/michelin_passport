import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/friendship.dart';
import '../../models/group.dart';
import 'challenge_repository.dart';
import 'friendship_repository.dart';
import 'photo_repository.dart';

/// A visit photo the member can choose to include when sharing a visit.
class ShareablePhoto {
  final String id;
  final String storagePath;
  final String? thumbnailUrl;

  const ShareablePhoto({
    required this.id,
    required this.storagePath,
    this.thumbnailUrl,
  });
}

/// A challenge the group reaches together (20261102320000): only visits
/// shared in the group count, by their own date.
class GroupChallengeProgress {
  final Challenge challenge;
  final int progress;

  /// Null when there is nothing to reach (an 'all of' with no venue).
  final int? target;
  final DateTime? completedOn;

  const GroupChallengeProgress({
    required this.challenge,
    required this.progress,
    this.target,
    this.completedOn,
  });

  bool get completed => completedOn != null;

  factory GroupChallengeProgress.fromRow(Map<String, dynamic> r) =>
      GroupChallengeProgress(
        challenge: Challenge.fromRow(r),
        progress: (r['progress'] as num?)?.toInt() ?? 0,
        target: (r['target'] as num?)?.toInt(),
        completedOn: r['completed_on'] == null
            ? null
            : DateTime.parse(r['completed_on'] as String),
      );
}

/// Groups (supabase/migrations/20261102130000_add_groups.sql). Every
/// write is a SECURITY DEFINER RPC whose `raise exception` messages are
/// sentences meant for the screen; reads go through RPCs too, which
/// apply membership and blocks in one place. Entries on a group list are
/// the one exception: they are member_list_items rows, written straight
/// to the table under RLS exactly like a personal list's.
class GroupRepository {
  GroupRepository(this._client);

  final SupabaseClient _client;

  // ── Groups ───────────────────────────────────────────────────────────

  /// The group's challenges with its progress. Empty on a server without
  /// group challenges, never an error the screen has to show.
  Future<List<GroupChallengeProgress>> challenges(String groupId) async {
    try {
      final rows = await _client.rpc(
        'get_group_challenges',
        params: {'p_group_id': groupId},
      );
      return [
        for (final row in (rows as List).cast<Map<String, dynamic>>())
          GroupChallengeProgress.fromRow(row),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<List<GroupSummary>> myGroups() async {
    final rows = await _client.rpc('get_my_groups');
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        GroupSummary.fromRow(row),
    ];
  }

  /// Null when the member has no place in the group (any more).
  Future<GroupDetail?> load(String groupId) async {
    final json = await _client.rpc(
      'get_group',
      params: {'p_group_id': groupId},
    );
    if (json is! Map) return null;
    return GroupDetail.fromJson(json.cast<String, dynamic>());
  }

  Future<String> create({required String name, String? description}) async {
    final id = await _client.rpc(
      'create_group',
      params: {
        'p_name': name.trim(),
        'p_description': _blankToNull(description),
      },
    );
    return id as String;
  }

  Future<void> update(
    String groupId, {
    required String name,
    String? description,
  }) => _client.rpc(
    'update_group',
    params: {
      'p_group_id': groupId,
      'p_name': name.trim(),
      'p_description': _blankToNull(description),
    },
  );

  Future<void> delete(String groupId) =>
      _client.rpc('delete_group', params: {'p_group_id': groupId});

  /// Returns how many were invited.
  Future<int> invite(String groupId, List<String> userIds) async {
    final n = await _client.rpc(
      'invite_to_group',
      params: {'p_group_id': groupId, 'p_user_ids': userIds},
    );
    return (n as num?)?.toInt() ?? 0;
  }

  Future<void> respond(String groupId, {required bool accept}) => _client.rpc(
    'respond_to_group_invite',
    params: {'p_group_id': groupId, 'p_accept': accept},
  );

  Future<void> leave(String groupId) =>
      _client.rpc('leave_group', params: {'p_group_id': groupId});

  Future<void> removeMember(String groupId, String userId) => _client.rpc(
    'remove_group_member',
    params: {'p_group_id': groupId, 'p_user_id': userId},
  );

  Future<void> setMuted(String groupId, bool muted) => _client.rpc(
    'set_group_muted',
    params: {'p_group_id': groupId, 'p_muted': muted},
  );

  /// The member's accepted friends, to invite.
  Future<List<Friendship>> friends() =>
      FriendshipRepository(_client).getFriends();

  // ── Posts ────────────────────────────────────────────────────────────

  static const feedPageSize = 30;

  /// Newest first; [before] is the last post already shown.
  Future<List<GroupPost>> feed(String groupId, {DateTime? before}) async {
    final rows = await _client.rpc(
      'get_group_feed',
      params: {
        'p_group_id': groupId,
        'p_before': before?.toUtc().toIso8601String(),
        'p_limit': feedPageSize,
      },
    );
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        GroupPost.fromRow(row),
    ];
  }

  Future<String> share({
    required String groupId,
    required GroupShareTarget target,
    String? note,
    List<String> photoIds = const [],
    bool includeVisitNote = true,
  }) async {
    final id = await _client.rpc(
      'share_to_group',
      params: {
        'p_group_id': groupId,
        'p_kind': target.kind.wire,
        'p_subject_id': target.id,
        'p_note': _blankToNull(note),
        'p_photo_ids': photoIds,
        'p_include_visit_note': includeVisitNote,
      },
    );
    return id as String;
  }

  Future<void> deletePost(String postId) =>
      _client.rpc('delete_group_post', params: {'p_post_id': postId});

  /// A visit's own photos, for choosing which to share. Own visits only:
  /// RLS returns another member's photos only when they may see them, and
  /// share_to_group takes only the poster's own.
  Future<List<ShareablePhoto>> visitPhotos(String visitId) async {
    final rows = await _client
        .from('photos')
        .select('id, storage_path')
        .eq('visit_id', visitId)
        .order('taken_at', ascending: true);
    final list = (rows as List).cast<Map<String, dynamic>>();
    final paths = [for (final r in list) r['storage_path'] as String];
    var urls = const <String, String>{};
    try {
      urls = await photoUrls(paths);
    } catch (_) {}
    return [
      for (final r in list)
        ShareablePhoto(
          id: r['id'] as String,
          storagePath: r['storage_path'] as String,
          thumbnailUrl: urls[r['storage_path']],
        ),
    ];
  }

  /// Signed URLs for the photos posts carry, path to URL: the smaller
  /// copy where there is one, else the photo itself.
  Future<Map<String, String>> photoUrls(List<String> paths) async {
    if (paths.isEmpty) return const {};
    final photos = PhotoRepository(_client);
    final thumbs = await photos.resolveThumbnailUrls(paths);
    final missing = [
      for (final p in paths)
        if (!thumbs.containsKey(p)) p,
    ];
    if (missing.isEmpty) return thumbs;
    return {...await photos.resolveDisplayUrls(missing), ...thumbs};
  }

  // ── Lists ────────────────────────────────────────────────────────────

  Future<List<GroupListSummary>> lists(String groupId) async {
    final rows = await _client.rpc(
      'get_group_lists',
      params: {'p_group_id': groupId},
    );
    return [
      for (final row in (rows as List).cast<Map<String, dynamic>>())
        GroupListSummary.fromRow(row),
    ];
  }

  Future<String> createList(
    String groupId, {
    required String title,
    String? description,
  }) async {
    final id = await _client.rpc(
      'create_group_list',
      params: {
        'p_group_id': groupId,
        'p_title': title.trim(),
        'p_description': _blankToNull(description),
      },
    );
    return id as String;
  }

  /// Null when the member may not see it (any more).
  Future<GroupListDetail?> loadList(String listId) async {
    final json = await _client.rpc(
      'get_group_list',
      params: {'p_list_id': listId},
    );
    if (json is! Map) return null;
    return GroupListDetail.fromJson(json.cast<String, dynamic>());
  }

  Future<void> renameList(
    String listId, {
    required String title,
    String? description,
  }) => _client
      .from('member_lists')
      .update({'title': title.trim(), 'description': _blankToNull(description)})
      .eq('id', listId);

  Future<void> deleteList(String listId) =>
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

  Future<void> removeEntry(String entryId) =>
      _client.from('member_list_items').delete().eq('id', entryId);

  Future<void> setNote(String entryId, String? note) => _client
      .from('member_list_items')
      .update({'note': _blankToNull(note)})
      .eq('id', entryId);

  static String? _blankToNull(String? value) =>
      (value == null || value.trim().isEmpty) ? null : value.trim();
}

/// The message a failed group RPC raised, else a calm default.
String groupErrorMessage(Object error) {
  if (error is PostgrestException && error.message.isNotEmpty) {
    final m = error.message;
    // A sentence written for the screen ends with a full stop.
    if (m.endsWith('.')) return m;
  }
  return 'That did not work. Please try again.';
}
