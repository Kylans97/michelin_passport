import '../../core/widgets/detail_section_heading.dart';
import '../../core/widgets/venue_address_lines.dart';
import '../../core/widgets/venue_location_map.dart';
import '../../data/repositories/map_repository.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../editor_notes/venue_editor_note.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/analytics/photo_views.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/analytics/supabase_analytics_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/utils/phone_utils.dart';
import '../../core/utils/venue_lifecycle.dart';
import '../../core/widgets/personal_photos_preview.dart';
import '../../core/widgets/section_divider.dart';
import '../../core/widgets/subtle_text_action.dart';
import '../../core/widgets/venue_about_section.dart';
import '../../core/widgets/venue_team_section.dart';
import '../../core/widgets/venue_lifecycle_banner.dart';
import '../../core/widgets/venue_score_strip.dart';
import '../../core/widgets/venue_guide_links.dart';
import '../../core/widgets/venue_utility_actions.dart';
import '../profile/widgets/owner_preview_marker.dart';
import '../../data/repositories/award_history_repository.dart';
import '../../data/repositories/events_repository.dart';
import '../../data/repositories/follow_repository.dart';
import '../../data/repositories/hotel_repository.dart';
import '../../data/repositories/planned_trips_repository.dart';
import '../../data/repositories/venue_about_repository.dart';
import '../../data/repositories/venue_instagram_repository.dart';
import '../../data/repositories/venue_team_repository.dart';
import '../../models/venue_team_member.dart';
import '../../data/repositories/visited_repository.dart';
import '../../data/repositories/wishlist_repository.dart';
import '../../models/event.dart';
import '../../models/hotel.dart';
import '../../models/passport_venue.dart';
import '../../models/published_venue_photo.dart';
import '../../models/restaurant.dart';
import '../../models/save_outcome.dart';
import '../passport/stamp_ceremony.dart';
import '../../models/visit.dart';
import '../events/event_detail_screen.dart';
import '../events/widgets/hosted_events_section.dart';
import '../planning/widgets/plan_venue_sheet.dart';
import '../restaurants/widgets/award_history_action.dart';
import '../passport/widgets/add_visit_flow.dart';
import 'award_history_screen.dart';
import 'widgets/hotel_hero.dart';
import 'widgets/hotel_restaurants_card.dart';
import 'widgets/hotel_stays_card.dart';
import '../notifications/push_service.dart';
import '../friends/widgets/venue_friends_been_row.dart';
import '../friends/widgets/venue_friends_photos.dart';
import '../friends/widgets/venue_recommendations_section.dart';
import '../../core/widgets/venue_signature_dish_section.dart';
import '../../data/repositories/venue_signature_dish_repository.dart';
import '../../models/venue_signature_dish.dart';
import '../stays/stay_detail_screen.dart';
import '../lists/add_to_member_list_sheet.dart';
import '../groups/share_to_group_sheet.dart';
import '../../models/group.dart' show GroupShareKind, GroupShareTarget;

const _signInMessage = 'Sign in to save stays and wishlist hotels.';

/// Hotel detail screen: identity, location, external links, the Michelin
/// restaurants linked to this hotel (when any exist), the user's own stay
/// history, and wishlist/plan-a-stay personal state.
class HotelDetailScreen extends StatefulWidget {
  final Hotel hotel;

  /// Owner preview only — see RestaurantDetailScreen.aboutTextOverride's
  /// own doc comment, identical reasoning.
  final String? aboutTextOverride;

  /// Owner preview only — see RestaurantDetailScreen.teamOverride.
  final List<VenueTeamMember>? teamOverride;

  /// Owner and reviewer preview only: a pending signature dish shown in
  /// place of the approved one, like [aboutTextOverride].
  final SignatureDish? signatureDishOverride;

  /// Owner preview only — see RestaurantDetailScreen.photosOverride's own
  /// doc comment, identical reasoning.
  final List<PublishedVenuePhoto>? photosOverride;

  /// Owner preview only — see RestaurantDetailScreen.isPreview's own doc
  /// comment, identical reasoning. Linked-restaurants (DINING) is
  /// venue-level content a visitor sees, same as award history/hosted
  /// events on the restaurant side — not gated by this flag either.
  final bool isPreview;

