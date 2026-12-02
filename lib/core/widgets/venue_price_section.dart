import 'package:flutter/material.dart';
import '../../models/restaurant_price.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// "PRICE" on a restaurant's page, under the opening hours: the figure the
/// restaurant publishes and its category, "Menus from €105 · €€", then
/// where it comes from and when it was checked. The figure leads; the
/// band only summarises it. Never gold. Nothing at all without a current
/// confirmed price.
class VenuePriceSection extends StatelessWidget {
  final RestaurantPriceBand price;

  const VenuePriceSection({super.key, required this.price});

  @override
  Widget build(BuildContext context) {
    final band = price.bandLabel;
    return Semantics(
      container: true,
      label: band == null
          ? 'Price. ${price.headline}.'
          : 'Price. ${price.headline}. Price category ${price.band} of 4.',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PRICE',
              style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
            ),
            const SizedBox(height: CsSpacing.sm),
            Text(
              band == null ? price.headline : '${price.headline} · $band',
              style: CsTypography.body.copyWith(color: AppColors.forestGreen),
            ),
            const SizedBox(height: 2),
            Text(
              price.sourceLine,
              style: CsTypography.metadata.copyWith(color: AppColors.taupe),
            ),
          ],
        ),
      ),
    );
  }
}
