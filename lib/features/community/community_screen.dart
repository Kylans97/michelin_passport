import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/impressions.dart';
import '../../core/analytics/screen_usage.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../core/widgets/star_row.dart';
import '../../core/widgets/venue_thumbnail.dart';
import '../../data/repositories/event_social_repository.dart';
import '../../data/repositories/country_lookup.dart';
import '../../data/repositories/events_repository.dart';
import '../../data/repositories/friend_activity_repository.dart';
import '../../data/repositories/friendship_repository.dart';
import '../../data/repositories/hottest_places_repository.dart';
import '../../data/repositories/rankings_repository.dart';
import '../../data/repositories/restaurant_repository.dart';
import '../../models/event.dart';
import '../../models/friendship.dart';
import '../../models/going_member_count.dart';
import '../../models/photo_framing.dart';
import '../../models/ranking_entry.dart';
import '../../models/restaurant.dart';
import '../events/event_detail_screen.dart';
import '../events/events_screen.dart';
import '../friends/add_friend_screen.dart';
import '../friends/friend_profile_screen.dart';
import '../friends/friends_screen.dart';
import '../restaurants/restaurant_detail_screen.dart';
import 'community_rankings_screen.dart';
import 'dining_together_screen.dart';
import 'friends_activity.dart';
import 'friends_activity_screen.dart';
import 'friends_plans.dart';
import '../friends/friends_together_data.dart';
import 'widgets/friends_round_one_sections.dart';
import '../../data/repositories/group_repository.dart';
import '../groups/groups_screen.dart';
import 'widgets/friend_activity_row.dart';
import 'widgets/community_events_preview.dart';
import 'widgets/community_local_tab_bar.dart';
import 'widgets/community_ranking_preview.dart';
import 'widgets/challenges_preview.dart';
import 'widgets/community_shared.dart';
import 'widgets/friends_circle_row.dart';

/// Community — Navigation & Information Architecture V2's fourth primary
/// destination. "What are other Mantelier members interested in?"
///
/// COMMUNITY & FRIENDS FOUNDATION V1: introduces two local top-level tabs
/// — COMMUNITY (discovery/activity across the wider Mantelier
/// community) and FRIENDS (personal activity from people the user
/// follows) — the same persistent-local-tab pattern Passport's own
/// PASSPORT/WISHLIST/RANKING/TRIPS subsections already established:
/// switching never pushes a route, never leaves this screen, and
/// Community stays the selected bottom-nav destination for both. This
/// does NOT rename or replace the existing standalone Friends feature
/// (`lib/features/friends/`, still reachable from Profile) — FRIENDS here
/// is a new, additional entry point built entirely on that same existing
/// `FriendshipRepository`/`Friendship` data, never a parallel source.
/// See `docs/Architecture/COMMUNITY_FRIENDS_UX.md` for that feature's own
/// prior architecture and its Step 1 decision to keep "Friends" (not
/// "Community") as the social feature's own label — this task's own
/// brief supersedes that naming note by design, folding both concepts
/// under one Community destination with an explicit internal split.
///
/// A bottom-tab body (no own `Scaffold`, matching `ExploreScreen`/
/// `PassportScreen`'s established convention).
/// Whether Community shows the Dining Together teaser. Off for launch;
/// see the comment where it is used.
const bool showDiningTogether = false;

class CommunityScreen extends StatefulWidget {
  final Future<List<CommunityRankingEntry>> Function()? loadCommunityRankings;
  final Future<Restaurant?> Function(String id)? getRestaurantById;
  final Future<List<Event>> Function()? loadUpcomingEvents;
  final Future<GoingMemberCount> Function(String eventId)? loadGoingMemberCount;
  final Future<List<Friendship>> Function()? loadFriends;
  final Future<List<FriendActivity>> Function(List<Friendship> friends)?
  loadFriendActivity;
  final Future<FriendsTabExtras> Function(List<Friendship> friends)?
  loadFriendsExtras;

  /// Test seam for the Groups tab; defaults to the real repository.
  final GroupRepository? groupRepository;

  /// Test seam for the Hottest Places hero's editorial picks.
  final Future<List<HottestPlace>> Function()? loadHottestPlaces;

