// RankingEditorialCard: since 2026-12-02 the same numbered row on the
// green as the Community ranking (rank, photo or drawing, name, stars or
// Keys before the city, score on the right), for Passport's Ranking and a
// friend's verdicts. Pumped directly, no Supabase.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/core/widgets/star_row.dart';
import 'package:michelin_passport/features/rankings/widgets/ranking_editorial_card.dart';

Widget _wrap(Widget child, {double width = 390}) => MaterialApp(
  home: Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: SizedBox(width: width, child: child),
  ),
);

RankingEditorialCard _card({
  int rank = 1,
  String? imageUrl,
  String title = 'ABAC',
  String subtitle = 'Barcelona 🇪🇸',
  Widget? recognition,
  String scoreText = '10.0',
  String visitText = '1 visit',
  VoidCallback? onTap,
}) => RankingEditorialCard(
  rank: rank,
  imageUrl: imageUrl,
  title: title,
  subtitle: subtitle,
  recognition: recognition,
  scoreText: scoreText,
  visitText: visitText,
  onTap: onTap ?? () {},
);

void main() {
  group('RankingEditorialCard', () {
    testWidgets('renders rank, title, subtitle, score and visit text', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(_card()));
      expect(find.text('1'), findsOneWidget);
      expect(find.text('ABAC'), findsOneWidget);
      expect(find.text('Barcelona 🇪🇸'), findsOneWidget);
      expect(find.text('10.0'), findsOneWidget);
      expect(find.text('1 visit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the rank never renders with a leading "#"', (tester) async {
      await tester.pumpWidget(_wrap(_card(rank: 3)));
      expect(find.text('3'), findsOneWidget);
      expect(find.textContaining('#'), findsNothing);
    });

    testWidgets('renders the recognition slot when provided, nothing when '
        'not', (tester) async {
      await tester.pumpWidget(
        _wrap(_card(recognition: const StarRow(count: 2, size: 12))),
      );
      expect(find.byType(StarRow), findsOneWidget);
      await tester.pumpWidget(_wrap(_card()));
      expect(find.byType(StarRow), findsNothing);
    });

    testWidgets('tapping the row fires onTap exactly once', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_wrap(_card(onTap: () => taps++)));
      await tester.tap(find.text('ABAC'));
      expect(taps, 1);
    });

    testWidgets('a row on the green: ivory name and score, no box, no gold', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(_card(recognition: const StarRow(count: 1, size: 12))),
      );
      expect(
        tester.widget<Text>(find.text('ABAC')).style?.color,
        AppColors.ivory,
      );
      expect(
        tester.widget<Text>(find.text('10.0')).style?.color,
        AppColors.ivory,
      );
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        expect(t.style?.color, isNot(AppColors.gold));
      }
    });

    for (final width in [320.0, 390.0]) {
      testWidgets('a long two-line name lays out at ${width.toInt()}px', (
        tester,
      ) async {
        await tester.pumpWidget(
          _wrap(
            _card(
              title: 'Restaurant With An Exceptionally Long Name, Truly',
              subtitle: 'Saint-Jean-Cap-Ferrat 🇫🇷',
            ),
            width: width,
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
