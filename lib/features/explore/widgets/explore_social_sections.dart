import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../models/friendship.dart';
import '../../../models/passport_venue.dart';
import '../../friends/widgets/identity_row.dart';
import '../social_selectors.dart';
import 'explore_discovery_cards.dart';
import 'explore_discovery_sections.dart'
    show DiscoverySectionHeader, restaurantRailHeight;

// Explore's social sections (testers' feedback and product owner
// decisions, 2026-11-29): sections inside the existing feed, never a
// separate screen, each rendering nothing at all (no header, no empty
// state) until it has something to show, like every other discovery
// section. Friends appear by name; other members only as a total.

/// A titled, horizontally scrolling rail of [ExploreSocialVenueCard]s,
/// the same rhythm and row height as Worth the Journey.
class _SocialRail extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> cards;

  /// Whether any card carries a second, quiet line.
  final bool withDetail;

  const _SocialRail({
    required this.title,
    required this.subtitle,
    required this.cards,
    this.withDetail = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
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
          height: restaurantRailHeight(context, withReason: withDetail),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: CsSpacing.pageHorizontal,
            ),
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(width: CsSpacing.md),
            itemBuilder: (_, i) => cards[i],
          ),
        ),
      ],
    ),
  );
}

/// "FROM YOUR FRIENDS": friends' recent visits they shared with friends,
/// each with the visit's own photo where there is one. Tapping opens the
/// friend's visit.
class FromYourFriendsSection extends StatelessWidget {
  final List<FriendVisitItem> items;
  final ValueChanged<FriendVisitItem> onTapVisit;

  const FromYourFriendsSection({
    super.key,
    required this.items,
    required this.onTapVisit,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return _SocialRail(
      title: 'From your friends',
      subtitle: 'Where your friends have been lately.',
      cards: [
        for (final item in items)
          ExploreSocialVenueCard(
            venue: item.venue,
            note: friendVisitLabel(item),
            photoUrl: item.photoUrl,
            onTap: () => onTapVisit(item),
          ),
      ],
    );
  }
}

/// "YOUR FRIENDS' FAVOURITES": places friends scored highest that the
/// viewer hasn't been to. Names, never a score.
class FriendsFavouritesSection extends StatelessWidget {
  final List<FriendFavourite> favourites;
  final ValueChanged<PassportVenue> onTapVenue;

  const FriendsFavouritesSection({
    super.key,
    required this.favourites,
    required this.onTapVenue,
  });

  @override
  Widget build(BuildContext context) {
    if (favourites.isEmpty) return const SizedBox.shrink();
    return _SocialRail(
      title: "Your friends' favourites",
      subtitle: 'Places they loved that you have yet to try.',
      cards: [
        for (final favourite in favourites)
          ExploreSocialVenueCard(
            venue: favourite.venue,
            note: favourite.note != null && favourite.noteBy != null
                ? friendNoteLabel(favourite.note!, favourite.noteBy!)
                : friendsLovedLabel(favourite.friends),
            onTap: () => onTapVenue(favourite.venue),
          ),
      ],
    );
  }
}

/// "POPULAR WITH MEMBERS": anonymous totals only, from visits members
/// shared with friends, at least three other members per place.
class PopularWithMembersSection extends StatelessWidget {
  final List<PopularVenue> venues;
  final ValueChanged<PassportVenue> onTapVenue;

  const PopularWithMembersSection({
    super.key,
    required this.venues,
    required this.onTapVenue,
  });

  @override
  Widget build(BuildContext context) {
    if (venues.isEmpty) return const SizedBox.shrink();
    return _SocialRail(
      title: 'Popular with members',
      subtitle: 'Where members have been this past year.',
      cards: [
        for (final popular in venues)
          ExploreSocialVenueCard(
            venue: popular.venue,
            note: popularLabel(popular.memberCount),
            onTap: () => onTapVenue(popular.venue),
          ),
      ],
    );
  }
}

/// "FRIENDS WITH YOUR TASTE": up to three friends whose shared visits
/// overlap most with yours, as quiet rows in one ivory card. Friends only
/// (product owner, 2026-11-29); tapping opens the friend's profile.
class FriendsWithYourTasteSection extends StatelessWidget {
  final List<TasteMatch> matches;
  final ValueChanged<Friendship> onTapFriend;

  const FriendsWithYourTasteSection({
    super.key,
    required this.matches,
    required this.onTapFriend,
  });

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const SizedBox.shrink();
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
            title: 'Friends with your taste',
            subtitle: 'Friends who have been where you have.',
          ),
          const SizedBox(height: CsSpacing.base),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: CsSpacing.md,
              vertical: CsSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.ivory,
              borderRadius: BorderRadius.circular(CsRadius.card),
              border: Border.all(
                color: AppColors.subtleBorderLight,
                width: 0.5,
              ),
            ),
            child: Column(
              children: [
                for (final match in matches)
                  IdentityRow(
                    label: match.friend.label,
                    username: match.friend.username,
                    avatarUrl: match.friend.avatarUrl,
                    trailing: Text(
                      sharedPlacesLabel(match.sharedPlaces),
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                    onTap: () => onTapFriend(match.friend),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "MOST SAVED BY MEMBERS": places at least three other members have on
/// their wishlist, as an anonymous total, each with why it stands out
/// when we have that in someone's own words: a friend's note, else the
/// venue's own about text. Never a member's name beyond your friends.
class MostSavedSection extends StatelessWidget {
  final List<PopularVenue> venues;
  final ValueChanged<PassportVenue> onTapVenue;

  const MostSavedSection({
    super.key,
    required this.venues,
    required this.onTapVenue,
  });

  @override
  Widget build(BuildContext context) {
    if (venues.isEmpty) return const SizedBox.shrink();
    return _SocialRail(
      title: 'Most saved by members',
      subtitle: 'The places members are keeping for later.',
      withDetail: venues.any((v) => v.why != null),
      cards: [
        for (final saved in venues)
          ExploreSocialVenueCard(
            venue: saved.venue,
            note: savedLabel(saved.memberCount),
            detail: saved.why,
            onTap: () => onTapVenue(saved.venue),
          ),
      ],
    );
  }
}
