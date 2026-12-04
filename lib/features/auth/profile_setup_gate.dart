import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/branded_splash.dart';
import '../../data/repositories/profile_repository.dart';
import '../claims/pending_claim.dart';
import '../onboarding/welcome_flow_screen.dart';
import '../onboarding/welcome_session.dart';
import 'profile_setup_screen.dart';

/// Between sign-in and the app: an account made with Apple or an email
/// code has no username yet, so it is set up here. Since 2026-12-04 a new
/// account first sees the three page walkthrough ([WelcomeFlow]: the
/// Passport, the Mantelier Selection, the events) and only then
/// [ProfileSetupScreen] (product owner: "I don't want to immediately ask
/// for all their information ... I first want to show them 3 key
/// features ... after that have people fill in their profile"). The
/// walkthrough is left out for an account that has already seen it, and
/// for someone who came for a venue claim, as OnboardingGate does.
/// When a check itself fails the app opens anyway (the Profile tab still
/// offers to choose a username); a member is never locked out by a read.
class ProfileSetupGate extends StatefulWidget {
  const ProfileSetupGate({
    super.key,
    required this.userId,
    required this.child,
    this.suggestedName,
    this.needsSetup,
    this.hasSeenWelcome,
    this.markWelcomeSeen,
    this.pendingClaim,
  });

  final String userId;
  final Widget child;
  final String? suggestedName;
  final Future<bool> Function(String userId)? needsSetup;

  /// Test seams for has_seen_welcome; default to [ProfileRepository].
  final Future<bool> Function(String userId)? hasSeenWelcome;
  final Future<void> Function(String userId)? markWelcomeSeen;

  /// Test seam; defaults to [PendingClaim.instance].
  final PendingClaim? pendingClaim;

  @override
  State<ProfileSetupGate> createState() => _ProfileSetupGateState();
}

class _ProfileSetupGateState extends State<ProfileSetupGate> {
  bool? _needsSetup;
  bool _walkthrough = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void didUpdateWidget(covariant ProfileSetupGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId) _check();
  }

  Future<void> _check() async {
    final userId = widget.userId;
    setState(() {
      _needsSetup = null;
      _walkthrough = false;
    });
    ProfileRepository repo() => ProfileRepository(Supabase.instance.client);
    bool needs;
    try {
      needs =
          await (widget.needsSetup ??
              (id) => repo().needsProfileSetup(userId: id))(userId);
    } catch (_) {
      needs = false;
    }
    var walkthrough = false;
    if (needs &&
        !(widget.pendingClaim ?? PendingClaim.instance).waiting.value) {
      try {
        walkthrough =
            !await (widget.hasSeenWelcome ??
                (id) => repo().hasSeenWelcome(userId: id))(userId);
      } catch (_) {
        // Unknown: straight to the setup rather than risk showing the
        // walkthrough twice.
      }
    }
    if (!mounted || userId != widget.userId) return;
    setState(() {
      _needsSetup = needs;
      _walkthrough = walkthrough;
    });
  }

  // Written as the walkthrough ends, so it is not shown again even if the
  // member leaves during the setup; best effort, never blocking.
  void _walkthroughDone() {
    final userId = widget.userId;
    WelcomeSession.markWalkedThrough(userId);
    setState(() => _walkthrough = false);
    final mark =
        widget.markWelcomeSeen ??
        (id) => ProfileRepository(
          Supabase.instance.client,
        ).markWelcomeSeen(userId: id);
    mark(userId).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final needs = _needsSetup;
    if (needs == null) return const BrandedSplash();
    if (!needs) return widget.child;
    if (_walkthrough) return WelcomeFlow(onDone: _walkthroughDone);
    return ProfileSetupScreen(
      userId: widget.userId,
      suggestedName: widget.suggestedName,
      onSaved: () => setState(() => _needsSetup = false),
    );
  }
}
