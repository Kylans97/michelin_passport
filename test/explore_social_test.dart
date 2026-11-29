// Explore's social sections (testers' feedback and product owner
// decisions, 2026-11-29): the pure selectors in social_selectors.dart and
// the three sections in explore_social_sections.dart. Pumped directly
// with model fixtures, no Supabase, like explore_discovery_widgets_test.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/explore/social_selectors.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_cards.dart';
import 'package:michelin_passport/features/explore/widgets/explore_social_sections.dart';
import 'package:michelin_passport/models/friendship.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/passport_venue.dart';
import 'package:michelin_passport/models/restaurant.dart';
import 'package:michelin_passport/models/venue_entry.dart';
import 'package:michelin_passport/models/visit.dart';

Restaurant _restaurant(String id, {String? name}) => Restaurant(
  id: id,
  restaurantCode: id,
  name: name ?? 'Restaurant $id',
  michelinStars: null,
  inclusionReason: 'michelin_star',
  cityName: 'Paris',
  countryCode: 'FR',
  countryName: 'France',
  flagEmoji: '🇫🇷',
  address: '1 Rue de Test',
);

Hotel _hotel(String id) => Hotel(
  id: id,
  hotelCode: id,
  michelinKeys: null,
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

var _visitSeq = 0;
Visit _visit(
  String userId,
  PassportVenue venue,
  DateTime on, {
  double? rating,
}) => Visit(
  id: 'v${_visitSeq++}',
  userId: userId,
  entityType: venue is HotelVenue ? 'hotel' : 'restaurant',
  entityId: switch (venue) {
    RestaurantVenue(:final restaurant) => restaurant.id,
    HotelVenue(:final hotel) => hotel.id,
  },
  visitedOn: on,
  rating: rating,
  visibility: VisitVisibility.friends,
);

VenueEntry _entry(PassportVenue venue, List<Visit> visits) =>
    VenueEntry(venue: venue, visits: visits);

final _today = DateTime(2026, 11, 29);

Widget _wrap(Widget child, {double textScale = 1}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 844),
      textScaler: TextScaler.linear(textScale),
    ),
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  final r1 = RestaurantVenue(_restaurant('r1', name: 'Boury'));
  final r2 = RestaurantVenue(_restaurant('r2', name: 'Hof van Cleve'));
  final r3 = RestaurantVenue(_restaurant('r3', name: 'Zilte'));
  final h1 = HotelVenue(_hotel('h1'));
  final anna = _friend('Anna');
  final bas = _friend('Bas');
  final cas = _friend('Cas');

  group('selectFromYourFriends', () {
    test('newest first, at most two per friend, one card per venue', () {
      final items = selectFromYourFriends(
        friends: [anna, bas],
        visitsByFriend: {
          'Anna': [
            _entry(r1, [
              _visit('Anna', r1, DateTime(2026, 11, 20)),
              _visit('Anna', r1, DateTime(2026, 3, 1)),
            ]),
            _entry(r2, [_visit('Anna', r2, DateTime(2026, 11, 10))]),
            _entry(r3, [_visit('Anna', r3, DateTime(2026, 11, 25))]),
          ],
          'Bas': [
            _entry(h1, [_visit('Bas', h1, DateTime(2026, 11, 15))]),
          ],
        },
        today: _today,
      );
      expect(
        [for (final i in items) '${i.friend.label}:${i.venue.name}'],
        ['Anna:Zilte', 'Anna:Boury', 'Bas:Hotel h1'],
      );
      expect(items[1].visit.visitedOn, DateTime(2026, 11, 20));
    });

    test('leaves out visits older than a year and dated after today', () {
      final items = selectFromYourFriends(
        friends: [anna],
        visitsByFriend: {
          'Anna': [
            _entry(r1, [_visit('Anna', r1, DateTime(2025, 11, 1))]),
            _entry(r2, [_visit('Anna', r2, DateTime(2026, 12, 5))]),
            _entry(r3, [_visit('Anna', r3, DateTime(2026, 1, 5))]),
          ],
        },
        today: _today,
      );
      expect([for (final i in items) i.venue.name], ['Zilte']);
    });

    test('ignores visits of anyone who is not a friend', () {
      final items = selectFromYourFriends(
        friends: [anna],
        visitsByFriend: {
          'Stranger': [
            _entry(r1, [_visit('Stranger', r1, DateTime(2026, 11, 1))]),
          ],
        },
        today: _today,
      );
      expect(items, isEmpty);
    });
  });

  group('selectFriendsFavourites', () {
    test('only high scores, best first, not where the viewer has been', () {
      final favourites = selectFriendsFavourites(
        friends: [anna, bas, cas],
        visitsByFriend: {
          'Anna': [
            _entry(r1, [_visit('Anna', r1, DateTime(2026, 5, 1), rating: 9)]),
            _entry(r2, [_visit('Anna', r2, DateTime(2026, 5, 1), rating: 9.5)]),
            _entry(r3, [_visit('Anna', r3, DateTime(2026, 5, 1), rating: 7)]),
          ],
          'Bas': [
            _entry(r1, [_visit('Bas', r1, DateTime(2026, 6, 1), rating: 8.5)]),
            _entry(h1, [_visit('Bas', h1, DateTime(2026, 6, 1), rating: 10)]),
          ],
          'Cas': [
            _entry(r3, [_visit('Cas', r3, DateTime(2026, 6, 1))]),
          ],
        },
        viewerVisitedKeys: {'h:h1'},
      );
      expect(
        [for (final f in favourites) f.venue.name],
        ['Hof van Cleve', 'Boury'],
      );
      expect([for (final f in favourites[1].friends) f.label], ['Anna', 'Bas']);
    });
  });

  group('selectFriendsWithYourTaste', () {
    final r4 = RestaurantVenue(_restaurant('r4'));
    test('friends with at least three places in common, most first', () {
      final matches = selectFriendsWithYourTaste(
        friends: [anna, bas, cas],
        visitsByFriend: {
          'Anna': [
            for (final v in [r1, r2, r3])
              _entry(v, [_visit('Anna', v, DateTime(2026, 5, 1))]),
          ],
          'Bas': [
            for (final v in [r1, r2, r3, h1])
              _entry(v, [_visit('Bas', v, DateTime(2026, 5, 1))]),
          ],
          // Two in common, plus one the viewer hasn't been to.
          'Cas': [
            for (final v in [r1, r2, r4])
              _entry(v, [_visit('Cas', v, DateTime(2026, 5, 1))]),
          ],
        },
        viewerVisitedKeys: {'r:r1', 'r:r2', 'r:r3', 'h:h1'},
      );
      expect(
        [for (final m in matches) '${m.friend.label}:${m.sharedPlaces}'],
        ['Bas:4', 'Anna:3'],
      );
    });

    test('never anyone who is not a friend, nothing without visits', () {
      final strangerVisits = {
        'Stranger': [
          for (final v in [r1, r2, r3])
            _entry(v, [_visit('Stranger', v, DateTime(2026, 5, 1))]),
        ],
      };
      expect(
        selectFriendsWithYourTaste(
          friends: [anna],
          visitsByFriend: strangerVisits,
          viewerVisitedKeys: {'r:r1', 'r:r2', 'r:r3'},
        ),
        isEmpty,
      );
      expect(
        selectFriendsWithYourTaste(
          friends: [anna],
          visitsByFriend: {'Anna': strangerVisits['Stranger']!},
          viewerVisitedKeys: const {},
        ),
        isEmpty,
      );
    });
  });

  test('labels name friends, never a score, and members never by name', () {
    expect(friendsLovedLabel([anna]), 'Loved by Anna');
    expect(friendsLovedLabel([anna, bas]), 'Loved by Anna & Bas');
    expect(friendsLovedLabel([anna, bas, cas]), 'Loved by Anna & 2 friends');
    expect(popularLabel(4), '4 members have been');
    expect(
      friendVisitLabel(
        FriendVisitItem(
          friend: anna,
          venue: r1,
          visit: _visit('Anna', r1, DateTime(2026, 11, 3)),
        ),
      ),
      'Anna · Nov 2026',
    );
  });

  group('sections', () {
    testWidgets('each renders nothing when empty', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              FromYourFriendsSection(items: const [], onTapVisit: (_) {}),
              FriendsFavouritesSection(
                favourites: const [],
                onTapVenue: (_) {},
              ),
              PopularWithMembersSection(venues: const [], onTapVenue: (_) {}),
            ],
          ),
        ),
      );
      expect(find.text('FROM YOUR FRIENDS'), findsNothing);
      expect(find.text("YOUR FRIENDS' FAVOURITES"), findsNothing);
      expect(find.text('POPULAR WITH MEMBERS'), findsNothing);
      expect(find.byType(ExploreSocialVenueCard), findsNothing);
    });

    testWidgets('From your friends names the friend and opens the visit', (
      tester,
    ) async {
      final item = FriendVisitItem(
        friend: anna,
        venue: r1,
        visit: _visit('Anna', r1, DateTime(2026, 11, 3)),
      );
      FriendVisitItem? tapped;
      await tester.pumpWidget(
        _wrap(
          FromYourFriendsSection(items: [item], onTapVisit: (i) => tapped = i),
        ),
      );
      expect(find.text('FROM YOUR FRIENDS'), findsOneWidget);
      expect(find.text('Boury'), findsOneWidget);
      expect(find.text('Anna · Nov 2026'), findsOneWidget);
      await tester.tap(find.text('Boury'));
      expect(tapped, same(item));
    });

    testWidgets('Favourites shows who loved it, never a score', (tester) async {
      PassportVenue? tapped;
      await tester.pumpWidget(
        _wrap(
          FriendsFavouritesSection(
            favourites: [
              FriendFavourite(venue: h1, friends: [anna, bas], topScore: 9.5),
            ],
            onTapVenue: (v) => tapped = v,
          ),
        ),
      );
      expect(find.text("YOUR FRIENDS' FAVOURITES"), findsOneWidget);
      expect(find.text('Loved by Anna & Bas'), findsOneWidget);
      expect(find.textContaining('9.5'), findsNothing);
      await tester.tap(find.text('Hotel h1'));
      expect(tapped, same(h1));
    });

    testWidgets('Popular shows a total and no member at all', (tester) async {
      PassportVenue? tapped;
      await tester.pumpWidget(
        _wrap(
          PopularWithMembersSection(
            venues: [PopularVenue(venue: r2, memberCount: 5)],
            onTapVenue: (v) => tapped = v,
          ),
        ),
      );
      expect(find.text('POPULAR WITH MEMBERS'), findsOneWidget);
      expect(find.text('5 members have been'), findsOneWidget);
      await tester.tap(find.text('Hof van Cleve'));
      expect(tapped, same(r2));
    });

    testWidgets('Friends with your taste names friends, opens the profile', (
      tester,
    ) async {
      Friendship? tapped;
      await tester.pumpWidget(
        _wrap(
          FriendsWithYourTasteSection(
            matches: [TasteMatch(friend: bas, sharedPlaces: 6)],
            onTapFriend: (f) => tapped = f,
          ),
        ),
      );
      expect(find.text('FRIENDS WITH YOUR TASTE'), findsOneWidget);
      expect(find.text('6 places in common'), findsOneWidget);
      await tester.tap(find.text('Bas'));
      expect(tapped, same(bas));
    });

    testWidgets('Friends with your taste renders nothing when empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          FriendsWithYourTasteSection(matches: const [], onTapFriend: (_) {}),
        ),
      );
      expect(find.text('FRIENDS WITH YOUR TASTE'), findsNothing);
    });

    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets('cards fit the rail at text scale $scale', (tester) async {
        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                FromYourFriendsSection(
                  items: [
                    FriendVisitItem(
                      friend: _friend('Annabelle van der Berg-Achternaam'),
                      venue: RestaurantVenue(
                        _restaurant(
                          'long',
                          name: 'A restaurant name long enough to wrap twice',
                        ),
                      ),
                      visit: _visit('x', r1, DateTime(2026, 11, 3)),
                    ),
                  ],
                  onTapVisit: (_) {},
                ),
                PopularWithMembersSection(
                  venues: [PopularVenue(venue: h1, memberCount: 12)],
                  onTapVenue: (_) {},
                ),
                FriendsWithYourTasteSection(
                  matches: [
                    TasteMatch(
                      friend: _friend('Annabelle van der Berg-Achternaam'),
                      sharedPlaces: 24,
                    ),
                  ],
                  onTapFriend: (_) {},
                ),
              ],
            ),
            textScale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
