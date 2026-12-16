// The Selection's kinds of place in the app (SELECTION_CATEGORIES_PLAN.md
// "In the app", product owner 2026-12-16: "show it on the cards and build
// them in the app"): the guide in chapters, the label on cards and the
// Filters option. Editorial judgement, never an award: no gold anywhere.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/editorial_selection_repository.dart';
import 'package:michelin_passport/features/explore/models/explore_filters.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_cards.dart';
import 'package:michelin_passport/features/explore/widgets/explore_filter_sheet.dart';
import 'package:michelin_passport/features/guides/selection_restaurant_guide_screen.dart';
import 'package:michelin_passport/models/restaurant.dart';
import 'package:michelin_passport/models/selection_category.dart';

Restaurant _restaurant(
  String id,
  String name, {
  List<String> slugs = const [],
  List<String> names = const [],
  String city = 'Amsterdam',
}) => Restaurant(
  id: id,
  restaurantCode: id,
  name: name,
  michelinStars: null,
  inclusionReason: 'editorial_selection',
  cityName: city,
  countryCode: 'NL',
  countryName: 'Netherlands',
  flagEmoji: '',
  address: 'a',
  selectionCategorySlugs: slugs,
  selectionCategoryNames: names,
);

SelectionEntry _entry(Restaurant r) =>
    (restaurant: r, selectedOn: DateTime(2026, 12, 16));

const _categories = [
  SelectionCategory(slug: 'gastronomic', name: 'Gastronomic', displayOrder: 1),
  SelectionCategory(
    slug: 'chefs_counter',
    name: "Chef's counter",
    intro: 'You sit at the counter.',
    displayOrder: 2,
  ),
  SelectionCategory(slug: 'bistro', name: 'Bistro', displayOrder: 3),
  SelectionCategory(slug: 'wine_bar', name: 'Wine bar', displayOrder: 4),
];

final _entries = [
  _entry(
    _restaurant(
      'r1',
      'Paulus',
      slugs: ['wine_bar', 'bistro'],
      names: ['Wine bar', 'Bistro'],
    ),
  ),
  _entry(
    _restaurant(
      'r2',
      'Hatsune',
      slugs: ['chefs_counter', 'gastronomic'],
      names: ["Chef's counter", 'Gastronomic'],
    ),
  ),
  _entry(_restaurant('r3', 'Unsorted', city: 'Utrecht')),
];

Future<void> _pumpGuide(
  WidgetTester tester, {
  List<SelectionCategory> categories = _categories,
}) async {
  tester.view.physicalSize = const Size(1170, 4000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SelectionRestaurantGuideScreen(
        load: () async => _entries,
        loadCuisineFamilies: () async => const [],
        loadCategories: () async => categories,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('the label carries the kinds, main one first', () {
    expect(
      mantelierSelectionLine(['Wine bar', 'Bistro']),
      'Mantelier Selection · Wine bar · Bistro',
    );
    expect(mantelierSelectionLine(const []), 'Mantelier Selection');
  });

  test('restaurants_full arrays are read in order', () {
    final r = Restaurant.fromJson({
      'id': 'x',
      'selection_category_slugs': ['wine_bar', 'bistro'],
      'selection_category_names': ['Wine bar', 'Bistro'],
    });
    expect(r.selectionCategorySlugs, ['wine_bar', 'bistro']);
    expect(r.selectionCategoryNames, ['Wine bar', 'Bistro']);
    final none = Restaurant.fromJson({'id': 'y'});
    expect(none.selectionCategoryNames, isEmpty);
  });

  group('the guide in chapters', () {
    testWidgets('chapters in display order; two kinds, two chapters; the '
        'rest last; every place counted once', (tester) async {
      await _pumpGuide(tester);
      expect(find.text('3 places'), findsOneWidget);
      final order = [
        'Gastronomic',
        "Chef's counter",
        'Bistro',
        'Wine bar',
        'Also in the Selection',
      ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
      expect(order, [...order]..sort());
      expect(find.text('You sit at the counter.'), findsOneWidget);
      expect(find.text('Hatsune'), findsNWidgets(2));
      expect(find.text('Paulus'), findsNWidgets(2));
      expect(find.text('Unsorted'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Unsorted')).dy,
        greaterThan(tester.getTopLeft(find.text('Also in the Selection')).dy),
      );
    });

    testWidgets('a chapter with nothing left after search is skipped', (
      tester,
    ) async {
      await _pumpGuide(tester);
      await tester.enterText(find.byType(TextField), 'paulus');
      await tester.pumpAndSettle();
      expect(find.text('1 place'), findsOneWidget);
      expect(find.text('Bistro'), findsOneWidget);
      expect(find.text('Wine bar'), findsOneWidget);
      expect(find.text('Gastronomic'), findsNothing);
      expect(find.text("Chef's counter"), findsNothing);
      expect(find.text('Also in the Selection'), findsNothing);
    });

    testWidgets('only uncategorised places left: no heading over them', (
      tester,
    ) async {
      await _pumpGuide(tester);
      await tester.enterText(find.byType(TextField), 'utrecht');
      await tester.pumpAndSettle();
      expect(find.text('Unsorted'), findsOneWidget);
      expect(find.text('Also in the Selection'), findsNothing);
    });

    testWidgets('without categories it is one plain list', (tester) async {
      await _pumpGuide(tester, categories: const []);
      expect(find.text('3 places'), findsOneWidget);
      expect(find.text('Hatsune'), findsOneWidget);
      expect(find.text('Also in the Selection'), findsNothing);
      expect(find.text('Gastronomic'), findsNothing);
    });
  });

  group('Filters', () {
    test('the kinds count as one dimension on the pill', () {
      expect(
        const RestaurantFilterChoice(
          award: RestaurantAwardFilter.all,
          priceBands: {},
          cuisineFamilies: {},
          selectionCategories: {'wine_bar', 'bistro'},
        ).activeCount,
        1,
      );
    });

    testWidgets('the sheet offers the kinds and commits the chosen slugs', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 4000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      RestaurantFilterChoice? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await showRestaurantFilterSheet(
                  context,
                  committed: const RestaurantFilterChoice(
                    award: RestaurantAwardFilter.all,
                    priceBands: {},
                    cuisineFamilies: {},
                  ),
                  families: const [],
                  selectionCategories: _categories,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('MANTELIER SELECTION'), findsOneWidget);
      await tester.tap(find.text('Wine bar'));
      await tester.tap(find.text("Chef's counter"));
      await tester.pump();
      await tester.tap(find.text('Show results'));
      await tester.pumpAndSettle();
      expect(result?.selectionCategories, {'wine_bar', 'chefs_counter'});
    });

    testWidgets('no categories, no group', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showRestaurantFilterSheet(
                  context,
                  committed: const RestaurantFilterChoice(
                    award: RestaurantAwardFilter.all,
                    priceBands: {},
                    cuisineFamilies: {},
                  ),
                  families: const [],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('MANTELIER SELECTION'), findsNothing);
    });
  });
}
