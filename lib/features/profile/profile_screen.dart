import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import '../guides/widgets/guide_cuisine_filter.dart'
    show loadGuideCuisineCatalogue;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/repositories/journey_repository.dart'
    show JourneyRepository, JourneyTravelEntry;
import '../../data/repositories/vineyard_repository.dart';
import '../../models/vineyard_visit.dart';
import '../../data/repositories/editor_note_repository.dart';
import '../../data/repositories/member_instagram_repository.dart';
import '../../data/repositories/member_social_repository.dart';
import '../../data/repositories/travel_plans_repository.dart';
import '../../models/member_travel_plan.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/utils/username_rules.dart';
import '../../core/widgets/country_picker_sheet.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/cs_picker_field.dart';
import '../../core/widgets/cs_text_field.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/event_confirmed_attendance_repository.dart';
import '../../data/repositories/friendship_repository.dart';
import '../../data/repositories/notifications_repository.dart';
import '../../data/repositories/profile_private_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/review_repository.dart';
import '../../data/repositories/venue_manager_repository.dart';
import '../../data/repositories/visited_repository.dart';
import '../../models/managed_venue.dart';
import '../../models/user_profile.dart';
import '../../models/venue_country.dart';
import '../../models/venue_entry.dart';
import '../claims/claim_venue_screen.dart';
import '../friends/friends_screen.dart';
import '../notifications/notifications_screen.dart';
import '../review/member_insights_screen.dart';
import '../review/review_queue_screen.dart';
import 'change_avatar_sheet.dart';
import 'change_password_screen.dart';
import 'sign_in_methods_screen.dart';
import 'delete_account_screen.dart';
import 'journey_card.dart';
import 'journey_metrics.dart';
import 'my_venues_screen.dart';
import 'privacy_settings_screen.dart';
import '../notifications/push_service.dart';
import 'widgets/independence_note.dart';
import 'widgets/favourite_pickers.dart';
import '../../data/repositories/hotel_repository.dart';
import '../../data/repositories/restaurant_repository.dart';
import '../../models/passport_venue.dart';
import '../friends/widgets/member_profile_hero.dart';