  /// Owner preview only — see RestaurantDetailScreen.previewIsStale's own
  /// doc comment, identical reasoning.
  final bool previewIsStale;

  /// Where this page was opened from, for analytics; null when unattributed.
  final AnalyticsOpenSource? openSource;

  /// The news article or event id when [openSource] is news or event.
  final String? openSourceId;

  const HotelDetailScreen({
    super.key,
    required this.hotel,
    this.aboutTextOverride,
    this.teamOverride,
    this.signatureDishOverride,
    this.photosOverride,
    this.isPreview = false,
    this.previewIsStale = false,
    this.openSource,
    this.openSourceId,
  });

  @override
  State<HotelDetailScreen> createState() => _HotelDetailScreenState();
}

class _HotelDetailScreenState extends State<HotelDetailScreen> {
  // Where the hotel is, for the small map under Location & contact. Never
  // throws: no coordinates, or no Supabase (tests), is simply no map.
  late final Future<(double, double)?> _point = () async {
    try {
      final id = widget.hotel.id;
      return (await MapRepository(
        Supabase.instance.client,
      ).loadHotelCoordinates([id]))[id];
    } catch (_) {
      return null;
    }
  }();

  late final _hotelRepo = HotelRepository(Supabase.instance.client);
  late final _visitedRepo = VisitedRepository(Supabase.instance.client);
  late final _wishlistRepo = WishlistRepository(Supabase.instance.client);
  late final _followRepo = FollowRepository(Supabase.instance.client);
  late final _plannedTripsRepo = PlannedTripsRepository(
    Supabase.instance.client,
  );
  late final _awardHistoryRepo = AwardHistoryRepository(
    Supabase.instance.client,
  );
  late final _eventsRepo = EventsRepository(Supabase.instance.client);
  late final _venueAboutRepo = VenueAboutRepository(Supabase.instance.client);
  late final _signatureDishRepo = VenueSignatureDishRepository(
    Supabase.instance.client,
  );
  SignatureDish? _signatureDish;
  late final _venueTeamRepo = VenueTeamRepository(Supabase.instance.client);
  late final _instagramRepo = VenueInstagramRepository(
    Supabase.instance.client,
  );
  late final Future<List<Restaurant>> _linkedRestaurantsFuture =
      widget.hotel.hasMichelinRestaurant
      ? _hotelRepo.getLinkedRestaurants(widget.hotel.id)
      : Future.value(const <Restaurant>[]);
  // Events V2 Step 6 — never wired into a constructor param (matching
  // EventDetailScreen's own established seam). SupabaseAnalyticsService
  // persists only its own narrow set (page opens, website/Call/Directions
  // taps here) — see that class's own doc comment; everything else this
  // screen tracks is still discarded.
  late final AnalyticsService _analytics =
      SupabaseAnalyticsService.ofInstance();

  String? get _userId => Supabase.instance.client.auth.currentUser?.id;

  bool _loadingPersonalState = true;
  List<Visit> _stays = [];
  bool _isWishlisted = false;
  bool _wishlistSaving = false;
  bool _isFollowing = false;
  // Set once the member taps Follow / the heart on this screen; see
  // _loadPersonalState.
  bool _followTouched = false;
  bool _wishlistTouched = false;
  bool _followBusy = false;

  // Catalogue data, not personal state — loaded regardless of sign-in.
  // Starts false (action hidden) rather than showing then hiding it, since
  // most hotels resolve this within a single indexed round trip. Mirrors
  // RestaurantDetailScreen's _hasAwardHistory exactly.
  bool _hasAwardHistory = false;

  // Events V2 Step 8B — mirrors RestaurantDetailScreen's _hostedEvents
  // exactly. Production currently has zero event_hotels rows, so this
  // stays empty (section hidden) on every real device today — see the
  // Step 8B pre-final doc.
  List<Event> _hostedEvents = const [];

  // Mirrors RestaurantDetailScreen's _aboutText exactly — venue_about_
  // current (the latest APPROVED submission), starts hidden, a failed
  // lookup leaves it hidden rather than affecting the rest of the
  // screen. `null` is already exactly what VenueAboutSection itself
  // treats as "nothing to show."
  String? _aboutText;