  const CommunityScreen({
    super.key,
    this.loadHottestPlaces,
    this.loadCommunityRankings,
    this.getRestaurantById,
    this.loadUpcomingEvents,
    this.loadGoingMemberCount,
    this.loadFriends,
    this.loadFriendActivity,
    this.loadFriendsExtras,
    this.groupRepository,
  });

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  CommunityTopTab _tab = CommunityTopTab.community;

  // Lazily populated as each tab is first visited, then cached for the
  // lifetime of this screen — the same IndexedStack-caching pattern
  // PassportScreen's own four subsections already use, so switching
  // Community ↔ Friends never re-fetches or loses scroll position once
  // visited once.
  late final Map<CommunityTopTab, Widget> _bodies = {
    CommunityTopTab.community: _CommunityTabBody(
      loadHottestPlaces: widget.loadHottestPlaces,
      loadCommunityRankings: widget.loadCommunityRankings,
      getRestaurantById: widget.getRestaurantById,
      loadUpcomingEvents: widget.loadUpcomingEvents,
      loadGoingMemberCount: widget.loadGoingMemberCount,
    ),
  };

  void _selectTab(CommunityTopTab tab) {
    setState(() {
      _tab = tab;
      _bodies.putIfAbsent(
        tab,
        () => switch (tab) {
          CommunityTopTab.friends => _FriendsTabBody(
            loadFriends: widget.loadFriends,
            loadFriendActivity: widget.loadFriendActivity,
            loadFriendsExtras: widget.loadFriendsExtras,
          ),
          CommunityTopTab.groups => GroupsScreen(
            embedded: true,
            repository: widget.groupRepository,
          ),
          CommunityTopTab.community => _CommunityTabBody(
            loadHottestPlaces: widget.loadHottestPlaces,
            loadCommunityRankings: widget.loadCommunityRankings,
            getRestaurantById: widget.getRestaurantById,
            loadUpcomingEvents: widget.loadUpcomingEvents,
            loadGoingMemberCount: widget.loadGoingMemberCount,
          ),
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.deepGreen,
    child: Column(
      // Header Alignment Fix (unchanged reasoning): stretch forces every
      // direct child to the full tight width, so the header/tab-bar
      // Columns/Rows left-align against real bounds instead of shrinking
      // to their own widest line.
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.lg,
              CsSpacing.pageHorizontal,
              CsSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Community',
                  style: CsTypography.screenTitle.copyWith(
                    color: AppColors.ivory,
                  ),
                ),
                const SizedBox(height: CsSpacing.xs),
                Text(
                  'Connect, follow and explore together.',
                  style: CsTypography.body.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            0,
            CsSpacing.pageHorizontal,
            0,
          ),
          child: CommunityLocalTabBar(selected: _tab, onSelect: _selectTab),
        ),
        Expanded(
          child: IndexedStack(
            index: _tab.index,
            children: [
              for (final tab in CommunityTopTab.values)
                _bodies[tab] ?? const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    ),
  );
}

// ── COMMUNITY tab ───────────────────────────────────────────────────────

/// Bundles a fetched Upcoming Events preview with the real, anonymous
/// Going count for each — fetched together so the combined result can be
/// memoized behind one `late final Future`, never re-fetched on rebuild.
class _EventsWithGoingCounts {
  final List<Event> events;
  final Map<String, GoingMemberCount> goingCounts;
  const _EventsWithGoingCounts(this.events, this.goingCounts);
}

class _CommunityTabBody extends StatefulWidget {
  final Future<List<HottestPlace>> Function()? loadHottestPlaces;
  final Future<List<CommunityRankingEntry>> Function()? loadCommunityRankings;
  final Future<Restaurant?> Function(String id)? getRestaurantById;
  final Future<List<Event>> Function()? loadUpcomingEvents;
  final Future<GoingMemberCount> Function(String eventId)? loadGoingMemberCount;

  const _CommunityTabBody({
    this.loadHottestPlaces,
    this.loadCommunityRankings,
    this.getRestaurantById,
    this.loadUpcomingEvents,
    this.loadGoingMemberCount,
  });

  @override
  State<_CommunityTabBody> createState() => _CommunityTabBodyState();
}

class _CommunityTabBodyState extends State<_CommunityTabBody> {
  // Hottest Places and the new Community Ranking preview both read the
  // exact same already-sorted (community_rating DESC) source — one fetch,
  // never two competing queries against the same view.
  late final Future<List<CommunityRankingEntry>> _rankingsFuture =
      _loadRankings();
  late final Future<_EventsWithGoingCounts> _eventsFuture =
      _loadEventsWithGoing();

  // Our own editorial picks (20261102150000). While there are none, the
  // hero keeps showing the community's number one, as before.
  late final Future<List<HottestPlace>> _hottestFuture = _loadHottest();

  /// How many picks the hero shows at most.
  static const _hottestShown = 3;

  // Hottest Places counts as seen once per visit to Community, the first
  // time it has a place to show (it sits at the top of the screen).
  bool _hottestSeenTracked = false;

  void _trackHottestSeen() {
    if (_hottestSeenTracked) return;
    _hottestSeenTracked = true;
    trackFeatureUsed(AnalyticsEvent.hottestPlacesSeen);
  }

  void _openHottest(String restaurantId) {
    trackFeatureUsed(AnalyticsEvent.hottestPlaceOpened);
    _openRestaurant(restaurantId);
  }

  Future<List<HottestPlace>> _loadHottest() async {
    try {
      final load =
          widget.loadHottestPlaces ??
          HottestPlacesRepository(Supabase.instance.client).loadCurrent;
      return await load();
    } catch (_) {
      return const [];
    }
  }

  Future<List<CommunityRankingEntry>> _loadRankings() async {
    try {
      final load =
          widget.loadCommunityRankings ??
          RankingsRepository(Supabase.instance.client).getCommunityRankings;
      return await load();
    } catch (_) {
      // Graceful omission, never a raw error surfaced on these sections —
      // matches this screen's own established Hottest Places behavior.
      return const [];
    }
  }

  Future<_EventsWithGoingCounts> _loadEventsWithGoing() async {
    List<Event> events;
    try {
      final load =
          widget.loadUpcomingEvents ??
          () => EventsRepository(
            Supabase.instance.client,
          ).loadEvents(from: DateTime.now());
      events = await load();
    } catch (_) {
      return const _EventsWithGoingCounts([], {});
    }
    if (events.isEmpty) return _EventsWithGoingCounts(events, const {});

    // The events LIST itself must never depend on the Going-count signal
    // resolving — everything below (including constructing the fallback
    // repository) is scoped to its own try/catch so a failure here only
    // ever costs the "N going" line on affected cards, never the events
    // themselves.
    final preview = events.take(3).toList();
    Map<String, GoingMemberCount> goingCounts = const {};
    try {
      final loadGoing =
          widget.loadGoingMemberCount ??
          EventSocialRepository(Supabase.instance.client).getGoingMemberCount;
      final results = await Future.wait(
        preview.map((event) async {
          try {
            return MapEntry(event.id, await loadGoing(event.id));
          } catch (_) {
            // A single event's Going count failing to load never blocks
            // the rest of the preview — that event's line simply omits it.
            return null;
          }
        }),
      );
      goingCounts = {
        for (final r in results)
          if (r != null) r.key: r.value,
      };
    } catch (_) {
      // loadGoing itself failed to construct (e.g. no live Supabase
      // session) — every card just omits its Going line.
    }
    return _EventsWithGoingCounts(events, goingCounts);
  }

  Future<void> _openRestaurant(String restaurantId) async {
    final getById =
        widget.getRestaurantById ??
        RestaurantRepository(Supabase.instance.client).getById;
    final restaurant = await getById(restaurantId);
    if (!mounted || restaurant == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RestaurantDetailScreen(
          restaurant: restaurant,
          openSource: AnalyticsOpenSource.community,
        ),
      ),
    );
  }

  void _openCommunityRankings() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CommunityRankingsScreen()),
  );

  void _openDiningTogether() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const DiningTogetherScreen()),
  );

