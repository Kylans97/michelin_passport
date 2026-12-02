// Explore made personal (personal_ranking.dart and the reason line on
// Worth the Journey, Mantelier's latest and Stay a Little Longer). The
// ranking itself is server side (20261101950000) and tested on a local
// replay; this covers the copy, the merge into the rails and the cards.

import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/explore/personal_ranking.dart';

PersonalPick _pick(String reason, {String? ref, DateTime? date}) =>
    PersonalPick(
      venueId: 'x',
      reason: reason,
      reasonRef: ref,
      reasonDate: date,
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
        'You loved Boury',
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

  test('a rail chosen for another reason keeps only trip reasons', () {
    // New at Mantelier: a place is there because it is new, so "You loved
    // Tacite" under it would misstate why (product owner, 2026-12-02).
    for (final r in ['trip_tip', 'trip_city', 'trip_country']) {
      expect(isTripReason(r), isTrue, reason: r);
    }
    for (final r in [
      'loved',
      'cuisine',
      'favourite_cuisine',
      'interest',
      'home',
      'country',
      null,
    ]) {
      expect(isTripReason(r), isFalse, reason: '$r');
    }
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

  group('rails with reasons', () {});
}
