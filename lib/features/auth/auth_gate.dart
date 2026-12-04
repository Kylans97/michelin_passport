import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/branded_splash.dart';
import '../../data/repositories/two_step_repository.dart';
import '../claims/claim_link_gate.dart';
import '../lists/pending_list_link.dart';
import '../invites/invite_link_gate.dart';
import '../onboarding/onboarding_gate.dart';
import 'auth_link_notice.dart';
import 'login_screen.dart';
import 'profile_setup_gate.dart';
import 'reset_password_screen.dart';
import 'two_step_sign_in_screen.dart';

// AuthGate listens to Supabase's auth state stream and shows the main app
// (behind OnboardingGate — see below), the login screen, or — mid password
// recovery — ResetPasswordScreen.
//
// A StatefulWidget with its own subscription, not a StreamBuilder, because
// "are we mid password recovery" has to survive events that aren't
// passwordRecovery itself. A recovery link leaves a real (if short-lived)
// session behind, and Supabase auto-refreshes it while the app is open —
// that later tokenRefreshed event would be the STREAM's latest value the
// moment it fires. A StreamBuilder keyed on "the latest event" would read
// that as "back to normal" and drop the person into the main app before
// they've actually set a new password. _passwordRecoveryPending is set by
// passwordRecovery and cleared only by signedOut (which
// completePasswordRecovery's own explicit sign-out triggers once the flow
// actually finishes) — nothing in between resets it.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.child,
    this.authStateChanges,
    this.hasSeenWelcome,
    this.markWelcomeSeen,
    this.needsTwoStep,
    this.twoStepRepository,
    this.needsProfileSetup,
  });

  // The main app scaffold — shown (via OnboardingGate) when a session is
  // active and no password recovery is in progress.
  final Widget child;

  // Defaults to the real Supabase.instance.client.auth.onAuthStateChange —
  // same constructor-injection convention as every other auth-adjacent
  // screen in this app. Overridden in tests with a plain StreamController
  // so the sticky passwordRecovery-vs-tokenRefreshed logic above can be
  // driven directly, without reaching into gotrue's own @internal
  // notifyAllSubscribers to fake a stream event.
  final Stream<AuthState>? authStateChanges;

  // Pure pass-through to the OnboardingGate this class renders once a
  // session exists — AuthGate itself has no opinion on welcome-flow state,
  // this only exists so a test can drive a signedIn session all the way to
  // `child` without OnboardingGate falling back to a real
  // ProfileRepository/Supabase.instance call.
  final Future<bool> Function(String userId)? hasSeenWelcome;
  final Future<void> Function(String userId)? markWelcomeSeen;

  // Whether a session still owes its two-step code. Defaults to
  // sessionNeedsTwoStep (read from the token and the user's factors);
  // overridable so a test can drive the code step without a real JWT.
  final bool Function(Session session)? needsTwoStep;
  final TwoStepRepository? twoStepRepository;

  /// Test seam for ProfileSetupGate; defaults to the profile's username.
  final Future<bool> Function(String userId)? needsProfileSetup;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _subscription;

  // Mirrors StreamBuilder's own ConnectionState.waiting — true until the
  // stream's first event arrives (SupabaseAuth always emits one, either a
  // restored session or initialSession, very shortly after app start).
  bool _hasEvent = false;
  Session? _session;
  bool _passwordRecoveryPending = false;

  // Set when an emailed link opened the app but didn't produce a session —
  // supabase_flutter reports that only as an error on this same stream
  // (see auth_link_notice.dart). Without a handler here the error went
  // nowhere and the person was left on a silent LoginScreen, after a link
  // that had in fact confirmed their account. Cleared by the next session.
  AuthLinkNotice? _linkNotice;

  @override
  void initState() {
    super.initState();
    final stream =
        widget.authStateChanges ??
        Supabase.instance.client.auth.onAuthStateChange;
    _subscription = stream.listen(
      (data) {
        setState(() {
          _hasEvent = true;
          _session = data.session;
          switch (data.event) {
            case AuthChangeEvent.passwordRecovery:
              _passwordRecoveryPending = true;
            case AuthChangeEvent.signedOut:
              _passwordRecoveryPending = false;
            default:
              break;
          }
          if (data.session != null) _linkNotice = null;
        });
      },
      onError: (Object error) {
        final notice = authLinkNoticeFor(error);
        if (notice == null || !mounted) return;
        setState(() => _linkNotice = notice);
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasEvent) return const BrandedSplash();
    if (_passwordRecoveryPending && _session != null) {
      return const ResetPasswordScreen();
    }
    final session = _session;
    if (session == null) return LoginScreen(notice: _linkNotice?.message);
    // Two-step sign-in: a password alone is aal1. Until the code raises the
    // session to aal2, nothing of the app is shown. The verify call emits
    // mfaChallengeVerified with the new session, which lands back here.
    if ((widget.needsTwoStep ?? sessionNeedsTwoStep)(session)) {
      return TwoStepSignInScreen(repository: widget.twoStepRepository);
    }
    // OnboardingGate owns "has THIS account completed the welcome flow" —
    // a separate concern from auth state, kept out of this class so it
    // doesn't grow a third sticky flag alongside password recovery.
    return ProfileSetupGate(
      userId: session.user.id,
      suggestedName: session.user.userMetadata?['apple_name'] as String?,
      needsSetup: widget.needsProfileSetup,
      hasSeenWelcome: widget.hasSeenWelcome,
      markWelcomeSeen: widget.markWelcomeSeen,
      // An invitation link waiting on this phone opens first: for a new
      // member right after "Your Passport is ready", before the welcome
      // flow (20261101670000).
      child: InviteLinkGate(
        // A venue guide arrival opens the venue explainer the same way,
        // and OnboardingGate then leaves the guests' welcome flow out.
        child: ClaimLinkGate(
          // A shared list's link (mantelier.app/l/, 20261102100000)
          // opens that list on top, the same way.
          child: MemberListLinkGate(
            child: OnboardingGate(
              userId: session.user.id,
              hasSeenWelcome: widget.hasSeenWelcome,
              markWelcomeSeen: widget.markWelcomeSeen,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