  void _openEvent(Event event) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => EventDetailScreen(
        eventId: event.id,
        sourceSurface: AnalyticsSourceSurface.discover,
        openSource: AnalyticsOpenSource.community,
      ),
    ),
  );

  void _openEventsScreen() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const EventsScreen()),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      CsSpacing.pageHorizontal,
      CsSpacing.lg,
      CsSpacing.pageHorizontal,
      floatingNavClearance(context),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<(List<HottestPlace>, List<CommunityRankingEntry>)>(
          future: (_hottestFuture, _rankingsFuture).wait,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            final (picks, ranking) =
                snap.data ??
                (const <HottestPlace>[], const <CommunityRankingEntry>[]);
            final cards = <Widget>[
              if (picks.isNotEmpty)
                for (final pick in picks.take(_hottestShown))
                  _HottestPlacesRestaurantCard(
                    restaurantId: pick.restaurantId,
                    name: pick.name,
                    city: pick.city,
                    countryFlag: pick.countryFlag,
                    michelinStars: pick.michelinStars,
                    imageUrl: pick.imageUrl,
                    imageFraming: pick.imageFraming,
                    logoUrl: pick.logoUrl,
                    // Product owner, 2026-11-30: "hottest places should say
                    // Editor's pick".
                    caption: "Editor's pick",
                    onTap: () => _openHottest(pick.restaurantId),
                  )
              else if (ranking.isNotEmpty)
                _HottestPlacesRestaurantCard(
                  restaurantId: ranking.first.restaurantId,
                  name: ranking.first.name,
                  city: ranking.first.city,
                  countryFlag: ranking.first.countryFlag,
                  michelinStars: ranking.first.michelinStars,
                  imageUrl: ranking.first.imageUrl,
                  imageFraming: ranking.first.imageFraming,
                  caption: 'Highest rated by the community',
                  rating: ranking.first.communityRating,
                  onTap: () => _openHottest(ranking.first.restaurantId),
                ),
            ];
            if (cards.isEmpty) {
              // Loading or genuinely empty — omit the whole section
              // rather than show a heading over nothing.
              return const SizedBox.shrink();
            }
            _trackHottestSeen();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CommunitySectionTitle('Hottest Places'),
                const SizedBox(height: CsSpacing.sm),
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(height: CsSpacing.sm),
                  cards[i],
                ],
                const SizedBox(height: CsSpacing.section),
              ],
            );
          },
        ),
        CommunitySectionTitle('Community Ranking'),
        const SizedBox(height: CsSpacing.sm),
        FutureBuilder<List<CommunityRankingEntry>>(
          future: _rankingsFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _SectionLoading();
            }
            return CommunityRankingPreview(
              entries: snap.data ?? const [],
              onTapEntry: (entry) => _openRestaurant(entry.restaurantId),
              onSeeFullRanking: _openCommunityRankings,
            );
          },
        ),
        const SizedBox(height: CsSpacing.section),
        // Trending Now — COMMUNITY V1 UI REFINEMENT explicitly hides this
        // section entirely rather than showing a placeholder/"coming
        // soon" state: no canonical trending source exists yet, and a
        // fabricated empty feature reads as unfinished. The extension
        // point is ready — reinsert a `CommunitySectionTitle('Trending
        // Now')` + real content block here once a genuine trending
        // signal exists; do not resurrect the old placeholder text.
        CommunitySectionTitle('Upcoming Events'),
        const SizedBox(height: CsSpacing.sm),
        FutureBuilder<_EventsWithGoingCounts>(
          future: _eventsFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _SectionLoading();
            }
            final data = snap.data ?? const _EventsWithGoingCounts([], {});
            return CommunityEventsPreview(
              events: data.events,
              goingCounts: data.goingCounts,
              onTapEvent: _openEvent,
              onSeeAll: data.events.isEmpty ? null : _openEventsScreen,
            );
          },
        ),
        const SizedBox(height: CsSpacing.section),
        // Recently Discovered — same reasoning as Trending Now above: no
        // canonical "recently discovered" source exists yet, so this
        // section is hidden entirely rather than shown empty. Reinsert a
        // `CommunitySectionTitle('Recently Discovered')` + real content
        // block once a genuine source exists.
        //
        // "Meet the Community" is deliberately absent — no genuine
        // editorial/user-story content exists yet (unchanged from before
        // this pass).
        //
        // Dining Together is hidden for launch (2026-10-31): its page is
        // a "Possible future concepts… Coming soon" placeholder, which
        // App Review can reject as incomplete (2.1/2.2). Flip
        // [showDiningTogether] once the concept is real.
        if (showDiningTogether) ...[
          CommunitySectionTitle('Dining Together'),
          const SizedBox(height: CsSpacing.xs),
          Text(
            'Great tables are better shared.',
            style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
          ),
          const SizedBox(height: CsSpacing.sm),
          CommunityActionLink(
            label: 'Discover the concept',
            onTap: _openDiningTogether,
          ),
        ],
      ],
    ),
  );
}

