import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import 'journey_metrics.dart';

/// Your journey on your own profile, right under your name (2026-12-02):
/// "19 places · 7 countries · 12 friends", the numbers in Spectral, with
/// "Member since November 2026" quietly under it. Friends is the one part
/// that opens something; open friend requests sit beside it in
/// terracotta. It replaced a boxed card with a passport stamp, and then a
/// line and a separate Friends row at the foot of the page, which hung
/// loose under everything else.
class JourneyLine extends StatelessWidget {
  final JourneyMetrics? journey;

  /// Already-formatted "Month Year", as `UserProfile.memberSince` gives it.
  final String memberSince;

  /// Null while loading (or without friends shown): no friends part.
  final int? friendCount;
  final int? pendingCount;
  final VoidCallback? onFriendsTap;

  const JourneyLine({
    super.key,
    required this.journey,
    required this.memberSince,
    this.friendCount,
    this.pendingCount,
    this.onFriendsTap,
  });

  @override
  Widget build(BuildContext context) {
    final number = CsTypography.placeTitle.copyWith(color: AppColors.ivory);
    final word = CsTypography.metadata.copyWith(
      color: AppColors.secondaryOnDark,
    );
    final j = journey;
    final friends = friendCount;
    final pending = pendingCount ?? 0;

    Widget figure(int n, String one, String many) => Text.rich(
      TextSpan(
        style: word,
        children: [
          TextSpan(text: '$n', style: number),
          TextSpan(text: n == 1 ? ' $one' : ' $many'),
        ],
      ),
    );

    final parts = <Widget>[
      if (j != null) ...[
        figure(j.places, 'place', 'places'),
        figure(j.countries, 'country', 'countries'),
      ],
      if (friends != null)
        Semantics(
          button: onFriendsTap != null,
          label:
              'Friends. $friends friend${friends == 1 ? '' : 's'}'
              '${pending > 0 ? ', $pending request${pending == 1 ? '' : 's'}' : ''}',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onFriendsTap,
            behavior: HitTestBehavior.opaque,
            child: Text.rich(
              TextSpan(
                style: word,
                children: [
                  TextSpan(text: '$friends', style: number),
                  TextSpan(text: friends == 1 ? ' friend' : ' friends'),
                  if (pending > 0)
                    TextSpan(
                      text: '  $pending new',
                      style: word.copyWith(color: AppColors.terracottaOnDark),
                    ),
                ],
              ),
            ),
          ),
        ),
    ];

    // Wrap, never one long Text: on a narrow phone or at large text the
    // figures move to a second line whole, never broken mid-figure.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (parts.isNotEmpty) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            runSpacing: 2,
            children: [
              for (var i = 0; i < parts.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CsSpacing.sm,
                    ),
                    child: Text('·', style: word),
                  ),
                parts[i],
              ],
            ],
          ),
          const SizedBox(height: 2),
        ],
        Text('Member since $memberSince', style: word),
      ],
    );
  }
}
