// Explore's five-row feed (product owner, 2026-12-02: "Yes, cut to
// five"): composeExploreFeed in explore_feed.dart and the rows in
// explore_feed_sections.dart. Pumped with model fixtures, no Supabase.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/data/repositories/explore_for_you_repository.dart';
import 'package:michelin_passport/data/repositories/explore_social_repository.dart';
import 'package:michelin_passport/features/explore/discovery_selectors.dart';
import 'package:michelin_passport/features/explore/explore_feed.dart';
import 'package:michelin_passport/features/explore/social_selectors.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_cards.dart';
import 'package:michelin_passport/features/explore/widgets/explore_feed_sections.dart';
import 'package:michelin_passport/models/friendship.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/passport_venue.dart';
import 'package:michelin_passport/models/restaurant.dart';
import 'package:michelin_passport/models/visit.dart';

Restaurant _r(String id, {int? stars}) => Restaurant(
  id: id,
  restaurantCode: id,
  name: 'Restaurant $id',
  michelinStars: stars,
  inclusionReason: 'michelin_star',
  cityName: 'Paris',
  countryCode: 'FR',
  countryName: 'France',
  flagEmoji: '🇫🇷',
  address: '1 Rue de Test',
);

Hotel _h(String id) => Hotel(
  id: id,
  hotelCode: id,
  michelinKeys: 2,
  name: 'Hotel $id',
  cityName: 'Paris',
  countryCode: 'FR',
  countryName: 'France',
  flagEmoji: '🇫🇷',
  address: '1 Rue de Test',
  hasMichelinRestaurant: false,
  restaurantCount: 0,
);

Friendship _friend(String name) =>
    Friendship(friendshipId: 'fs-$name', friendId: name, displayName: name);

FriendVisitItem _visit(Friendship f, Restaurant r) => FriendVisitItem(
  friend: f,
  venue: RestaurantVenue(r),
  visit: Visit(
    id: 'v-${f.friendId}-${r.id}',
    userId: f.friendId,
    entityType: 'restaurant',
    entityId: r.id,
    visitedOn: DateTime(2026, 7, 2),
    visibility: VisitVisibility.friends,
  ),
);

PersonalRail<T> _rail<T>(List<T> venues, [Map<String, String>? reasons]) =>
    PersonalRail<T>(venues, reasons ?? const {});

ExploreFeed _compose({
  List<Restaurant> restaurants = const [],
  Map<String, String> restaurantReasons = const {},
  List<Hotel> hotels = const [],
  ExploreFriendsFeed friends = ExploreFriendsFeed.empty,
  List<PopularVenue> popular = const [],
  List<PopularVenue> saved = const [],
  List<Restaurant> latest = const [],
  List<FreshFindItem> fresh = const [],
}) => composeExploreFeed(
  restaurants: _rail(restaurants, restaurantReasons),
  hotels: _rail(hotels),
  friends: friends,
  popular: popular,
  saved: saved,
  latest: _rail(latest),
  freshFinds: fresh,
);

List<String> _ids(List<ExploreFeedItem> row) => [
  for (final i in row)
    switch (i.venue) {
      RestaurantVenue(:final restaurant) => restaurant.id,
      HotelVenue(:final hotel) => hotel.id,
      null => 'fresh',
    },
];

