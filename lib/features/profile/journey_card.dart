import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_typography.dart';
import 'journey_metrics.dart';

/// Your journey on your own profile, as one line of figures (DESIGN.md,
/// 2026-12-02): "4 places · 3 countries", the numbers in Spectral, with
/// "Member since November 2026" under it. It replaced a boxed card with a passport stamp
/// that was cut off at the card's edge. Blank, at the same height, while
/// the figures load.
class JourneyLine extends StatelessWidget {
  final JourneyMetrics? journey;

  /// Already-formatted "Month Year", as `UserProfile.memberSince` gives it.
  final String memberSince;

  const JourneyLine({
    super.key,
    required this.journey,
    required this.memberSince,
  });

  @override
  Widget build(BuildContext context) {
    final number = CsTypography.placeTitle.copyWith(color: AppColors.ivory);
    final word = CsTypography.metadata.copyWith(
      color: AppColors.secondaryOnDark,
    );
    final j = journey;
    // The figures on one line, member since quietly under them, so a long
    // month never breaks the line awkwardly.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (j != null) ...[
          Text.rich(
            TextSpan(
              style: word,
              children: [
                TextSpan(text: '${j.places}', style: number),
                TextSpan(text: j.places == 1 ? ' place' : ' places'),
                const TextSpan(text: '   ·   '),
                TextSpan(text: '${j.countries}', style: number),
                TextSpan(text: j.countries == 1 ? ' country' : ' countries'),
              ],
            ),
          ),
          const SizedBox(height: 2),
        ],
        Text('Member since $memberSince', style: word),
      ],
    );
  }
}