/// My Profile — PROFILE UI REDESIGN V1.
///
/// Profile answers "who am I and what is the shape of my overall
/// journey" — deliberately distinct from Passport's own "what have I
/// collected/visited/rated/planned" AND from Passport's own per-category
/// Restaurants/Hotels/Events filtering — so Your Journey below is a
/// compact TOTAL summary (Places/Countries only; see
/// `journey_metrics.dart` for the exact, audited definition of each),
/// never a restatement of anything Passport already shows in detail.
///
/// Dark editorial canvas, matching Explore/Guides/Trips/Auth. Root tab
/// screen (reached via bottom navigation) — no back button, matching
/// Passport/Explore/Rankings/Wishlist's own root-tab treatment.
///
/// The previous version of this screen also rendered a tier badge,
/// "Community Stats" (tier distribution), and "Trophies" — all three
/// depended on database views/tables (`user_tiers`, `tier_stats`,
/// `trophies`, `user_trophies`) that were dropped when the production
/// schema was rebuilt and never recreated; those sections were removed
/// (not hidden) in an earlier pass and stay removed here.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _authRepo = AuthRepository(Supabase.instance.client);
  late final _visitedRepo = VisitedRepository(Supabase.instance.client);
  late final _profileRepo = ProfileRepository(Supabase.instance.client);
  late final _friendshipRepo = FriendshipRepository(Supabase.instance.client);
  late final _notificationsRepo = NotificationsRepository(
    Supabase.instance.client,
  );
  late final _eventAttendanceRepo = EventConfirmedAttendanceRepository(
    Supabase.instance.client,
  );
  late final _venueManagerRepo = VenueManagerRepository(
    Supabase.instance.client,
  );

  late Future<UserProfile> _profileFuture;
  // The same photo at full stored size, for the hero across the top.
  late Future<String?> _heroUrlFuture;
  late Future<JourneyMetrics> _journeyFuture;
  late Future<_FriendsSummary> _friendsSummaryFuture;
  late Future<int> _unreadNotificationCountFuture;
  // Drives the "My venues" row's own visibility (see build()) — never
  // shown to the other twelve accounts who manage nothing. Reuses the
  // same list MyVenuesScreen itself will independently fetch when
  // opened, rather than adding a separate count-only repository method
  // purely to decorate this row — mirrors _friendsSummaryFuture's own
  // stated reasoning just above.
  late Future<List<ManagedVenue>> _managedVenuesFuture;

  // Admins only (20261017120000): the Review row and how much is waiting.
  // Null when the user is not an admin, so the row stays hidden; any
  // failure reads the same way.
  late final _reviewRepo = ReviewRepository(Supabase.instance.client);
  late Future<int?> _reviewCountFuture;

  Future<int?> _loadReviewCount() async {
    if (!await _reviewRepo.isAdmin()) return null;
    // Hottest places waiting for an editor's note count too
    // (20261102150000); loadTasks is empty on any failure.
    final tasks = await EditorNoteRepository(
      Supabase.instance.client,
    ).loadTasks();
    try {
      return (await _reviewRepo.loadQueue()).length + tasks.length;
    } catch (_) {
      return tasks.length;
    }
  }

  // Loaded once, not re-fetched on pull-to-refresh (_load) — the running
  // build's own version/build number can't change at runtime.
  late final Future<PackageInfo> _packageInfoFuture =
      PackageInfo.fromPlatform();

  final String _uid = Supabase.instance.client.auth.currentUser?.id ?? '';

  // Your about fields (20261101920000), shown under your name as other
  // members see them. Best effort; empty hides the block.
  MemberAbout _myAbout = MemberAbout.empty;
  // Favourites and Instagram (20261102160000, 20261101900000), shown the
  // same way. Best effort; empty hides the section.
  MemberFavourites _myFavourites = MemberFavourites.empty;
  MemberChannels _myChannels = MemberChannels.empty;
  String? _myInstagram;
  // The trips you show to friends (20261102270000), as they see them.
  List<MemberTravelPlan> _myTravelPlans = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    MemberSocialRepository(Supabase.instance.client)
        .myAbout(_uid)
        .then((a) {
          if (mounted) setState(() => _myAbout = a);
        })
        .catchError((_) {});
    MemberSocialRepository(Supabase.instance.client)
        .myProfileExtras(_uid)
        .then((x) {
          if (mounted) {
            setState(() {
              _myFavourites = x.favourites;
              _myChannels = x.channels;
            });
          }
        })
        .catchError((_) {});
    MemberInstagramRepository(Supabase.instance.client)
        .mine(_uid)
        .then((h) {
          if (mounted) setState(() => _myInstagram = h);
        })
        .catchError((_) {});
    TravelPlansRepository(Supabase.instance.client)
        .memberPlans(_uid)
        .then((p) {
          if (mounted) setState(() => _myTravelPlans = p);
        })
        .catchError((_) {});
    setState(() {
      // One Passport load feeds both the profile's Journey Stats and the
      // journey card below.
      final passportVenues = _visitedRepo.loadPassportVenues(_uid);
      _profileFuture = passportVenues.then(
        (entries) => _profileRepo.getProfile(
          userId: _uid,
          visited: visitedRestaurantsOf(entries),
        ),
      );

      // Chained off the profile load — avatarPath is only known once the
      // profile row itself has loaded. resolveAvatarUrl returns null
      // (no network call) when there's nothing to resolve, so this stays
      // cheap for every member who hasn't set a photo yet.
      _heroUrlFuture = _profileFuture.then(
        (profile) =>
            _profileRepo.resolveAvatarUrl(profile.avatarPath, fullSize: true),
      );

      // Places = restaurants + hotels + confirmed-attendance events
      // combined (see journey_metrics.dart) — just these same two lists,
      // no Trips query needed anymore now the card no longer shows one.
      _journeyFuture =
          Future.wait<Object>([
            passportVenues,
            _eventAttendanceRepo.loadPassportEventAttendance(_uid),
            // Estates and journeys never fail the card, as in the
            // Passport's own loader.
            VineyardRepository(Supabase.instance.client)
                .loadPassportVineyardVisits(_uid)
                .catchError((Object _) => <VineyardVisitEntry>[]),
            JourneyRepository(Supabase.instance.client)
                .loadPassportJourneyTravels(_uid)
                .catchError((Object _) => <JourneyTravelEntry>[]),
          ]).then(
            (results) => computeJourneyMetrics(
              passportVenues: results[0] as List<VenueEntry>,
              confirmedEventAttendance:
                  results[1] as List<EventAttendanceEntry>,
              vineyardVisits: results[2] as List<VineyardVisitEntry>,
              journeyTravels: results[3] as List<JourneyTravelEntry>,
            ),
          );

      // Genuinely cheap and already-needed data (the Friends screen itself
      // fetches the same two lists) — not a new aggregate query invented
      // purely to decorate this row, just the lengths of lists this
      // screen already has a reason to know about.
      _friendsSummaryFuture =
          Future.wait([
            _friendshipRepo.getFriends(),
            _friendshipRepo.getIncomingRequests(),
          ]).then(
            (results) => _FriendsSummary(
              friendCount: results[0].length,
              pendingCount: results[1].length,
            ),
          );

      _unreadNotificationCountFuture = _notificationsRepo.getUnreadCount();
      _managedVenuesFuture = _venueManagerRepo.loadMyManagedVenues();
      _reviewCountFuture = _loadReviewCount();
    });
  }

  // Unregister this device's push token first, while the session can
  // still prove whose token it is.
  Future<void> _signOut() async {
    await PushService.instance.unregisterBeforeSignOut();
    await _authRepo.signOut();
  }

  void _openDeleteAccount() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const DeleteAccountScreen()),
  );

  void _openSignInMethods() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const SignInMethodsScreen()),
  );

  void _openChangePassword() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
  );

  void _openPrivacySettings() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const PrivacySettingsScreen()),
  );

  void _openClaimVenue() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ClaimVenueScreen()),
  );

  void _openMyVenues() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const MyVenuesScreen()),
  );

  Future<void> _openReview() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewQueueScreen(repository: _reviewRepo),
      ),
    );
    if (mounted) {
      setState(() {
        _reviewCountFuture = _loadReviewCount();
      });
    }
  }

  // Same external-browser pattern RestaurantDetailScreen/HotelDetailScreen
  // already use for venue links — never an in-app webview. Apple requires
  // the privacy policy be reachable from inside the app itself, not only
  // from the App Store listing; this is that requirement's entry point.
  Future<void> _openExternal(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openEditProfile(UserProfile profile) async {
    // Awaited (not passed as a Future) so the sheet can show the member's
    // actual current photo immediately rather than always starting on the
    // initials fallback — cheap since resolveAvatarUrl is already loaded
    // or loading by the time any entry point can reach this method.
    // The full-size photo: the sheet previews it as the profile's hero.
    final avatarUrl = await _heroUrlFuture;
    if (!mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      // Taller since the favourites (2026-11-30): keep it below the
      // status bar, so it can still be swiped closed.
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditProfileSheet(
        userId: _uid,
        profileRepo: _profileRepo,
        initialDisplayName: profile.name,
        initialUsername: profile.username,
        currentAvatarPath: profile.avatarPath,
        currentAvatarUrl: avatarUrl,
        initialHomeCountryCode: profile.homeCountryCode,
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _openChangeAvatar(UserProfile profile) async {
    final changed = await ChangeAvatarSheet.show(
      context,
      userId: _uid,
      currentAvatarPath: profile.avatarPath,
    );
    if (changed == true) _load();
  }

  // [openRequests] when the row is showing "N requests", so the tap lands
  // on the Requests tab rather than the friends list.
  void _openFriends({bool openRequests = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FriendsScreen(openRequests: openRequests),
      ),
    );
    _load();
  }

  /// Settings, behind the gear on the profile (2026-12-02): every row
  /// that used to sit under the profile itself, in the same order. One
  /// Notifications row (the inbox, which links to its settings) instead of
  /// two.
  void _openSettings(UserProfile user) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) {
          void refresh() => setLocal(() {});
          return Scaffold(
            backgroundColor: AppColors.deepGreen,
            appBar: AppBar(
              backgroundColor: AppColors.deepGreen,
              surfaceTintColor: Colors.transparent,
              iconTheme: const IconThemeData(color: AppColors.ivory),
              title: Text(
                'Settings',
                style: CsTypography.placeTitle.copyWith(color: AppColors.ivory),
              ),
            ),
            body: ListView(
              padding: EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.sm,
                CsSpacing.pageHorizontal,
                floatingNavClearance(context),
              ),
              children: [
                _SettingsRow(
                  icon: Icons.edit_outlined,
                  label: 'Edit profile',
                  onTap: () => _openEditProfile(user),
                ),
                _SettingsRow(
                  icon: Icons.key_outlined,
                  label: 'Ways to sign in',
                  onTap: _openSignInMethods,
                ),
                _SettingsRow(
                  icon: Icons.lock_reset_outlined,
                  label: 'Change password',
                  onTap: _openChangePassword,
                ),
                FutureBuilder<int>(
                  future: _unreadNotificationCountFuture,
                  builder: (context, unreadSnap) => _SettingsRow(
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    badgeCount: unreadSnap.data,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      );
                      // NotificationsScreen marks everything read on
                      // open — refresh so the badge reflects that
                      // immediately on return, not on the next full
                      // profile reload.
                      if (mounted) {
                        setState(() {
                          _unreadNotificationCountFuture = _notificationsRepo
                              .getUnreadCount();
                        });
                        refresh();
                      }
                    },
                  ),
                ),
                _SettingsRow(
                  icon: Icons.lock_outline_rounded,
                  label: 'Privacy',
                  onTap: _openPrivacySettings,
                ),
                _SettingsRow(
                  icon: Icons.storefront_outlined,
                  label: 'Claim your venue',
                  onTap: _openClaimVenue,
                ),
                // Invisible to the other twelve accounts who manage
                // nothing — an empty "My venues" row would be pure
                // database-UI noise for everyone but the handful of
                // approved managers. FutureBuilder + SizedBox.shrink()
                // on empty/error/still-loading, same conditional-row
                // technique the Notifications badge above already
                // establishes in this exact file (just without a
                // badge, since presence/absence IS the signal here).
                FutureBuilder<List<ManagedVenue>>(
                  future: _managedVenuesFuture,
                  builder: (context, managedSnap) {
                    final venues = managedSnap.data;
                    if (venues == null || venues.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return _SettingsRow(
                      // Outline-stroke, matching this list's own
                      // established icon register (see the Sign out
                      // icon-audit note below) — distinct from Claim
                      // your venue's storefront_outlined just above so
                      // the two rows don't read as duplicates.
                      icon: Icons.dashboard_outlined,
                      label: 'My venues',
                      onTap: _openMyVenues,
                    );
                  },
                ),
                FutureBuilder<int?>(
                  future: _reviewCountFuture,
                  builder: (context, reviewSnap) {
                    final waiting = reviewSnap.data;
                    if (waiting == null) return const SizedBox.shrink();
                    return Column(
                      children: [
                        _SettingsRow(
                          icon: Icons.fact_check_outlined,
                          label: 'Review',
                          badgeCount: waiting,
                          onTap: _openReview,
                        ),
                        // Admins only, like Review: members by country
                        // and age group, counts only.
                        _SettingsRow(
                          icon: Icons.insights_outlined,
                          label: 'Insights',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  MemberInsightsScreen(repository: _reviewRepo),
                            ),
                          ),
                        ),
                        // Admins only: the website dashboard, in Safari.
                        // It has its own sign-in with the code; the app's
                        // session doesn't carry over, on purpose.
                        _SettingsRow(
                          icon: Icons.space_dashboard_outlined,
                          label: 'Studio',
                          trailingIcon: Icons.open_in_new_rounded,
                          onTap: () =>
                              _openExternal('https://studio.mantelier.app'),
                        ),
                      ],
                    );
                  },
                ),

                // FINAL VISUAL REFINEMENT — no "ACCOUNT ACTIONS" eyebrow:
                // Sign out/Delete account read clearly as their own
                // group from generous spacing alone (and Delete
                // account's own destructive tint), matching this pass's
                // "calmer composition" preference over a label that
                // added little beyond what the spacing and color already
                // communicate.
                const SizedBox(height: CsSpacing.xxl),
                _SettingsRow(
                  // Icon audit: was logout_rounded (solid), the only
                  // filled icon among this list's otherwise
                  // outline-stroke icons — normalized to match.
                  icon: Icons.logout_outlined,
                  label: 'Sign out',
                  onTap: _signOut,
                ),
                // App Store readiness — real, findable, not buried
                // behind Privacy/Terms/About/support email. Error-tinted
                // (not gold, not the neutral secondaryOnDark other rows
                // use) purely as a destructive-action clarity signal —
                // not a dark pattern; the row is exactly as large and
                // easy to tap as every other row above it.
                _SettingsRow(
                  icon: Icons.delete_outline_rounded,
                  label: 'Delete account',
                  color: AppColors.error,
                  onTap: _openDeleteAccount,
                ),

                // Legal/info footer — deliberately separated from the
                // ACCOUNT actions above by extra space rather than its
                // own eyebrow label, matching this screen's existing
                // "spacing alone signals a new group" convention. The
                // open-in-new (not chevron) trailing icon marks these as
                // leaving the app, not pushing a route.
                const SizedBox(height: CsSpacing.xxl),
                _SettingsRow(
                  icon: Icons.public_rounded,
                  label: 'Website',
                  trailingIcon: Icons.open_in_new_rounded,
                  onTap: () => _openExternal('https://mantelier.app'),
                ),
                _SettingsRow(
                  icon: Icons.privacy_tip_outlined,
                  label: 'Privacy policy',
                  trailingIcon: Icons.open_in_new_rounded,
                  onTap: () => _openExternal('https://mantelier.app/privacy'),
                ),
                _SettingsRow(
                  icon: Icons.gavel_rounded,
                  label: 'Terms',
                  trailingIcon: Icons.open_in_new_rounded,
                  onTap: () => _openExternal('https://mantelier.app/terms'),
                ),
                _SettingsRow(
                  icon: Icons.help_outline_rounded,
                  label: 'Support',
                  trailingIcon: Icons.open_in_new_rounded,
                  onTap: () => _openExternal('https://mantelier.app/support'),
                ),
                const SizedBox(height: CsSpacing.lg),
                const IndependenceNote(),
                const SizedBox(height: CsSpacing.md),
                FutureBuilder<PackageInfo>(
                  future: _packageInfoFuture,
                  builder: (context, infoSnap) {
                    final info = infoSnap.data;
                    if (info == null) return const SizedBox.shrink();
                    return Center(
                      child: Text(
                        'Mantelier ${info.version} (${info.buildNumber})',
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.secondaryOnDark.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.textOnDark,
                strokeWidth: 1.5,
              ),
            );
          }
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Could not load profile',
                    style: CsTypography.body.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                  const SizedBox(height: CsSpacing.md),
                  TextButton(
                    onPressed: _load,
                    child: Text(
                      'Retry',
                      style: CsTypography.bodyMedium.copyWith(
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final user = snap.data!;

          return RefreshIndicator(
            color: AppColors.textOnDark,
            backgroundColor: AppColors.brandGreenLight,
            onRefresh: () async => _load(),
            // The photo runs to the top edge (2026-11-30), so no SafeArea
            // here: the hero keeps its own buttons clear of the notch. The
            // floating nav pill isn't part of Scaffold's layout (see
            // app.dart), so the bottom padding keeps Sign out clear of it;
            // floatingNavClearance() already folds in the safe-area inset.
            child: ListView(
              padding: EdgeInsets.only(bottom: floatingNavClearance(context)),
              children: [
                FutureBuilder<String?>(
                  future: _heroUrlFuture,
                  builder: (context, avatarSnap) => MemberProfileHero(
                    photoUrl: avatarSnap.data,
                    name: user.name,
                    line: user.username == null
                        ? null
                        : '@${user.username!.toUpperCase()}',
                    hasPhoto: user.avatarPath != null,
                    onPhotoTap: () => _openChangeAvatar(user),
                    // Settings behind a gear beside Edit (2026-12-02): the
                    // profile is about the member, not their admin. A
                    // terracotta dot when notifications wait.
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FutureBuilder<int>(
                          future: _unreadNotificationCountFuture,
                          builder: (context, unreadSnap) => _SettingsButton(
                            unread: (unreadSnap.data ?? 0) > 0,
                            onTap: () => _openSettings(user),
                          ),
                        ),
                        const SizedBox(width: CsSpacing.sm),
                        HeroPillButton(
                          icon: Icons.edit_outlined,
                          label: 'Edit',
                          onTap: () => _openEditProfile(user),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CsSpacing.pageHorizontal,
                    CsSpacing.lg,
                    CsSpacing.pageHorizontal,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MemberProfileSections(
                        about: _myAbout,
                        favourites: _myFavourites,
                        instagramHandle: _myInstagram,
                        channels: _myChannels,
                        travelPlans: _myTravelPlans,
                        emptyHint: _AboutEmptyHint(
                          onTap: () => _openEditProfile(user),
                        ),
                      ),

                      if (user.username == null) ...[
                        const SizedBox(height: CsSpacing.lg),
                        _ChooseUsernameBanner(
                          onTap: () => _openEditProfile(user),
                        ),
                      ],

                      // Your journey as one line of figures, no card
                      // (DESIGN.md, 2026-12-02), and friends right under
                      // it without a label of their own.
                      const SizedBox(height: CsSpacing.xl),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: AppColors.hairlineOnGreen,
                      ),
                      const SizedBox(height: CsSpacing.xl),
                      FutureBuilder<JourneyMetrics>(
                        future: _journeyFuture,
                        builder: (context, journeySnap) => JourneyLine(
                          journey: journeySnap.data,
                          memberSince: user.memberSince,
                        ),
                      ),
                      const SizedBox(height: CsSpacing.lg),
                      FutureBuilder<_FriendsSummary>(
                        future: _friendsSummaryFuture,
                        builder: (context, friendsSnap) {
                          final summary = friendsSnap.data;
                          return _FriendsEntryRow(
                            friendCount: summary?.friendCount,
                            pendingCount: summary?.pendingCount,
                            onTap: () => _openFriends(
                              openRequests: (summary?.pendingCount ?? 0) > 0,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Your own profile with nothing about you yet: one quiet invitation.
class _AboutEmptyHint extends StatelessWidget {
  final VoidCallback onTap;
  const _AboutEmptyHint({required this.onTap});

  // One line of text with its link, no box (DESIGN.md, 2026-12-02).
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Text.rich(
      TextSpan(
        style: CsTypography.body.copyWith(
          color: AppColors.secondaryOnDark,
          height: 1.45,
        ),
        children: [
          const TextSpan(
            text:
                'Add a few lines about you, your interests and your '
                'favourite restaurant, hotel and wine. ',
          ),
          TextSpan(
            text: 'Edit profile',
            style: CsTypography.body.copyWith(
              color: AppColors.terracottaOnDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class _FriendsSummary {
  final int friendCount;
  final int pendingCount;
  const _FriendsSummary({
    required this.friendCount,
    required this.pendingCount,
  });
}

/// A quiet eyebrow section label matching Guides/Trips' own established
/// treatment (`CsTypography.eyebrow` on `secondaryOnDark`) — not importing
/// Trips' own `TripSectionLabel` (a Trips-internal component per that
/// feature's own scope), just the identical, tiny, already-proven pattern
/// reused locally.
class TripSectionLabelStandIn extends StatelessWidget {
  final String text;
  const TripSectionLabelStandIn(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: CsTypography.eyebrow.copyWith(color: AppColors.secondaryOnDark),
  );
}

// ── Identity hero: avatar, name, @username, edit ────────────────────────

class _ChooseUsernameBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _ChooseUsernameBanner({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CsRadius.medium),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(CsSpacing.base),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.subtleBorderDark),
          borderRadius: BorderRadius.circular(CsRadius.medium),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.alternate_email_rounded,
              color: AppColors.ivory,
              size: 18,
            ),
            const SizedBox(width: CsSpacing.sm),
            Expanded(
              child: Text(
                'Choose a username so friends can find you',
                style: CsTypography.bodyMedium.copyWith(
                  color: AppColors.textOnDark,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.secondaryOnDark,
              size: 20,
            ),
          ],
        ),
      ),
    ),
  );
}

// ── Friends entry row ─────────────────────────────────────────────────

/// A restrained editorial action row — the same "label … detail →"
/// language as Community's `_CommunityActionLink` (no card background, no
/// leading icon avatar) — so Friends reads as part of Profile's content
/// rather than a dashboard tile.
class _FriendsEntryRow extends StatelessWidget {
  final int? friendCount;
  final int? pendingCount;
  final VoidCallback onTap;
  const _FriendsEntryRow({
    required this.friendCount,
    required this.pendingCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (friendCount != null) {
      parts.add('$friendCount friend${friendCount == 1 ? '' : 's'}');
    }
    if (pendingCount != null && pendingCount! > 0) {
      parts.add('$pendingCount request${pendingCount == 1 ? '' : 's'}');
    }

    return Semantics(
      button: true,
      label: 'Friends. ${parts.join(', ')}',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(CsRadius.medium),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: CsSpacing.md,
              horizontal: CsSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Friends',
                    style: CsTypography.body.copyWith(
                      color: AppColors.textOnDark,
                    ),
                  ),
                ),
                if (parts.isNotEmpty) ...[
                  Text(
                    parts.join(' · '),
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                  const SizedBox(width: CsSpacing.sm),
                ],
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.ivory,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Account settings ──────────────────────────────────────────────────

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  // Optional tint override — used only by the destructive "Delete
  // account" row (AppColors.error); every other row omits it and keeps
  // the original neutral secondaryOnDark/textOnDark styling unchanged.
  final Color? color;
  // Defaults to the in-app-navigation chevron every existing row uses.
  // The Website/Privacy policy rows pass open_in_new instead, since
  // those leave the app rather than push a route.
  final IconData trailingIcon;
  // A small count pill between the label and the chevron — currently
  // only the Notifications row uses this (unread count). Null/zero
  // renders nothing, so every other existing row is unaffected.
  final int? badgeCount;
  const _SettingsRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.trailingIcon = Icons.chevron_right_rounded,
    this.badgeCount,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppColors.secondaryOnDark;
    final count = badgeCount;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.medium),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: CsSpacing.md,
            horizontal: CsSpacing.xs,
          ),
          child: Row(
            children: [
              Icon(icon, color: tint, size: 20),
              const SizedBox(width: CsSpacing.base),
              Expanded(
                child: Text(
                  label,
                  style: CsTypography.body.copyWith(
                    color: color ?? AppColors.textOnDark,
                  ),
                ),
              ),
              // Never gold — Step 1B's color rule reserves gold for
              // Michelin stars/Keys only; an unread count is an
              // attention signal, matching the same AppColors.error
              // register Delete account already uses for that purpose.
              if (count != null && count > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    count > 9 ? '9+' : '$count',
                    style: CsTypography.smallLabel.copyWith(
                      color: AppColors.textOnDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: CsSpacing.sm),
              ],
              Icon(trailingIcon, color: tint, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Edit profile sheet ────────────────────────────────────────────────

class _EditProfileSheet extends StatefulWidget {
  final String userId;
  final ProfileRepository profileRepo;
  final String initialDisplayName;
  final String? initialUsername;
  final String? currentAvatarPath;
  final String? currentAvatarUrl;
  final String? initialHomeCountryCode;
  const _EditProfileSheet({
    required this.userId,
    required this.profileRepo,
    required this.initialDisplayName,
    required this.initialUsername,
    required this.currentAvatarPath,
    required this.currentAvatarUrl,
    required this.initialHomeCountryCode,
  });

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final _nameCtrl = TextEditingController(text: widget.initialDisplayName);
  late final _usernameCtrl = TextEditingController(
    text: widget.initialUsername ?? '',
  );
  // The member's own Instagram (20261101900000): every member who may see
  // this profile sees it. Loaded here; written only when it changed.
  final _instagramCtrl = TextEditingController();
  // About you (20261101920000): every member who may see the profile.
  final _occupationCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  // Where you live and your nationality (20261102210000), same rule.
  final _livesInCtrl = TextEditingController();
  final _nationalityCtrl = TextEditingController();
  Set<String> _hereFor = {};
  Set<String> _interests = {};
  // Cuisines (20261102290000): family slugs, labelled from the catalogue.
  Set<String> _cuisines = {};
  Map<String, String> _cuisineLabels = const {};
  MemberAbout _initialAbout = MemberAbout.empty;
  late final _socialRepo = MemberSocialRepository(Supabase.instance.client);
  // Favourites (20261102160000): a restaurant and a hotel from the
  // catalogue (id and the name shown in the field), and a wine as text.
  MemberFavourites _initialFavourites = MemberFavourites.empty;
  ({String id, String name})? _favRestaurant;
  ({String id, String name})? _favHotel;
  final _favWineCtrl = TextEditingController();
  // YouTube and TikTok (20261102160000), beside Instagram.
  final _youtubeCtrl = TextEditingController();
  final _tiktokCtrl = TextEditingController();
  MemberChannels _initialChannels = MemberChannels.empty;
  // Travel plans (20261102270000): one on/off for every trip you show.
  late final _travelRepo = TravelPlansRepository(Supabase.instance.client);
  // Null until read, and on a server without the column: no switch.
  bool? _showTravelPlans;
  bool? _initialShowTravelPlans;
  String? _initialInstagram;
  late final _instagramRepo = MemberInstagramRepository(
    Supabase.instance.client,
  );
  // Internal-only field (see UserProfile.homeCountryCode's own doc comment)
  // — never shown to other users, so this sheet is the only place it's
  // ever read back after being set.
  VenueCountry? _country;
  // True once the initial code (if any) has been resolved against the
  // full country list — distinguishes "still loading the flag/name for an
  // existing selection" from "genuinely not set" so the field never
  // flashes "Not set" before correcting itself.
  bool _countryResolved = false;
  bool _saving = false;
  String? _error;

  // Birth date and greeting (profile_private): only this member sees them.
  late final _privateRepo = ProfilePrivateRepository(Supabase.instance.client);
  ProfilePrivate _private = const ProfilePrivate();
  ProfilePrivate _initialPrivate = const ProfilePrivate();

  @override
  void initState() {
    super.initState();
    _loadPrivate();
    _instagramRepo
        .mine(widget.userId)
        .then((h) {
          if (!mounted) return;
          _initialInstagram = h;
          if (_instagramCtrl.text.isEmpty && h != null) _instagramCtrl.text = h;
        })
        .catchError((_) {});
    _socialRepo
        .myAbout(widget.userId)
        .then((a) {
          if (!mounted) return;
          setState(() {
            _initialAbout = a;
            if (_occupationCtrl.text.isEmpty) {
              _occupationCtrl.text = a.occupation ?? '';
            }
            if (_bioCtrl.text.isEmpty) _bioCtrl.text = a.bio ?? '';
            if (_livesInCtrl.text.isEmpty) _livesInCtrl.text = a.livesIn ?? '';
            if (_nationalityCtrl.text.isEmpty) {
              _nationalityCtrl.text = a.nationality ?? '';
            }
            _hereFor = {...a.hereFor};
            _interests = {...a.interests};
            _cuisines = {...a.cuisineFamilies};
          });
        })
        .catchError((_) {});
    _loadFavourites();
    loadGuideCuisineCatalogue().then((all) {
      if (!mounted) return;
      setState(() => _cuisineLabels = {for (final f in all) f.slug: f.name});
    });
    _travelRepo
        .myShowTravelPlans(widget.userId)
        .then((v) {
          if (!mounted) return;
          setState(() {
            _initialShowTravelPlans = v;
            _showTravelPlans = v;
          });
        })
        .catchError((_) {});
    final code = widget.initialHomeCountryCode;
    if (code == null) {
      _countryResolved = true;
      return;
    }
    widget.profileRepo.getAllCountries().then((all) {
      if (!mounted) return;
      setState(() {
        _country = all.where((c) => c.code == code).firstOrNull;
        _countryResolved = true;
      });
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _instagramCtrl.dispose();
    _occupationCtrl.dispose();
    _livesInCtrl.dispose();
    _nationalityCtrl.dispose();
    _bioCtrl.dispose();
    _favWineCtrl.dispose();
    _youtubeCtrl.dispose();
    _tiktokCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFavourites() async {
    try {
      final extras = await _socialRepo.myProfileExtras(widget.userId);
      final f = extras.favourites;
      final channels = extras.channels;
      if (!mounted) return;
      final client = Supabase.instance.client;
      final restaurant = f.restaurantId == null
          ? null
          : await RestaurantRepository(client).getById(f.restaurantId!);
      final hotel = f.hotelId == null
          ? null
          : await HotelRepository(client).getById(f.hotelId!);
      if (!mounted) return;
      setState(() {
        _initialFavourites = f;
        _initialChannels = channels;
        if (_youtubeCtrl.text.isEmpty) {
          _youtubeCtrl.text = channels.youtube ?? '';
        }
        if (_tiktokCtrl.text.isEmpty) {
          _tiktokCtrl.text = channels.tiktok ?? '';
        }
        // Untouched while loading only: a pick made meanwhile wins.
        if (_favRestaurant == null && restaurant != null) {
          _favRestaurant = (id: restaurant.id, name: restaurant.name);
        }
        if (_favHotel == null && hotel != null) {
          _favHotel = (id: hotel.id, name: hotel.name);
        }
        if (_favWineCtrl.text.isEmpty) _favWineCtrl.text = f.wine ?? '';
      });
    } catch (_) {
      // The fields stay empty; saving then writes only what was picked.
    }
  }

  Future<void> _pickFavourite({required bool hotel}) async {
    final picked = await showFavouriteVenuePicker(context, hotels: hotel);
    if (picked == null || !mounted) return;
    setState(() {
      switch (picked) {
        case RestaurantVenue(:final restaurant):
          _favRestaurant = (id: restaurant.id, name: restaurant.name);
        case HotelVenue(hotel: final h):
          _favHotel = (id: h.id, name: h.name);
      }
    });
  }

  Future<void> _pickWineFromCellar() async {
    final line = await showFavouriteWineFromCellar(
      context,
      userId: widget.userId,
    );
    if (line == null || !mounted) return;
    setState(() => _favWineCtrl.text = line);
  }

  // Opens the same canonical photo-edit sheet the identity hero's avatar
  // tap uses (§26 of this feature's own spec: one mechanism, reached from
  // two places) — closes THIS sheet with `true` if the photo actually
  // changed, since the caller (ProfileScreen) reloads on any `true` pop
  // regardless of which field changed.
  Future<void> _changePhoto() async {
    final changed = await ChangeAvatarSheet.show(
      context,
      userId: widget.userId,
      currentAvatarPath: widget.currentAvatarPath,
    );
    if (changed == true && mounted) Navigator.pop(context, true);
  }

  // Never passes allowAll to showCountryPickerSheet: that reuses `null`
  // for both "an All/None option was tapped" and "the sheet was dismissed
  // without choosing anything" — indistinguishable at this call site, and
  // conflating them would silently clear a person's country if they just
  // swiped the sheet away. A null result here always means "no change";
  // clearing has its own explicit, separate affordance below.
  Future<void> _pickCountry() async {
    final all = await widget.profileRepo.getAllCountries();
    if (!mounted) return;
    final picked = await showCountryPickerSheet(context, countries: all);
    if (picked != null) setState(() => _country = picked);
  }

  void _clearCountry() => setState(() => _country = null);

  Future<void> _loadPrivate() async {
    try {
      final value = await _privateRepo.load(widget.userId);
      if (!mounted) return;
      setState(() => _private = _initialPrivate = value);
    } catch (_) {
      // The field stays empty; saving only writes it when it changed.
    }
  }

  Future<void> _pickBirthDate() async {
    final latest = latestAllowedBirthDate();
    final picked = await showDatePicker(
      context: context,
      initialDate: _private.birthDate ?? DateTime(latest.year - 14, 1, 1),
      firstDate: DateTime(1900),
      lastDate: latest,
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Your birthday',
    );
    if (picked == null || !mounted) return;
    setState(
      () => _private = ProfilePrivate(
        birthDate: picked,
        birthdayGreeting: _private.birthdayGreeting,
      ),
    );
  }

  void _clearBirthDate() => setState(
    () =>
        _private = ProfilePrivate(birthdayGreeting: _private.birthdayGreeting),
  );

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final username = UsernameRules.normalize(_usernameCtrl.text);
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name');
      return;
    }
    final usernameError = UsernameRules.validate(username);
    if (usernameError != null) {
      setState(() => _error = usernameError);
      return;
    }
    final instagramText = _instagramCtrl.text.trim();
    final instagram = instagramText.isEmpty
        ? null
        : normalizeMemberInstagram(instagramText);
    if (instagramText.isNotEmpty && instagram == null) {
      setState(() => _error = "That doesn't look like an Instagram handle");
      return;
    }
    final youtubeText = _youtubeCtrl.text.trim();
    final youtube = youtubeText.isEmpty
        ? null
        : normalizeYoutubeHandle(youtubeText);
    if (youtubeText.isNotEmpty && youtube == null) {
      setState(() => _error = "That doesn't look like a YouTube handle");
      return;
    }
    final tiktokText = _tiktokCtrl.text.trim();
    final tiktok = tiktokText.isEmpty
        ? null
        : normalizeTiktokHandle(tiktokText);
    if (tiktokText.isNotEmpty && tiktok == null) {
      setState(() => _error = "That doesn't look like a TikTok username");
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.profileRepo.updateProfile(
        userId: widget.userId,
        displayName: name,
        username: username,
      );
      // Its own call, only when actually changed — updateProfile's
      // null-means-untouched convention can't express "clear this field",
      // which is exactly why updateHomeCountryCode is separate (see its
      // own doc comment).
      if (instagram != _initialInstagram) {
        await _instagramRepo.setMine(widget.userId, instagram);
        trackFeatureUsed(AnalyticsEvent.profileInstagramSaved);
      }
      final about = MemberAbout(
        bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
        occupation: _occupationCtrl.text.trim().isEmpty
            ? null
            : _occupationCtrl.text.trim(),
        hereFor: [
          for (final k in memberHereForLabels.keys)
            if (_hereFor.contains(k)) k,
        ],
        interests: [
          for (final k in memberInterestLabels.keys)
            if (_interests.contains(k)) k,
        ],
        livesIn: _livesInCtrl.text.trim().isEmpty
            ? null
            : _livesInCtrl.text.trim(),
        nationality: _nationalityCtrl.text.trim().isEmpty
            ? null
            : _nationalityCtrl.text.trim(),
      );
      if (about.bio != _initialAbout.bio ||
          about.occupation != _initialAbout.occupation ||
          about.hereFor.join(',') != _initialAbout.hereFor.join(',') ||
          about.interests.join(',') != _initialAbout.interests.join(',')) {
        await _socialRepo.setMyAbout(widget.userId, about);
        trackFeatureUsed(AnalyticsEvent.profileAboutSaved);
      }
      final cuisines = [
        for (final slug in _cuisineLabels.keys)
          if (_cuisines.contains(slug)) slug,
      ];
      if (_cuisineLabels.isNotEmpty &&
          cuisines.join(',') != _initialAbout.cuisineFamilies.join(',')) {
        await _socialRepo.setMyCuisines(widget.userId, cuisines);
        trackFeatureUsed(AnalyticsEvent.profileAboutSaved);
      }
      if (about.livesIn != _initialAbout.livesIn ||
          about.nationality != _initialAbout.nationality) {
        await _socialRepo.setMyOrigin(widget.userId, about);
        trackFeatureUsed(AnalyticsEvent.profileAboutSaved);
      }
      final favourites = MemberFavourites(
        restaurantId: _favRestaurant?.id,
        hotelId: _favHotel?.id,
        wine: _favWineCtrl.text.trim().isEmpty
            ? null
            : _favWineCtrl.text.trim(),
      );
      final channels = MemberChannels(youtube: youtube, tiktok: tiktok);
      if (channels != _initialChannels) {
        await _socialRepo.setMyChannels(widget.userId, channels);
        trackFeatureUsed(AnalyticsEvent.profileChannelsSaved);
      }
      if (favourites != _initialFavourites) {
        await _socialRepo.setMyFavourites(widget.userId, favourites);
        trackFeatureUsed(AnalyticsEvent.profileFavouritesSaved);
      }
      if (_showTravelPlans case final show?
          when show != _initialShowTravelPlans) {
        await _travelRepo.setMyShowTravelPlans(widget.userId, show);
      }
      if (_country?.code != widget.initialHomeCountryCode) {
        await widget.profileRepo.updateHomeCountryCode(
          userId: widget.userId,
          homeCountryCode: _country?.code,
        );
      }
      if (_private.birthDate != _initialPrivate.birthDate ||
          _private.birthdayGreeting != _initialPrivate.birthdayGreeting) {
        await _privateRepo.save(widget.userId, _private);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      setState(() {
        _saving = false;
        _error = e.code == '23505'
            ? 'That username is already taken.'
            : e.code == '23514'
            ? 'Usernames are 3–30 characters: lowercase letters, numbers, '
                  '"_" or "." only.'
            // MT001 — check_username_not_blocked() trigger (username
            // blocklist migration).
            : e.code == 'MT001'
            ? 'That username is not allowed.'
            : 'Could not save changes. Please try again.';
      });
    } catch (_) {
      setState(() {
        _saving = false;
        _error = 'Could not save changes. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.brandGreenLight,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          // Scrolls once the birthday field makes it taller than a small
          // phone's sheet.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.textOnDark.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: CsSpacing.xl),
                Text(
                  'EDIT PROFILE',
                  style: CsTypography.eyebrow.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
                const SizedBox(height: CsSpacing.lg),
                // The photo as it shows across the top of the profile
                // (product owner, 2026-11-30: "already show that the
                // picture will be a big hero picture in edit profile").
                ProfilePhotoPreview(
                  photoUrl: widget.currentAvatarUrl,
                  name: widget.initialDisplayName,
                  onChange: _changePhoto,
                ),
                const SizedBox(height: 6),
                Text(
                  'Shown large across the top of your profile.',
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
                const SizedBox(height: CsSpacing.lg),
                CsTextField(label: 'Name', controller: _nameCtrl),
                const SizedBox(height: CsSpacing.lg),
                CsTextField(label: 'Username', controller: _usernameCtrl),
                const SizedBox(height: CsSpacing.lg),
                CsTextField(
                  label: 'Instagram',
                  controller: _instagramCtrl,
                  hintText: 'your.handle',
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: CsSpacing.lg),
                CsTextField(
                  label: 'YouTube',
                  controller: _youtubeCtrl,
                  hintText: '@yourchannel',
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: CsSpacing.lg),
                CsTextField(
                  label: 'TikTok',
                  controller: _tiktokCtrl,
                  hintText: '@yourname',
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 6),
                Text(
                  'Optional. Members who can see your profile can open these.',
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
                const SizedBox(height: CsSpacing.xl),
                Text(
                  'ABOUT YOU',
                  style: CsTypography.eyebrow.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'All optional. Members who can see your profile see this.',
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
                const SizedBox(height: CsSpacing.lg),
                CsTextField(
                  label: 'Occupation',
                  controller: _occupationCtrl,
                  hintText: 'Sommelier, architect, chef…',
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: memberOccupationMaxLength,
                ),
                const SizedBox(height: CsSpacing.md),
                CsTextField(
                  label: 'Lives in',
                  controller: _livesInCtrl,
                  hintText: 'Amsterdam',
                  textCapitalization: TextCapitalization.words,
                  maxLength: memberLivesInMaxLength,
                ),
                const SizedBox(height: CsSpacing.md),
                CsTextField(
                  label: 'Nationality',
                  controller: _nationalityCtrl,
                  hintText: 'Dutch',
                  textCapitalization: TextCapitalization.words,
                  maxLength: memberNationalityMaxLength,
                ),
                const SizedBox(height: CsSpacing.md),
                CsTextField(
                  label: 'Bio',
                  controller: _bioCtrl,
                  hintText: 'A few words about you.',
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: memberBioMaxLength,
                ),
                const SizedBox(height: CsSpacing.md),
                ProfileKeyChips(
                  label: "I'm here for",
                  labels: memberHereForLabels,
                  selected: _hereFor,
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _hereFor = v),
                ),
                const SizedBox(height: CsSpacing.lg),
                ProfileKeyChips(
                  label: 'Interests',
                  labels: memberInterestLabels,
                  selected: _interests,
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _interests = v),
                ),
                if (_cuisineLabels.isNotEmpty) ...[
                  const SizedBox(height: CsSpacing.lg),
                  ProfileKeyChips(
                    label: 'Cuisines you love',
                    labels: _cuisineLabels,
                    selected: _cuisines,
                    onChanged: _saving
                        ? null
                        : (v) => setState(() => _cuisines = v),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Places in these cuisines come first in For you.',
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                ],
                const SizedBox(height: CsSpacing.xl),
                Text(
                  'FAVOURITES',
                  style: CsTypography.eyebrow.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'All optional. Members who can see your profile see these.',
                  style: CsTypography.metadata.copyWith(color: AppColors.taupe),
                ),
                const SizedBox(height: CsSpacing.lg),
                CsPickerField(
                  label: 'Favourite restaurant',
                  value: _favRestaurant?.name,
                  placeholder: 'Not set (optional)',
                  onTap: _saving ? null : () => _pickFavourite(hotel: false),
                  onClear: _saving
                      ? null
                      : () => setState(() => _favRestaurant = null),
                ),
                const SizedBox(height: CsSpacing.lg),
                CsPickerField(
                  label: 'Favourite hotel',
                  value: _favHotel?.name,
                  placeholder: 'Not set (optional)',
                  onTap: _saving ? null : () => _pickFavourite(hotel: true),
                  onClear: _saving
                      ? null
                      : () => setState(() => _favHotel = null),
                ),
                const SizedBox(height: CsSpacing.lg),
                CsTextField(
                  label: 'Favourite wine',
                  controller: _favWineCtrl,
                  hintText: 'Domaine Leflaive, Puligny-Montrachet 2017',
                  textCapitalization: TextCapitalization.words,
                  maxLength: memberFavouriteWineMaxLength,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _saving ? null : _pickWineFromCellar,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textOnDark,
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.wine_bar_outlined, size: 16),
                    label: Text(
                      'Choose from your Cellar',
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.textOnDark,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.textOnDark.withValues(
                          alpha: 0.5,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_showTravelPlans case final showTravelPlans?) ...[
                  const SizedBox(height: CsSpacing.lg),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: showTravelPlans,
                    activeThumbColor: AppColors.deepGreen,
                    activeTrackColor: AppColors.ivory,
                    inactiveThumbColor: AppColors.secondaryOnDark,
                    inactiveTrackColor: Colors.transparent,
                    trackOutlineColor: const WidgetStatePropertyAll(
                      AppColors.subtleBorderDark,
                    ),
                    title: Text(
                      'Travel plans',
                      style: CsTypography.body.copyWith(
                        color: AppColors.textOnDark,
                      ),
                    ),
                    subtitle: Text(
                      'Friends see the trips you choose to show, so they can '
                      'suggest places. Choose them on each trip.',
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    ),
                    onChanged: _saving
                        ? null
                        : (v) => setState(() => _showTravelPlans = v),
                  ),
                ],
                const SizedBox(height: CsSpacing.lg),
                _CountryField(
                  country: _country,
                  resolved: _countryResolved,
                  onTap: _saving ? null : _pickCountry,
                  onClear: _saving ? null : _clearCountry,
                ),
                const SizedBox(height: CsSpacing.lg),
                CsPickerField(
                  label: 'Birthday',
                  value: _private.birthDate == null
                      ? null
                      : formatBirthDate(_private.birthDate!),
                  placeholder: 'Not set (optional)',
                  helper:
                      'Only you see this. We use it to wish you a happy birthday, '
                      'and in anonymous age statistics.',
                  onTap: _saving ? null : _pickBirthDate,
                  onClear: _saving ? null : _clearBirthDate,
                ),
                if (_private.birthDate != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _private.birthdayGreeting,
                    // The sheet is green itself, so the switch is inverted:
                    // an ivory track when on, a quiet outline when off.
                    activeThumbColor: AppColors.deepGreen,
                    activeTrackColor: AppColors.ivory,
                    inactiveThumbColor: AppColors.secondaryOnDark,
                    inactiveTrackColor: Colors.transparent,
                    trackOutlineColor: const WidgetStatePropertyAll(
                      AppColors.subtleBorderDark,
                    ),
                    title: Text(
                      'Birthday greeting',
                      style: CsTypography.body.copyWith(
                        color: AppColors.textOnDark,
                      ),
                    ),
                    subtitle: Text(
                      'A note from Mantelier on the day',
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    ),
                    onChanged: _saving
                        ? null
                        : (v) => setState(
                            () => _private = ProfilePrivate(
                              birthDate: _private.birthDate,
                              birthdayGreeting: v,
                            ),
                          ),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: CsSpacing.base),
                  Text(
                    _error!,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: CsSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: CsPrimaryButton(
                    label: 'Save changes',
                    onTap: _save,
                    loading: _saving,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The tappable "Country" row in Edit Profile — visually matches
/// [CsTextField]'s own label/field shape (eyebrow label, ivory rounded
/// container) so it reads as one more field in the same form, not a
/// bolted-on control. A plain tap opens the picker; a separate "×" only
/// renders once a country is set, so clearing is its own explicit action
/// distinct from dismissing the picker without choosing (see
/// _EditProfileSheetState._pickCountry's own doc comment for why that
/// distinction matters).
class _CountryField extends StatelessWidget {
  final VenueCountry? country;
  final bool resolved;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  const _CountryField({
    required this.country,
    required this.resolved,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final label = !resolved ? 'Loading…' : country?.name ?? 'Not set';
    final labelColor = country != null ? AppColors.charcoal : AppColors.taupe;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Country',
          style: CsTypography.eyebrow.copyWith(
            color: AppColors.secondaryOnDark,
          ),
        ),
        const SizedBox(height: CsSpacing.sm),
        Material(
          color: AppColors.ivory,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.base,
                vertical: 16,
              ),
              child: Row(
                children: [
                  if (country != null && country!.flag.isNotEmpty) ...[
                    Text(country!.flag, style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: CsSpacing.sm),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      style: CsTypography.body.copyWith(color: labelColor),
                    ),
                  ),
                  if (country != null && onClear != null)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onClear,
                        borderRadius: BorderRadius.circular(12),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.taupe,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.taupe,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A label and a set of quiet toggles from a fixed list, for the about
/// fields (20261101920000).
class ProfileKeyChips extends StatelessWidget {
  final String label;
  final Map<String, String> labels;
  final Set<String> selected;
  final ValueChanged<Set<String>>? onChanged;

  const ProfileKeyChips({
    super.key,
    required this.label,
    required this.labels,
    required this.selected,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: CsTypography.metadata.copyWith(
          color: AppColors.secondaryOnDark,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: CsSpacing.sm),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in labels.entries)
            _KeyChip(
              text: e.value,
              on: selected.contains(e.key),
              onTap: onChanged == null
                  ? null
                  : () {
                      final next = {...selected};
                      if (!next.remove(e.key)) next.add(e.key);
                      onChanged!(next);
                    },
            ),
        ],
      ),
    ],
  );
}

class _KeyChip extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback? onTap;
  const _KeyChip({required this.text, required this.on, this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? AppColors.ivory : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: on ? AppColors.ivory : AppColors.hairlineOnGreen,
          ),
        ),
        child: Text(
          text,
          style: CsTypography.metadata.copyWith(
            color: on ? AppColors.forestGreen : AppColors.textOnDark,
          ),
        ),
      ),
    ),
  );
}

/// The gear on the profile hero, with a small terracotta dot while
/// notifications wait unread.
class _SettingsButton extends StatelessWidget {
  final bool unread;
  final VoidCallback onTap;
  const _SettingsButton({required this.unread, required this.onTap});

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      HeroRoundButton(
        icon: Icons.settings_outlined,
        semanticLabel: unread ? 'Settings, notifications waiting' : 'Settings',
        onTap: onTap,
      ),
      if (unread)
        Positioned(
          top: 2,
          right: 2,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.terracottaOnDark,
              border: Border.all(color: AppColors.deepGreen, width: 1.5),
            ),
          ),
        ),
    ],
  );
}
