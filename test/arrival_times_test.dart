// Arrival times (2026-12-04): a restaurant that publishes when guests
// arrive, never shown as a closing time, and only without opening hours.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/widgets/venue_glance.dart';
import 'package:michelin_passport/core/widgets/venue_opening_hours_section.dart';
import 'package:michelin_passport/models/opening_hours.dart';

// Tuesday to Saturday dinner, arrival 18:30 to 20:00; Sunday lunch from 12:00.
final _arrivals = ArrivalTimes.fromRows([
  for (final d in [2, 3, 4, 5, 6])
    {
      'weekday': d,
      'slot': 2,
      'wording': 'arrival',
      'first_time': '18:30:00',
      'last_time': '20:00:00',
    },
  {
    'weekday': 7,
    'slot': 1,
    'wording': 'start',
    'first_time': '12:00:00',
    'last_time': null,
  },
]);

void main() {
  test('labels say arrival or from, never a closing time', () {
    expect(
      const ArrivalTime(
        slot: 2,
        isArrival: true,
        first: HoursTime(18, 30),
        last: HoursTime(20, 0),
      ).label,
      'Arrival 18:30–20:00',
    );
    expect(
      const ArrivalTime(
        slot: 2,
        isArrival: true,
        first: HoursTime(19, 0),
      ).label,
      'Arrival from 19:00',
    );
    expect(
      const ArrivalTime(
        slot: 2,
        isArrival: false,
        first: HoursTime(18, 0),
      ).label,
      'From 18:00',
    );
  });

  test('the week folds like opening hours', () {
    final lines = _arrivals.lines;
    expect(lines.map((l) => l.daysLabel), ['Mon', 'Tue – Sat', 'Sun']);
    expect(lines.map((l) => l.timesLabel), [
      'Closed',
      'Arrival 18:30–20:00',
      'From 12:00',
    ]);
  });

  test("today's line on the page", () {
    final g = VenueGlance(hours: OpeningHours.empty, arrivals: _arrivals);
    // 2026-12-08 is a Tuesday, 2026-12-13 a Sunday, 2026-12-07 a Monday.
    expect(g.hoursLine(DateTime(2026, 12, 8, 9)), 'Today, arrival 18:30–20:00');
    expect(g.hoursLine(DateTime(2026, 12, 13, 9)), 'Today, from 12:00');
    expect(g.hoursLine(DateTime(2026, 12, 7, 9)), 'Closed today');
    expect(
      VenueGlance.hasContent(OpeningHours.empty, const [], null, _arrivals),
      isTrue,
    );
  });

  test("the venue's own opening hours win over arrival times", () {
    final hours = OpeningHours.fromRows([
      {
        'weekday': 2,
        'slot': 2,
        'opens_at': '18:00:00',
        'closes_at': '22:00:00',
      },
    ]);
    final g = VenueGlance(hours: hours, arrivals: _arrivals);
    expect(g.hoursLine(DateTime(2026, 12, 8, 9)), 'Today 18:00–22:00');
  });

  testWidgets('the week sheet shows the arrival lines', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VenueOpeningHoursSection(
            hours: OpeningHours.empty,
            arrivals: _arrivals,
          ),
        ),
      ),
    );
    expect(find.text('OPENING HOURS'), findsOneWidget);
    expect(find.text('Tue – Sat'), findsOneWidget);
    expect(find.text('Arrival 18:30–20:00'), findsOneWidget);
    expect(find.text('From 12:00'), findsOneWidget);
  });
}
