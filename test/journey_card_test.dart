// Your journey on your own profile, right under your name (2026-12-02):
// places, countries and friends as one line of figures, member since
// under it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/features/profile/journey_card.dart';
import 'package:michelin_passport/features/profile/journey_metrics.dart';

Widget _wrap(Widget child, {double scale = 1, double width = 320}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 640),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(body: child),
      ),
    );

String _plain(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((r) => r.text.toPlainText())
    .join(' ');

void main() {
  testWidgets('places, countries and friends, member since under them', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const JourneyLine(
          journey: JourneyMetrics(places: 19, countries: 7),
          memberSince: 'November 2026',
          friendCount: 12,
          pendingCount: 0,
        ),
      ),
    );
    expect(
      _plain(tester),
      '19 places · 7 countries · 12 friends Member since November 2026',
    );
  });

  testWidgets('singular when there is one', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const JourneyLine(
          journey: JourneyMetrics(places: 1, countries: 1),
          memberSince: 'May 2026',
          friendCount: 1,
        ),
      ),
    );
    expect(_plain(tester), contains('1 place · 1 country · 1 friend'));
  });

  testWidgets('open requests sit beside friends, in terracotta', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const JourneyLine(
          journey: JourneyMetrics(places: 4, countries: 3),
          memberSince: 'May 2026',
          friendCount: 3,
          pendingCount: 2,
        ),
      ),
    );
    expect(_plain(tester), contains('3 friends  2 new'));
    final spans = <TextSpan>[];
    for (final r in tester.widgetList<RichText>(find.byType(RichText))) {
      r.text.visitChildren((s) {
        if (s is TextSpan) spans.add(s);
        return true;
      });
    }
    final pending = spans.firstWhere((s) => s.text == '  2 new');
    expect(pending.style?.color, AppColors.terracottaOnDark);
  });

  testWidgets('tapping friends opens them', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      _wrap(
        JourneyLine(
          journey: const JourneyMetrics(places: 4, countries: 3),
          memberSince: 'May 2026',
          friendCount: 3,
          onFriendsTap: () => opened = true,
        ),
      ),
    );
    await tester.tap(find.textContaining('friends', findRichText: true));
    expect(opened, isTrue);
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
          friendCount: 240,
          pendingCount: 12,
        ),
        scale: 2,
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
