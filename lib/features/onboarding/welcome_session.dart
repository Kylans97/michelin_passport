import 'package:flutter/foundation.dart';

/// Which accounts went through the walkthrough before their profile in
/// this run of the app (2026-12-04). A new account sees the walkthrough
/// in ProfileSetupGate, before it is asked its name; OnboardingGate, which
/// sits below and would otherwise show the walkthrough a second time, then
/// goes straight to the profile step. In memory only: has_seen_welcome is
/// the lasting record, written when the walkthrough ends.
class WelcomeSession {
  WelcomeSession._();

  static final _walkedThrough = <String>{};

  static void markWalkedThrough(String userId) => _walkedThrough.add(userId);

  static bool walkedThrough(String userId) => _walkedThrough.contains(userId);

  @visibleForTesting
  static void reset() => _walkedThrough.clear();
}
