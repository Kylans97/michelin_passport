import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../data/repositories/member_social_repository.dart';

/// "About you" under a member's name (20261101920000): occupation, bio,
/// why they're here and their interests. Quiet, centred, nothing when
/// the member filled in nothing.
class MemberAboutBlock extends StatelessWidget {
  final MemberAbout about;
  final bool onDark;

  /// Centred under a profile's name; left aligned on your own Profile tab.
  final bool centered;

  const MemberAboutBlock({
    super.key,
    required this.about,
    this.onDark = true,
    this.centered = true,
  });

  @override
  Widget build(BuildContext context) {
    if (about.isEmpty) return const SizedBox.shrink();
    final main = onDark ? AppColors.textOnDark : AppColors.forestGreen;
    final soft = onDark ? AppColors.secondaryOnDark : AppColors.taupe;
    final align = centered ? TextAlign.center : TextAlign.start;
    return Padding(
      padding: const EdgeInsets.only(top: CsSpacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          crossAxisAlignment: centered
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            if (about.occupation case final occupation?)
              Text(
                occupation.toUpperCase(),
                textAlign: align,
                style: CsTypography.editorialLabel().copyWith(color: soft),
              ),
            if (about.bio case final bio?) ...[
              if (about.occupation != null) const SizedBox(height: 8),
              Text(
                bio,
                textAlign: align,
                style: CsTypography.body.copyWith(color: main, height: 1.45),
              ),
            ],
            if (about.hereFor.isNotEmpty) ...[
              const SizedBox(height: CsSpacing.sm),
              _LabelledLine(
                label: 'Here for',
                values: about.hereForLabels,
                main: main,
                soft: soft,
                align: align,
              ),
            ],
            if (about.interests.isNotEmpty) ...[
              const SizedBox(height: 6),
              _LabelledLine(
                label: 'Into',
                values: about.interestLabels,
                main: main,
                soft: soft,
                align: align,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LabelledLine extends StatelessWidget {
  final String label;
  final List<String> values;
  final Color main;
  final Color soft;
  final TextAlign align;

  const _LabelledLine({
    required this.label,
    required this.values,
    required this.main,
    required this.soft,
    required this.align,
  });

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$label  ',
          style: CsTypography.metadata.copyWith(color: soft),
        ),
        TextSpan(
          text: values.join(' · '),
          style: CsTypography.metadata.copyWith(color: main),
        ),
      ],
    ),
    textAlign: align,
  );
}

/// "12 friends · 3 in common" under a member's name (20261101910000).
/// [friendCount] is null when the viewer may not see the full list (not
/// their friend); then only the friends in common show, by name.
class MemberCircleLine extends StatelessWidget {
  final int? friendCount;
  final List<String> inCommonNames;
  final VoidCallback? onOpenFriends;
  final VoidCallback? onOpenInCommon;

  const MemberCircleLine({
    super.key,
    this.friendCount,
    this.inCommonNames = const [],
    this.onOpenFriends,
    this.onOpenInCommon,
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
    if (inCommonNames.isNotEmpty) {
      parts.add(
        _Link(
          text: friendCount == null
              ? inCommonText(inCommonNames)
              : '${inCommonNames.length} in common',
          onTap: onOpenInCommon,
        ),
      );
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        alignment: WrapAlignment.center,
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
        style: CsTypography.metadata.copyWith(
          color: AppColors.textOnDark,
          decoration: onTap == null ? null : TextDecoration.underline,
          decorationColor: AppColors.textOnDark.withValues(alpha: 0.5),
        ),
      ),
    ),
  );
}
