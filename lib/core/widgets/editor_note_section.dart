import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// Our own editorial voice on a venue page (20261102150000): signed
/// "Editor's note", set apart from the venue's own About text by a fine
/// terracotta rule and an italic serif. Never gold: it is editorial
/// judgement, not an award.
///
/// Renders nothing when [text] is null or blank, so the section exists
/// only once a note is published.
///
/// [onEdit] is for writers only (can_write_editor_notes()): a quiet link
/// under the note, or, when there is no note yet, the only thing shown.
class EditorNoteSection extends StatelessWidget {
  final String? text;
  final VoidCallback? onEdit;

  const EditorNoteSection({super.key, required this.text, this.onEdit});

  /// Whether the section shows anything for this text and writer state.
  static bool hasContent(String? text, {bool canEdit = false}) =>
      canEdit || (text?.trim().isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final copy = text?.trim();
    final hasNote = copy != null && copy.isNotEmpty;
    if (!hasNote && onEdit == null) return const SizedBox.shrink();

    final edit = onEdit == null
        ? null
        : Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onEdit,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.terracotta,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                hasNote ? 'Edit editor\'s note' : 'Write an editor\'s note',
                style: CsTypography.smallLabel.copyWith(
                  color: AppColors.terracotta,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );

    if (!hasNote) return edit!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'EDITOR\'S NOTE',
          style: CsTypography.eyebrow.copyWith(color: AppColors.terracotta),
        ),
        const SizedBox(height: CsSpacing.md),
        Container(
          padding: const EdgeInsets.only(left: CsSpacing.base),
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: AppColors.terracotta, width: 1.5),
            ),
          ),
          child: _FoldedNote(text: copy),
        ),
        ?edit,
      ],
    );
  }
}

/// The note itself, folded to its first lines with "Read more" when it is
/// longer (2026-12-02): it opens the venue page now, above the address
/// and Directions, so a long note must not push those off the screen.
class _FoldedNote extends StatefulWidget {
  final String text;
  const _FoldedNote({required this.text});

  static const foldedLines = 5;

  @override
  State<_FoldedNote> createState() => _FoldedNoteState();
}

class _FoldedNoteState extends State<_FoldedNote> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = CsTypography.reading.copyWith(
      color: AppColors.forestGreen,
      fontStyle: FontStyle.italic,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _FoldedNote.foldedLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final folds = painter.didExceedMaxLines;
        painter.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: style,
              maxLines: folds && !_open ? _FoldedNote.foldedLines : null,
              overflow: folds && !_open
                  ? TextOverflow.ellipsis
                  : TextOverflow.visible,
            ),
            if (folds)
              TextButton(
                onPressed: () => setState(() => _open = !_open),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.forestGreen,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  _open ? 'Show less' : 'Read more',
                  style: CsTypography.smallLabel.copyWith(
                    color: AppColors.forestGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
