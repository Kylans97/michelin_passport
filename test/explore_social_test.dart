// Explore's social sections (testers' feedback and product owner
// decisions, 2026-11-29): the pure selectors in social_selectors.dart and
// the three sections in explore_social_sections.dart. Pumped directly
// with model fixtures, no Supabase, like explore_discovery_widgets_test.

import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/explore/social_selectors.dart';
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
  });
}
