import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/repositories/member_instagram_repository.dart';
import '../../data/repositories/member_social_repository.dart';
import '../../data/repositories/travel_plans_repository.dart';
import '../../models/member_travel_plan.dart';
import 'widgets/member_travel_plans.dart';
import 'member_friends_screen.dart';
import 'widgets/member_profile_extras.dart';
import 'widgets/member_profile_hero.dart';
import '../../data/repositories/member_avatar_repository.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../data/repositories/country_lookup.dart';
import '../../data/repositories/event_attendance_repository.dart';
import '../../data/repositories/planned_trips_repository.dart';
import '../passport/widgets/cellar_body.dart';
import '../../models/event.dart';
import '../../models/event_attendance.dart';
import '../../models/planned_trip.dart';
import '../../data/repositories/friendship_repository.dart';
import '../../data/repositories/photo_repository.dart';
import '../../data/repositories/visited_repository.dart';
import '../../data/repositories/wishlist_repository.dart';
import '../../models/content_report.dart';
import '../../models/passport_venue.dart';
import '../../models/profile_identity.dart';
import '../../models/venue_entry.dart';
import '../../models/visit.dart';
import '../events/event_detail_screen.dart';
import '../hotels/hotel_detail_screen.dart';
import '../reports/widgets/report_content_sheet.dart';
import '../restaurants/restaurant_detail_screen.dart';
import '../stays/stay_detail_screen.dart';
import '../visits/visit_detail_screen.dart';
import 'friend_profile_data.dart';
import 'tabs/friend_profile_overview_tab.dart';
import 'friends_together_data.dart';
import 'tabs/friend_profile_passport_tab.dart';
import 'tabs/friend_profile_palate_tab.dart';
import 'tabs/friend_profile_together_tab.dart';
import 'widgets/friend_profile_header.dart';
import 'widgets/friend_profile_plan_dinner_sheet.dart';
import 'widgets/non_friend_profile.dart';
import '../../core/analytics/screen_usage.dart';
import '../notifications/push_prompt_sheet.dart';
import '../notifications/push_service.dart';

/// One (venue, visit) pair — [VenueEntry] groups every visit under its
/// venue for Passport's own grouped display; this screen instead flattens
/// to one row per visit, newest first overall — every stamp/verdict row
/// across all three tabs is built from this same shape.
class FriendVenueVisit {
  final PassportVenue venue;
  final Visit visit;
  const FriendVenueVisit(this.venue, this.visit);
}

/// Flattens/sorts VenueEntry groups into one row per visit, newest first.
List<FriendVenueVisit> flattenFriendVisits(List<VenueEntry> entries) => [
  for (final entry in entries)
    for (final visit in entry.visits) FriendVenueVisit(entry.venue, visit),
]..sort((a, b) => b.visit.visitedOn.compareTo(a.visit.visitedOn));

// Opens the canonical, unmodified RestaurantDetailScreen/HotelDetailScreen
// — never a friend-specific detail wrapper.
void openFriendVenue(BuildContext context, PassportVenue venue) {
  switch (venue) {
    case RestaurantVenue(:final restaurant):
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RestaurantDetailScreen(
            restaurant: restaurant,
            openSource: AnalyticsOpenSource.friends,
          ),
        ),
      );
    case HotelVenue(:final hotel):
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HotelDetailScreen(
            hotel: hotel,
            openSource: AnalyticsOpenSource.friends,
          ),
        ),
      );
  }
}

/// Opens the existing VisitDetailScreen/StayDetailScreen for [fv] — "Tik op
/// een stempel/rij opent de bestaande visit-detail", reused exactly as it
/// already exists, not a friend-specific copy.
///
/// The owner-only-controls gap this doc comment used to flag here is
/// fixed — both screens now gate their edit/delete controls on actual
/// ownership (`visit.userId == currentUser.id`), not just on RLS blocking
/// the mutation server-side (see EDITORIAL_REDESIGN_TRACKING.md's own
/// note on that fix, and VisitDetailScreen/StayDetailScreen's own
/// `_isOwner` getters). Safe to open for someone else's visit — including
/// from the Passport tab's own read-only friend booklet — without
/// re-checking anything here.
void openVisitDetail(BuildContext context, FriendVenueVisit fv) {
  switch (fv.venue) {
    case RestaurantVenue(:final restaurant):
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              VisitDetailScreen(restaurant: restaurant, visit: fv.visit),
        ),
      );
    case HotelVenue(:final hotel):
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StayDetailScreen(hotel: hotel, stay: fv.visit),
        ),
      );
  }
}

