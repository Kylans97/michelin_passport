import 'package:flutter/material.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/light_list_row.dart';
import '../../../core/widgets/star_row.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../models/photo_framing.dart';
import '../../../models/private_chef_restaurant_history.dart';

/// One restaurant-background item in Chef Detail's BACKGROUND section
/// (renamed from "Restaurant Provenance" in Step 2B — background now also
/// includes non-restaurant items, e.g. education, via the sibling
/// [PrivateChefEducationRow] — but this widget itself is unchanged:
/// restaurant background keeps its own richer shape).
///
/// HARD RULE (PRIVATE_CHEFS.md §10/§15): [StarRow] renders beside the
/// RESTAURANT name, sourced only from [PrivateChefRestaurantHistory.
/// restaurant]'s own current `michelinStars` — never beside the chef's own
/// name, never implying the chef personally holds the recognition. This is
/// the only place in the entire Private Chefs feature a star is ever
/// rendered. Audited explicitly in Step 2B for a non-kitchen role
/// (front-of-house "Service"): the star renders only on the same line as
/// —  and grammatically bound only to — the restaurant's own name (via one
/// `Text.rich` span); `role`/`period_text` render on their own separate
/// line below, in a visually distinct, subordinate style. There is no
/// rendering path where a star could appear adjacent to a role/period
/// value or to the chef's own name — confirmed unambiguous as-is, no
/// change required.
///
/// Canonical rows (`history.isCanonical`) are tappable → the caller's
/// [onTap] (RestaurantDetailScreen) and show the restaurant's city + flag.
/// Text-only rows are never tappable ([onTap] is ignored/absent), never
/// show stars, and never show a fabricated location — only
/// [PrivateChefRestaurantHistory.restaurantNameText] plus role/period.
class PrivateChefProvenanceRow extends StatelessWidget {
  final PrivateChefRestaurantHistory history;
  final VoidCallback? onTap;

  const PrivateChefProvenanceRow({
    super.key,
    required this.history,
    this.onTap,
  });

  // A row like every other list of places on a light page (2026-12-02):
  // the restaurant's photo or drawing, its name with its stars, the role,
  // period and city under it, a chevron when it opens the restaurant.
  @override
  Widget build(BuildContext context) {
    final restaurant = history.restaurant;
    final city = restaurant == null
        ? ''
        : [
            restaurant.cityName.trim(),
            restaurant.flagEmoji.trim(),
          ].where((s) => s.isNotEmpty).join(' ');
    final detail = [
      history.role,
      history.periodText,
      city,
    ].where((s) => (s ?? '').trim().isNotEmpty).join(' · ');
    return LightListRow(
      thumbnail: VenueThumbnail(
        imageUrl: restaurant?.cardImageUrl,
        framing: restaurant?.cardFraming ?? PhotoFraming.center,
        drawing: HeaderDrawing.restaurant(restaurant?.id ?? history.id),
        size: 52,
      ),
      title: history.displayName,
      titleTrailing: (restaurant?.hasMichelinStar ?? false)
          ? StarRow(count: restaurant!.michelinStars!, size: 12)
          : null,
      detail: detail,
      onTap: restaurant == null ? null : onTap,
    );
  }
}
