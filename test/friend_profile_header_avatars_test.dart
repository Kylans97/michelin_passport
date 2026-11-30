// The friend's globe titles itself after the friend. (The overlapping
// avatars this file also checked gave way to the photo across the top of
// the profile on 2026-11-30; profile_favourites_test.dart covers that.)

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/map/visited_map_screen.dart';

void main() {
  testWidgets("a friend's globe is titled after the friend", (tester) async {
    // No Supabase in tests: the load fails into the error message, which
    // is exactly the friend-worded copy this checks.
    await tester.pumpWidget(
      const MaterialApp(
        home: VisitedMapScreen(userId: 'anna', ownerName: 'Anna'),
      ),
    );
    await tester.pump();
    expect(find.text("Anna's Map"), findsOneWidget);
    expect(find.text('Every place Anna has shared with you.'), findsOneWidget);
    expect(find.text("Could not load Anna's places."), findsOneWidget);
    expect(find.text('My Map'), findsNothing);
  });
}
