import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/price_filter_control.dart';
import 'package:michelin_passport/core/widgets/venue_price_section.dart';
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

  testWidgets('the price section shows the figure and the band', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: VenuePriceSection(price: _band()))),
    );
    expect(find.text('PRICE'), findsOneWidget);
    expect(find.text('Menus from €105 · €€'), findsOneWidget);
  });

  testWidgets('without a band only the figure shows', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VenuePriceSection(
            price: _band(band: null, amount: 120, currency: 'CHF'),
          ),
        ),
      ),
    );
    expect(find.text('Menus from CHF 120'), findsOneWidget);
  });

  test('the filter trigger summarises its choice', () {
    expect(PriceFilterControl.labelFor({}), 'Any price');
    expect(PriceFilterControl.labelFor({2}), '€€');
    expect(PriceFilterControl.labelFor({3, 1}), '€ +1');
  });

  testWidgets('the sheet returns the ticked categories', (tester) async {
    Set<int>? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => PriceFilterControl(
              selected: const {},
              onChanged: (v) => picked = v,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Any price'));
    await tester.pumpAndSettle();
    expect(find.text('€125 to €199'), findsOneWidget);
    await tester.tap(find.text('€€€'));
    await tester.pump();
    await tester.tap(find.text('Show restaurants'));
    await tester.pumpAndSettle();
    expect(picked, {3});
  });
}