  // The venue's approved team (venue_team_current). Same "starts empty,
  // only ever set on success" shape as _aboutText.
  List<VenueTeamMember> _team = const [];

  // The venue's approved Instagram account; venue content, so it loads in
  // a manager's preview too.
  String? _instagramHandle;

  // Mirrors RestaurantDetailScreen's _photos exactly — the hotel's full
  // published-photo set, one venue/one query, independent of hotel_hero
  // .dart's coverImageUrl fallback.
  List<PublishedVenuePhoto> _photos = const [];

  @override
  void initState() {
    super.initState();
    // A visitor's page open — never a manager's own preview.
    if (!widget.isPreview) {
      _analytics.track(
        AnalyticsEvent.venueDetailOpened,
        AnalyticsProperties(
          entityType: AnalyticsEntityType.hotel,
          entityId: widget.hotel.id,
          openSource: widget.openSource,
          openSourceId: widget.openSourceId,
        ),
      );
    }
    // Award history/hosted events/linked restaurants are venue-level
    // content a real visitor sees, so they always load, preview or not —
    // only _loadPersonalState itself is gated (see its own doc comment).
    _loadPersonalState();
    _checkAwardHistory();
    _loadHostedEvents();
    if (widget.aboutTextOverride != null) {
      _aboutText = widget.aboutTextOverride;
    } else {
      _loadAboutText();
    }
    if (widget.signatureDishOverride != null) {
      _signatureDish = widget.signatureDishOverride;
    } else {
      _loadSignatureDish();
    }
    if (widget.teamOverride != null) {
      _team = widget.teamOverride!;
    } else {
      _loadTeam();
    }
    _loadInstagram();
    if (widget.photosOverride != null) {
      _photos = widget.photosOverride!;
    } else {
      _loadPhotos();
    }
  }

  Future<void> _loadPhotos() async {
    try {
      final photos = await _hotelRepo.getPhotos(widget.hotel.id);
      if (!mounted) return;
      setState(() => _photos = photos);
    } catch (_) {
      // Leave the hero on its single cover photo (or gradient) on a
      // failed lookup — same reasoning as every other enhancement-content
      // load on this screen.
    }
  }

  Future<void> _loadInstagram() async {
    try {
      final handle = await _instagramRepo.loadCurrent(
        venueType: 'hotel',
        venueId: widget.hotel.id,
      );
      if (!mounted) return;
      setState(() => _instagramHandle = handle);
    } catch (_) {
      // No Instagram action on a failed lookup.
    }
  }

  Future<void> _loadTeam() async {
    try {
      final team = await _venueTeamRepo.loadCurrent(
        venueType: 'hotel',
        venueId: widget.hotel.id,
      );
      if (!mounted) return;
      setState(() => _team = team);
    } catch (_) {
      // Leave the section hidden on a failed lookup, like the about text.
    }
  }

  Future<void> _loadSignatureDish() async {
    try {
      final dish = await _signatureDishRepo.loadCurrent(
        venueType: 'hotel',
        venueId: widget.hotel.id,
      );
      if (!mounted) return;
      setState(() => _signatureDish = dish);
    } catch (_) {
      // Leave the section hidden on a failed lookup, like the about text.
    }
  }

  Future<void> _loadAboutText() async {
    try {
      final text = await _venueAboutRepo.loadCurrentText(
        venueType: 'hotel',
        venueId: widget.hotel.id,
      );
      if (!mounted) return;
      setState(() => _aboutText = text);
    } catch (_) {
      // Leave the section hidden on a failed lookup — same reasoning as
      // _checkAwardHistory/_loadHostedEvents above.
    }
  }

  // Events V2 Step 8B — mirrors RestaurantDetailScreen's
  // _loadHostedEvents exactly: a failed lookup (or zero qualifying
  // Events) silently leaves the section hidden, never surfaces an error.
  Future<void> _loadHostedEvents() async {
    try {
      final events = await _eventsRepo.loadHostedEventsForHotel(
        widget.hotel.id,
      );
      if (!mounted) return;
      setState(() => _hostedEvents = events);
    } catch (_) {
      // Leave the section hidden on a failed lookup.
    }
  }

