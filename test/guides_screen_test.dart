// Covers GuidesScreen (the Guides landing page, Step 2A; since 2026-12-02
// a choice of Restaurants, Hotels and Wine over the guides themselves). Safe to pump
// directly — like Passport/Explore, it has no Scaffold of its own and it
// constructs no repository and touches no Supabase itself, so it needs
// only a Scaffold ancestor for Material widgets (InkWell etc.) to resolve.
// As of Step 2D, ALL FIVE of its destinations (Michelin Restaurants/
// Hotels, Step 2B; World's 50 Best Restaurants/Hotels, Step 2C;
// Gault&Millau Restaurants, Step 2D) construct a repository against
// Supabase.instance.client eagerly in their own initState — see the note
// above the "destination routing" comment below for why none of them are
// tapped through to completion here anymore.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/features/guides/guides_screen.dart';
import 'package:michelin_passport/models/vineyard_recognition.dart';

Widget _wrap(Widget child) => MaterialApp(home: child);

void main() {
  group('GuidesScreen', () {
    testWidgets('renders the Guides header and proposition', (tester) async {
      await tester.pumpWidget(_wrap(const GuidesScreen()));
      expect(find.text('Guides'), findsOneWidget);
      expect(find.text('GUIDES'), findsNothing);
      expect(
        find.text(
          "Exceptional places, recognised by the world's leading guides.",
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('deep-green canvas, ivory title and back arrow, no ivory '
        'boxes', (tester) async {
      await tester.pumpWidget(_wrap(const GuidesScreen()));
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.deepGreen);
      expect(
        tester.widget<Text>(find.text('Guides')).style!.color,
        AppColors.ivory,
      );
      expect(
        tester
            .widget<Icon>(find.byIcon(Icons.arrow_back_ios_new_rounded))
            .color,
        AppColors.ivory,
      );
      final ivoryBlocks = tester
          .widgetList<Container>(find.byType(Container))
          .where((c) {
            final d = c.decoration;
            return d is BoxDecoration && d.color == AppColors.ivory;
          });
      expect(ivoryBlocks, isEmpty);
    });

    testWidgets('Restaurants is chosen first and lists the guides by name, '
        'the Selection first', (tester) async {
      await tester.pumpWidget(_wrap(const GuidesScreen()));
      for (final name in [
        'Mantelier Selection',
        'MICHELIN Guide',
        "The World's 50 Best",
        'Gault&Millau',
        'Guía Repsol',
        'Asia',
        'Latin America',
        'North America',
      ]) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(
        tester.getTopLeft(find.text('Mantelier Selection')).dy,
        lessThan(tester.getTopLeft(find.text('MICHELIN Guide')).dy),
      );
      expect(
        find.text('Exceptional stays recognised with Michelin Keys.'),
        findsNothing,
      );
    });

    testWidgets('Hotels shows the two hotel guides only', (tester) async {
      await tester.pumpWidget(_wrap(const GuidesScreen()));
      await tester.tap(find.text('Hotels'));
      await tester.pump();
      expect(
        find.text('Exceptional stays recognised with Michelin Keys.'),
        findsOneWidget,
      );
      expect(find.text("The world's most remarkable stays."), findsOneWidget);
      expect(find.text('Mantelier Selection'), findsNothing);
      expect(find.text('Guía Repsol'), findsNothing);
    });

    testWidgets('Wine shows the vineyards, and Bordeaux once loaded', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          GuidesScreen(
            loadClassificationSchemes: () async => {
              bordeauxClassifications.first.code,
            },
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Wine'));
      await tester.pump();
      expect(
        find.text("The World's 50 Best Vineyards, estate by estate."),
        findsOneWidget,
      );
      expect(find.text('Bordeaux classifications'), findsOneWidget);
      expect(find.text(bordeauxClassifications.first.label), findsOneWidget);
      expect(find.text('MICHELIN Guide'), findsNothing);
    });

    testWidgets('shows no fake venue/ranking content', (tester) async {
      await tester.pumpWidget(_wrap(const GuidesScreen()));
      expect(find.textContaining('#'), findsNothing);
      expect(find.textContaining('★'), findsNothing);
    });

    testWidgets('320px and 390px widths, no overflow', (tester) async {
      for (final width in [320.0, 390.0]) {
        await tester.binding.setSurfaceSize(Size(width, 844));
        await tester.pumpWidget(_wrap(const GuidesScreen()));
        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('short iPhone-like height (320x568), no overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      await tester.pumpWidget(_wrap(const GuidesScreen()));
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('1.6x text scale, no overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: const GuidesScreen(),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
