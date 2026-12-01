// Your journey on your own profile as one line of figures (2026-12-02),
// replacing the boxed JourneyCard.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/profile/journey_card.dart';
import 'package:michelin_passport/features/profile/journey_metrics.dart';

Widget _wrap(Widget child, {double scale = 1}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(320, 640),
      textScaler: TextScaler.linear(scale),
    ),
    child: Scaffold(body: child),
  ),
);

String _plain(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((r) => r.text.toPlainText())
    .join(' / ');

void main() {
  testWidgets('places, countries and member since on one line', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const JourneyLine(
          journey: JourneyMetrics(places: 4, countries: 3),
          memberSince: 'November 2026',
        ),
      ),
    );
    expect(
      _plain(tester),
      '4 places   ·   3 countries / Member since November 2026',
    );
  });

  testWidgets('singular when there is one', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const JourneyLine(
          journey: JourneyMetrics(places: 1, countries: 1),
          memberSince: 'May 2026',
        ),
      ),
    );
    expect(_plain(tester), contains('1 place   ·   1 country'));
  });

  testWidgets('while loading, only member since', (tester) async {
    await tester.pumpWidget(
      _wrap(const JourneyLine(journey: null, memberSince: 'May 2026')),
    );
    expect(_plain(tester), 'Member since May 2026');
  });

  testWidgets('wraps rather than overflowing at 2x text on a narrow phone', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const JourneyLine(
          journey: JourneyMetrics(places: 128, countries: 34),
          memberSince: 'September 2026',
        ),
        scale: 2,
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
