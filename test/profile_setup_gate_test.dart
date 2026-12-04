// Covers the order a new account goes through since 2026-12-04: first the
// three page walkthrough, then the profile setup, then (in OnboardingGate)
// the profile step, never the walkthrough a second time.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/auth/profile_setup_gate.dart';
import 'package:michelin_passport/features/auth/profile_setup_screen.dart';
import 'package:michelin_passport/features/claims/pending_claim.dart';
import 'package:michelin_passport/features/onboarding/onboarding_gate.dart';
import 'package:michelin_passport/features/onboarding/welcome_flow_screen.dart';
import 'package:michelin_passport/features/onboarding/welcome_session.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: child,
    ),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

void main() {
  setUp(WelcomeSession.reset);
  tearDown(() => PendingClaim.instance.waiting.value = false);

  testWidgets('a new account sees the walkthrough before the setup', (
    tester,
  ) async {
    final marked = <String>[];
    await tester.pumpWidget(
      _wrap(
        ProfileSetupGate(
          userId: 'new-1',
          needsSetup: (_) async => true,
          hasSeenWelcome: (_) async => false,
          markWelcomeSeen: (id) async => marked.add(id),
          child: const Text('App'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byType(WelcomeFlow), findsOneWidget);
    expect(find.byType(ProfileSetupScreen), findsNothing);

    await tester.tap(find.text('Skip'));
    await _settle(tester);
    expect(find.byType(WelcomeFlow), findsNothing);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
    expect(marked, ['new-1']);
    expect(WelcomeSession.walkedThrough('new-1'), isTrue);
  });

  testWidgets('an account that saw the walkthrough goes straight to the '
      'setup', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ProfileSetupGate(
          userId: 'back-1',
          needsSetup: (_) async => true,
          hasSeenWelcome: (_) async => true,
          child: const Text('App'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byType(WelcomeFlow), findsNothing);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
  });

  testWidgets('a failed read skips the walkthrough rather than repeat it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        ProfileSetupGate(
          userId: 'x',
          needsSetup: (_) async => true,
          hasSeenWelcome: (_) async => throw Exception('offline'),
          child: const Text('App'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byType(WelcomeFlow), findsNothing);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
  });

  testWidgets('someone who came for a venue claim skips the walkthrough', (
    tester,
  ) async {
    PendingClaim.instance.waiting.value = true;
    await tester.pumpWidget(
      _wrap(
        ProfileSetupGate(
          userId: 'venue-1',
          needsSetup: (_) async => true,
          hasSeenWelcome: (_) async => false,
          pendingClaim: PendingClaim.instance,
          child: const Text('App'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byType(WelcomeFlow), findsNothing);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
  });

  testWidgets('an account with a username never sees either here', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        ProfileSetupGate(
          userId: 'member-1',
          needsSetup: (_) async => false,
          hasSeenWelcome: (_) async => false,
          child: const Text('App'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('App'), findsOneWidget);
    expect(find.byType(WelcomeFlow), findsNothing);
  });

  testWidgets('after the setup, OnboardingGate goes to the profile step, '
      'not the walkthrough again', (tester) async {
    WelcomeSession.markWalkedThrough('new-2');
    await tester.pumpWidget(
      _wrap(
        OnboardingGate(
          userId: 'new-2',
          // Already marked seen by the walkthrough; the session wins.
          hasSeenWelcome: (_) async => true,
          profileStep: (onDone) =>
              TextButton(onPressed: onDone, child: const Text('Profile step')),
          askForNotifications: (_) async {},
          child: const Text('App'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byType(WelcomeFlow), findsNothing);
    expect(find.text('Profile step'), findsOneWidget);
    await tester.tap(find.text('Profile step'));
    await _settle(tester);
    expect(find.text('App'), findsOneWidget);
  });
}
