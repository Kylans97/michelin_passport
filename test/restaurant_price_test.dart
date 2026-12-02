import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/venue_glance.dart';
import 'package:michelin_passport/models/opening_hours.dart';
import 'package:michelin_passport/models/restaurant_price.dart';

RestaurantPriceBand _band({
  int? band = 2,
  double amount = 105,
  String currency = 'EUR',
  String kind = 'dinner_menu',
}) => RestaurantPriceBand.fromJson({
  'band': band,
  'from_amount': amount,
  'currency': currency,
  'basis_kind': kind,
  'checked_on': '2026-12-02',
});

void main() {
  group('RestaurantPriceBand', () {
    test('reads the view row and words the figure as published', () {
      final p = _band();
      expect(p.headline, 'Menus from €105');
      expect(p.bandLabel, '€€');
      expect(p.sourceLine, 'As published by the restaurant, December 2026');
    });

    test('keeps cents only when there are any', () {
      expect(_band(amount: 99.5).fromLabel, '€99.50');
      expect(_band(amount: 125).fromLabel, '€125');
    });

    test('a lunch basis says lunch', () {
      expect(_band(kind: 'lunch_menu', amount: 59).headline, 'Lunch from €59');
    });

    test('never converts: another currency keeps its own code', () {
      final p = _band(band: null, amount: 120, currency: 'CHF');
      expect(p.fromLabel, 'CHF 120');
      expect(p.bandLabel, isNull);
    });
  });

  testWidgets('the glance shows the band first, then the figure', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VenueGlance(hours: OpeningHours.empty, price: _band()),
        ),
      ),
    );
    expect(find.text('€€ · Menus from €105'), findsOneWidget);
  });

  testWidgets('without a band only the figure shows', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VenueGlance(
            hours: OpeningHours.empty,
            price: _band(band: null, amount: 120, currency: 'CHF'),
          ),
        ),
      ),
    );
    expect(find.text('Menus from CHF 120'), findsOneWidget);
  });

  testWidgets('tapping the price opens every menu and what the signs mean, '
      'with this band marked', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VenueGlance(
            hours: OpeningHours.empty,
            price: _band(amount: 85),
            loadMenus: () async => const [
              RestaurantMenuPrice(
                kind: 'lunch_menu',
                menuName: 'Lunch 2 courses',
                amount: 55,
                currency: 'EUR',
              ),
              RestaurantMenuPrice(
                kind: 'dinner_menu',
                menuName: 'Dinner 5 courses',
                amount: 85,
                currency: 'EUR',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('€€ · Menus from €85'));
    await tester.pumpAndSettle();
    expect(find.text('MENUS'), findsOneWidget);
    expect(find.text('Dinner 5 courses'), findsOneWidget);
    expect(find.text('€85'), findsOneWidget);
    expect(find.text('Lunch 2 courses'), findsOneWidget);
    expect(find.text('WHAT THE SIGNS MEAN'), findsOneWidget);
    expect(find.text('€75 to €124'), findsOneWidget);
  });

  test('menus sort dinner first, then lunch and pairings, cheapest first', () {
    final list = [
      const RestaurantMenuPrice(kind: 'pairing', amount: 48, currency: 'EUR'),
      const RestaurantMenuPrice(
        kind: 'lunch_menu',
        amount: 75,
        currency: 'EUR',
      ),
      const RestaurantMenuPrice(
        kind: 'dinner_menu',
        amount: 95,
        currency: 'EUR',
      ),
      const RestaurantMenuPrice(
        kind: 'dinner_menu',
        amount: 85,
        currency: 'EUR',
      ),
    ]..sort(RestaurantMenuPrice.compare);
    expect([for (final m in list) m.amount], [85, 95, 75, 48]);
    expect(
      const RestaurantMenuPrice(
        kind: 'dinner_menu',
        amount: 85,
        currency: 'EUR',
        courses: 5,
      ).label,
      'Dinner, 5 courses',
    );
  });
}
