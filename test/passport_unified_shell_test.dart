// Covers PassportScreen's persistent shell (Passport Unified Experience
// V1) — Passport/Wishlist/Ranking/Trips are one continuous page with a
// local tab bar switching the content region in place, never
// Navigator.push, never a back button between them. PassportScreen
// injects passportBody/wishlistBody/rankingBody/tripsBody (see its own
// doc comment) — the same constructor-injection seam this app's other
// Supabase-eager screens already use — so the REAL widget is pumped
// directly with fake bodies, no mirror of its build() logic.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/constants/app_colors.dart';
import 'package:michelin_passport/features/passport/passport_screen.dart';

/// A fake subsection body that records how many times it was actually
/// constructed/initialized — proves lazy construction (never built until
/// first visited) and state preservation across repeated tab switches
/// (never rebuilt on a revisit) far more rigorously than a plain Text
/// widget could.
class _CountingBody extends StatefulWidget {
  final String label;
  final ValueNotifier<int> initCount;
  const _CountingBody({required this.label, required this.initCount});

  @override
  State<_CountingBody> createState() => _CountingBodyState();
}

class _CountingBodyState extends State<_CountingBody> {
  @override
  void initState() {
    super.initState();
    widget.initCount.value++;
  }

  @override
  Widget build(BuildContext context) => Text(widget.label);
}

class _PushRecordingObserver extends NavigatorObserver {
  int pushCount = 0;

  @override
  void didPush(Route route, Route? previousRoute) {
    pushCount++;
    super.didPush(route, previousRoute);
  }
}

class _Harness {
  final ValueNotifier<int> passportInits = ValueNotifier(0);
  final ValueNotifier<int> cellarInits = ValueNotifier(0);
  final ValueNotifier<int> wishlistInits = ValueNotifier(0);
  final ValueNotifier<int> rankingInits = ValueNotifier(0);
  final ValueNotifier<int> tripsInits = ValueNotifier(0);
  final observer = _PushRecordingObserver();

  Widget wrap({double width = 390}) => MaterialApp(
    navigatorObservers: [observer],
    home: Scaffold(
      body: SizedBox(
        width: width,
        child: PassportScreen(
          passportBody: _CountingBody(
            label: 'FAKE PASSPORT BODY',
            initCount: passportInits,
          ),
          cellarBody: _CountingBody(
            label: 'FAKE CELLAR BODY',
            initCount: cellarInits,
          ),
          wishlistBody: _CountingBody(
            label: 'FAKE WISHLIST BODY',
            initCount: wishlistInits,
          ),
          rankingBody: _CountingBody(
            label: 'FAKE RANKING BODY',
            initCount: rankingInits,
          ),
          tripsBody: _CountingBody(
            label: 'FAKE TRIPS BODY',
            initCount: tripsInits,
          ),
        ),
      ),
    ),
  );
}

int _activeIndex(WidgetTester tester) =>
    tester.widget<IndexedStack>(find.byType(IndexedStack)).index!;

// The tab bar's own SingleChildScrollView safety net (see
// _PassportLocalTabBar's doc comment) means a tab past the visible edge
// needs scrolling into view before it can be tapped, exactly as a real
// user would need to scroll it — ensureVisible does that.
// A tab by its label: since 2026-12-02 the labels are sentence case, so
// the Passport tab's label is the same text as the page title above it.
Finder _tab(String label) =>
    find.descendant(of: find.byType(InkWell), matching: find.text(label)).first;

