import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../core/widgets/key_row.dart';
import '../../../core/widgets/star_row.dart';
import '../../../core/widgets/venue_thumbnail.dart';
import '../../../models/friendship.dart';
import '../../../models/passport_venue.dart';
import '../explore_feed.dart';
import '../social_selectors.dart' show TasteMatch;
import 'explore_discovery_cards.dart';
import 'explore_discovery_sections.dart'
    show DiscoverySectionHeader, MissingVenueCard, exploreRailHeight;

// The rows of Explore's five-row feed (see ../explore_feed.dart), each
// with its own rhythm so the page doesn't read as one long list
// (2026-12-02): For you and From your friends as image cards, Popular
// with members as a short numbered list, New at Mantelier as smaller
// cards ending in the Missing a venue card.

/// One titled, sideways row of image cards. Renders nothing when empty.
class ExploreCardRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<ExploreFeedItem> items;
  final ValueChanged<ExploreFeedItem> onTap;

  /// New at Mantelier's smaller cards.
  final bool compact;

  /// A card after the last item (New at Mantelier: Missing a venue).
  final VoidCallback? onMissingVenue;

  /// Under the row (From your friends: friends with your taste).
  final Widget? footer;

  const ExploreCardRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.items,
    required this.onTap,
    this.compact = false,
    this.onMissingVenue,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final width = compact
        ? ExploreImageCard.compactWidth
        : ExploreImageCard.width;
    final height = compact
        ? exploreRailHeight(context) * 0.82
        : exploreRailHeight(context);
    final count = items.length + (onMissingVenue == null ? 0 : 1);
    return Padding(
      padding: const EdgeInsets.only(top: CsSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CsSpacing.pageHorizontal,
            ),
            child: DiscoverySectionHeader(title: title, subtitle: subtitle),
          ),
          const SizedBox(height: CsSpacing.base),
          SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              itemCount: count,
              separatorBuilder: (_, _) => const SizedBox(width: CsSpacing.md),
              itemBuilder: (context, i) => i == items.length
                  ? MissingVenueCard(onTap: onMissingVenue!, width: width)
                  : _card(items[i], width),
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.md,
                CsSpacing.pageHorizontal,
                0,
              ),
              child: footer,
            ),
        ],
      ),
    );
  }

  Widget _card(ExploreFeedItem item, double width) {
    if (item.fresh case final fresh?) {
      return ExploreFreshFindCard(
        item: fresh,
        cardWidth: width,
        onTap: () => onTap(item),
      );
    }
    return ExploreSocialVenueCard(
      venue: item.venue!,
      note: item.note,
      detail: item.reason,
      photoUrl: item.photoUrl,
      cardWidth: width,
      onTap: () => onTap(item),
    );
  }
}

/// "Popular with members": a short numbered list rather than another row
/// of cards. Anonymous: only counts, never a member's name.
class ExploreMembersList extends StatelessWidget {
  final List<ExploreFeedItem> items;
  final ValueChanged<ExploreFeedItem> onTap;

  const ExploreMembersList({
    super.key,
    required this.items,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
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
          const DiscoverySectionHeader(
            title: 'Popular with members',
            subtitle: 'Where members have been and what they are saving.',
          ),
          const SizedBox(height: CsSpacing.sm),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.hairlineOnGreen,
              ),
            _MemberRow(rank: i + 1, item: items[i], onTap: onTap),
          ],
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final int rank;
  final ExploreFeedItem item;
  final ValueChanged<ExploreFeedItem> onTap;

  const _MemberRow({
    required this.rank,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final venue = item.venue!;
    final (city, drawing, award) = switch (venue) {
      RestaurantVenue(:final restaurant) => (
        restaurant.cityName,
        HeaderDrawing.restaurant(restaurant.id),
        restaurant.hasMichelinStar
            ? StarRow(count: restaurant.michelinStars!, size: 11)
            : null,
      ),
      HotelVenue(:final hotel) => (
        hotel.cityName,
        HeaderDrawing.hotel(hotel.id),
        hotel.hasMichelinKeys
            ? KeyRow(count: hotel.michelinKeys!, size: 11)
            : null,
      ),
    };
    final meta = CsTypography.metadata.copyWith(
      color: AppColors.secondaryOnDark,
    );
    return Semantics(
      button: true,
      label: '$rank. ${venue.name}, $city. ${item.note ?? ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onTap(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CsSpacing.md),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '$rank',
                  style: CsTypography.placeTitle.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
              ),
              VenueThumbnail(
                imageUrl: venue.cardImageUrl,
                framing: venue.cardFraming,
                drawing: drawing,
                size: 52,
              ),
              const SizedBox(width: CsSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      venue.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.placeTitle.copyWith(
                        color: AppColors.textOnDark,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (award != null) ...[
                          award,
                          const SizedBox(width: CsSpacing.sm),
                        ],
                        Flexible(
                          child: Text(
                            [city, ?item.note].join('  ·  '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: meta,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.secondaryOnDark,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Friends with your taste, as one quiet line under From your friends:
/// "Your taste matches Anna and Bas", each name opening their profile.
class TasteMatchesLine extends StatelessWidget {
  final List<TasteMatch> matches;
  final ValueChanged<Friendship> onTapFriend;

  const TasteMatchesLine({
    super.key,
    required this.matches,
    required this.onTapFriend,
  });

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const SizedBox.shrink();
    final shown = matches.take(3).toList();
    final style = CsTypography.metadata.copyWith(
      color: AppColors.secondaryOnDark,
    );
    final link = style.copyWith(
      color: AppColors.textOnDark,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.textOnDark.withValues(alpha: 0.4),
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Your taste matches ', style: style),
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) Text(i == shown.length - 1 ? ' and ' : ', ', style: style),
          GestureDetector(
            onTap: () => onTapFriend(shown[i].friend),
            child: Text(shown[i].friend.label, style: link),
          ),
        ],
      ],
    );
  }
}
