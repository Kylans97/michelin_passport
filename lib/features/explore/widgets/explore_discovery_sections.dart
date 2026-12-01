import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_section_title.dart';
import '../../../models/event.dart';
import '../../../models/hotel.dart';
import '../../../models/restaurant.dart';
import '../discovery_selectors.dart'
    show FreshFindItem, FreshFindRestaurant, FreshFindHotel, FreshFindEvent;
import 'explore_discovery_cards.dart';

/// A section heading shared by all three discovery sections: an eyebrow-
/// weight editorial title plus a short, restrained one-line subtitle — the
/// same "large Spectral title, small Hanken Grotesk subtitle on secondaryOnDark"
/// pairing Explore's own header and Passport's header both already use.
/// Copy only (no data), so it's safe even when the section beneath it is
/// momentarily empty while loading.
///
/// [trailing] (e.g. "View all events →") shares the title's row, not the
/// subtitle's — the subtitle always gets the section's full width on its
/// own line below. Squeezing all three (title, subtitle, trailing) into
/// one Row previously forced the subtitle to compete with trailing for
/// horizontal space, clipping it on narrow widths even though nothing sat
/// directly beside it visually.
class DiscoverySectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;

  const DiscoverySectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Sentence case since 2026-12-02 (DESIGN.md: no uppercase
          // headings); still scales down rather than truncating on the
          // narrowest phones, since a cut-off title reads worse.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: CsSectionTitle(
                title,
                color: AppColors.textOnDark,
                maxLines: 1,
              ),
            ),
          ),
          if (trailing != null) Flexible(child: trailing!),
        ],
      ),
      const SizedBox(height: 2),
      Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: CsTypography.metadata.copyWith(color: AppColors.secondaryOnDark),
      ),
    ],
  );
}

class _ViewAllLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _ViewAllLink({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CsSpacing.xs,
          vertical: CsSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CsTypography.metadata.copyWith(
                  color: AppColors.textOnDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textOnDark,
              size: 16,
            ),
          ],
        ),
      ),
    ),
  );
}

/// The most prominent discovery section — one large [ExploreFeaturedEventCard]
/// for the soonest upcoming, non-cancelled event (see
/// discovery_selectors.dart's selectFeaturedEvent), plus a "View all
/// events" link through to the existing, unmodified [EventsScreen]. Renders
/// nothing at all when there's no featured event yet (first load) or none
/// exists (selector returned null, or the events fetch failed — see this
/// section's call site in ExploreScreen for why a failed fetch degrades to
/// "nothing to feature" rather than an inline error box).
class WhatsOnSection extends StatelessWidget {
  final Event? featuredEvent;
  final ValueChanged<Event> onTapEvent;
  final VoidCallback onViewAll;

  const WhatsOnSection({
    super.key,
    required this.featuredEvent,
    required this.onTapEvent,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final event = featuredEvent;
    if (event == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.section,
        CsSpacing.pageHorizontal,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DiscoverySectionHeader(
            title: "What's on",
            subtitle: 'Things worth making plans for.',
            trailing: _ViewAllLink(label: 'View all events', onTap: onViewAll),
          ),
          const SizedBox(height: CsSpacing.base),
          ExploreFeaturedEventCard(
            event: event,
            onTap: () => onTapEvent(event),
          ),
        ],
      ),
    );
  }
}

/// "Fresh Finds" — restaurants/hotels/events added because someone
/// reported them missing (see selectFreshFinds in discovery_selectors.dart).
/// Placed ABOVE Worth the Journey/Stay a Little Longer deliberately: those
/// two are always there, this is what actually changed since the last
/// visit — the reason to come back. Renders nothing at all (no header,
/// no empty row) until the first item exists; there is no "nothing here
/// yet" placeholder, matching every other discovery section's own
/// "silently omit itself" empty behaviour.
class FreshFindsSection extends StatelessWidget {
  final List<FreshFindItem> items;
  final ValueChanged<Restaurant> onTapRestaurant;
  final ValueChanged<Hotel> onTapHotel;
  final ValueChanged<Event> onTapEvent;

  const FreshFindsSection({
    super.key,
    required this.items,
    required this.onTapRestaurant,
    required this.onTapHotel,
    required this.onTapEvent,
  });

