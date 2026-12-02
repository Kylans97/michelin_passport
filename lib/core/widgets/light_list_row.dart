import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// A row on an ivory detail page (2026-12-02): an optional thumbnail, the
/// title in the serif, one line of detail, a quiet chevron when it opens
/// something, and a hairline above. Used for what an article mentions, a
/// chef's background, and "In the news".
class LightListRow extends StatelessWidget {
  final Widget? thumbnail;
  final String title;

  /// Shown after [title] on the same line (stars beside a name).
  final Widget? titleTrailing;
  final String? detail;

  /// Null: the row only shows, no chevron and no tap.
  final VoidCallback? onTap;

  const LightListRow({
    super.key,
    this.thumbnail,
    required this.title,
    this.titleTrailing,
    this.detail,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final row = Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.subtleBorderLight)),
      ),
      padding: const EdgeInsets.symmetric(vertical: CsSpacing.md),
      child: Row(
        children: [
          if (thumbnail case final t?) ...[
            t,
            const SizedBox(width: CsSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: title),
                      if (titleTrailing case final trailing?) ...[
                        const WidgetSpan(child: SizedBox(width: CsSpacing.sm)),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: trailing,
                        ),
                      ],
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CsTypography.placeTitle.copyWith(
                    fontSize: 17,
                    color: AppColors.forestGreen,
                  ),
                ),
                if ((detail ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onTap != null)
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.taupe,
              size: 20,
            ),
        ],
      ),
    );
    final label = [title, ?detail].join(', ');
    if (onTap == null) return Semantics(label: label, child: row);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, child: row),
      ),
    );
  }
}
