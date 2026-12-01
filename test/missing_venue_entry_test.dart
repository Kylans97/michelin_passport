// "Missing a venue? Let us know" after the last card of Mantelier's
// latest on Explore (product owner, 2026-11-30).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/explore/explore_feed.dart';
import 'package:michelin_passport/features/explore/widgets/explore_discovery_sections.dart';
import 'package:michelin_passport/features/explore/widgets/explore_feed_sections.dart';
import 'package:michelin_passport/models/passport_venue.dart';
import 'package:michelin_passport/models/restaurant.dart';

Restaurant _r(String id, String name) =>
    Restaurant.fromJson({'id': id, 'name': name, 'city_name': 'Amsterdam'});

Widget _host({VoidCallback? onMissingVenue}) => MaterialApp(
  home: Scaffold(
    // New at Mantelier since 2026-12-02 (was Mantelier's latest).
    body: ExploreCardRow(
      title: 'New at Mantelier',
      subtitle: 'Just added.',
      compact: true,
      items: [
        ExploreFeedItem.venue(
          RestaurantVenue(_r('r1', 'Tacite')),
          source: ExploreFeedSource.selection,
        ),
      ],
      onTap: (_) {},
      onMissingVenue: onMissingVenue,
    ),
  ),
);

void main() {
  testWidgets('the card closes the row and opens the report', (tester) async {
    var opened = 0;
    await tester.pumpWidget(_host(onMissingVenue: () => opened++));
    expect(find.text('Tacite'), findsOneWidget);

    await tester.dragUntilVisible(
      find.byType(MissingVenueCard),
      find.byType(ListView),
      const Offset(-200, 0),
    );
    expect(find.text('Missing a venue?'), findsOneWidget);
    expect(find.text('Let us know'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(MissingVenueCard));
    expect(opened, 1);
  });

  testWidgets('no card without a callback', (tester) async {
    await tester.pumpWidget(_host());
    expect(find.byType(MissingVenueCard), findsNothing);
  });
}