  void _handleTap(FreshFindItem item) => switch (item) {
    FreshFindRestaurant(:final restaurant) => onTapRestaurant(restaurant),
    FreshFindHotel(:final hotel) => onTapHotel(hotel),
    FreshFindEvent(:final event) => onTapEvent(event),
  };

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, CsSpacing.section, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CsSpacing.pageHorizontal,
            ),
            child: const DiscoverySectionHeader(
              title: 'Fresh finds',
              subtitle: 'Found by you, added by us.',
            ),
          ),
          const SizedBox(height: CsSpacing.base),
          // Same row height as WorthTheJourneySection — ExploreFreshFindCard
          // shares its exact card shape/content proportions.
          SizedBox(
            height: restaurantRailHeight(context),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: CsSpacing.md),
              itemBuilder: (context, i) => ExploreFreshFindCard(
                item: items[i],
                onTap: () => _handleTap(items[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Row height for every card rail: Explore's one image card
// ([ExploreImageCard], 2026-12-02), whose text sits over the image, so
// the card only needs to grow a little with the text size: the fixed part
// is the image, the scaled part the room for a two-line name and two
// quiet lines at large text sizes.
double restaurantRailHeight(BuildContext context, {bool withReason = false}) =>
    exploreRailHeight(context);

double exploreRailHeight(BuildContext context) =>
    200 + MediaQuery.textScalerOf(context).scale(96);

/// The restaurant discovery section — a horizontally-scrolling row of
/// [ExploreDiscoveryRestaurantCard]s. [restaurants] is expected to already
/// be the selected/limited discovery subset (see
/// discovery_selectors.dart's selectDiscoveryRestaurants) — this widget
/// only renders what it's given. Renders nothing while the list is empty
/// (first load, or the catalogue fetch failed) rather than an empty-state
/// box — a non-critical discovery row silently omitting itself is the
/// right degrade here, not a visible error.
class WorthTheJourneySection extends StatelessWidget {
  final List<Restaurant> restaurants;
  final ValueChanged<Restaurant> onTapRestaurant;

  /// The member's reason line per restaurant id (personal_ranking.dart).
  final Map<String, String> reasons;

  const WorthTheJourneySection({
    super.key,
    required this.restaurants,
    required this.onTapRestaurant,
    this.reasons = const {},
  });

  @override
  Widget build(BuildContext context) {
    if (restaurants.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, CsSpacing.section, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CsSpacing.pageHorizontal,
            ),
            child: const DiscoverySectionHeader(
              title: 'Worth the journey',
              subtitle: 'Tables carrying real distinction.',
            ),
          ),
          const SizedBox(height: CsSpacing.base),
          // A ListView can't use IntrinsicHeight to size itself (a lazy
          // Viewport doesn't support intrinsic-dimension queries), so this
          // is worked out: see restaurantRailHeight.
          SizedBox(
            height: restaurantRailHeight(
              context,
              withReason: restaurants.any((r) => reasons.containsKey(r.id)),
            ),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              itemCount: restaurants.length,
              separatorBuilder: (_, _) => const SizedBox(width: CsSpacing.md),
              itemBuilder: (context, i) => ExploreDiscoveryRestaurantCard(
                restaurant: restaurants[i],
                reason: reasons[restaurants[i].id],
                onTap: () => onTapRestaurant(restaurants[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How many Selection restaurants "Mantelier's latest" shows on Explore;
/// the full Selection lives in Guides.
const mantelierLatestCount = 8;

/// "MANTELIER'S LATEST" — the newest restaurants in our own editorial
/// Selection, directly below What's On. Same horizontal ivory cards as
/// [WorthTheJourneySection], each labelled "Mantelier Selection" in forest
/// green (editorial judgement, never gold). Renders nothing until there is
/// at least one Selection restaurant.
class MantelierLatestSection extends StatelessWidget {
  final List<Restaurant> restaurants;
  final ValueChanged<Restaurant> onTapRestaurant;

  /// The member's reason line per restaurant id (personal_ranking.dart).
  final Map<String, String> reasons;

  /// "Missing a venue? Let us know", a card after the last restaurant
  /// (product owner, 2026-11-30). No card when null.
  final VoidCallback? onMissingVenue;

  const MantelierLatestSection({
    super.key,
    required this.restaurants,
    required this.onTapRestaurant,
    this.reasons = const {},
    this.onMissingVenue,
  });

  @override
  Widget build(BuildContext context) {
    if (restaurants.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, CsSpacing.section, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CsSpacing.pageHorizontal,
            ),
            child: const DiscoverySectionHeader(
              title: "Mantelier's latest",
              subtitle: 'New to our own Selection.',
            ),
          ),
          const SizedBox(height: CsSpacing.base),
          SizedBox(
            height: restaurantRailHeight(
              context,
              withReason: restaurants.any((r) => reasons.containsKey(r.id)),
            ),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              itemCount: restaurants.length + (onMissingVenue == null ? 0 : 1),
              separatorBuilder: (_, _) => const SizedBox(width: CsSpacing.md),
              itemBuilder: (context, i) => i == restaurants.length
                  ? MissingVenueCard(onTap: onMissingVenue!)
                  : ExploreDiscoveryRestaurantCard(
                      restaurant: restaurants[i],
                      inSelection: true,
                      reason: reasons[restaurants[i].id],
                      onTap: () => onTapRestaurant(restaurants[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The last card in Mantelier's latest: an invitation to tell us about a
/// restaurant, hotel or event we don't have yet. The same size and shape
/// as the image cards beside it (2026-12-02): the dark green of the
/// drawings, a light green emblem ringed in ivory (product owner,
/// 2026-11-30), and the text at the bottom where a venue's name sits.
class MissingVenueCard extends StatelessWidget {
  final VoidCallback onTap;
  const MissingVenueCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Missing a venue? Let us know',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: ExploreImageCard.width,
        decoration: BoxDecoration(
          color: AppColors.deepGreen,
          borderRadius: BorderRadius.circular(CsRadius.medium),
          border: Border.all(color: AppColors.subtleBorderDark),
        ),
        padding: const EdgeInsets.all(CsSpacing.base),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.brandGreenLight,
                    border: Border.all(
                      color: AppColors.ivory.withValues(alpha: 0.7),
                    ),
                  ),
                  child: const Icon(
                    Icons.add_location_alt_outlined,
                    size: 28,
                    color: AppColors.ivory,
                  ),
                ),
              ),
            ),
            Text(
              'Missing a venue?',
              style: CsTypography.placeTitle.copyWith(
                color: AppColors.textOnDark,
                height: 1.2,
              ),
            ),
            const SizedBox(height: CsSpacing.xs),
            Text(
              'A restaurant, hotel or event we should know.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: CsTypography.metadata.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
            const SizedBox(height: CsSpacing.xs),
            Row(
              children: [
                Text(
                  'Let us know',
                  style: CsTypography.metadata.copyWith(
                    color: AppColors.terracottaOnDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 14,
                  color: AppColors.terracottaOnDark,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// The hotel discovery section: mirrors [WorthTheJourneySection], in the
/// same image card as every other rail (2026-12-02; it had its own
/// image-left shape before).
class StayALittleLongerSection extends StatelessWidget {
  final List<Hotel> hotels;
  final ValueChanged<Hotel> onTapHotel;

  /// The member's reason line per hotel id (personal_ranking.dart).
  final Map<String, String> reasons;

  const StayALittleLongerSection({
    super.key,
    required this.hotels,
    required this.onTapHotel,
    this.reasons = const {},
  });

  @override
  Widget build(BuildContext context) {
    if (hotels.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, CsSpacing.section, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CsSpacing.pageHorizontal,
            ),
            child: const DiscoverySectionHeader(
              title: 'Stay a little longer',
              subtitle: 'Hotels worth extending your trip for.',
            ),
          ),
          const SizedBox(height: CsSpacing.base),
          // Same reasoning as WorthTheJourneySection's row height.
          SizedBox(
            height: exploreRailHeight(context),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              itemCount: hotels.length,
              separatorBuilder: (_, _) => const SizedBox(width: CsSpacing.md),
              itemBuilder: (context, i) => ExploreDiscoveryHotelCard(
                hotel: hotels[i],
                reason: reasons[hotels[i].id],
                onTap: () => onTapHotel(hotels[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
