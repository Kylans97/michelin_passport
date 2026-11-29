import 'package:flutter/material.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_content_sheet.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/cs_text_field.dart';

/// What the group or group list sheet hands back.
class GroupDraft {
  final String name;
  final String? description;

  const GroupDraft({required this.name, this.description});
}

/// A new group, or a new name and description for one. Also used for a
/// list in a group ([forList]). Returns null when dismissed.
Future<GroupDraft?> showEditGroupSheet(
  BuildContext context, {
  GroupDraft? initial,
  bool forList = false,
}) => showModalBottomSheet<GroupDraft>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _EditGroupSheet(initial: initial, forList: forList),
);

class _EditGroupSheet extends StatefulWidget {
  const _EditGroupSheet({this.initial, this.forList = false});

  final GroupDraft? initial;
  final bool forList;

  @override
  State<_EditGroupSheet> createState() => _EditGroupSheetState();
}

class _EditGroupSheetState extends State<_EditGroupSheet> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );

  bool get _isNew => widget.initial == null;
  bool get _canSave => _name.text.trim().isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (!_canSave) return;
    final description = _description.text.trim();
    Navigator.pop(
      context,
      GroupDraft(
        name: _name.text.trim(),
        description: description.isEmpty ? null : description,
      ),
    );
  }

  String get _heading => switch ((widget.forList, _isNew)) {
    (true, true) => 'New list for the group',
    (true, false) => 'Edit list',
    (false, true) => 'New group',
    (false, false) => 'Edit group',
  };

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
          Text(_heading, style: CsTypography.sectionTitle),
          if (_isNew && !widget.forList) ...[
            const SizedBox(height: CsSpacing.xs),
            Text(
              'A small circle of friends to share places, evenings and '
              'wines with. Only its members see what is shared there.',
              style: CsTypography.metadata,
            ),
          ],
          const SizedBox(height: CsSpacing.lg),
          CsTextField(
            label: 'Name',
            controller: _name,
            hintText: widget.forList ? 'Lisbon in May' : 'Thursday supper club',
            surface: CsSurface.light,
            maxLength: widget.forList ? 80 : 60,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: CsSpacing.md),
          CsTextField(
            label: 'Description (optional)',
            controller: _description,
            surface: CsSurface.light,
            maxLength: widget.forList ? 500 : 200,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: CsSpacing.lg),
          CsPrimaryButton(
            label: _isNew
                ? (widget.forList ? 'Start list' : 'Start group')
                : 'Save',
            surface: CsSurface.light,
            onTap: _canSave ? _save : null,
          ),
        ],
      ),
    ),
  );
}