// Still exported for friend_activity_list_screen.dart's own
// FriendGoingListScreen/FriendInterestedListScreen (unchanged, out of
// scope for this pass — see this file's own class doc) — those two
// screens are reached from elsewhere, not from this redesigned profile
// itself anymore.
void openFriendEvent(BuildContext context, String eventId) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => EventDetailScreen(
        eventId: eventId,
        sourceSurface: AnalyticsSourceSurface.friendActivity,
        sourceContext: AnalyticsSourceContext.friendSignal,
        openSource: AnalyticsOpenSource.friends,
      ),
    ),
  );
}

/// The friend-profile screen — reached from Community → Friends. Identity-
/// only for anyone not an accepted friend (unchanged legacy hero/action
/// UI, out of scope for this pass; the redesign below applies only once
/// [RelationshipStatus.accepted] is confirmed, the only case Friends' own
/// list can ever navigate here from).
///
/// ONE profile, four tabs (Overview / Passport / Together / Taste; Taste
/// added 2026-11-22, Friends round one) plus a "Plan a dinner" sheet — replaces the earlier three-separate-layouts-behind-a-
/// debug-picker pass entirely (see
/// docs/Architecture/EDITORIAL_REDESIGN_TRACKING.md for that history).
///
/// "Remove friend" lives in the shared header's "⋯" menu, with a
/// confirmation dialog — no standalone "Friends" text/button anywhere.
///
/// "Friends since" is deliberately NOT shown anywhere: neither
/// `get_profile_identity` nor `get_friends` returns when a friendship was
/// accepted (confirmed by reading both RPCs' own Dart models — no
/// createdAt/acceptedAt field exists on [ProfileIdentity] or `Friendship`).
/// TODO(friend-profile): surface a friendship acceptance date from the
/// backend (`get_friends`/`get_profile_identity` would need to start
/// returning the friendship row's own `created_at`/`accepted_at`) before
/// this can ever be shown — not guessed, not left as a silent gap.
class FriendProfileScreen extends StatefulWidget {
  final String userId;
  const FriendProfileScreen({super.key, required this.userId});

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen>
    with SingleTickerProviderStateMixin {
  late final _repo = FriendshipRepository(Supabase.instance.client);
  late final _visitedRepo = VisitedRepository(Supabase.instance.client);
  late final _wishlistRepo = WishlistRepository(Supabase.instance.client);
  late final _photoRepo = PhotoRepository(Supabase.instance.client);
  late final _attendanceRepo = EventAttendanceRepository(
    Supabase.instance.client,
  );
  late final _tripsRepo = PlannedTripsRepository(Supabase.instance.client);
  // The friend's Instagram (20261101900000), loaded on its own so the
  // profile never waits for it.
  String? _instagram;
  // About fields, the member's friends (for their friends only) and the
  // friends in common (20261101910000, 20261101920000), each loaded on
  // its own so the profile never waits for them.
  MemberAbout _about = MemberAbout.empty;
  // Favourites (20261102160000) and the photo at full size for the hero
  // (2026-11-30), each loaded on its own as well.
  MemberFavourites _favourites = MemberFavourites.empty;
  MemberChannels _channels = MemberChannels.empty;
  // Trips they show to friends (20261102270000), loaded on its own too.
  List<MemberTravelPlan> _travelPlans = const [];
  String? _heroUrl;
  List<ProfileIdentity> _theirFriends = const [];
  List<ProfileIdentity> _inCommon = const [];
  // Constructed eagerly in initState, NOT as a `late final` field
  // initializer: `late final x = TabController(...)` only actually runs
  // the initializer the first time `x` is read, and this widget's own
  // `build()` doesn't always reach the point that reads it (its own
  // loading/error states return before ever building the tab view). A
  // widget test that only ever exercises those earlier states confirmed
  // the real failure mode this avoids: dispose() was the very first
  // read, lazily constructing a brand-new TabController — which needs
  // `vsync: this` to do a live ancestor lookup — AFTER this element was
  // already deactivated, throwing "Looking up a deactivated widget's
  // ancestor is unsafe." Eager construction in initState is the standard
  // TabController lifecycle for exactly this reason.
  late final TabController _tabController;
  late Future<ProfileIdentity?> _future;

  Future<FriendProfileLayoutData>? _layoutFuture;

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.friendProfile);
    _tabController = TabController(length: 5, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadSocial() {
    final social = MemberSocialRepository(Supabase.instance.client);
    social
        .about(widget.userId)
        .then((a) {
          if (mounted) setState(() => _about = a);
        })
        .catchError((_) {});
    social
        .profileExtras(widget.userId)
        .then((x) {
          if (mounted) {
            setState(() {
              _favourites = x.favourites;
              _channels = x.channels;
            });
          }
        })
        .catchError((_) {});
    _loadTravelPlans();
    MemberAvatarRepository(Supabase.instance.client)
        .heroUrlFor(widget.userId)
        .then((u) {
          if (mounted && u != null) setState(() => _heroUrl = u);
        })
        .catchError((_) {});
    social
        .memberFriends(widget.userId)
        .then((l) {
          if (mounted) setState(() => _theirFriends = l);
        })
        .catchError((_) {});
    social
        .mutualFriends(widget.userId)
        .then((l) {
          if (mounted) setState(() => _inCommon = l);
        })
        .catchError((_) {});
  }

  void _loadTravelPlans() {
    TravelPlansRepository(Supabase.instance.client)
        .memberPlans(widget.userId)
        .then((p) {
          if (mounted) setState(() => _travelPlans = p);
        })
        .catchError((_) {});
  }

  Future<void> _suggestTip(MemberTravelPlan plan, String firstName) async {
    final sent = await showSuggestTripTipSheet(
      context,
      plan: plan,
      memberId: widget.userId,
      memberFirstName: firstName,
    );
    if (!sent || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Sent to $firstName.')));
    _loadTravelPlans();
  }

  void _openFriends(String firstName, MemberFriendsMode mode) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => MemberFriendsScreen(
        userId: widget.userId,
        ownerName: firstName,
        mode: mode,
      ),
    ),
  );

