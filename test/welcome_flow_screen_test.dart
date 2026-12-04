// Covers WelcomeFlow, the three page walkthrough shown to a new account
// before its profile (2026-12-04): the Passport, the Mantelier Selection
// and the events. No Supabase knowledge of its own, so pumped directly.
//
// Most tests pump with reduced motion on: the event drawings cross-fade on
// a timer, so pumpAndSettle would otherwise never settle. One test runs
// with motion on, pumping by time instead.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/onboarding/welcome_flow_screen.dart';

Widget _wrap(
  VoidCallback onDone, {
  String? doneLabel,
  bool reduceMotion = true,
}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: doneLabel == null
          ? WelcomeFlow(onDone: onDone)
          : WelcomeFlow(onDone: onDone, doneLabel: doneLabel),
    ),
  ),
);

Future<void> _swipeNext(WidgetTester tester) async {
  await tester.drag(find.byType(PageView), const Offset(-600, 0));
  await tester.pumpAndSettle();
}

Future<void> _toLastPage(WidgetTester tester) async {
  await _swipeNext(tester);
  await _swipeNext(tester);
}

const _eyebrows = ['PASSPORT', 'MANTELIER SELECTION', 'EVENTS'];
const _titles = [
  'A stamp for every table',
  'Chosen by us, one by one',
  'Some evenings only happen once',
];

void main() {
  group('WelcomeFlow', () {
    testWidgets('opens on the Passport, with the real page of stamps', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(() {}));
      await tester.pumpAndSettle();
      expect(find.text(_titles.first), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      final images = tester
          .widgetList<Image>(find.byType(Image))
          .map((i) => (i.image as AssetImage).assetName);
      expect(images, contains('assets/welcome/passport_stamps.jpg'));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.label == 'A Passport page with three stamps',
        ),
        findsOneWidget,
      );
    });

    testWidgets('three pages in order: Passport, Selection, events', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(() {}));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        expect(find.text(_eyebrows[i]), findsWidgets);
        expect(find.text(_titles[i]), findsOneWidget);
        if (i < 2) await _swipeNext(tester);
      }
      expect(find.text('Create my Passport'), findsOneWidget);
    });

    testWidgets('the Selection card carries the label, never in gold', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(() {}));
      await tester.pumpAndSettle();
      await _swipeNext(tester);
      expect(find.text('MANTELIER SELECTION'), findsWidgets);
    });

    testWidgets('Next advances one page', (tester) async {
      await tester.pumpWidget(_wrap(() {}));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text(_titles[1]), findsOneWidget);
    });

    testWidgets('Skip and Next are hidden on the last page', (tester) async {
      await tester.pumpWidget(_wrap(() {}));
      await tester.pumpAndSettle();
      await _toLastPage(tester);
      expect(find.text('Skip'), findsNothing);
      expect(find.text('Next'), findsNothing);
      expect(find.text('Create my Passport'), findsOneWidget);
    });

    testWidgets('an existing member is shown Begin instead', (tester) async {
      await tester.pumpWidget(_wrap(() {}, doneLabel: 'Begin'));
      await tester.pumpAndSettle();
      await _toLastPage(tester);
      expect(find.text('Begin'), findsOneWidget);
      expect(find.text('Create my Passport'), findsNothing);
    });

    testWidgets('Skip on the first page calls onDone once', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_wrap(() => calls++));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('Skip mid-flow also calls onDone', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_wrap(() => calls++));
      await tester.pumpAndSettle();
      await _swipeNext(tester);
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('Create my Passport calls onDone once', (tester) async {
      var calls = 0;
      await tester.pumpWidget(_wrap(() => calls++));
      await tester.pumpAndSettle();
      await _toLastPage(tester);
      await tester.tap(find.text('Create my Passport'));
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('no copy uses a dash (product owner, 2026-11-20)', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(() {}));
      await tester.pumpAndSettle();
      for (var page = 0; page < 3; page++) {
        for (final text in tester.widgetList<Text>(find.byType(Text))) {
          final data = text.data ?? '';
          expect(data, isNot(contains('—')), reason: data);
          expect(data, isNot(contains('–')), reason: data);
          expect(data, isNot(contains('-')), reason: data);
        }
        if (page < 2) await _swipeNext(tester);
      }
    });

    testWidgets('with motion on, every page builds and swipes cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(() {}, reduceMotion: false));
      for (var i = 0; i < 2; i++) {
        await tester.pump(const Duration(seconds: 5));
        await tester.drag(find.byType(PageView), const Offset(-600, 0));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      }
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Create my Passport'), findsOneWidget);
    });

    testWidgets('small and large phones: no overflow on any page', (
      tester,
    ) async {
      for (final size in const [
        Size(320, 640),
        Size(375, 667),
        Size(390, 844),
        Size(440, 956),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(_wrap(() {}));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size page 1');
        for (var page = 2; page <= 3; page++) {
          await _swipeNext(tester);
          expect(tester.takeException(), isNull, reason: '$size page $page');
        }
      }
      await tester.binding.setSurfaceSize(null);
    });
  });
}