  void _openEvent(Event event) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventDetailScreen(
          eventId: event.id,
          sourceSurface: AnalyticsSourceSurface.hostProfile,
          openSource: AnalyticsOpenSource.venue,
        ),
      ),
    );
  }

  Future<void> _checkAwardHistory() async {
    try {
      final hasHistory = await _awardHistoryRepo.hasAnyHotelHistory(
        widget.hotel.id,
      );
      if (!mounted) return;
      setState(() => _hasAwardHistory = hasHistory);
    } catch (_) {
      // Leave the action hidden on a failed check rather than risk opening
      // HotelAwardHistoryScreen to a broken state.
    }
  }

  void _openAwardHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HotelAwardHistoryScreen(hotel: widget.hotel),
      ),
    );
  }

  Future<void> _loadPersonalState() async {
    // Preview: personal state (stays/wishlisted/following) is meaningless
    // when previewing your own page — skipped entirely, same treatment as
    // not being signed in below.
    final uid = widget.isPreview ? null : _userId;
    if (uid == null) {
      // Not signed in (or previewing): nothing to load, catalogue browsing
      // stays available.
      setState(() => _loadingPersonalState = false);
      return;
    }
    try {
      // Started together so they run concurrently, then awaited in turn.
      final staysFuture = _visitedRepo.loadStaysForHotel(uid, widget.hotel.id);
      final wishlistedFuture = _wishlistRepo.isHotelWishlisted(
        userId: uid,
        hotelId: widget.hotel.id,
      );
      final followingFuture = _followRepo.isFollowingHotel(
        userId: uid,
        hotelId: widget.hotel.id,
      );
      // Each awaited on its own, and a tap before this returns wins —
      // see RestaurantDetailScreen._loadPersonalState.
      final stays = await _orNull(staysFuture);
      final wishlisted = await _orNull(wishlistedFuture);
      final following = await _orNull(followingFuture);
      if (!mounted) return;
      setState(() {
        if (stays != null) _stays = stays;
        if (wishlisted != null && !_wishlistTouched) {
          _isWishlisted = wishlisted;
        }
        if (following != null && !_followTouched) _isFollowing = following;
        _loadingPersonalState = false;
      });
    } catch (_) {
      // A failed personal-state load shouldn't block catalogue browsing —
      // fall back to "not yet" rather than showing an error for this.
      if (!mounted) return;
      setState(() => _loadingPersonalState = false);
    }
  }

  // A personal-state value that failed to load is null, not an error for
  // the whole page — see _loadPersonalState.
  Future<T?> _orNull<T>(Future<T> f) =>
      f.then<T?>((v) => v, onError: (Object _) => null);

  // Reloads just the stay history, e.g. after saving a new stay, so it
  // reflects the change immediately without leaving/reopening the screen.
  Future<void> _refreshStays() async {
    final uid = _userId;
    if (uid == null) return;
    try {
      final stays = await _visitedRepo.loadStaysForHotel(uid, widget.hotel.id);
      if (!mounted) return;
      setState(() => _stays = stays);
    } catch (_) {
      // Keep showing the previous list rather than clearing it on a
      // transient error.
    }
  }

  Future<void> _toggleWishlist() async {
    // Preview: the heart stays visible (a visitor sees it) but does
    // nothing — see widget.isPreview's own doc comment.
    if (widget.isPreview) return;
    final uid = _userId;
    if (uid == null) {
      _showSnack(_signInMessage, isError: true);
      return;
    }
    if (_wishlistSaving) return;

    _wishlistTouched = true;
    setState(() => _wishlistSaving = true);
    try {
      final nowWishlisted = await _wishlistRepo.toggleHotelWishlist(
        userId: uid,
        hotelId: widget.hotel.id,
      );
      if (!mounted) return;
      setState(() {
        _isWishlisted = nowWishlisted;
        _wishlistSaving = false;
      });
      _showSnack(nowWishlisted ? 'Added to wishlist' : 'Removed from wishlist');
    } catch (_) {
      if (!mounted) return;
      setState(() => _wishlistSaving = false);
      _showSnack('Could not update wishlist. Please try again.', isError: true);
    }
  }

  // Events V2 Step 6 — mirrors RestaurantDetailScreen._toggleFollow
  // exactly: optimistic, analytics only after the write succeeds.
  Future<void> _toggleFollow() async {
    // Preview: same as _toggleWishlist — inert, not hidden.
    if (widget.isPreview) return;
    final uid = _userId;
    if (uid == null) {
      _showSnack(_signInMessage, isError: true);
      return;
    }
    if (_followBusy) return;

    // Optimistic: the pill flips now and flips back if the write fails,
    // so the state is visible the moment it is tapped. [_followBusy]
    // only blocks a second tap while the write is in flight.
    _followTouched = true;
    final wasFollowing = _isFollowing;
    setState(() {
      _isFollowing = !wasFollowing;
      _followBusy = true;
    });
    try {
      if (wasFollowing) {
        await _followRepo.unfollowHotel(userId: uid, hotelId: widget.hotel.id);
      } else {
        await _followRepo.followHotel(userId: uid, hotelId: widget.hotel.id);
      }
      if (!mounted) return;
      setState(() => _followBusy = false);
      _analytics.track(
        wasFollowing
            ? AnalyticsEvent.followRemoved
            : AnalyticsEvent.followAdded,
        AnalyticsProperties(
          entityType: AnalyticsEntityType.hotel,
          entityId: widget.hotel.id,
        ),
      );
      if (!wasFollowing) {
        // The one place a follow can lead to notifications: a single
        // explanation the first time, nothing after (PushService).
        unawaited(
          PushService.instance.offerAfterFollow(context, widget.hotel.name),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isFollowing = wasFollowing;
        _followBusy = false;
      });
      _showSnack('Could not update. Please try again.', isError: true);
    }
  }

  Future<void> _openPlanStay() async {
    // Preview: inert — see _toggleWishlist's own comment; opening the
    // sheet at all would let a manager go on to actually save a stay.
    if (widget.isPreview) return;
    final uid = _userId;
    if (uid == null) {
      _showSnack(_signInMessage, isError: true);
      return;
    }
    final saved = await showPlanVenueSheet(
      context,
      venue: HotelVenue(widget.hotel),
      userId: uid,
      plannedTripsRepository: _plannedTripsRepo,
    );
    if (saved == true && mounted) _showSnack('Stay planned');
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: CsTypography.metadata.copyWith(color: AppColors.textOnDark),
        ),
        // Step 1B color rule: gold is reserved for MICHELIN Keys only —
        // this is a generic save/wishlist confirmation, not a Michelin
        // moment, so it reads forest-green rather than gold.
        backgroundColor: isError ? AppColors.error : AppColors.forestGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openAddStaySheet() async {
    // Preview: inert — see _openPlanStay's own comment.
    if (widget.isPreview) return;
    final uid = _userId;
    if (uid == null) {
      _showSnack(_signInMessage, isError: true);
      return;
    }
    // The same sheet as Passport → +, opened at this hotel.
    final result = await showAddVisitFlow(
      context,
      userId: uid,
      initialVenue: HotelVenue(widget.hotel),
    );
    if (result != null && mounted) {
      // Same order as RestaurantDetailScreen._openAddVisitSheet: the
      // stamp first, then this screen catches up underneath it.
      await celebrateNewStamp(context, EarnedStamp.visit(result.visit));
      if (!mounted) return;
      await _refreshStays();
      if (!mounted) return;
      final photoErrors = result.outcome == SaveOutcome.savedWithPhotoErrors;
      final wineErrors = result.outcome == SaveOutcome.savedWithWineErrors;
      _showSnack(
        photoErrors
            ? 'Stay saved, but some photos could not be uploaded.'
            : wineErrors
            ? 'Stay saved, but some wines could not be added.'
            : 'Stay saved',
        isError: photoErrors || wineErrors,
      );
    }
  }

  Future<void> _openMaps() async {
    final hotel = widget.hotel;
    final Uri uri;
    if (hotel.googlePlaceId != null && hotel.googlePlaceId!.isNotEmpty) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${hotel.googlePlaceId}&query_place_id=${hotel.googlePlaceId}',
      );
    } else {
      final query = Uri.encodeComponent('${hotel.name} ${hotel.cityName}');
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    }
    if (await canLaunchUrl(uri)) {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) _trackVenueAction(AnalyticsEvent.venueDirectionsOpened);
    }
  }

  // Call / Directions, after launchUrl returned true — the same boundary
  // as the website link below. Never from a manager's own preview.
  void _trackVenueAction(AnalyticsEvent event) {
    if (widget.isPreview) return;
    _analytics.track(
      event,
      AnalyticsProperties(
        entityType: AnalyticsEntityType.hotel,
        entityId: widget.hotel.id,
        sourceScreen: AnalyticsVenueDetailScreen.hotelDetail,
      ),
    );
  }

  // [trackAs] null (the default, e.g. the Michelin link) means "never
  // track this open" — only a caller that explicitly names a
  // destination (the website link today; booking_url once its own
  // action exists) fires venueBookingLinkOpened. Fired only after
  // launchUrl itself returns true (Analytics Contract §15's exact
  // boundary) — canLaunchUrl only confirms capability, not that an
  // attempt was actually made.
  Future<void> _openUrl(String url, {AnalyticsLinkDestination? trackAs}) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched && trackAs != null && !widget.isPreview) {
        _analytics.track(
          AnalyticsEvent.venueBookingLinkOpened,
          AnalyticsProperties(
            entityType: AnalyticsEntityType.hotel,
            entityId: widget.hotel.id,
            linkDestination: trackAs,
            sourceScreen: AnalyticsVenueDetailScreen.hotelDetail,
          ),
        );
      }
    }
  }

  // See RestaurantDetailScreen._openCall — only ever wired up with a tel:
  // URI buildTelUri already resolved, so failing silently matches
  // _openUrl/_openMaps.
  Future<void> _openCall(Uri uri) async {
    if (await canLaunchUrl(uri)) {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) _trackVenueAction(AnalyticsEvent.venuePhoneTapped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hotel = widget.hotel;
    final michelinUrl = hotel.michelinUrl;
    final websiteUrl = hotel.websiteUrl;
    final isAuthenticated = _userId != null;
    final latestStay = _stays.isEmpty ? null : _stays.first;
    final hasMichelinLink = michelinUrl != null && michelinUrl.isNotEmpty;
    final hasWebsiteLink = websiteUrl != null && websiteUrl.isNotEmpty;
    final worlds50BestUrl = (hotel.worlds50BestUrl?.isNotEmpty ?? false)
        ? hotel.worlds50BestUrl!
        : null;
    // See the identical note in restaurant_detail_screen.dart.
    final lifecycleState = resolveLifecycleState(
      status: hotel.status,
      isExpired: hotel.isExpired,
    );
    final websiteSuppressed =
        lifecycleState == VenueLifecycleState.permanentlyClosed;
    final callSuppressed =
        lifecycleState == VenueLifecycleState.permanentlyClosed ||
        lifecycleState == VenueLifecycleState.temporarilyClosed;
    // Same "presence of a usable tel: URI" signal as RestaurantDetailScreen.
    final telUri = (hotel.phone ?? '').isEmpty || callSuppressed
        ? null
        : buildTelUri(hotel.phone!);
    // Wired to venue_about_current (via _loadAboutText/_aboutText) — an
    // approved submission, or null/hidden when nothing has been approved
    // yet. See _aboutText's own doc comment.
    final aboutText = _aboutText;

    final guideLinks = VenueGuideLinks(
      onOpenMichelin: hasMichelinLink ? () => _openUrl(michelinUrl) : null,
      onOpenWorlds50Best: worlds50BestUrl == null
          ? null
          : () => _openUrl(worlds50BestUrl),
    );

    final scaffold = Scaffold(
      backgroundColor: AppColors.ivory,
      body: CustomScrollView(
        slivers: [
          HotelHero(
            hotel: hotel,
            onPhotosSeen: (ids) => trackVenuePhotosSeen(
              AnalyticsEntityType.hotel,
              widget.hotel.id,
              ids,
            ),
            photos: _photos,
            isPreview: widget.isPreview,
            isWishlisted: _isWishlisted,
            wishlistSaving: _wishlistSaving,
            onTapWishlist: _toggleWishlist,
            isFollowing: _isFollowing,
            followBusy: _followBusy,
            onTapFollow: _toggleFollow,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.xl,
                CsSpacing.pageHorizontal,
                100,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  VenueLifecycleBanner(
                    state: lifecycleState,
                    statusNote: hotel.statusNote,
                  ),

                  // The hero is the single primary identity + recognition
                  // area — hotel name and MICHELIN Keys/World's 50 Best
                  // both live there only. Just city/country as light
                  // supporting context here, shown once.
                  Text(
                    '${hotel.flagEmoji}  ${hotel.cityName}, '
                    '${hotel.countryName}',
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                  // The award line: history and the guides' own pages,
                  // side by side, since they speak about the same thing.
                  if (_hasAwardHistory || guideLinks.hasAny) ...[
                    const SizedBox(height: CsSpacing.sm),
                    Wrap(
                      spacing: CsSpacing.lg,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_hasAwardHistory)
                          AwardHistoryAction(onTap: _openAwardHistory),
                        if (guideLinks.hasAny) guideLinks,
                      ],
                    ),
                  ],
                  // Friends who've been — faces only, no scores. Personal
                  // state, so left out of the manager's preview.
                  if (!widget.isPreview && isAuthenticated)
                    VenueFriendsBeenRow(
                      entityType: 'hotel',
                      entityId: hotel.id,
                    ),

                  // The member's own actions, right under the introduction
                  // (2026-12-02): been here, plan, list, share. Directions,
                  // Website and Call moved to Location & contact at the
                  // foot of the page, where someone on their way looks.
                  const SizedBox(height: CsSpacing.lg),
                  VenueIconActions(
                    actions: [
                      VenueSecondaryAction(
                        icon: Icons.check_circle_outline_rounded,
                        label: 'Been here',
                        semanticsLabel: 'Add a stay',
                        onTap: _openAddStaySheet,
                      ),
                      VenueSecondaryAction(
                        icon: Icons.event_note_outlined,
                        label: 'Plan',
                        onTap: _openPlanStay,
                      ),
                      VenueSecondaryAction(
                        icon: Icons.bookmark_add_outlined,
                        label: 'Add to list',
                        onTap: widget.isPreview
                            ? () {}
                            : () => showAddToMemberListSheet(
                                context,
                                entityType: 'hotel',
                                entityId: widget.hotel.id,
                                venueName: widget.hotel.name,
                              ),
                      ),
                      VenueSecondaryAction(
                        icon: Icons.ios_share_rounded,
                        label: 'Share',
                        semanticsLabel: 'Share to a group',
                        onTap: widget.isPreview
                            ? () {}
                            : () => showShareToGroupSheet(
                                context,
                                target: GroupShareTarget(
                                  kind: GroupShareKind.hotel,
                                  id: widget.hotel.id,
                                  label: widget.hotel.name,
                                ),
                              ),
                      ),
                    ],
                  ),

                  // Our own editorial voice (20261102150000), never mixed
                  // with the venue's own About. Since 2026-12-02 it opens
                  // the page, straight after the introduction: it is why a
                  // member would go, so it comes before the practical part.
                  VenueEditorNote(
                    venueType: 'hotel',
                    venueId: widget.hotel.id,
                    venueName: widget.hotel.name,
                    allowEdit: !widget.isPreview,
                    leadingDivider: true,
                    trailingDivider: false,
                  ),

                  if (aboutText != null) ...[
                    const SectionDivider(),
                    VenueAboutSection(
                      text: aboutText,
                      heading: 'About',
                      headingStyle: detailSectionHeadingStyle,
                      foldLines: 6,
                    ),
                  ],

                  if (_team.isNotEmpty) ...[
                    const SectionDivider(),
                    VenueTeamSection(members: _team, venueType: 'hotel'),
                  ],

                  if (_signatureDish case final dish?) ...[
                    const SectionDivider(),
                    VenueSignatureDishSection(dish: dish),
                  ],

                  const SectionDivider(),

                  // ── History — recording a stay that already happened.
                  // "Add another stay"/"Add your first stay" lives here,
                  // beside the history it belongs to, never as a large
                  // top-of-screen CTA competing with venue navigation.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: DetailSectionHeading('Your stays')),
                      SubtleTextAction(
                        label: _stays.isNotEmpty
                            ? 'Add another stay'
                            : 'Add your first stay',
                        onTap: _openAddStaySheet,
                      ),
                    ],
                  ),
                  // Your own score sits with your stays since 2026-12-02,
                  // not in a SCORES block of its own near the top.
                  if (isAuthenticated && latestStay != null) ...[
                    const SizedBox(height: CsSpacing.md),
                    VenueOverallScore(
                      overall: latestStay.rating,
                      scores: [
                        ScoreDimension(
                          label: 'Service',
                          value: latestStay.serviceRating,
                        ),
                        ScoreDimension(
                          label: 'Room',
                          value: latestStay.roomRating,
                        ),
                        ScoreDimension(
                          label: 'Experience',
                          value: latestStay.experienceRating,
                        ),
                        ScoreDimension(
                          label: 'Value',
                          value: latestStay.valueRating,
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: CsSpacing.md),
                  HotelStaysCard(
                    isAuthenticated: isAuthenticated,
                    loading: _loadingPersonalState,
                    stays: _stays,
                    hotel: hotel,
                    signInMessage: _signInMessage,
                    onReturn: _refreshStays,
                  ),

                  // Your photos under your stays, without a label of
                  // their own; nothing shows when there are none.
                  if (latestStay != null) ...[
                    const SizedBox(height: CsSpacing.md),
                    PersonalPhotosPreview(latestVisitId: latestStay.id),
                  ],

                  // Friends' photos from stays they shared with friends.
                  // Members' photos, never the venue's gallery or cover;
                  // personal state, so left out of the manager's preview.
                  if (!widget.isPreview && isAuthenticated)
                    VenueFriendsPhotos(
                      entityType: 'hotel',
                      entityId: hotel.id,
                      onOpenVisit: (stay) => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StayDetailScreen(
                            hotel: hotel,
                            stay: stay,
                            linkToVenue: false,
                          ),
                        ),
                      ),
                    ),

                  // Friends' recommendations by name, other members only
                  // as a count; the member's own note once they've been.
                  if (!widget.isPreview && isAuthenticated)
                    VenueRecommendationsSection(
                      key: ValueKey('recs-${_stays.isNotEmpty}'),
                      entityType: 'hotel',
                      entityId: hotel.id,
                      canRecommend: _stays.isNotEmpty,
                    ),

                  if (hotel.hasMichelinRestaurant) ...[
                    const SectionDivider(),
                    const DetailSectionHeading('Dining'),
                    const SizedBox(height: CsSpacing.md),
                    HotelRestaurantsCard(future: _linkedRestaurantsFuture),
                  ],

                  // Events V2 Step 8B — same relative position DINING
                  // occupies: just before the closing Info/Location card.
                  if (_hostedEvents.isNotEmpty) ...[
                    const SectionDivider(),
                    HostedEventsSection(
                      events: _hostedEvents,
                      onTapEvent: _openEvent,
                    ),
                  ],

                  // Location & contact, at the foot (2026-12-02): a small
                  // map, the address and phone, then Directions, Website
                  // and Call, the hours, and the guides' own pages.
                  const SectionDivider(),
                  const DetailSectionHeading('Location & contact'),
                  const SizedBox(height: CsSpacing.md),
                  VenueLocationMap(point: _point, onTap: _openMaps),
                  VenueAddressLines(address: hotel.address, phone: hotel.phone),
                  VenueUtilityActions(
                    onOpenMaps: _openMaps,
                    onOpenInstagram: _instagramHandle == null
                        ? null
                        : () => _openUrl(
                            instagramProfileUri(_instagramHandle!).toString(),
                          ),
                    onOpenWebsite: (hasWebsiteLink && !websiteSuppressed)
                        ? () => _openUrl(
                            websiteUrl,
                            trackAs: AnalyticsLinkDestination.website,
                          )
                        : null,
                    onCall: telUri == null ? null : () => _openCall(telUri),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return widget.isPreview
        ? OwnerPreviewMarker(
            subtitle: widget.previewIsStale
                ? 'Showing your last saved details'
                : null,
            child: scaffold,
          )
        : scaffold;
  }
}