  /// About block plus the friends line. [isFriend] decides whether the
  /// full list may be opened; the server enforces the same.
  Widget _extras(String name, {required bool isFriend}) {
    final first = name.split(' ').first;
    // The viewer is one of a friend's friends but left out of the list.
    final count = isFriend ? _theirFriends.length + 1 : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Transform.translate(
          offset: const Offset(-4, 0),
          child: MemberCircleLine(
            alignment: WrapAlignment.start,
            friendCount: count,
            inCommonNames: [for (final p in _inCommon) p.label],
            onOpenFriends: () => _openFriends(first, MemberFriendsMode.all),
            onOpenInCommon: () =>
                _openFriends(first, MemberFriendsMode.inCommon),
          ),
        ),
        const SizedBox(height: CsSpacing.lg),
        MemberProfileSections(
          about: _about,
          favourites: _favourites,
          instagramHandle: _instagram,
          channels: _channels,
          travelPlans: isFriend ? _travelPlans : const [],
          onSuggestTip: isFriend ? (p) => _suggestTip(p, first) : null,
        ),
      ],
    );
  }

  void _load() {
    _loadSocial();
    MemberInstagramRepository(Supabase.instance.client)
        .forUser(widget.userId)
        .then((h) {
          if (mounted) setState(() => _instagram = h);
        })
        .catchError((_) {});
    setState(() {
      _future = _repo.getProfileIdentity(widget.userId);
      _layoutFuture = null;
    });
    _future
        .then((identity) {
          if (!mounted ||
              identity?.relationshipStatus != RelationshipStatus.accepted) {
            return;
          }
          setState(() {
            _layoutFuture = _loadLayoutData(identity!);
          });
        })
        .catchError((_) {});
  }

  Future<FriendProfileLayoutData> _loadLayoutData(
    ProfileIdentity identity,
  ) async {
    final myId = Supabase.instance.client.auth.currentUser?.id ?? '';
    final results = await Future.wait([
      _visitedRepo.loadPassportVenues(widget.userId),
      _wishlistRepo.loadWishlistVenues(widget.userId),
      _wishlistRepo.loadWishlistVenues(myId),
      _repo.getProfileIdentity(myId),
    ]);
    final entries = results[0] as List<VenueEntry>;
    final wishlist = results[1] as List<PassportVenue>;
    final myWishlist = results[2] as List<PassportVenue>;
    final myIdentity = results[3] as ProfileIdentity?;
    final visits = flattenFriendVisits(entries);

    var coverPhotos = <String, String>{};
    try {
      // Only the verdicts Overview shows; the All screen loads its own.
      coverPhotos = await _photoRepo.loadCoverPhotoUrlsForVisits([
        for (final v in visits.take(friendVerdictPreviewCount)) v.visit.id,
      ]);
    } catch (_) {
      // Photo rows just fall back to PhotoOrTile's own tile — never
      // blocks the rest of the screen.
    }

    // For the Passport tab's booklet — country chips, stamp semantic
    // labels. Same "never blocks the rest of the screen, falls back to
    // the bare country code" precedent as the main Passport screen's own
    // identical load.
    var countryNameByCode = <String, String>{};
    try {
      final countries = await getAllCountries(Supabase.instance.client);
      countryNameByCode = {for (final c in countries) c.code: c.name};
    } catch (_) {}

    final extras = await _loadRoundOneExtras(myId);

    return FriendProfileLayoutData(
      upcomingEvents: extras.upcoming,
      myVisitedEntries: extras.myVisited,
      tripsTogether: extras.trips,
      identity: identity,
      myIdentity: myIdentity,
      visitedEntries: entries,
      visits: visits,
      wishlist: wishlist,
      myWishlist: myWishlist,
      sharedKeys: sharedWishlistKeys(
        wishlist: wishlist,
        myWishlist: myWishlist,
      ),
      stats: FriendProfileStats.from(entries),
      coverPhotoByVisitId: coverPhotos,
      countryNameByCode: countryNameByCode,
    );
  }

  /// Friends round one (2026-11-22): the friend's events, the viewer's own
  /// Passport and intents, and trips both are on. Each
  /// falls back to empty on its own, so a failure here only hides a
  /// section and never the profile.
  Future<
    ({
      List<FriendUpcomingEvent> upcoming,
      List<VenueEntry> myVisited,
      List<PlannedTrip> trips,
    })
  >
  _loadRoundOneExtras(String myId) async {
    Future<T> orElse<T>(Future<T> future, T fallback) =>
        future.catchError((Object _) => fallback);

    final (going, interested, myIntents, myVisited, myTrips) = await (
      orElse(
        _attendanceRepo.getFriendUpcomingEvents(
          userId: widget.userId,
          status: EventIntentStatus.going,
        ),
        const <Event>[],
      ),
      orElse(
        _attendanceRepo.getFriendUpcomingEvents(
          userId: widget.userId,
          status: EventIntentStatus.interested,
        ),
        const <Event>[],
      ),
      orElse(
        _attendanceRepo.getMyIntents(myId),
        const <String, EventIntentStatus>{},
      ),
      orElse(_visitedRepo.loadPassportVenues(myId), const <VenueEntry>[]),
      orElse(_tripsRepo.loadTrips(myId), const <PlannedTrip>[]),
    ).wait;
    final members = await orElse(
      _tripsRepo.loadAcceptedMemberIds([for (final t in myTrips) t.id]),
      const <String, Set<String>>{},
    );
    return (
      upcoming: friendUpcomingEvents(
        going: going,
        interested: interested,
        myIntents: myIntents,
      ),
      myVisited: myVisited,
      trips: tripsWithFriend(
        trips: myTrips,
        membersByTrip: members,
        friendId: widget.userId,
        today: DateTime.now(),
      ),
    );
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: CsTypography.metadata.copyWith(color: AppColors.textOnDark),
        ),
        backgroundColor: isError ? AppColors.error : AppColors.forestGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _sendRequest() async {
    try {
      await _repo.sendRequest(widget.userId);
      _load();
      if (mounted) {
        PushService.instance.askAfter(context, const FriendsPrompt());
      }
    } on PostgrestException catch (e) {
      _showSnack(e.message, isError: true);
    }
  }

  Future<void> _accept(String friendshipId) async {
    try {
      await _repo.acceptRequest(friendshipId);
      _load();
      if (mounted) {
        PushService.instance.askAfter(context, const FriendsPrompt());
      }
    } on PostgrestException catch (e) {
      _showSnack(e.message, isError: true);
    }
  }

  Future<void> _decline(String friendshipId) async {
    try {
      await _repo.declineRequest(friendshipId);
      _load();
    } on PostgrestException catch (e) {
      _showSnack(e.message, isError: true);
    }
  }

  Future<void> _removeFriend() async {
    final friends = await _repo.getFriends();
    final match = friends.where((f) => f.friendId == widget.userId);
    if (match.isEmpty) return;
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.warmWhite,
        title: Text(
          'Remove friend?',
          style: CsTypography.placeTitle.copyWith(
            color: AppColors.forestGreen,
            fontSize: 18,
          ),
        ),
        content: Text(
          'You will no longer be friends. Either of you can send a new '
          'request later.',
          style: CsTypography.body.copyWith(color: AppColors.taupe),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: CsTypography.bodyMedium.copyWith(color: AppColors.taupe),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Remove',
              style: CsTypography.bodyMedium.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repo.removeFriendship(match.first.friendshipId);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      _showSnack('Could not remove. Please try again.', isError: true);
    }
  }

  Future<void> _blockUser(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.warmWhite,
        title: Text(
          'Block $name?',
          style: CsTypography.placeTitle.copyWith(
            color: AppColors.forestGreen,
            fontSize: 18,
          ),
        ),
        content: Text(
          "You'll no longer see each other's content, and any existing "
          'friendship will end.',
          style: CsTypography.body.copyWith(color: AppColors.taupe),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: CsTypography.bodyMedium.copyWith(color: AppColors.taupe),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Block',
              style: CsTypography.bodyMedium.copyWith(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.blockUser(widget.userId);
      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Blocked $name.',
            style: CsTypography.metadata.copyWith(color: AppColors.textOnDark),
          ),
          backgroundColor: AppColors.forestGreen,
          duration: const Duration(seconds: 2),
        ),
      );
    } on PostgrestException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Could not block. Please try again.', isError: true);
    }
  }

  Future<void> _reportProfile() => showReportSheet(
    context,
    contentType: ReportContentType.profile,
    contentId: widget.userId,
  );

  Future<String?> _incomingFriendshipId(String requesterId) async {
    final incoming = await _repo.getIncomingRequests();
    final match = incoming.where((r) => r.otherUserId == requesterId);
    return match.isEmpty ? null : match.first.friendshipId;
  }

  String _labelFor(ProfileIdentity identity) =>
      identity.displayName?.trim().isNotEmpty == true
      ? identity.displayName!
      : identity.label;

  Future<void> _planDinner(
    FriendProfileLayoutData data,
    PassportVenue? preselected,
  ) async {
    final sent = await showPlanDinnerSheet(
      context,
      data: data,
      viewerUserId: Supabase.instance.client.auth.currentUser?.id ?? '',
      preselected: preselected,
    );
    if (!sent || !mounted) return;
    _showSnack('Sent to ${data.friendName}.');
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.deepGreen,
        body: FutureBuilder<ProfileIdentity?>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const _LoadingState();
            }
            final identity = snap.data;
            if (snap.hasError || identity == null) {
              return const _ErrorState();
            }
            if (identity.relationshipStatus != RelationshipStatus.accepted) {
              return NonFriendProfile(
                identity: identity,
                isSelf:
                    identity.id ==
                    Supabase.instance.client.auth.currentUser?.id,
                onSendRequest: _sendRequest,
                onAccept: () async {
                  final friendshipId = await _incomingFriendshipId(identity.id);
                  if (friendshipId != null) _accept(friendshipId);
                },
                onDecline: () async {
                  final friendshipId = await _incomingFriendshipId(identity.id);
                  if (friendshipId != null) _decline(friendshipId);
                },
                onBlock: () => _blockUser(_labelFor(identity)),
                onReport: _reportProfile,
                heroPhotoUrl: _heroUrl,
                extras: _extras(_labelFor(identity), isFriend: false),
              );
            }
            return FutureBuilder<FriendProfileLayoutData>(
              future: _layoutFuture,
              builder: (context, layoutSnap) {
                if (layoutSnap.connectionState == ConnectionState.waiting ||
                    _layoutFuture == null) {
                  return const _LoadingState();
                }
                final data = layoutSnap.data;
                if (layoutSnap.hasError || data == null) {
                  return const _ErrorState();
                }
                return NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    SliverToBoxAdapter(
                      child: FriendProfileHeaderTop(
                        friendPhoto: data.identity.avatarUrl,
                        heroPhotoUrl: _heroUrl,
                        name: data.friendName,
                        username: data.identity.username,
                        stamps: data.stats.stamps,
                        stars: data.stats.totalStars,
                        onBack: () => Navigator.pop(context),
                        onRemoveFriend: _removeFriend,
                        onBlock: () => _blockUser(data.friendName),
                        onReport: _reportProfile,
                        extras: _extras(data.friendName, isFriend: true),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: FriendProfileTabBarDelegate(
                        controller: _tabController,
                      ),
                    ),
                  ],
                  body: TabBarView(
                    controller: _tabController,
                    children: [
                      FriendProfileOverviewTab(
                        data: data,
                        onPlanTapped: () => _tabController.animateTo(2),
                      ),
                      FriendProfilePassportTab(data: data),
                      FriendProfileTogetherTab(
                        data: data,
                        wishlistRepo: _wishlistRepo,
                        viewerUserId:
                            Supabase.instance.client.auth.currentUser?.id ?? '',
                        onPlanDinner: (venue) => _planDinner(data, venue),
                      ),
                      FriendProfilePalateTab(data: data),
                      // The friend's Cellar, read only (2026-11-24). The
                      // real Cellar screen, loading itself; the visit
                      // places come from the visits already loaded here.
                      CellarBody(
                        key: PageStorageKey('cellar-${widget.userId}'),
                        ownerId: widget.userId,
                        ownerFirstName: data.friendName.split(' ').first,
                        visitPlaceById: {
                          for (final fv in data.visits)
                            fv.visit.id: fv.venue.name,
                        },
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _SimpleBackRow(),
      Expanded(
        child: Center(
          child: CircularProgressIndicator(
            color: AppColors.textOnDark,
            strokeWidth: 1.5,
          ),
        ),
      ),
    ],
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _SimpleBackRow(),
      Expanded(
        child: Center(
          child: Text(
            'Could not load this profile',
            style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
          ),
        ),
      ),
    ],
  );
}

class _SimpleBackRow extends StatelessWidget {
  const _SimpleBackRow();

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.base,
        CsSpacing.sm,
        CsSpacing.base,
        0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: EditorialBackButton(color: AppColors.ivory),
      ),
    ),
  );
}

// ── Non-friend / pending relationship — unchanged legacy UI ────────────
// Out of scope for the editorial redesign (see this file's own class doc):
