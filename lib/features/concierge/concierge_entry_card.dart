import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';

/// The card's two lines for a given moment. From Thursday to Saturday it
/// becomes the weekend note: the same way in, asked about the weekend.
/// No notification and no badge; it is only what the card says.
({String title, String line}) conciergeEntryCopy(DateTime now) =>
    switch (now.weekday) {
      DateTime.thursday || DateTime.friday => (
        title: 'Plans for the weekend?',
        line: "Tell us what Saturday is for. We'll suggest a few places.",
      ),
      DateTime.saturday => (
        title: 'Where shall we go tonight?',
        line: "Tell us what the evening is for. We'll suggest a few places.",
      ),
      _ => (
        title: 'Where shall we go?',
        line: "Tell us what the evening is for. We'll suggest a few places.",
      ),
    };

/// The way into the concierge from Discover: one card, one sentence, no
/// buttons of its own.
class ConciergeEntryCard extends StatelessWidget {
  const ConciergeEntryCard({super.key, required this.onTap, this.now});

  final VoidCallback onTap;

  /// For tests; the device clock otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final copy = conciergeEntryCopy(now ?? DateTime.now());
    return Semantics(
      button: true,
      label: '${copy.title} Answer a few questions and get a few places.',
      excludeSemantics: true,
      child: Material(
        color: AppColors.darkGreen,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(CsSpacing.lg),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.hairlineOnGreen),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy.title,
                        style: CsTypography.sectionTitle.copyWith(
                          color: AppColors.ivory,
                        ),
                      ),
                      const SizedBox(height: CsSpacing.xs),
                      Text(
                        copy.line,
                        style: CsTypography.body.copyWith(
                          color: AppColors.secondaryOnDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: CsSpacing.md),
                const Icon(Icons.arrow_forward_rounded, color: AppColors.ivory),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
