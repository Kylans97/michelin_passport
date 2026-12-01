// Covers OnboardingGate — the layer between AuthGate and the real app that
// decides whether THIS signed-in account still needs the first-run welcome
// flow. hasSeenWelcome/markWelcomeSeen are constructor-injected (same
// convention as every other Supabase-backed screen in this app), so the
// REAL widget is pumped directly.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/profile_repository.dart'
    show WelcomeGreeting;
import 'package:michelin_passport/features/onboarding/onboarding_gate.dart';
import 'package:michelin_passport/features/onboarding/welcome_flow_screen.dart';
import 'package:michelin_passport/features/onboarding/welcome_profile_step.dart';

Widget _wrap(Widget child) => MaterialApp(home: child);

void main() {
  group('OnboardingGate', () {
    testWidgets('shows the branded splash while the check is pending', (
      tester,
    ) async {
      // A Completer that's never completed, not Future.delayed — a real
      // Timer left pending when the test tears down its widget tree trips
      // flutter_test's own "Timer is still pending" assertion; an
      // uncompleted Future involves no Timer at all.
      final neverResolves = Completer<bool>();
      addTearDown(() => neverResolves.complete(true));
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) => neverResolves.future,
            child: const Text('App'),
          ),
        ),
      );
      // One pump only — the fetch above deliberately never resolves
      // within it, and BrandedSplash's own spinner animates forever, so
      // pumpAndSettle would never terminate here.
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('App'), findsNothing);
      expect(find.byType(WelcomeFlow), findsNothing);
    });

    testWidgets('an account that has already seen the welcome flow goes '
        'straight to the app, never WelcomeFlow', (tester) async {
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) async => true,
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('App'), findsOneWidget);
      expect(find.byType(WelcomeFlow), findsNothing);
    });

    testWidgets('an account that has NOT seen it shows WelcomeFlow, not '
        'the app', (tester) async {
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) async => false,
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(WelcomeFlow), findsOneWidget);
      expect(find.text('App'), findsNothing);
    });

    testWidgets('the greeting is fetched for the same userId and handed '
        'to WelcomeFlow', (tester) async {
      final fetchedFor = <String>[];
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-7',
            hasSeenWelcome: (id) async => false,
            welcomeGreeting: (id) async {
              fetchedFor.add(id);
              return const WelcomeGreeting(
                firstName: 'Sophie',
                memberNumber: 128,
              );
            },
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      final flow = tester.widget<WelcomeFlow>(find.byType(WelcomeFlow));
      expect(fetchedFor, ['user-7']);
      expect(flow.firstName, 'Sophie');
      expect(flow.memberNumber, 128);
    });

    testWidgets('a greeting failure still shows WelcomeFlow, without a '
        'name or number', (tester) async {
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) async => false,
            welcomeGreeting: (id) async => throw Exception('network error'),
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      final flow = tester.widget<WelcomeFlow>(find.byType(WelcomeFlow));
      expect(flow.firstName, isNull);
      expect(flow.memberNumber, isNull);
    });

    testWidgets('an account that has already seen it never fetches the '
        'greeting', (tester) async {
      var fetches = 0;
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) async => true,
            welcomeGreeting: (id) async {
              fetches++;
              return const WelcomeGreeting();
            },
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(fetches, 0);
    });

    testWidgets('completing WelcomeFlow calls markWelcomeSeen with the '
        'right userId, then shows the app', (tester) async {
      final markedFor = <String>[];
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-42',
            hasSeenWelcome: (id) async => false,
            markWelcomeSeen: (id) async => markedFor.add(id),
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(WelcomeFlow), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump();
      // Then the profile step (2026-12-01), skipped too.
      expect(find.byType(WelcomeProfileStep), findsOneWidget);
      await tester.tap(find.text('Skip for now'));
      await tester.pump();
      await tester.pump();

      expect(markedFor, ['user-42']);
      expect(find.text('App'), findsOneWidget);
      expect(find.byType(WelcomeFlow), findsNothing);
    });

    testWidgets('finishing the welcome flow offers notifications once, over '
        'the app', (tester) async {
      var asked = 0;
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-42',
            hasSeenWelcome: (id) async => false,
            markWelcomeSeen: (id) async {},
            askForNotifications: (_) async => asked++,
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(asked, 0);

      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump();
      // Then the profile step (2026-12-01), skipped too.
      expect(find.byType(WelcomeProfileStep), findsOneWidget);
      await tester.tap(find.text('Skip for now'));
      await tester.pump();
      await tester.pump();
      expect(find.text('App'), findsOneWidget);
      expect(asked, 1);
    });

    testWidgets('an account that already saw the welcome flow is not asked '
        'here', (tester) async {
      var asked = 0;
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) async => true,
            askForNotifications: (_) async => asked++,
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('App'), findsOneWidget);
      expect(asked, 0);
    });

    testWidgets('a fetch failure defaults to "already seen" rather than '
        'permanently blocking app entry behind the splash', (tester) async {
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) async => throw Exception('network error'),
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('App'), findsOneWidget);
      expect(find.byType(WelcomeFlow), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a markWelcomeSeen failure still lets the person into the '
        'app rather than trapping them on WelcomeFlow', (tester) async {
      await tester.pumpWidget(
        _wrap(
          OnboardingGate(
            userId: 'user-1',
            hasSeenWelcome: (id) async => false,
            markWelcomeSeen: (id) async => throw Exception('network error'),
            child: const Text('App'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(WelcomeFlow), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump();
      // Then the profile step (2026-12-01), skipped too.
      expect(find.byType(WelcomeProfileStep), findsOneWidget);
      await tester.tap(find.text('Skip for now'));
      await tester.pump();
      await tester.pump();

      expect(find.text('App'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a different userId (e.g. a different account signing in '
        'on the same device) triggers a fresh check', (tester) async {
      final checkedIds = <String>[];
      Widget build(String userId) => _wrap(
        OnboardingGate(
          userId: userId,
          hasSeenWelcome: (id) async {
            checkedIds.add(id);
            return id == 'user-1'; // user-1 already seen, user-2 has not
          },
          child: const Text('App'),
        ),
      );

      await tester.pumpWidget(build('user-1'));
      await tester.pump();
      await tester.pump();
      expect(find.text('App'), findsOneWidget);

      await tester.pumpWidget(build('user-2'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(WelcomeFlow), findsOneWidget);
      expect(checkedIds, ['user-1', 'user-2']);
    });
  });

  group('WelcomeProfileStep', () {
    Future<void> pumpStep(
      WidgetTester tester, {
      required VoidCallback onDone,
      required WelcomeDetailsSaver save,
    }) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          WelcomeProfileStep(
            userId: 'user-1',
            firstName: 'Kylan',
            onDone: onDone,
            save: save,
            loadCuisineNames: () async => {
              'japanese': 'Japanese',
              'seasonal-farm': 'Seasonal & farm-to-table',
            },
            pickPhoto: (_) async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('saves where you live, interests and cuisines, then goes on', (
      tester,
    ) async {
      var done = 0;
      Map<String, Object?>? saved;
      await pumpStep(
        tester,
        onDone: () => done++,
        save: ({livesIn, required interests, required cuisineFamilies}) async {
          saved = {
            'livesIn': livesIn,
            'interests': interests,
            'cuisines': cuisineFamilies,
          };
        },
      );
      expect(find.text('Make it yours'), findsOneWidget);
      expect(
        find.text('So friends recognise you when you send a request.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Add a photo'));
      await tester.pumpAndSettle();
      expect(find.text('Photo added'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Amsterdam');
      await tester.scrollUntilVisible(
        find.text('Fine dining'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Fine dining'));
      await tester.scrollUntilVisible(
        find.text('Japanese'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Japanese'));
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(saved, {
        'livesIn': 'Amsterdam',
        'interests': ['fine_dining'],
        'cuisines': ['japanese'],
      });
      expect(done, 1);
    });

    testWidgets('Continue with nothing chosen saves nothing; Skip for now '
        'goes on', (tester) async {
      var done = 0;
      var saves = 0;
      await pumpStep(
        tester,
        onDone: () => done++,
        save: ({livesIn, required interests, required cuisineFamilies}) async =>
            saves++,
      );
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(saves, 0);
      expect(done, 1);
      await tester.tap(find.text('Skip for now'));
      await tester.pump();
      expect(done, 2);
    });
  });
}
