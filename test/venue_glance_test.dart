// VenueGlance's hours line (2026-12-02): today's hours near the top of a
// restaurant's page, tapping through to the whole week.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/venue_glance.dart';
import 'package:michelin_passport/models/opening_hours.dart';

// Album's week: Wednesday dinner, Thursday to Saturday lunch and dinner.
final _album = OpeningHours.fromRows([
  {'weekday': 3, 'slot': 1, 'opens_at': '18:00:00', 'closes_at': '20:30:00'},
  for (final d in [4, 5, 6]) ...[
    {'weekday': d, 'slot': 1, 'opens_at': '12:00:00', 'closes_at': '14:00:00'},
    {'weekday': d, 'slot': 2, 'opens_at': '18:00:00', 'closes_at': '20:30:00'},
  ],
]);

void main() {
  test('an open day lists its hours; a closed day says so', () {
    final g = VenueGlance(hours: _album);
    // 2026-12-02 is a Wednesday, 2026-12-03 a Thursday, 2026-12-07 a Monday.
    expect(g.hoursLine(DateTime(2026, 12, 2, 9)), 'Today 18:00–20:30');
    expect(
      g.hoursLine(DateTime(2026, 12, 3, 9)),
      'Today 12:00–14:00 · 18:00–20:30',
    );
    expect(g.hoursLine(DateTime(2026, 12, 7, 9)), 'Closed today');
  });

  test('a closure covering today wins over the week', () {
    final g = VenueGlance(
      hours: _album,
      closures: [
        RestaurantClosure(
          id: 'c1',
          startsOn: DateTime(2026, 12, 24),
          endsOn: DateTime(2026, 12, 26),
        ),
      ],
    );
    expect(g.hoursLine(DateTime(2026, 12, 24, 19)), 'Closed today');
  });

  test('nothing to show without hours or a price', () {
    expect(VenueGlance.hasContent(OpeningHours.empty, const [], null), isFalse);
    expect(
      VenueGlance(hours: OpeningHours.empty).hoursLine(DateTime(2026, 12, 2)),
      isNull,
    );
  });

  testWidgets('tapping the hours opens the whole week', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VenueGlance(hours: _album, today: DateTime(2026, 12, 2, 9)),
        ),
      ),
    );
    expect(find.text('Today 18:00–20:30'), findsOneWidget);
    await tester.tap(find.text('Today 18:00–20:30'));
    await tester.pumpAndSettle();
    expect(find.text('OPENING HOURS'), findsOneWidget);
    expect(find.text('Thu – Sat'), findsOneWidget);
  });
}
