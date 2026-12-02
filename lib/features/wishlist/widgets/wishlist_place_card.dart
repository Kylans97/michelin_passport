import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../models/event.dart';
import '../../../models/journey.dart';
import '../../../models/passport_venue.dart';
import '../../../models/photo_framing.dart';
import '../../../models/vineyard.dart';
import '../wishlist_view_model.dart';
import 'wishlist_view_selector.dart' show wishlistViewIcon;

/// One place on "Everything, by place": the region, its country and what
/// is saved there, then a compact row per saved thing — a kind icon, the
/// name, the kind and town. Tapping a row opens that thing's own page.
class WishlistPlaceCard extends StatelessWidget {
  final WishlistPlaceGroup group;
  final ValueChanged<Object> onTapItem;

  const WishlistPlaceCard({
    super.key,
    required this.group,
    required this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    final summary = wishlistGroupSummary(group);
    final subtitle = group.isOnTheMove
        ? '$summary · they cross borders'
        : [?group.country, summary].join(' · ');
    // No box since 2026-12-02: the place is a heading and its saves are
    // rows under it with their photo or drawing, hairlines between them,
    // the way lists of venues read everywhere else (DESIGN.md, Layout).
    return Padding(
      padding: const EdgeInsets.only(bottom: CsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            group.title,
            style: CsTypography.placeTitle.copyWith(
              color: AppColors.textOnDark,
              fontSize: 24,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: CsTypography.metadata.copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
          const SizedBox(height: CsSpacing.sm),
          for (var i = 0; i < group.items.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.hairlineOnGreen,
              ),
            _PlaceRow(
              item: group.items[i],
              onTap: () => onTapItem(group.items[i].target),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  final WishlistPlaceItem item;
  final VoidCallback onTap;

  const _PlaceRow({required this.item, required this.onTap});

  String get _kindLabel => switch (item.kind) {
    WishlistView.restaurants => 'Restaurant',
    WishlistView.hotels => 'Hotel',
    WishlistView.events => 'Event',
    WishlistView.estates => 'Wine estate',
    WishlistView.trains => 'Train',
    WishlistView.ships => 'Ship',
    WishlistView.everything => '',
  };

  /// The place's own card photo, else its line drawing; a small icon
  /// only for something that has neither (2026-12-02, was always an icon).
  Widget _thumbnail() {
    const size = 52.0;
    const radius = BorderRadius.all(Radius.circular(4));
    final (url, framing, drawing) = switch (item.target) {
      final PassportVenue v => (
        v.cardImageUrl,
        v.cardFraming,
        switch (v) {
          RestaurantVenue(:final restaurant) => HeaderDrawing.restaurant(
            restaurant.id,
          ),
          HotelVenue(:final hotel) => HeaderDrawing.hotel(hotel.id),
        },
      ),
      final Event e => (
        e.imageUrl,
        PhotoFraming.center,
        HeaderDrawing.event(e.id, e.eventType),
      ),
      final Vineyard v => (
        null,
        PhotoFraming.center,
        HeaderDrawing.vineyard(v.id),
      ),
      final Journey j => (
        null,
        PhotoFraming.center,
        HeaderDrawing.journey(
          j.id,
          j.kind,
          shipType: j.shipType,
          code: j.journeyCode,
        ),
      ),
      _ => (null, PhotoFraming.center, null),
    };
    if (drawing == null) {
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: AppColors.forestGreen,
          borderRadius: radius,
        ),
        child: Icon(
          wishlistViewIcon(item.kind),
          size: 18,
          color: AppColors.textOnDark,
        ),
      );
    }
    return VenueThumbnail(
      imageUrl: url,
      framing: framing,
      drawing: drawing,
      size: size,
      borderRadius: radius,
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = [_kindLabel, ?item.town].join(' · ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CsRadius.medium),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
          child: Row(
            children: [
              _thumbnail(),
              const SizedBox(width: CsSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.placeTitle.copyWith(
                        color: AppColors.textOnDark,
                        fontSize: 17,
                        height: 1.3,
                      ),
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.secondaryOnDark,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
