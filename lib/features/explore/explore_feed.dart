import '../../data/repositories/explore_for_you_repository.dart'
    show PersonalRail;
import '../../data/repositories/explore_social_repository.dart'
    show ExploreFriendsFeed;
import '../../models/hotel.dart';
import '../../models/passport_venue.dart';
import '../../models/restaurant.dart';
import '../friends/friends_together_data.dart' show venueKey;
import 'discovery_selectors.dart'
    show FreshFindItem, FreshFindRestaurant, FreshFindHotel, FreshFindEvent;
import 'social_selectors.dart';
import 'widgets/explore_discovery_cards.dart' show mantelierSelectionLine;

// Explore's feed in five rows (product owner, 2026-12-02: "the explore
// feels like a very long list of the same items", then "Yes, cut to
// five"). Up to ten rows showed the same kind of venue card, often the
// same venue more than once. Now:
//
//   What's on          the featured event (built elsewhere, unchanged)
//   For you            Worth the journey and Stay a little longer as one
//                      ranked row, restaurants and hotels together
//   From your friends  friends' recent visits, then their favourites
//   Popular with       visits and saves by other members, as one list
//     members
//   New at Mantelier   the newest in our Selection, then Fresh finds
//
// A venue appears in one row only. The most specific reason to show it
// wins: a friend's visit, then something new, then other members, then
// For you, which has the deepest pool and so fills last. A row with
// fewer than [exploreRowMinimum] cards is left out.
//
// Pure: the inputs are what each repository already loaded.

/// Fewest cards a row needs to be shown at all.
const exploreRowMinimum = 3;

/// Most cards per row.
const exploreRowMaximum = 10;

/// Most entries in Popular with members, a short numbered list.
const exploreMembersMaximum = 5;

/// Where a card came from, which decides what tapping it opens and what
/// it is recorded as.
enum ExploreFeedSource {
  forYou,
  friendVisit,
  friendFavourite,
  members,
  selection,
  freshFind,
}

/// One card in a row: a venue, or a Fresh find (which may be an event).
class ExploreFeedItem {
  final PassportVenue? venue;
  final FreshFindItem? fresh;
  final ExploreFeedSource source;

  /// The first quiet line: who or what put it here.
  final String? note;

  /// The second, italic line: why it is here for this member.
  final String? reason;

  /// A friend's own visit photo, on From your friends only.
  final String? photoUrl;

  /// The friend's visit, for From your friends: tapping opens it.
  final FriendVisitItem? visit;

  const ExploreFeedItem.venue(
    PassportVenue this.venue, {
    required this.source,
    this.note,
    this.reason,
    this.photoUrl,
    this.visit,
  }) : fresh = null;

  const ExploreFeedItem.fresh(FreshFindItem this.fresh)
    : venue = null,
      source = ExploreFeedSource.freshFind,
      note = null,
      reason = null,
      photoUrl = null,
      visit = null;

  /// The same key the wishlist and friends code use, so one venue is one
  /// key whichever row it came from.
  String get key => switch ((venue, fresh)) {
    (final PassportVenue v, _) => venueKey(v),
    (_, FreshFindRestaurant(:final restaurant)) => venueKey(
      RestaurantVenue(restaurant),
    ),
    (_, FreshFindHotel(:final hotel)) => venueKey(HotelVenue(hotel)),
    (_, FreshFindEvent(:final event)) => 'event:${event.id}',
    _ => '',
  };
}

class ExploreFeed {
  final List<ExploreFeedItem> forYou;
  final List<ExploreFeedItem> friends;
  final List<ExploreFeedItem> members;
  final List<ExploreFeedItem> fresh;

  /// Friends whose visits overlap most with yours: a quiet line under the
  /// friends row rather than a row of its own.
  final List<TasteMatch> tasteMatches;

  const ExploreFeed({
    this.forYou = const [],
    this.friends = const [],
    this.members = const [],
    this.fresh = const [],
    this.tasteMatches = const [],
  });

  static const empty = ExploreFeed();
}

/// "3 members have been · 2 saved it", or one of the two.
String membersLabel({required int been, required int saved}) => [
  if (been > 0) popularLabel(been),
  if (saved > 0) savedLabel(saved),
].join(' · ');

