import 'package:flutter/material.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/venue_lifecycle.dart';
import '../../../core/widgets/star_row.dart';
import '../../../core/widgets/venue_lifecycle_line.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../models/restaurant.dart';
import '../../restaurants/restaurant_detail_screen.dart';
import '../../../core/analytics/analytics_properties.dart';
import '../../../core/analytics/impressions.dart';
import '../../../core/theme/cs_fonts.dart';
import 'explore_discovery_cards.dart' show mantelierSelectionLine;

// A discovery card, not a database row: a photo-ready thumbnail leads,
// with the award context folded into the text content rather than a
// dominant gold badge circle. See VenueThumbnail for the photography hook.
class RestaurantTile extends StatelessWidget {
  final Restaurant restaurant;

  // Only relevant while the Explore World's 50 Best filter is active. The
  // rank already shows for a non-starred restaurant via the award line;
  // this only fills the gap for a starred restaurant that's *also*
  // World's 50 Best ranked. Never duplicates what's already shown.
  final bool showWorlds50BestRank;

  /// In our Selection right now (editorial_selections, removed_on null).
  /// Shown as a quiet "Mantelier Selection · Wine bar" line, never gold,
  /// and only when there are no stars to say it already, as on New at
  /// Mantelier's cards (product owner, 2026-12-02; categories 2026-12-16).
  final bool inSelection;

  const RestaurantTile({
    super.key,
    required this.restaurant,
    this.showWorlds50BestRank = false,
    this.inSelection = false,
  });

  String get _locationLabel {
    final parts = <String>[
      if (restaurant.flagEmoji.isNotEmpty) restaurant.flagEmoji,
      if (restaurant.cityName.isNotEmpty) restaurant.cityName,
    ];
    return parts.join('  ');
  }

  @override
  Widget build(BuildContext context) {
    trackImpression(
      AnalyticsEntityType.restaurant,
      restaurant.id,
      ImpressionSurface.search,
    );
    final locationLabel = _locationLabel;
    final hasHotel =
        restaurant.isInHotel && (restaurant.hotelName?.isNotEmpty ?? false);
    final showRankLine =
        showWorlds50BestRank &&
        restaurant.isWorlds50Best &&
        restaurant.hasMichelinStar;
    final lifecycleState = resolveLifecycleState(
      status: restaurant.status,
      isExpired: restaurant.isExpired,
    );

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RestaurantDetailScreen(
            restaurant: restaurant,
            openSource: AnalyticsOpenSource.search,
          ),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.cardBorder.withValues(alpha: 0.55),
            width: 0.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VenueThumbnail(
              imageUrl: restaurant.cardImageUrl,
              drawing: HeaderDrawing.restaurant(restaurant.id),
              framing: restaurant.cardFraming,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    restaurant.name,
                    style: AppTypography.editorialHeading.copyWith(
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (restaurant.hasMichelinStar) ...[
                        StarRow(count: restaurant.michelinStars!, size: 11),
                        const SizedBox(width: 8),
                      ],
                      if (locationLabel.isNotEmpty)
                        Expanded(
                          child: Text(
                            locationLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.metadata,
                          ),
                        ),
                    ],
                  ),
                  if (inSelection && !restaurant.hasMichelinStar) ...[
                    const SizedBox(height: 4),
                    Text(
                      mantelierSelectionLine(restaurant.selectionCategoryNames),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.metadata.copyWith(fontSize: 11.5),
                    ),
                  ],
                  if (hasHotel) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.hotel_rounded,
                          size: 12,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            restaurant.hotelName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.metadata.copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (showRankLine) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.emoji_events_rounded,
                          size: 12,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            "#${restaurant.worlds50BestRank} · World's 50 Best",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CsFonts.sans(
                              color: AppColors.gold,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (lifecycleState != VenueLifecycleState.normal) ...[
                    const SizedBox(height: 4),
                    VenueLifecycleLine(state: lifecycleState),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
