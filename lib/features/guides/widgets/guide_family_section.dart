import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import 'guide_destination_row.dart';

/// One source family on the Guides landing page — "MICHELIN GUIDE",
/// "THE WORLD'S 50 BEST", and later "GAULT&MILLAU" (see this class's own
/// doc on why adding a third family needs no change here). Step 1A: an
/// ivory editorial block sitting on [GuidesScreen]'s forest-green canvas —
/// the canvas itself, visible between blocks, is now what separates one
/// family from the next (see [GuidesScreen]), so this widget no longer
/// needs to create that separation on its own.
///
/// The family name reads as a genuine masthead — [CsTypography.sectionTitle]
/// (Spectral), not the eyebrow-weight metadata treatment Step 1
/// used — with a [GuideVenueCardDivider] hairline between each destination:
/// physical-device review of Step 1 found the family name and its
/// destinations competing rather than reading as two distinct levels, and
/// asked for internal hairlines between destinations specifically (unlike
/// the family-to-family separation above, which stays block-boundary-based,
/// never a hairline).
///
/// [GuidesScreen] adds a third family later purely by adding another
/// `GuideFamilySection(title: 'GAULT&MILLAU', destinations: [...])` to its
/// own Column — nothing here assumes exactly two families, and nothing
/// here is Michelin/50-Best-specific.
class GuideFamilySection extends StatelessWidget {
  /// Null: the rows stand without a heading of their own.
  final String? title;
  final List<GuideDestinationRow> destinations;

  const GuideFamilySection({super.key, this.title, required this.destinations});

  // On the green since 2026-12-02: the guide's name as a serif heading
  // and its lists as rows with hairlines between, instead of an ivory box
  // per guide with an uppercase title. Seven boxes stacked read as a form;
  // headings and rows read as a contents page.
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (title case final t?) ...[
        Text(
          t,
          style: CsTypography.placeTitle.copyWith(
            color: AppColors.textOnDark,
            fontSize: 24,
          ),
        ),
        const SizedBox(height: CsSpacing.sm),
      ],
      for (final d in destinations)
        DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.hairlineOnGreen)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CsSpacing.xs),
            child: d,
          ),
        ),
    ],
  );
}
