import 'package:flutter/material.dart';
import '../../models/venue_signature_dish.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// "SIGNATURE DISH" on Restaurant/Hotel Detail: the dish's name, the
/// venue's own story of it, and, when the venue wrote one, a quiet "Make
/// it at home" that opens their home version. Venue-supplied, reviewed
/// before it shows (20261101990000). Renders nothing without a dish; the
/// caller adds the divider above it.
class VenueSignatureDishSection extends StatelessWidget {
  final SignatureDish dish;

  const VenueSignatureDishSection({super.key, required this.dish});

  void _openHomeVersion(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.ivory,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            0,
            CsSpacing.pageHorizontal,
            CsSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MAKE IT AT HOME',
                style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
              ),
              const SizedBox(height: CsSpacing.xs),
              Text(dish.dishName, style: CsTypography.placeTitle),
              const SizedBox(height: CsSpacing.md),
              Text(dish.homeVersion!, style: CsTypography.reading),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'SIGNATURE DISH',
        style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
      ),
      const SizedBox(height: CsSpacing.sm),
      Text(dish.dishName, style: CsTypography.placeTitle),
      const SizedBox(height: CsSpacing.xs),
      Text(dish.story, style: CsTypography.reading),
      if (dish.homeVersion != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _openHomeVersion(context),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: CsSpacing.xs),
              foregroundColor: AppColors.forestGreen,
            ),
            child: Text(
              'Make it at home',
              style: CsTypography.metadata.copyWith(
                color: AppColors.forestGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
    ],
  );
}
