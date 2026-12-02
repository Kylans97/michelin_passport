import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/cs_typography.dart';

/// Text folded to its first [lines] with "Read more" when it is longer,
/// "Show less" once open (2026-12-02: the editor's note at the top of a
/// venue page, then the venue's own About). Short text shows whole.
class FoldedText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final int lines;
  final Color linkColor;

  const FoldedText({
    super.key,
    required this.text,
    required this.style,
    this.lines = 5,
    this.linkColor = AppColors.forestGreen,
  });

  @override
  State<FoldedText> createState() => _FoldedTextState();
}

class _FoldedTextState extends State<FoldedText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: widget.style),
        maxLines: widget.lines,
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
            style: widget.style,
            maxLines: folds && !_open ? widget.lines : null,
            overflow: folds && !_open
                ? TextOverflow.ellipsis
                : TextOverflow.visible,
          ),
          if (folds)
            TextButton(
              onPressed: () => setState(() => _open = !_open),
              style: TextButton.styleFrom(
                foregroundColor: widget.linkColor,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _open ? 'Show less' : 'Read more',
                style: CsTypography.smallLabel.copyWith(
                  color: widget.linkColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      );
    },
  );
}
