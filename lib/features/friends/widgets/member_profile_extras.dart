import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_typography.dart';

/// "12 friends · 3 in common" under a member's name (20261101910000).
/// [friendCount] is null when the viewer may not see the full list (not
/// their friend); then only the friends in common show, by name.
class MemberCircleLine extends StatelessWidget {
  final int? friendCount;
  final List<String> inCommonNames;
  final VoidCallback? onOpenFriends;
  final VoidCallback? onOpenInCommon;

  /// Centred by default; left aligned under the profile photo.
  final WrapAlignment alignment;

  const MemberCircleLine({
    super.key,
    this.friendCount,
    this.inCommonNames = const [],
    this.onOpenFriends,
    this.onOpenInCommon,
    this.alignment = WrapAlignment.center,
  });

  static String inCommonText(List<String> names) {
    final n = names.length;
    if (n == 0) return '';
    if (n == 1) return '1 friend in common: ${names.first}';
    if (n == 2) return '2 friends in common: ${names[0]} and ${names[1]}';
    return '$n friends in common: ${names[0]}, ${names[1]} and ${n - 2} more';
  }

  @override
  Widget build(BuildContext context) {
    final parts = <Widget>[];
    if (friendCount case final count? when count > 0) {
      parts.add(
        _Link(
          text: count == 1 ? '1 friend' : '$count friends',
          onTap: onOpenFriends,
        ),
      );
    }
    // Beside the count, always on a friend's profile, 0 included
    // (product owner, 2026-11-30: "naast friends wil ik nog x friends in
    // common"); a stranger's profile names them, and only when there are.
    final inCommon = inCommonNames.length;
    if (friendCount != null && friendCount! > 0) {
      parts.add(
        _Link(
          text: inCommon == 1
              ? '1 friend in common'
              : '$inCommon friends in common',
          onTap: inCommon == 0 ? null : onOpenInCommon,
        ),
      );
    } else if (inCommon > 0) {
      parts.add(
        _Link(text: inCommonText(inCommonNames), onTap: onOpenInCommon),
      );
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        alignment: alignment,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0)
              Text(
                ' · ',
                style: CsTypography.metadata.copyWith(
                  color: AppColors.secondaryOnDark,
                ),
              ),
            parts[i],
          ],
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  const _Link({required this.text, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: CsTypography.metadata.copyWith(color: AppColors.textOnDark),
      ),
    ),
  );
}
