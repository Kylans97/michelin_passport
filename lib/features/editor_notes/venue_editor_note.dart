import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/editor_note_section.dart';
import '../../core/widgets/section_divider.dart';
import '../../data/repositories/editor_note_repository.dart';
import 'editor_note_editor_screen.dart';

/// The editor's note on a venue page, loading itself: the published note
/// for everyone, and for a writer (can_write_editor_notes()) a quiet link
/// to write or edit it. Shows nothing at all, divider included, when
/// there is neither.
///
/// [allowEdit] is false in a manager's preview: the note itself is
/// venue-level content and still loads, but the writer's link is personal
/// state and stays out.
class VenueEditorNote extends StatefulWidget {
  final String venueType;
  final String venueId;
  final String venueName;
  final bool allowEdit;

  /// Draws a SectionDivider above, or below, the note when it shows.
  final bool leadingDivider;
  final bool trailingDivider;

  /// Space around the note, only when it shows.
  final EdgeInsets padding;
  final EditorNoteRepository? repository;

  const VenueEditorNote({
    super.key,
    required this.venueType,
    required this.venueId,
    required this.venueName,
    this.allowEdit = true,
    this.leadingDivider = true,
    this.trailingDivider = false,
    this.padding = EdgeInsets.zero,
    this.repository,
  });

  @override
  State<VenueEditorNote> createState() => _VenueEditorNoteState();
}

class _VenueEditorNoteState extends State<VenueEditorNote> {
  late final EditorNoteRepository _repo =
      widget.repository ?? EditorNoteRepository(Supabase.instance.client);
  String? _text;
  bool _canWrite = false;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.allowEdit) _checkWriter();
  }

  Future<void> _load() async {
    try {
      final text = await _repo.loadPublished(
        venueType: widget.venueType,
        venueId: widget.venueId,
      );
      if (mounted) setState(() => _text = text);
    } catch (_) {
      // Leave the section hidden on a failed lookup, like About.
    }
  }

  Future<void> _checkWriter() async {
    final canWrite = await _repo.canWrite();
    if (mounted && canWrite) setState(() => _canWrite = true);
  }

  Future<void> _openEditor() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditorNoteEditorScreen(
          venueType: widget.venueType,
          venueId: widget.venueId,
          venueName: widget.venueName,
          repository: _repo,
        ),
      ),
    );
    if (mounted) {
      setState(() => _text = null);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!EditorNoteSection.hasContent(_text, canEdit: _canWrite)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.leadingDivider) const SectionDivider(),
          EditorNoteSection(
            text: _text,
            onEdit: _canWrite ? _openEditor : null,
          ),
          if (widget.trailingDivider) const SectionDivider(),
        ],
      ),
    );
  }
}