class _SectionLoading extends StatelessWidget {
  const _SectionLoading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: CsSpacing.md),
    child: Center(
      child: CircularProgressIndicator(
        color: AppColors.secondaryOnDark,
        strokeWidth: 1.5,
      ),
    ),
  );
}

/// Community's editorial hero: one of our own hottest places
/// (20261102150000), or, while there are none, the community's
/// highest-rated restaurant from `restaurant_rankings`. Deliberately not
/// styled as a generic Material dashboard card: dark-canvas editorial
/// treatment (VenueThumbnail, serif name, StarRow — gold there is correct,
/// it's the Michelin-star signal — everything else ivory/secondaryOnDark,
/// never gold on the rating numeral itself, and never gold for a pick:
/// it is editorial judgement, not an award).
class _HottestPlacesRestaurantCard extends StatelessWidget {
  final String restaurantId;
  final String name;
  final String city;
  final String countryFlag;
  final int michelinStars;
  final String? imageUrl;
  final PhotoFraming imageFraming;

  /// The venue's logo, shown only without [imageUrl] (20261102180000).
  final String? logoUrl;

  /// Why this place is here, under its name.
  final String caption;

  /// The community rating, for the computed number one only.
  final double? rating;
  final VoidCallback onTap;

  const _HottestPlacesRestaurantCard({
    required this.restaurantId,
    required this.name,
    required this.city,
    required this.countryFlag,
    required this.michelinStars,
    required this.imageUrl,
    required this.imageFraming,
    this.logoUrl,
    required this.caption,
    this.rating,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    trackImpression(
      AnalyticsEntityType.restaurant,
      restaurantId,
      ImpressionSurface.community,
    );
    return _buildCard(context);
  }

  Widget _buildCard(BuildContext context) => Semantics(
    button: true,
    label: [
      '$name, $city. $caption',
      if (rating != null) rating!.toStringAsFixed(1),
    ].join(', '),
    excludeSemantics: true,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CsRadius.medium),
        child: Container(
          padding: const EdgeInsets.all(CsSpacing.base),
          decoration: BoxDecoration(
            color: AppColors.brandGreenLight,
            borderRadius: BorderRadius.circular(CsRadius.medium),
            border: Border.all(color: AppColors.subtleBorderDark),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (imageUrl == null && logoUrl != null)
                HottestPlaceLogo(url: logoUrl!, size: 64)
              else
                VenueThumbnail(
                  imageUrl: imageUrl,
                  framing: imageFraming,
                  size: 64,
                ),
              const SizedBox(width: CsSpacing.base),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RESTAURANT',
                      style: CsTypography.eyebrow.copyWith(
                        color: AppColors.secondaryOnDark,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.placeTitle.copyWith(
                        color: AppColors.textOnDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (michelinStars > 0) ...[
                          StarRow(count: michelinStars, size: 12),
                          const SizedBox(width: CsSpacing.xs),
                        ],
                        Flexible(
                          child: Text(
                            '$countryFlag $city',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.secondaryOnDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: CsSpacing.xs),
                    Text(
                      caption,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    ),
                  ],
                ),
              ),
              if (rating != null) ...[
                const SizedBox(width: CsSpacing.sm),
                Text(
                  rating!.toStringAsFixed(1),
                  style: CsTypography.largeMetric.copyWith(
                    color: AppColors.ivory,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

// ── FRIENDS tab ─────────────────────────────────────────────────────────

class _FriendsTabBody extends StatefulWidget {
  final Future<List<Friendship>> Function()? loadFriends;
  final Future<List<FriendActivity>> Function(List<Friendship> friends)?
  loadFriendActivity;
  final Future<FriendsTabExtras> Function(List<Friendship> friends)?
  loadFriendsExtras;
  const _FriendsTabBody({
    this.loadFriends,
    this.loadFriendActivity,
    this.loadFriendsExtras,
  });

  @override
  State<_FriendsTabBody> createState() => _FriendsTabBodyState();
}

class _FriendsTabBodyState extends State<_FriendsTabBody> {
  late final Future<List<Friendship>> _friendsFuture = _load();
  late final Future<_FriendActivityData> _activityFuture = _loadActivity();
  late final Future<FriendsTabExtras> _extrasFuture = _loadExtras();
  late final Future<(_FriendActivityData, FriendsTabExtras)> _roundOneFuture = (
    _activityFuture,
    _extrasFuture,
  ).wait;

  /// How many plans, events and loved places the FRIENDS tab previews.
  static const _roundOnePreviewCount = 3;
  static const _winePreviewCount = 2;

  /// How many items the FRIENDS tab previews before "All activity →".
  static const _activityPreviewCount = 5;

  Future<List<Friendship>> _load() async {
    try {
      final load =
          widget.loadFriends ??
          FriendshipRepository(Supabase.instance.client).getFriends;
      return await load();
    } catch (_) {
      return const [];
    }
  }

  // Never throws: an activity hiccup shows the quiet empty line, never an
  // error over the rest of the tab. Zero friends never touches the network.
  Future<_FriendActivityData> _loadActivity() async {
    final friends = await _friendsFuture;
    if (friends.isEmpty) return const _FriendActivityData([], {});
    try {
      final load =
          widget.loadFriendActivity ??
          (friends) => FriendActivityRepository(
            Supabase.instance.client,
          ).load(friends: friends);
      final activity = await load(friends);
      var countryNameByCode = <String, String>{};
      if (activity.isNotEmpty && widget.loadFriendActivity == null) {
        try {
          final countries = await getAllCountries(Supabase.instance.client);
          countryNameByCode = {for (final c in countries) c.code: c.name};
        } catch (_) {}
      }
      return _FriendActivityData(activity, countryNameByCode);
    } catch (_) {
      return const _FriendActivityData([], {});
    }
  }

  // Friends round one (2026-11-22): plans, the viewer's own intents and
  // visited venues, and friends' wines. Never throws, like the activity
  // load; a test that injects activity but no extras gets none, so it
  // never reaches Supabase.
  Future<FriendsTabExtras> _loadExtras() async {
    final friends = await _friendsFuture;
    if (friends.isEmpty) return FriendsTabExtras.empty;
    final load = widget.loadFriendsExtras;
    if (load == null && widget.loadFriendActivity != null) {
      return FriendsTabExtras.empty;
    }
    try {
      return await (load ??
          FriendActivityRepository(Supabase.instance.client).loadExtras)(
        friends,
      );
    } catch (_) {
      return FriendsTabExtras.empty;
    }
  }

  void _openAllActivity(_FriendActivityData data) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => FriendsActivityScreen(
        activity: data.activity,
        countryNameByCode: data.countryNameByCode,
      ),
    ),
  );

  void _openFriendProfile(Friendship friend) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => FriendProfileScreen(userId: friend.friendId),
    ),
  );

  void _openFriendsScreen() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const FriendsScreen()),
  );

  void _openAddFriend() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AddFriendScreen()),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      CsSpacing.pageHorizontal,
      CsSpacing.lg,
      CsSpacing.pageHorizontal,
      floatingNavClearance(context),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CommunitySectionTitle('Your Circle'),
        const SizedBox(height: CsSpacing.sm),
        FutureBuilder<List<Friendship>>(
          future: _friendsFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _SectionLoading();
            }
            return FriendsCircleRow(
              friends: snap.data ?? const [],
              onTapFriend: _openFriendProfile,
              onSeeAll: _openFriendsScreen,
              onFindPeople: _openAddFriend,
            );
          },
        ),
        // Challenges and standings (20261101870000): nothing at all until
        // the server has them.
        const ChallengesPreview(),
        FutureBuilder<(_FriendActivityData, FriendsTabExtras)>(
          future: _roundOneFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            final (data, extras) =
                snap.data ??
                (const _FriendActivityData([], {}), FriendsTabExtras.empty);
            final events = eventsWithFriends(
              activity: data.activity,
              myIntents: extras.myIntents,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (extras.plans.isNotEmpty) ...[
                  const SizedBox(height: CsSpacing.section),
                  CommunitySectionTitle('Plans in motion'),
                  const SizedBox(height: CsSpacing.sm),
                  for (final plan in extras.plans) FriendPlanRow(plan: plan),
                ],
                if (events.isNotEmpty) ...[
                  const SizedBox(height: CsSpacing.section),
                  CommunitySectionTitle('Coming up with friends'),
                  const SizedBox(height: CsSpacing.sm),
                  for (final item in events.take(_roundOnePreviewCount))
                    EventWithFriendsRow(item: item),
                  if (events.length > _roundOnePreviewCount) ...[
                    const SizedBox(height: CsSpacing.xs),
                    CommunityActionLink(
                      label: 'All ${events.length} events',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              EventsWithFriendsScreen(items: events),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            );
          },
        ),
        const SizedBox(height: CsSpacing.section),
        CommunitySectionTitle("Friends' Activity"),
        const SizedBox(height: CsSpacing.sm),
        // Derived from what friends already share with you — see
        // FriendActivityRepository. Empty (no friends, or nothing shared
        // yet) keeps the restrained line, never fabricated activity.
        FutureBuilder<_FriendActivityData>(
          future: _activityFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _SectionLoading();
            }
            final data = snap.data ?? const _FriendActivityData([], {});
            if (data.activity.isEmpty) {
              return const CommunityEmptyNote(
                message: 'Activity from your friends will appear here.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in data.activity.take(_activityPreviewCount))
                  FriendActivityRow(
                    activity: item,
                    countryNameByCode: data.countryNameByCode,
                  ),
                if (data.activity.length > _activityPreviewCount) ...[
                  const SizedBox(height: CsSpacing.xs),
                  CommunityActionLink(
                    label: 'All activity',
                    onTap: () => _openAllActivity(data),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: CsSpacing.section),
        CommunitySectionTitle('Loved by your friends'),
        const SizedBox(height: CsSpacing.sm),
        // Friends round one (2026-11-22) fills what was a placeholder:
        // places friends scored highly that the viewer hasn't been to,
        // worked out from the same shared visits Friends' Activity already
        // loads, then the wines friends would drink again.
        FutureBuilder<(_FriendActivityData, FriendsTabExtras)>(
          future: _roundOneFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _SectionLoading();
            }
            final (data, extras) =
                snap.data ??
                (const _FriendActivityData([], {}), FriendsTabExtras.empty);
            final loved = venuesLovedByFriends(
              activity: data.activity,
              myVisitedKeys: extras.myVisitedKeys,
            );
            if (loved.isEmpty && extras.wines.isEmpty) {
              return const CommunityEmptyNote(
                message: 'Places your friends loved will appear here.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in loved.take(_roundOnePreviewCount))
                  LovedByFriendsRow(item: item),
                if (extras.wines.isNotEmpty) ...[
                  if (loved.isNotEmpty) const SizedBox(height: CsSpacing.md),
                  Text(
                    'IN THEIR GLASS',
                    style: CsTypography.editorialLabel().copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                  for (final wine in extras.wines.take(_winePreviewCount))
                    FriendAgainWineRow(item: wine),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _FriendActivityData {
  final List<FriendActivity> activity;
  final Map<String, String> countryNameByCode;
  const _FriendActivityData(this.activity, this.countryNameByCode);
}

/// A hottest place's logo from its own website (product owner,
/// 2026-11-30: "gebruik het logo van de eigen website"), on white so a
/// logo drawn for a white page reads as intended. Falls back to the
/// placeholder if the image can't load.
class HottestPlaceLogo extends StatelessWidget {
  final String url;
  final double size;
  const HottestPlaceLogo({super.key, required this.url, this.size = 64});

  @override
  Widget build(BuildContext context) => ClipRRect(
    // The corner VenueThumbnail draws beside it elsewhere.
    borderRadius: BorderRadius.circular(CsRadius.medium),
    child: Container(
      width: size,
      height: size,
      color: Colors.white,
      child: Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => VenueThumbnail(imageUrl: null, size: size),
      ),
    ),
  );
}
