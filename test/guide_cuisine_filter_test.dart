// Cuisine in the restaurant Guides and the Mantelier Selection (product
// owner, 2026-11-29). The same cuisine families as Explore, filtered on
// the device: the picker offers only the families present in the guide,
// with counts, and a place without a cuisine shows while no cuisine is
// chosen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/core/theme/cs_surface_context.dart';
import 'package:michelin_passport/core/widgets/cuisine_filter_control.dart';
import 'package:michelin_passport/data/repositories/editorial_selection_repository.dart';
import 'package:michelin_passport/features/guides/selection_restaurant_guide_screen.dart';
import 'package:michelin_passport/features/guides/widgets/guide_cuisine_filter.dart';
import 'package:michelin_passport/models/cuisine_family.dart';
import 'package:michelin_passport/models/restaurant.dart';

const _catalogue = [
  CuisineFamily(slug: 'french', name: 'French'),
  CuisineFamily(slug: 'italian', name: 'Italian'),
  CuisineFamily(slug: 'japanese', name: 'Japanese'),
  CuisineFamily(slug: 'seafood', name: 'Seafood'),
];

Restaurant _restaurant(
  String id,
  String name, {
  String city = 'Amsterdam',
  String? cuisineNames,
  List<String> families = const [],
  String? cuisineSearch,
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
  cuisineNames: cuisineNames,
  cuisineFamilySlugs: families,
  cuisineSearch: cuisineSearch,
);

final _sushi = _restaurant(
  'r1',
  'Sushi Misaki',
  cuisineNames: 'Japanese, Sushi',
  families: const ['japanese', 'seafood'],
  cuisineSearch: 'Japanese Sushi Japans',
);
final _bistro = _restaurant(
  'r2',
  'Bistro Rouge',
  cuisineNames: 'French',
  families: const ['french'],
  cuisineSearch: 'French Frans',
);
final _oyster = _restaurant(
  'r3',
  'Oyster Bar',
  city: 'Rotterdam',
  cuisineNames: 'Seafood',
  families: const ['seafood'],
);
final _unknown = _restaurant('r4', 'Tacite');

SelectionEntry _entry(Restaurant r) =>
    (restaurant: r, selectedOn: DateTime(2026, 11, 29));

Future<void> _pumpSelection(
  WidgetTester tester,
  List<Restaurant> restaurants,
) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SelectionRestaurantGuideScreen(
        load: () async => [for (final r in restaurants) _entry(r)],
        loadCuisineFamilies: () async => _catalogue,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pick(WidgetTester tester, List<String> names) async {
  await tester.tap(find.byType(CuisineFilterControl));
  await tester.pumpAndSettle();
  for (final name in names) {
    await tester.tap(
      find.descendant(
        of: find.byType(CuisinePickerSheet),
        matching: find.text(name),
      ),
    );
    await tester.pump();
  }
  await tester.tap(find.text('Show restaurants'));
  await tester.pumpAndSettle();
}

void main() {
  group('guide cuisine helpers', () {
    test('no selection matches every place, a cuisine or not', () {
      expect(matchesGuideCuisines(_unknown, const {}), isTrue);
      expect(matchesGuideCuisines(_sushi, const {}), isTrue);
    });

    test('any chosen family matches; a place without one never does', () {
      expect(matchesGuideCuisines(_sushi, {'seafood'}), isTrue);
      expect(matchesGuideCuisines(_sushi, {'french', 'japanese'}), isTrue);
      expect(matchesGuideCuisines(_bistro, {'japanese'}), isFalse);
      expect(matchesGuideCuisines(_unknown, {'japanese'}), isFalse);
    });

    test('counts each place once per family', () {
      final twice = _restaurant(
        'r5',
        'Twice',
        families: const ['japanese', 'japanese'],
      );
      expect(guideCuisineCounts([_sushi, _bistro, _oyster, _unknown, twice]), {
        'japanese': 2,
        'seafood': 2,
        'french': 1,
      });
    });

    test('offers only present families, in catalogue order, plus any '
        'already chosen', () {
      final counts = guideCuisineCounts([_oyster, _bistro]);
      expect(
        guideCuisineOptions(_catalogue, counts, const {}).map((f) => f.slug),
        ['french', 'seafood'],
      );
      expect(
        guideCuisineOptions(_catalogue, counts, {
          'japanese',
        }).map((f) => f.slug),
        ['french', 'japanese', 'seafood'],
      );
    });
  });

  group('SelectionRestaurantGuideScreen cuisine', () {
    testWidgets('without a cuisine chosen every place shows, including one '
        'without a cuisine', (tester) async {
      await _pumpSelection(tester, [_sushi, _bistro, _oyster, _unknown]);
      expect(find.text('4 places'), findsOneWidget);
      expect(find.text('Tacite'), findsOneWidget);
      expect(find.text('All cuisines'), findsOneWidget);
    });

    testWidgets('the sheet lists only the cuisines in the guide, with counts', (
      tester,
    ) async {
      await _pumpSelection(tester, [_sushi, _bistro, _oyster, _unknown]);
      await tester.tap(find.byType(CuisineFilterControl));
      await tester.pumpAndSettle();
      final sheet = find.byType(CuisinePickerSheet);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('French'), findsOneWidget);
      expect(inSheet('Japanese'), findsOneWidget);
      expect(inSheet('Seafood'), findsOneWidget);
      // No Selection restaurant is Italian: not offered.
      expect(inSheet('Italian'), findsNothing);
      final seafoodRow = find.ancestor(
        of: inSheet('Seafood'),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: seafoodRow, matching: find.text('2')),
        findsOneWidget,
      );
    });

    testWidgets('choosing cuisines narrows the list and the trigger sums it '
        'up', (tester) async {
      await _pumpSelection(tester, [_sushi, _bistro, _oyster, _unknown]);
      await _pick(tester, ['Japanese']);
      expect(find.text('1 place'), findsOneWidget);
      expect(find.text('Sushi Misaki'), findsOneWidget);
      expect(find.text('Tacite'), findsNothing);
      expect(find.text('Bistro Rouge'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CuisineFilterControl),
          matching: find.text('Japanese'),
        ),
        findsOneWidget,
      );

      await _pick(tester, ['French']);
      expect(find.text('2 places'), findsOneWidget);
      expect(find.text('French +1'), findsOneWidget);
    });

    testWidgets('the trigger is ivory-body styled: forest green, never gold', (
      tester,
    ) async {
      await _pumpSelection(tester, [_sushi]);
      final control = tester.widget<CuisineFilterControl>(
        find.byType(CuisineFilterControl),
      );
      expect(control.surface, CsSurface.light);
      final label = tester.widget<Text>(
        find.descendant(
          of: find.byType(CuisineFilterControl),
          matching: find.text('All cuisines'),
        ),
      );
      expect(label.style?.color, AppColors.forestGreen);
      expect(label.style?.color, isNot(AppColors.gold));
    });

    testWidgets('search matches cuisine names and Dutch cuisine words', (
      tester,
    ) async {
      await _pumpSelection(tester, [_sushi, _bistro, _oyster, _unknown]);
      await tester.enterText(find.byType(TextField), 'sushi');
      await tester.pumpAndSettle();
      expect(find.text('1 place'), findsOneWidget);
      expect(find.text('Sushi Misaki'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'frans');
      await tester.pumpAndSettle();
      expect(find.text('1 place'), findsOneWidget);
      expect(find.text('Bistro Rouge'), findsOneWidget);

      // No cuisine_search loaded: falls back to the cuisine names.
      await tester.enterText(find.byType(TextField), 'seafood rotterdam');
      await tester.pumpAndSettle();
      expect(find.text('1 place'), findsOneWidget);
      expect(find.text('Oyster Bar'), findsOneWidget);
    });

    testWidgets('a cuisine with no match left shows the filtered empty state', (
      tester,
    ) async {
      await _pumpSelection(tester, [_sushi, _bistro, _oyster, _unknown]);
      await _pick(tester, ['Japanese']);
      await tester.enterText(find.byType(TextField), 'rotterdam');
      await tester.pumpAndSettle();
      expect(find.text('0 places'), findsOneWidget);
      expect(find.text('No places found'), findsOneWidget);
      expect(
        find.text('Try adjusting your search or filters.'),
        findsOneWidget,
      );
      // The choice stays offered, so it can be undone from the sheet.
      await tester.tap(find.byType(CuisineFilterControl));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pump();
      await tester.tap(find.text('Show restaurants'));
      await tester.pumpAndSettle();
      expect(find.text('1 place'), findsOneWidget);
      expect(find.text('Oyster Bar'), findsOneWidget);
    });

    testWidgets('no cuisine control when no place has a cuisine', (
      tester,
    ) async {
      await _pumpSelection(tester, [_unknown]);
      expect(find.byType(CuisineFilterControl), findsNothing);
      expect(find.text('1 place'), findsOneWidget);
    });
  });

  group('CuisinePickerSheet counts', () {
    testWidgets('without counts the sheet is unchanged (Explore)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CuisinePickerSheet(families: _catalogue, initial: {}),
          ),
        ),
      );
      expect(find.text('French'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(find.text('1'), findsNothing);
    });
  });
}
