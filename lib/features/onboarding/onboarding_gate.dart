import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/branded_splash.dart';
import '../../data/repositories/profile_repository.dart';
import '../claims/pending_claim.dart';
import '../notifications/push_prompt_sheet.dart';
import '../notifications/push_service.dart';
import 'welcome_profile_step.dart';
import 'welcome_flow_screen.dart';
import 'welcome_session.dart';

/// Sits between AuthGate and the real app — AuthGate only cares about
/// "is there a session"; this is specifically about "has THIS signed-in
/// account completed the first-run welcome flow", kept separate rather
/// than folded into AuthGate's own sticky-state tracking (which already
/// juggles password recovery) to keep each widget's job narrow.
///
/// [hasSeenWelcome]/[markWelcomeSeen]/[welcomeGreeting] are optional DI seams (same
/// constructor-injection convention as every other Supabase-backed screen
/// in this app) defaulting to real ProfileRepository-backed calls.
class OnboardingGate extends StatefulWidget {
  final String userId;
  final Widget child;
  final Future<bool> Function(String userId)? hasSeenWelcome;
  final Future<void> Function(String userId)? markWelcomeSeen;

  /// The first name and member number for the flow's last page, the
  /// member's own Passport cover. Fetched only once the flow is known to
  /// be needed, while the member is still on the first pages.
  final Future<WelcomeGreeting> Function(String userId)? welcomeGreeting;

  /// Someone who arrived from the website's venue guide goes to the venue
  /// explainer (ClaimLinkGate) instead of the guests' welcome flow, which
  /// is then marked seen (product owner, 2026-11-25). Test seam; defaults
  /// to [PendingClaim.instance].
  final PendingClaim? pendingClaim;

  /// Offers notifications once the welcome flow is done (product owner,
  /// 2026-11-30). Test seam; defaults to [PushService.askAfter] with a
  /// [WelcomePrompt], which shows nothing if iOS was already asked or the
  /// sheet already answered.
  final Future<void> Function(BuildContext context)? askForNotifications;

  /// The profile step after the welcome pages (2026-12-01). Test seam;
  /// defaults to [WelcomeProfileStep].
  final Widget Function(VoidCallback onDone)? profileStep;

  const OnboardingGate({
    super.key,
    required this.userId,
    required this.child,
    this.hasSeenWelcome,
    this.markWelcomeSeen,
    this.welcomeGreeting,
    this.pendingClaim,
    this.askForNotifications,
    this.profileStep,
  });

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  // null = still checking (BrandedSplash shown, same "waiting" visual
  // AuthGate uses for its own first-auth-event gap).
  bool? _needsWelcome;
  // After the welcome pages: the profile step, then the app.
  bool _profileStep = false;
  WelcomeGreeting _greeting = const WelcomeGreeting();

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void didUpdateWidget(covariant OnboardingGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A different account signed in on the same device (shared device,
    // sign-out then a different sign-in) — re-check for the NEW user
    // rather than keep showing whatever the previous account's result was.
    if (widget.userId != oldWidget.userId) _check();
  }

  Future<void> _check() async {
    final userId = widget.userId;
    setState(() {
      _needsWelcome = null;
      _profileStep = false;
      _greeting = const WelcomeGreeting();
    });
    // Walked through the three pages a moment ago, before the profile
    // setup (ProfileSetupGate): on to the profile step, not the pages
    // again.
    if (WelcomeSession.walkedThrough(userId)) {
      setState(() {
        _needsWelcome = true;
        _profileStep = true;
      });
      _loadGreeting(userId);
      return;
    }
    final fetch =
        widget.hasSeenWelcome ??
        (id) => ProfileRepository(
          Supabase.instance.client,
        ).hasSeenWelcome(userId: id);
    // A flaky fetch must never permanently block the whole app behind the
    // splash — default to "already seen" (skip the flow) on failure. The
    // opposite failure mode (showing the welcome flow again to someone who
    // already saw it, on the rare occasion this happens to error) is a
    // minor annoyance; blocking app entry outright would not be.
    bool seen;
    try {
      seen = await fetch(userId);
    } catch (_) {
      seen = true;
    }
    if (!mounted || userId != widget.userId) return; // stale response guard
    if (!seen && (widget.pendingClaim ?? PendingClaim.instance).waiting.value) {
      // Came for the claim: the explainer opens over the app instead.
      setState(() => _needsWelcome = false);
      _markSeen();
      return;
    }
    setState(() => _needsWelcome = !seen);
    if (!seen) _loadGreeting(userId);
  }

  // Best effort: without it the last page still works, it just says "Your
  // Passport is ready" and the cover's "NO. —" instead of a name and
  // number. Never blocks or delays the flow itself.
  Future<void> _loadGreeting(String userId) async {
    final fetch =
        widget.welcomeGreeting ??
        (id) => ProfileRepository(
          Supabase.instance.client,
        ).getWelcomeGreeting(userId: id);
    try {
      final greeting = await fetch(userId);
      if (!mounted || userId != widget.userId) return;
      setState(() => _greeting = greeting);
    } catch (_) {
      // Swallowed deliberately — see above.
    }
  }

  // Marked seen as the pages end, so a member who leaves on the profile
  // step is not shown the pages again.
  Future<void> _onDone() async {
    await _markSeen();
    if (!mounted) return;
    setState(() => _profileStep = true);
  }

  void _onProfileDone() {
    if (!mounted) return;
    setState(() {
      _profileStep = false;
      _needsWelcome = false;
    });
    // Over the app's first frame, not over the last welcome page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ask =
          widget.askForNotifications ??
          (context) =>
              PushService.instance.askAfter(context, const WelcomePrompt());
      ask(context);
    });
  }

  Future<void> _markSeen() async {
    final mark =
        widget.markWelcomeSeen ??
        (id) => ProfileRepository(
          Supabase.instance.client,
        ).markWelcomeSeen(userId: id);
    // Same reasoning as the fetch above: if the write fails, still let the
    // person into the app rather than trap them on the welcome flow — the
    // worst case is seeing it again next launch, not being unable to
    // proceed at all.
    try {
      await mark(widget.userId);
    } catch (_) {
      // Swallowed deliberately — see above.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_needsWelcome == null) return const BrandedSplash();
    if (_needsWelcome! && _profileStep) {
      return widget.profileStep?.call(_onProfileDone) ??
          WelcomeProfileStep(
            userId: widget.userId,
            firstName: _greeting.firstName,
            onDone: _onProfileDone,
          );
    }
    if (_needsWelcome!) {
      return WelcomeFlow(onDone: _onDone, doneLabel: 'Begin');
    }
    return widget.child;
  }
}
