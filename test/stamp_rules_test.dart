// Which visits are stamps (20261101930000, then 20261102490000: every
// visit, unless the member chose "Restaurants only"), every year in the
// booklet, and the Visited list.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/passport/models/passport_stamp_item.dart';
import 'package:michelin_passport/features/passport/passport_booklet_data.dart';
import 'package:michelin_passport/features/passport/visited_places_screen.dart';
import 'package:michelin_passport/models/passport_venue.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/restaurant.dart';
import 'package:michelin_passport/models/venue_entry.dart';
import 'package:michelin_passport/models/visit.dart';

Restaurant restaurant(
  String id,
  String name, {
  int? stars,
  String city = 'Amsterdam',
}) => Restaurant(
  id: id,
  restaurantCode: id,
  name: name,
  michelinStars: stars,
  inclusionReason: stars == null ? 'editorial_selection' : 'michelin_star',
  cityName: city,
  countryCode: 'NL',
  countryName: 'Netherlands',
  flagEmoji: '🇳🇱',
  address: '1 Prinsengracht',
);

Visit visit(String id, String restaurantId, DateTime on, {bool stamp = true}) =>
    Visit(
      id: id,
      userId: 'u1',
      entityType: 'restaurant',
      entityId: restaurantId,
      visitedOn: on,
      earnsStamp: stamp,
    );

const _hotel = Hotel(
  id: 'h1',
  hotelCode: 'h1',
  name: 'Test Hotel',
  michelinKeys: 1,
  cityName: 'Amsterdam',
  cityId: 'c-ams',
  countryCode: 'NL',
  countryName: 'Netherlands',
  flagEmoji: '🇳🇱',
  address: '1 Test Street',
  hasMichelinRestaurant: false,
  restaurantCount: 0,
);

Visit stay(String id, DateTime on, {bool stamp = true}) => Visit(
  id: id,
  userId: 'u1',
  entityType: 'hotel',
  entityId: 'h1',
  visitedOn: on,
  earnsStamp: stamp,
);

void main() {
  test('"Restaurants only" keeps restaurant stamps and drops the rest', () {
    final entries = [
      VenueEntry(
        venue: RestaurantVenue(restaurant('r2', 'Onglet')),
        visits: [visit('sel', 'r2', DateTime(2025, 5, 1))],
      ),
      VenueEntry(
        venue: HotelVenue(_hotel),
        visits: [stay('s1', DateTime(2025, 6, 1))],
      ),
    ];
    final all = buildPassportVolumes(entries: entries, eventEntries: const []);
    expect(all.single.items.map((i) => i.id), ['sel', 's1']);

    final only = buildPassportVolumes(
      entries: entries,
      eventEntries: const [],
      restaurantsOnly: true,
    );
    expect(only.single.items.map((i) => i.id), ['sel']);
  });

  test("a friend's stay the server says earns no stamp is left out", () {
    final entries = [
      VenueEntry(
        venue: HotelVenue(_hotel),
        visits: [stay('s1', DateTime(2025, 6, 1), stamp: false)],
      ),
    ];
    expect(
      buildPassportVolumes(entries: entries, eventEntries: const []),
      isEmpty,
    );
  });


  test('a missing earns_stamp keeps the stamp', () {
    final v = Visit.fromJson({
      'id': 'v',
      'user_id': 'u',
      'entity_type': 'restaurant',
      'entity_id': 'r',
      'visited_on': '2024-01-01',
    });
    expect(v.earnsStamp, isTrue);
    expect(
      Visit.fromJson({
        'id': 'v',
        'user_id': 'u',
        'entity_type': 'restaurant',
        'entity_id': 'r',
        'visited_on': '2024-01-01',
        'earns_stamp': false,
      }).earnsStamp,
      isFalse,
    );
  });

  test('the booklet holds only stamps, from every year', () {
    final entries = [
      VenueEntry(
        venue: RestaurantVenue(restaurant('r1', 'Flore', stars: 2)),
        visits: [visit('old', 'r1', DateTime(2012, 5, 1))],
      ),
      VenueEntry(
        venue: RestaurantVenue(restaurant('r2', 'Onglet')),
        visits: [visit('sel', 'r2', DateTime(2025, 5, 1), stamp: false)],
      ),
    ];
    final volumes = buildPassportVolumes(
      entries: entries,
      eventEntries: const [],
    );
    expect(volumes, hasLength(1));
    final ids = volumes.single.items.map((i) => i.id).toList();
    expect(ids, ['old']); // 2012 kept, the Selection visit isn't a stamp
    expect(volumes.single.collectionFirstYear, 2012);
    expect(volumes.single.items.whereType<RestaurantStampItem>(), hasLength(1));
  });

  test('a passport with no stamps at all has no volume', () {
    final entries = [
      VenueEntry(
        venue: RestaurantVenue(restaurant('r2', 'Onglet')),
        visits: [visit('sel', 'r2', DateTime(2025, 5, 1), stamp: false)],
      ),
    ];
    expect(
      buildPassportVolumes(entries: entries, eventEntries: const []),
      isEmpty,
    );
  });

  final entries = [
    VenueEntry(
      venue: RestaurantVenue(restaurant('r1', 'Flore', stars: 2)),
      visits: [
        visit('a', 'r1', DateTime(2024, 3, 1)),
        visit('b', 'r1', DateTime(2019, 3, 1)),
      ],
    ),
    VenueEntry(
      venue: RestaurantVenue(restaurant('r2', 'Onglet', city: 'Maastricht')),
      visits: [visit('c', 'r2', DateTime(2025, 6, 1), stamp: false)],
    ),
  ];

  test('a place line says city, visits and when last', () {
    expect(
      visitedPlaceSummary(entries[0]),
      'Amsterdam · 2 visits · last Mar 2024',
    );
    expect(sortVisitedPlaces(entries).map((e) => e.venue.name), [
      'Onglet',
      'Flore',
    ]);
  });

  testWidgets('Visited lists every place, stamp or not, and searches', (
    tester,
  ) async {
    PassportVenue? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: VisitedPlacesScreen(
          entries: entries,
          onOpenVenue: (v) => opened = v,
        ),
      ),
    );
    expect(find.text('Every place you have been. 2 places.'), findsOneWidget);
    expect(find.text('Onglet'), findsOneWidget);
    expect(find.text('2 STAMPS'), findsOneWidget); // Flore
    expect(find.text('Flore'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'maas');
    await tester.pump();
    expect(find.text('Onglet'), findsOneWidget);
    expect(find.text('Flore'), findsNothing);

    await tester.tap(find.text('Onglet'));
    expect(opened?.name, 'Onglet');
  });
}
