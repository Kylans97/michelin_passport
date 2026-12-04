import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';

/// The way into the concierge from Discover: its name and an arrow, nothing
/// more (product owner, 2026-12-04: "Mantelier Concierge", no line under it).
class ConciergeEntryCard extends StatelessWidget {
  const ConciergeEntryCard({super.key, required this.onTap});

  final VoidCallback onTap;

  static const title = 'Mantelier Concierge';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title. Answer a few questions and get a few places.',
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
                  child: Text(
                    title,
                    style: CsTypography.sectionTitle.copyWith(
                      color: AppColors.ivory,
                    ),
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
