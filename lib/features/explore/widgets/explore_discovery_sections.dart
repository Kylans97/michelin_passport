import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_section_title.dart';
import '../../../models/event.dart';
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

  /// Events tagged Wine or Winemaker: the claret card ground.
  final Set<String> wineEventIds;

  const WhatsOnSection({
    super.key,
    required this.featuredEvent,
    required this.onTapEvent,
    required this.onViewAll,
    this.wineEventIds = const {},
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
            wine: wineEventIds.contains(event.id),
            onTap: () => onTapEvent(event),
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
double exploreRailHeight(BuildContext context) =>
    200 + MediaQuery.textScalerOf(context).scale(96);

/// The last card in Mantelier's latest: an invitation to tell us about a
/// restaurant, hotel or event we don't have yet. The same size and shape
/// as the image cards beside it (2026-12-02): the dark green of the
/// drawings, a light green emblem ringed in ivory (product owner,
/// 2026-11-30), and the text at the bottom where a venue's name sits.
class MissingVenueCard extends StatelessWidget {
  final VoidCallback onTap;
  final double width;
  const MissingVenueCard({
    super.key,
    required this.onTap,
    this.width = ExploreImageCard.width,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Missing a venue? Let us know',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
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
                // Flexible: on the smaller New at Mantelier card it would
                // otherwise run past the edge at large text sizes.
                Flexible(
                  child: Text(
                    'Let us know',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.terracottaOnDark,
                      fontWeight: FontWeight.w600,
                    ),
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
