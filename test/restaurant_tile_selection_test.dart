// A search result in our Selection says so, the way New at Mantelier's
// cards do (product owner, 2026-12-02: "willen we bij explore ook bij
// Album in dit geval Mantelier selection eronder zetten?"). Only without
// stars: a starred restaurant already shows its stars.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/explore/widgets/restaurant_tile.dart';
import 'package:michelin_passport/models/restaurant.dart';

Restaurant _restaurant({int? michelinStars}) => Restaurant(
  id: 'r1',
  restaurantCode: 'rest_4260',
  name: 'Album',
  michelinStars: michelinStars,
  inclusionReason: 'editorial_selection',
  cityName: 'Antwerp',
  countryCode: 'BE',
  countryName: 'Belgium',
  flagEmoji: '🇧🇪',
  address: 'Vlaamsekaai 6, 2000 Antwerpen',
);

Future<void> _pump(WidgetTester tester, Widget tile) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: SizedBox(width: 390, child: tile)),
  ),
);

void main() {
  testWidgets('a Selection restaurant without stars says so', (tester) async {
    await _pump(
      tester,
      RestaurantTile(restaurant: _restaurant(), inSelection: true),
    );
    expect(find.text('Mantelier Selection'), findsOneWidget);
  });

  testWidgets('not in the Selection: no line', (tester) async {
    await _pump(tester, RestaurantTile(restaurant: _restaurant()));
    expect(find.text('Mantelier Selection'), findsNothing);
  });

  testWidgets('in the Selection with a star: the stars say it, no line', (
    tester,
  ) async {
    await _pump(
      tester,
      RestaurantTile(
        restaurant: _restaurant(michelinStars: 1),
        inSelection: true,
      ),
    );
    expect(find.text('Mantelier Selection'), findsNothing);
  });
}
