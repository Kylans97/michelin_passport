// Explore made personal (personal_ranking.dart and the reason line on
// Worth the Journey, Mantelier's latest and Stay a Little Longer). The
// ranking itself is server side (20261101950000) and tested on a local
// replay; this covers the copy, the merge into the rails and the cards.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/explore/personal_ranking.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_sections.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/restaurant.dart';

Restaurant _restaurant(String id) => Restaurant(
  id: id,
  restaurantCode: id,
  name: 'Restaurant $id',
  michelinStars: 2,
  inclusionReason: 'michelin_star',
  cityName: 'Lisbon',
  countryCode: 'PT',
  countryName: 'Portugal',
  flagEmoji: '🇵🇹',
  address: '1 Rua de Teste',
);

Hotel _hotel(String id) => Hotel(
  id: id,
  hotelCode: id,
  name: 'Hotel $id',
  michelinKeys: 2,
  cityName: 'Lisbon',
  countryCode: 'PT',
  countryName: 'Portugal',
  flagEmoji: '🇵🇹',
  address: '1 Rua de Teste',
  hasMichelinRestaurant: false,
  restaurantCount: 0,
);

PersonalPick _pick(String reason, {String? ref, DateTime? date}) =>
    PersonalPick(
      venueId: 'x',
      reason: reason,
      reasonRef: ref,
      reasonDate: date,
    );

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
  group('personalReasonLabel', () {
    String? label(PersonalPick p) =>
        personalReasonLabel(p, countryName: 'Portugal');

    test('one quiet line per reason, no dashes', () {
      final labels = [
        label(_pick('trip_city', ref: 'Lisbon', date: DateTime(2027, 3, 4))),
        label(_pick('trip_country', ref: 'PT', date: DateTime(2027, 3, 4))),
        label(_pick('loved', ref: 'Boury')),
        label(_pick('cuisine', ref: 'Japanese')),
        label(_pick('interest', ref: 'Modern & creative')),
        label(_pick('favourite_cuisine', ref: 'Japanese')),
        label(_pick('home', ref: 'NL')),
        label(_pick('country', ref: 'PT')),
      ];
      expect(labels, [
        'For your trip to Lisbon in March',
        'For your trip to Portugal in March',
        'Like Boury, which you loved',
        'Japanese, as you often choose',
        'Modern & creative, from your interests',
        'Japanese, one of your cuisines',
        'Close to home',
        'In Portugal, where you often travel',
      ]);
      for (final l in labels) {
        expect(l, isNot(contains('-')));
        expect(l, isNot(contains('—')));
      }
    });

    test('nothing for no reason, an unknown one, or a missing name', () {
      expect(label(const PersonalPick(venueId: 'x')), isNull);
      expect(label(_pick('something_new', ref: 'x')), isNull);
      expect(label(_pick('loved')), isNull);
    });

    test('reads a server row', () {
      final pick = PersonalPick.fromRow({
        'restaurant_id': 'r1',
        'reason': 'trip_city',
        'reason_ref': 'Lisbon',
        'reason_date': '2027-03-04',
      }, 'restaurant_id');
      expect(pick.venueId, 'r1');
      expect(pick.reasonDate, DateTime(2027, 3, 4));
    });
  });

  group('personalFirst', () {
    String id(String s) => s;

    test('no personal picks leaves the editorial rail as it was', () {
      final editorial = ['a', 'b'];
      expect(
        personalFirst<String>(
          personal: const [],
          editorial: editorial,
          idOf: id,
        ),
        same(editorial),
      );
    });

    test('personal first, each venue once, capped', () {
      expect(
        personalFirst(
          personal: ['c', 'a'],
          editorial: ['a', 'b', 'd'],
          idOf: id,
          limit: 4,
        ),
        ['c', 'a', 'b', 'd'],
      );
      expect(
        personalFirst(
          personal: ['c', 'a'],
          editorial: ['a', 'b', 'd'],
          idOf: id,
          limit: 3,
        ),
        ['c', 'a', 'b'],
      );
    });
  });

  test('orderByPicks follows the server, the rest keep their order', () {
    final picks = [
      const PersonalPick(venueId: 'd'),
      const PersonalPick(venueId: 'b'),
    ];
    expect(orderByPicks(['a', 'b', 'c', 'd'], picks, (s) => s), [
      'd',
      'b',
      'a',
      'c',
    ]);
    expect(orderByPicks(['a', 'b'], const [], (s) => s), ['a', 'b']);
  });

  group('rails with reasons', () {
    testWidgets('a reason shows under its own card only', (tester) async {
      await tester.pumpWidget(
        _wrap(
          WorthTheJourneySection(
            restaurants: [_restaurant('r1'), _restaurant('r2')],
            reasons: const {'r1': 'For your trip to Lisbon in March'},
            onTapRestaurant: (_) {},
          ),
        ),
      );
      expect(find.text('For your trip to Lisbon in March'), findsOneWidget);
      expect(find.textContaining('For your trip'), findsOneWidget);
    });

    testWidgets('no reasons, no reason line', (tester) async {
      await tester.pumpWidget(
        _wrap(
          StayALittleLongerSection(hotels: [_hotel('h1')], onTapHotel: (_) {}),
        ),
      );
      expect(find.text('Hotel h1'), findsOneWidget);
      expect(find.textContaining('For your trip'), findsNothing);
      expect(find.textContaining('Close to home'), findsNothing);
    });

    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets('cards with a reason fit at text scale $scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                WorthTheJourneySection(
                  restaurants: [_restaurant('r1')],
                  reasons: const {
                    'r1': 'Modern & creative, as you often choose',
                  },
                  onTapRestaurant: (_) {},
                ),
                MantelierLatestSection(
                  restaurants: [_restaurant('r2')],
                  reasons: const {'r2': 'Like Boury, which you loved'},
                  onTapRestaurant: (_) {},
                ),
                StayALittleLongerSection(
                  hotels: [_hotel('h1')],
                  reasons: const {'h1': 'For your trip to Lisbon in March'},
                  onTapHotel: (_) {},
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
