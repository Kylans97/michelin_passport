import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_content_sheet.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/cs_text_field.dart';
import '../../models/member_list.dart';

/// What the edit sheet hands back.
class MemberListDraft {
  final String title;
  final String? description;
  final MemberListVisibility visibility;

  const MemberListDraft({
    required this.title,
    required this.visibility,
    this.description,
  });
}

/// A new list, or the name, description and who sees it of an existing
/// one. Returns null when dismissed.
Future<MemberListDraft?> showEditMemberListSheet(
  BuildContext context, {
  MemberListDraft? initial,
}) => showModalBottomSheet<MemberListDraft>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _EditMemberListSheet(initial: initial),
);

class _EditMemberListSheet extends StatefulWidget {
  const _EditMemberListSheet({this.initial});

  final MemberListDraft? initial;

  @override
  State<_EditMemberListSheet> createState() => _EditMemberListSheetState();
}

class _EditMemberListSheetState extends State<_EditMemberListSheet> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late MemberListVisibility _visibility =
      widget.initial?.visibility ?? MemberListVisibility.private;

  bool get _isNew => widget.initial == null;
  bool get _canSave => _title.text.trim().isNotEmpty;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (!_canSave) return;
    Navigator.pop(
      context,
      MemberListDraft(
        title: _title.text.trim(),
        description: _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        visibility: _visibility,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: CsContentSheet(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.md,
          CsSpacing.pageHorizontal,
          CsSpacing.xl,
        ),
        children: [
          Text(
            _isNew ? 'New list' : 'Edit list',
            style: CsTypography.sectionTitle,
          ),
          const SizedBox(height: CsSpacing.lg),
          CsTextField(
            label: 'Name',
            controller: _title,
            hintText: 'Favourites in Antwerp',
            surface: CsSurface.light,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CsSpacing.md),
          CsTextField(
            label: 'Description (optional)',
            controller: _description,
            surface: CsSurface.light,
            maxLength: 500,
            maxLines: 4,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: CsSpacing.lg),
          Text('Who sees it', style: CsTypography.bodyMedium),
          const SizedBox(height: CsSpacing.xs),
          for (final v in MemberListVisibility.values)
            _VisibilityChoice(
              value: v,
              selected: v == _visibility,
              onTap: () => setState(() => _visibility = v),
            ),
          const SizedBox(height: CsSpacing.lg),
          CsPrimaryButton(
            label: _isNew ? 'Make list' : 'Save',
            surface: CsSurface.light,
            onTap: _canSave ? _save : null,
          ),
        ],
      ),
    ),
  );
}

class _VisibilityChoice extends StatelessWidget {
  const _VisibilityChoice({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final MemberListVisibility value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: AppColors.forestGreen,
            ),
            const SizedBox(width: CsSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value.label, style: CsTypography.body),
                  Text(value.explanation, style: CsTypography.metadata),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The note under one entry, 280 characters. Returns the new note
/// ('' to clear it), or null when dismissed.
Future<String?> showMemberListNoteSheet(
  BuildContext context, {
  required String venueName,
  String? initial,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _NoteSheet(venueName: venueName, initial: initial),
);

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.venueName, this.initial});

  final String venueName;
  final String? initial;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _note = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: CsContentSheet(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.md,
          CsSpacing.pageHorizontal,
          CsSpacing.xl,
        ),
        children: [
          Text('Your note', style: CsTypography.sectionTitle),
          const SizedBox(height: 2),
          Text(widget.venueName, style: CsTypography.metadata),
          const SizedBox(height: CsSpacing.lg),
          CsTextField(
            label: 'Note',
            controller: _note,
            hintText: 'Order the langoustine',
            surface: CsSurface.light,
            maxLength: 280,
            maxLines: 4,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: CsSpacing.lg),
          CsPrimaryButton(
            label: 'Save note',
            surface: CsSurface.light,
            onTap: () => Navigator.pop(context, _note.text.trim()),
          ),
        ],
      ),
    ),
  );
}
