import 'package:supabase_flutter/supabase_flutter.dart';

/// An editor's note as a writer sees it: draft or published.
class EditorNoteDraft {
  final String body;
  final DateTime? publishedAt;
  final DateTime? updatedAt;

  const EditorNoteDraft({required this.body, this.publishedAt, this.updatedAt});

  bool get isPublished => publishedAt != null;

  factory EditorNoteDraft.fromJson(Map<String, dynamic> json) =>
      EditorNoteDraft(
        body: json['body'] as String,
        publishedAt: DateTime.tryParse(json['published_at'] as String? ?? ''),
        updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? ''),
      );
}

/// A hottest place still waiting for a published editor's note
/// (get_editor_note_tasks()), shown to admins under Review.
class EditorNoteTask {
  final String venueType;
  final String venueId;
  final String venueName;
  final String? venueCity;
  final DateTime? markedOn;

  /// A draft is already started.
  final bool hasDraft;

  const EditorNoteTask({
    required this.venueType,
    required this.venueId,
    required this.venueName,
    this.venueCity,
    this.markedOn,
    this.hasDraft = false,
  });

  factory EditorNoteTask.fromJson(Map<String, dynamic> json) => EditorNoteTask(
    venueType: json['venue_type'] as String,
    venueId: json['venue_id'].toString(),
    venueName: (json['venue_name'] as String?) ?? '',
    venueCity: json['venue_city'] as String?,
    markedOn: DateTime.tryParse(json['marked_on'] as String? ?? ''),
    hasDraft: json['has_draft'] == true,
  );
}

/// Our own editorial note on a venue page (20261102150000). Not the
/// venue's about text: that is venue_about_current, and the two never mix.
///
/// Members and visitors read only a published note, straight from the
/// table (RLS shows nothing else). Writers (admins today, editors later:
/// can_write_editor_notes()) read drafts and write through RPCs that check
/// that permission server-side.
class EditorNoteRepository {
  final SupabaseClient _client;
  EditorNoteRepository(this._client);

  /// The published note's text, or null when there is none.
  Future<String?> loadPublished({
    required String venueType,
    required String venueId,
  }) async {
    final row = await _client
        .from('editor_notes')
        .select('body')
        .eq('venue_type', venueType)
        .eq('venue_id', venueId)
        .not('published_at', 'is', null)
        .maybeSingle();
    final body = (row?['body'] as String?)?.trim();
    return (body == null || body.isEmpty) ? null : body;
  }

  /// Whether the signed-in user may write editor's notes. False on any
  /// failure, so the writer's controls simply stay hidden.
  Future<bool> canWrite() async {
    try {
      return await _client.rpc('can_write_editor_notes') == true;
    } catch (_) {
      return false;
    }
  }

  /// The note as a writer sees it, or null when the venue has none.
  Future<EditorNoteDraft?> loadDraft({
    required String venueType,
    required String venueId,
  }) async {
    final rows = await _client.rpc(
      'get_editor_note_draft',
      params: {'p_venue_type': venueType, 'p_venue_id': venueId},
    );
    final list = rows as List;
    if (list.isEmpty) return null;
    return EditorNoteDraft.fromJson(list.first as Map<String, dynamic>);
  }

  Future<void> save({
    required String venueType,
    required String venueId,
    required String body,
    required bool publish,
  }) => _client.rpc(
    'save_editor_note',
    params: {
      'p_venue_type': venueType,
      'p_venue_id': venueId,
      'p_body': body,
      'p_publish': publish,
    },
  );

  Future<void> delete({required String venueType, required String venueId}) =>
      _client.rpc(
        'delete_editor_note',
        params: {'p_venue_type': venueType, 'p_venue_id': venueId},
      );

  /// Hottest places without a published note, the longest waiting first.
  /// Empty on any failure (a build ahead of its migration, say), so Review
  /// itself never breaks over it.
  Future<List<EditorNoteTask>> loadTasks() async {
    try {
      final rows = await _client.rpc('get_editor_note_tasks');
      return [
        for (final row in rows as List)
          EditorNoteTask.fromJson(row as Map<String, dynamic>),
      ];
    } catch (_) {
      return const [];
    }
  }
}
