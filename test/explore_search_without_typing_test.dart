// Explore search without typing (product owner, 2026-11-30): a type,
// cuisine or country searches on its own, results come in steps, and the
// search field reports when it is active.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/cs_search_field.dart';
import 'package:michelin_passport/features/explore/models/explore_search_results.dart';
import 'package:michelin_passport/features/explore/widgets/explore_search_results_view.dart';
import 'package:michelin_passport/models/hotel.dart';
import 'package:michelin_passport/models/restaurant.dart';

void main() {
  test('results come in steps of a set size per kind', () {
    final results = ExploreSearchResults(
      restaurants: [
        for (var i = 0; i < 120; i++)
          Restaurant.fromJson({'id': 'r$i', 'name': 'R$i', 'city_name': 'X'}),
      ],
      hotels: [
        for (var i = 0; i < 3; i++)
          Hotel.fromJson({'id': 'h$i', 'name': 'H$i', 'city_name': 'X'}),
      ],
      events: const [],
    );
    expect(results.hasMoreThan(50), isTrue);
    final first = results.take(50);
    expect(first.restaurants.length, 50);
    expect(first.restaurants.first.id, 'r0');
    expect(first.hotels.length, 3);
    expect(results.take(100).restaurants.length, 100);
    expect(results.hasMoreThan(120), isFalse);
    expect(ExploreSearchResults.empty.take(50).isEmpty, isTrue);
  });

  testWidgets('the hint points to the type chips', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ExploreSearchHint())),
    );
    expect(
      find.textContaining(
        'choose a type above, such as Restaurants or Wine estates',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the search field reports focus through its node', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CsSearchField(focusNode: node)),
      ),
    );
    expect(node.hasFocus, isFalse);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(node.hasFocus, isTrue);
  });
}