Future<void> _tapTab(WidgetTester tester, String label) async {
  final finder = _tab(label);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

void main() {
  group('PassportScreen — Passport default', () {
    testWidgets('shows the header, PASSPORT active, and the passport body — '
        'the other three bodies are not built yet (lazy)', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());

      expect(find.text('Passport'), findsNWidgets(2)); // title and tab
      expect(
        find.text('Your collection of remarkable places.'),
        findsOneWidget,
      );
      expect(find.text('Passport'), findsNWidgets(2)); // title and tab
      expect(find.text('FAKE PASSPORT BODY'), findsOneWidget);
      expect(_activeIndex(tester), 0);

      expect(h.passportInits.value, 1);
      expect(h.wishlistInits.value, 0);
      expect(h.rankingInits.value, 0);
      expect(h.tripsInits.value, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('PassportScreen — subsection switching', () {
    testWidgets('tapping WISHLIST swaps only the content region — the '
        'header and tab bar persist, and no back button ever appears', (
      tester,
    ) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());

      await _tapTab(tester, 'Wishlists');
      await tester.pump();

      expect(
        find.text('Passport'),
        findsNWidgets(2),
      ); // title and tab // header persists
      expect(
        find.text('Your collection of remarkable places.'),
        findsOneWidget,
      );
      expect(
        find.text('Passport'),
        findsNWidgets(2),
      ); // title and tab // tab bar persists
      expect(find.text('Wishlists'), findsOneWidget);
      expect(_activeIndex(tester), 2);
      expect(h.wishlistInits.value, 1);

      expect(find.byType(BackButton), findsNothing);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.byIcon(Icons.arrow_back_ios_rounded), findsNothing);
      expect(
        h.observer.pushCount,
        1,
      ); // only the initial route — never an additional push
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping CELLAR swaps the content region the same way — '
        'no back button, no push', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());

      await _tapTab(tester, 'Cellar');
      await tester.pump();

      expect(find.text('FAKE CELLAR BODY'), findsOneWidget);
      expect(_activeIndex(tester), 1);
      expect(h.cellarInits.value, 1);
      expect(find.byType(BackButton), findsNothing);
      expect(h.observer.pushCount, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping RANKING swaps the content region the same way — '
        'no back button, no push', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());

      await _tapTab(tester, 'Ranking');
      await tester.pump();

      expect(find.text('Passport'), findsNWidgets(2)); // title and tab
      expect(_activeIndex(tester), 3);
      expect(h.rankingInits.value, 1);
      expect(find.byType(BackButton), findsNothing);
      expect(h.observer.pushCount, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping TRIPS swaps the content region the same way — no '
        'back button, no push', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());

      await _tapTab(tester, 'Trips');
      await tester.pump();

      expect(find.text('Passport'), findsNWidgets(2)); // title and tab
      expect(_activeIndex(tester), 4);
      expect(h.tripsInits.value, 1);
      expect(find.byType(BackButton), findsNothing);
      expect(h.observer.pushCount, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('PassportScreen — repeated switching', () {
    testWidgets('switching Passport → Wishlist → Ranking → Trips → Passport '
        '→ Wishlist repeatedly never re-initializes an already-visited '
        'body (state survives), never pushes a route, never duplicates the '
        'header, and never crashes', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());

      for (final label in [
        'Cellar',
        'Wishlists',
        'Ranking',
        'Trips',
        'Passport',
        'Wishlists',
        'Passport',
      ]) {
        await _tapTab(tester, label);
        await tester.pump();
      }

      // Each body was constructed exactly once despite multiple revisits.
      expect(h.passportInits.value, 1);
      expect(h.cellarInits.value, 1);
      expect(h.wishlistInits.value, 1);
      expect(h.rankingInits.value, 1);
      expect(h.tripsInits.value, 1);

      // Ends back on Passport.
      expect(_activeIndex(tester), 0);
      expect(
        find.text('Passport'),
        findsNWidgets(2),
      ); // title and tab // never duplicated
      expect(
        find.text('Your collection of remarkable places.'),
        findsOneWidget,
      );

      expect(h.observer.pushCount, 1); // still just the initial route
      expect(tester.takeException(), isNull);
    });
  });

  group('PassportScreen — local tab bar visual hierarchy', () {
    testWidgets('the active tab is ivory + bold; inactive tabs are muted — '
        'and this swaps correctly when the selection changes', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());

      Text styleOf(String label) => tester.widget<Text>(_tab(label));

      expect(styleOf('Passport').style?.color, AppColors.ivory);
      expect(styleOf('Passport').style?.fontWeight, FontWeight.w600);
      expect(styleOf('Wishlists').style?.color, AppColors.secondaryOnDark);
      expect(styleOf('Wishlists').style?.fontWeight, FontWeight.w500);

      await _tapTab(tester, 'Wishlists');
      await tester.pump();

      expect(styleOf('Wishlists').style?.color, AppColors.ivory);
      expect(styleOf('Wishlists').style?.fontWeight, FontWeight.w600);
      expect(styleOf('Passport').style?.color, AppColors.secondaryOnDark);
      expect(styleOf('Passport').style?.fontWeight, FontWeight.w500);
    });

    for (final width in [320.0, 375.0, 390.0, 430.0]) {
      testWidgets('all five tabs render, in order, no wrapping/overflow at '
          '${width.toInt()}px', (tester) async {
        final h = _Harness();
        await tester.pumpWidget(h.wrap(width: width));

        final labels = ['Passport', 'Cellar', 'Wishlists', 'Ranking', 'Trips'];
        for (final label in labels) {
          expect(_tab(label), findsOneWidget, reason: label);
        }
        final ys = labels.map((l) => tester.getTopLeft(_tab(l)).dy).toSet();
        expect(ys.length, 1, reason: 'all five sit on the same row');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('spreads across the available width rather than clustering '
        'left — the gap between Passport and Trips grows with the '
        'screen width (spaceBetween, not a fixed gap)', (tester) async {
      final h390 = _Harness();
      await tester.pumpWidget(h390.wrap(width: 390));
      final tripsX390 = tester.getTopLeft(find.text('Trips')).dx;

      final h430 = _Harness();
      await tester.pumpWidget(h430.wrap(width: 430));
      final tripsX430 = tester.getTopLeft(find.text('Trips')).dx;

      expect(
        tripsX430,
        greaterThan(tripsX390),
        reason: 'TRIPS should sit further right on a wider screen',
      );
    });
  });

  group('PassportScreen — map action', () {
    testWidgets('the map button is a globe, present and restrained (no '
        'gold)', (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.wrap());
      expect(find.byIcon(Icons.map_outlined), findsNothing);
      final icon = tester.widget<Icon>(find.byIcon(Icons.public_outlined));
      expect(icon.color, isNot(AppColors.gold));
      expect(tester.takeException(), isNull);
    });
  });
}
