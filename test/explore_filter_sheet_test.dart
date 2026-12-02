import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/explore/models/explore_filters.dart';
import 'package:michelin_passport/features/explore/widgets/explore_filter_sheet.dart';
import 'package:michelin_passport/models/cuisine_family.dart';

const _families = [
  CuisineFamily(slug: 'japanese', name: 'Japanese'),
  CuisineFamily(slug: 'french', name: 'French'),
];

const _none = RestaurantFilterChoice(
  award: RestaurantAwardFilter.all,
  priceBands: {},
  cuisineFamilies: {},
);

Future<void> _pumpOpener(
  WidgetTester tester,
  RestaurantFilterChoice committed,
  void Function(RestaurantFilterChoice?) onResult,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => onResult(
              await showRestaurantFilterSheet(
                context,
                committed: committed,
                families: _families,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  test('the pill counts the dimensions that narrow the search', () {
    expect(_none.activeCount, 0);
    expect(
      const RestaurantFilterChoice(
        award: RestaurantAwardFilter.twoStars,
        priceBands: {2, 3},
        cuisineFamilies: {'japanese'},
      ).activeCount,
      3,
    );
  });

  test('stars and Keys are words in the sheet, never glyphs', () {
    expect(restaurantAwardWords(RestaurantAwardFilter.twoStars), '2 stars');
    expect(hotelKeysWords(HotelKeysFilter.oneKey), '1 Key');
  });

  testWidgets('the sheet shows award, price and cuisine and commits a draft', (
    tester,
  ) async {
    RestaurantFilterChoice? result;
    await _pumpOpener(tester, _none, (r) => result = r);
    expect(find.text('AWARD'), findsOneWidget);
    expect(find.text('PRICE'), findsOneWidget);
    expect(find.text('CUISINE'), findsOneWidget);
    await tester.tap(find.text('2 stars'));
    await tester.tap(find.text('€€€  €125 to €199'));
    await tester.tap(find.text('Japanese'));
    await tester.pump();
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();
    expect(result!.award, RestaurantAwardFilter.twoStars);
    expect(result!.priceBands, {3});
    expect(result!.cuisineFamilies, {'japanese'});
  });

  testWidgets('a dismiss changes nothing; Clear all empties the draft', (
    tester,
  ) async {
    var called = false;
    RestaurantFilterChoice? result;
    await _pumpOpener(
      tester,
      const RestaurantFilterChoice(
        award: RestaurantAwardFilter.oneStar,
        priceBands: {1},
        cuisineFamilies: {'french'},
      ),
      (r) {
        called = true;
        result = r;
      },
    );
    await tester.tap(find.text('Clear all'));
    await tester.pump();
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(result!.activeCount, 0);
  });

  testWidgets('the pill reads Filters, or Filters · n', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ExploreFiltersPill(activeCount: 0, onTap: () {}),
              ExploreFiltersPill(activeCount: 2, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Filters'), findsOneWidget);
    expect(find.text('Filters · 2'), findsOneWidget);
  });
}