Widget _wrap(Widget child, {double scale = 1}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 844),
      textScaler: TextScaler.linear(scale),
    ),
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  final rs = [
    for (var i = 1; i <= 12; i++) _r('r$i', stars: i.isOdd ? 1 : null),
  ];
  final hs = [for (var i = 1; i <= 6; i++) _h('h$i')];
  final anna = _friend('Anna');

  group('composeExploreFeed', () {
    test('For you: own picks first, then two restaurants to each hotel', () {
      final feed = _compose(
        restaurants: rs.take(6).toList(),
        restaurantReasons: {'r5': 'You loved Tacite'},
        hotels: hs.take(3).toList(),
      );
      expect(_ids(feed.forYou), [
        'r5',
        'r1',
        'r2',
        'h1',
        'r3',
        'r4',
        'h2',
        'r6',
        'h3',
      ]);
      // The pick goes first, but without a reason line (2026-12-02).
      expect(feed.forYou.first.reason, isNull);
    });

    test('a venue shows in one row only: friends win over For you', () {
      final feed = _compose(
        restaurants: rs.take(6).toList(),
        friends: ExploreFriendsFeed(
          recent: [
            _visit(anna, rs[0]),
            _visit(anna, rs[1]),
            _visit(anna, rs[2]),
          ],
          favourites: const [],
        ),
      );
      expect(_ids(feed.friends), ['r1', 'r2', 'r3']);
      expect(_ids(feed.forYou), ['r4', 'r5', 'r6']);
      expect(feed.friends.first.note, 'Anna · Jul 2026');
      expect(feed.friends.first.source, ExploreFeedSource.friendVisit);
    });

    test('a row with fewer than three cards is left out', () {
      final feed = _compose(
        restaurants: rs.take(2).toList(),
        friends: ExploreFriendsFeed(
          recent: [_visit(anna, rs[5])],
          favourites: const [],
        ),
      );
      expect(feed.forYou, isEmpty);
      expect(feed.friends, isEmpty);
    });

    test('members: visits and saves merged per venue, most first, five '
        'at most', () {
      final feed = _compose(
        popular: [
          for (final r in rs.take(6))
            PopularVenue(venue: RestaurantVenue(r), memberCount: 3),
        ],
        saved: [PopularVenue(venue: RestaurantVenue(rs[5]), memberCount: 4)],
      );
      expect(feed.members.length, exploreMembersMaximum);
      expect(_ids(feed.members).first, 'r6');
      expect(
        feed.members.first.note,
        '3 members have been · 4 members saved it',
      );
    });

    test('New at Mantelier: the Selection first, labelled when unstarred', () {
      final feed = _compose(
        latest: [rs[1], rs[3]],
        fresh: [FreshFindHotel(hs[0])],
      );
      expect(_ids(feed.fresh), ['r2', 'r4', 'fresh']);
      expect(feed.fresh.first.note, mantelierSelectionLabel);
    });
  });

  group('rows', () {
    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets('every row lays out at ${scale}x text', (tester) async {
        final feed = _compose(
          restaurants: rs,
          hotels: hs,
          popular: [
            for (final r in rs.take(3))
              PopularVenue(venue: RestaurantVenue(r), memberCount: 3),
          ],
          latest: rs.take(3).toList(),
        );
        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                ExploreCardRow(
                  title: 'For you',
                  subtitle: 'Worth the journey.',
                  items: feed.forYou,
                  onTap: (_) {},
                ),
                ExploreMembersList(items: feed.members, onTap: (_) {}),
                ExploreCardRow(
                  title: 'New at Mantelier',
                  subtitle: 'Just added.',
                  items: feed.fresh,
                  compact: true,
                  onTap: (_) {},
                  onMissingVenue: () {},
                ),
              ],
            ),
            scale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('members are a numbered list and taps reach the item', (
      tester,
    ) async {
      ExploreFeedItem? tapped;
      final feed = _compose(
        popular: [
          for (final r in rs.take(3))
            PopularVenue(venue: RestaurantVenue(r), memberCount: 3),
        ],
      );
      await tester.pumpWidget(
        _wrap(
          ExploreMembersList(items: feed.members, onTap: (x) => tapped = x),
        ),
      );
      expect(find.text('Popular with members'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.text('Restaurant r2'));
      expect(_ids([tapped!]), ['r2']);
    });

    testWidgets('the Selection label is never gold', (tester) async {
      final feed = _compose(latest: [rs[1], rs[3], rs[5]]);
      await tester.pumpWidget(
        _wrap(
          ExploreCardRow(
            title: 'New at Mantelier',
            subtitle: 'Just added.',
            items: feed.fresh,
            onTap: (_) {},
          ),
        ),
      );
      final labels = tester.widgetList<Text>(
        find.text(mantelierSelectionLabel),
      );
      expect(labels, isNotEmpty);
      for (final label in labels) {
        expect(label.style?.color, isNot(AppColors.gold));
      }
    });

    testWidgets('friends with your taste is one line, each name a link', (
      tester,
    ) async {
      Friendship? opened;
      await tester.pumpWidget(
        _wrap(
          TasteMatchesLine(
            matches: [
              TasteMatch(friend: anna, sharedPlaces: 5),
              TasteMatch(friend: _friend('Bas'), sharedPlaces: 3),
            ],
            onTapFriend: (f) => opened = f,
          ),
        ),
      );
      expect(find.text('Your taste matches '), findsOneWidget);
      expect(find.text(' and '), findsOneWidget);
      await tester.tap(find.text('Bas'));
      expect(opened?.friendId, 'Bas');
    });

    testWidgets('an empty row renders nothing', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ExploreCardRow(
            title: 'For you',
            subtitle: 'x',
            items: const [],
            onTap: (_) {},
          ),
        ),
      );
      expect(find.text('For you'), findsNothing);
    });
  });
}
