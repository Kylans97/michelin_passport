// The Selection on a map (2026-12-19): opens 2 km around the member, or on
// the busiest city without a location; distances read plainly; the guide
// offers the map once its places have loaded.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:michelin_passport/data/repositories/editorial_selection_repository.dart';
import 'package:michelin_passport/features/guides/selection_map_screen.dart';
import 'package:michelin_passport/features/guides/selection_restaurant_guide_screen.dart';
import 'package:michelin_passport/models/cuisine_family.dart';
import 'package:michelin_passport/models/restaurant.dart';

Restaurant _restaurant(String id, String city) => Restaurant(
  id: id,
  restaurantCode: id,
  name: 'Place $id',
  michelinStars: null,
  inclusionReason: 'editorial_selection',
  cityName: city,
  countryCode: 'NL',
  countryName: 'Netherlands',
  flagEmoji: '',
  address: 'a',
);

SelectionEntry _entry(Restaurant r) =>
    (restaurant: r, selectedOn: DateTime(2026, 12, 19));

void main() {
  test('distances read as metres under a kilometre, then kilometres', () {
    expect(formatDistance(0.012), '50 m');
    expect(formatDistance(0.64), '650 m');
    expect(formatDistance(0.99), '1 km');
    expect(formatDistance(2.43), '2.4 km');
    expect(formatDistance(13.6), '14 km');
  });

  test('the opening frame reaches 2 km on every side', () {
    const dam = LatLng(52.3731, 4.8926);
    final fit = nearbyFit(dam) as FitBounds;
    final b = fit.bounds;
    expect(distanceKm(dam, LatLng(b.north, dam.longitude)), closeTo(2, 0.05));
    expect(distanceKm(dam, LatLng(dam.latitude, b.east)), closeTo(2, 0.05));
    expect(distanceKm(dam, LatLng(b.south, dam.longitude)), closeTo(2, 0.05));
  });

  test('without a location it opens on the city with the most places', () {
    final entries = [
      _entry(_restaurant('a1', 'Amsterdam')),
      _entry(_restaurant('a2', 'Amsterdam')),
      _entry(_restaurant('u1', 'Utrecht')),
      _entry(_restaurant('x', 'Amsterdam')), // no coordinates: not counted
    ];
    final points = busiestCityPoints(entries, {
      'a1': (52.37, 4.89),
      'a2': (52.36, 4.88),
      'u1': (52.09, 5.12),
    });
    expect(points, [const LatLng(52.37, 4.89), const LatLng(52.36, 4.88)]);
    expect(busiestCityPoints(entries, const {}), isEmpty);
  });

  testWidgets('the guide offers the map once its places are in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SelectionRestaurantGuideScreen(
          load: () async => [_entry(_restaurant('a1', 'Amsterdam'))],
          loadCuisineFamilies: () async => const <CuisineFamily>[],
          loadCategories: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Map'), findsOneWidget);
  });

  testWidgets('without map tiles the screen says so instead of a blank map', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SelectionMapScreen(
          entries: [_entry(_restaurant('a1', 'Amsterdam'))],
          categories: const [],
          loadCoordinates: (_) async => {'a1': (52.37, 4.89)},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("The map can't be shown right now."), findsOneWidget);
  });
}