ExploreFeed composeExploreFeed({
  required PersonalRail<Restaurant> restaurants,
  required PersonalRail<Hotel> hotels,
  required ExploreFriendsFeed friends,
  required List<PopularVenue> popular,
  required List<PopularVenue> saved,
  required PersonalRail<Restaurant> latest,
  required List<FreshFindItem> freshFinds,
}) {
  final taken = <String>{};

  List<ExploreFeedItem> take(Iterable<ExploreFeedItem> candidates, int max) {
    final row = <ExploreFeedItem>[];
    for (final item in candidates) {
      if (row.length == max) break;
      if (taken.add(item.key)) row.add(item);
    }
    return row;
  }

  // 1. Friends: the most specific reason there is.
  final friendsRow = take([
    for (final v in friends.recent)
      ExploreFeedItem.venue(
        v.venue,
        source: ExploreFeedSource.friendVisit,
        note: friendVisitLabel(v),
        photoUrl: v.photoUrl,
        visit: v,
      ),
    for (final f in friends.favourites)
      ExploreFeedItem.venue(
        f.venue,
        source: ExploreFeedSource.friendFavourite,
        note: f.note != null && f.noteBy != null
            ? friendNoteLabel(f.note!, f.noteBy!)
            : friendsLovedLabel(f.friends),
      ),
  ], exploreRowMaximum);

  // 2. New at Mantelier: the newest in our Selection, then Fresh finds.
  final freshRow = take([
    for (final r in latest.venues)
      ExploreFeedItem.venue(
        RestaurantVenue(r),
        source: ExploreFeedSource.selection,
        note: r.hasMichelinStar
            ? null
            : mantelierSelectionLine(r.selectionCategoryNames),
      ),
    for (final f in freshFinds) ExploreFeedItem.fresh(f),
  ], exploreRowMaximum);

  // 3. Popular with members: visits and saves together, most first.
  final counts = <String, (PassportVenue, int, int)>{};
  for (final p in popular) {
    final k = venueKey(p.venue);
    final c = counts[k];
    counts[k] = (p.venue, (c?.$2 ?? 0) + p.memberCount, c?.$3 ?? 0);
  }
  for (final p in saved) {
    final k = venueKey(p.venue);
    final c = counts[k];
    counts[k] = (p.venue, c?.$2 ?? 0, (c?.$3 ?? 0) + p.memberCount);
  }
  final ranked = counts.values.toList()
    ..sort((a, b) {
      final byTotal = (b.$2 + b.$3).compareTo(a.$2 + a.$3);
      return byTotal != 0 ? byTotal : a.$1.name.compareTo(b.$1.name);
    });
  final membersRow = take([
    for (final (venue, been, savedBy) in ranked)
      ExploreFeedItem.venue(
        venue,
        source: ExploreFeedSource.members,
        note: membersLabel(been: been, saved: savedBy),
      ),
  ], exploreMembersMaximum);

  // 4. For you: the member's own picks first, then the editorial order,
  // two restaurants to each hotel. No reason line under a card: the row's
  // name already says there is a link, and the same line again and again
  // made Explore busy (product owner, 2026-12-02: "For you betekent
  // eigenlijk al dat er een link is", "het algoritme zijn werk laten doen.
  // Dat maakt het wat rustiger"). The reasons still decide which picks
  // are personal and go first.
  ExploreFeedItem restaurant(Restaurant r) => ExploreFeedItem.venue(
    RestaurantVenue(r),
    source: ExploreFeedSource.forYou,
  );
  ExploreFeedItem hotel(Hotel h) =>
      ExploreFeedItem.venue(HotelVenue(h), source: ExploreFeedSource.forYou);
  final personal = [
    for (final r in restaurants.venues)
      if (restaurants.reasons.containsKey(r.id)) restaurant(r),
    for (final h in hotels.venues)
      if (hotels.reasons.containsKey(h.id)) hotel(h),
  ];
  final restRestaurants = [
    for (final r in restaurants.venues)
      if (!restaurants.reasons.containsKey(r.id)) restaurant(r),
  ];
  final restHotels = [
    for (final h in hotels.venues)
      if (!hotels.reasons.containsKey(h.id)) hotel(h),
  ];
  final editorial = <ExploreFeedItem>[];
  var ri = 0, hi = 0;
  while (ri < restRestaurants.length || hi < restHotels.length) {
    for (var n = 0; n < 2 && ri < restRestaurants.length; n++) {
      editorial.add(restRestaurants[ri++]);
    }
    if (hi < restHotels.length) editorial.add(restHotels[hi++]);
  }
  final forYouRow = take([...personal, ...editorial], exploreRowMaximum);

  List<ExploreFeedItem> shown(List<ExploreFeedItem> row) =>
      row.length >= exploreRowMinimum ? row : const [];

  return ExploreFeed(
    forYou: shown(forYouRow),
    friends: shown(friendsRow),
    members: shown(membersRow),
    fresh: shown(freshRow),
    tasteMatches: friends.tasteMatches,
  );
}
