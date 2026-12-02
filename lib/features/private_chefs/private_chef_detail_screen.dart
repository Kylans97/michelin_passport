import 'dart:async';
import 'package:flutter/material.dart';
import '../editor_notes/venue_editor_note.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/analytics/supabase_analytics_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_header_drawing.dart';
import '../../core/widgets/section_divider.dart';
import '../../core/widgets/detail_section_heading.dart';
import '../../core/widgets/primary_link_button.dart';
import '../../core/widgets/venue_about_section.dart';
import '../../data/repositories/events_repository.dart';
import '../../data/repositories/follow_repository.dart';
import '../../data/repositories/news_repository.dart';
import '../../data/repositories/private_chef_repository.dart';
import '../../data/repositories/venue_about_repository.dart';
import '../../data/repositories/venue_instagram_repository.dart';
import '../../models/event.dart';
import '../../models/news_article.dart';
import '../../models/private_chef.dart';
import '../../models/private_chef_education.dart';
import '../../models/private_chef_photo.dart';
import '../../models/private_chef_restaurant_history.dart';
import '../../models/venue_country.dart';
import '../events/event_detail_screen.dart';
import '../events/widgets/hosted_events_section.dart';
import '../news/news_article_detail_screen.dart';
import '../news/widgets/news_mentions_section.dart';
import '../profile/widgets/owner_preview_marker.dart';
import '../restaurants/restaurant_detail_screen.dart';
import 'private_chef_location.dart';
import 'widgets/private_chef_connect_section.dart';
import 'widgets/private_chef_education_row.dart';
import 'widgets/private_chef_experience_section.dart';
import 'widgets/private_chef_hero.dart';
import 'widgets/private_chef_provenance_row.dart';
import 'widgets/private_chef_states.dart';
import '../notifications/push_service.dart';

/// Chef Detail — takes only [chefId] and resolves it internally (matching
/// [EventDetailScreen]'s `eventId`-only convention, not Restaurant/Hotel
/// Detail's "caller already has the full model" convention), because a
/// chef must be independently re-verifiable as currently published (a
/// removed/archived chef must show [PrivateChefNotFoundState], not stale
/// data) and because the repository's own `getPrivateChefById` is a
/// required, genuinely exercised capability here, not spec work.
///
/// Canonical hierarchy (PRIVATE_CHEFS.md, Step 2B): HERO → ABOUT →
/// BACKGROUND → THE EXPERIENCE → CONNECT. No enquiry form yet (Step 3) —
/// no CTA of any kind is rendered here in the meantime; see [_body]'s
/// trailing comment for the seam.
///
/// ABOUT is a single section with a precedence, not two — venue_about_
/// current (a chef's own approved submission) wins whenever one exists;
/// chef.biography renders only as the fallback shown until then. Never
/// both at once — see [_body]'s own comment for why. PRIVATE_CHEFS.md
/// itself is unchanged (not touched by this feature), so this is noted
/// here rather than there.
///
/// Step 2B — BACKGROUND (renamed from "Restaurant Provenance"): a chef's
/// relevant professional background is broader than kitchen positions —
/// hospitality, service, wine, and education can all be curation-relevant
/// (PRIVATE_CHEFS.md, Step 2B §1). The section merges two distinct
/// sources — restaurant background ([PrivateChefRestaurantHistory], via
/// [PrivateChefProvenanceRow]) and education background
/// ([PrivateChefEducation], via [PrivateChefEducationRow]) — restaurant
/// items first, then education items, matching the approved worked
/// example exactly. The two stay separate, simply-shaped data sources
/// under one editorial heading; see the education migration's own header
/// comment for why they were deliberately NOT collapsed into one
/// generalized/polymorphic background table.
class PrivateChefDetailScreen extends StatefulWidget {
  final String chefId;

  /// Owner preview only. Unlike Restaurant/Hotel Detail, this screen
  /// normally resolves its own base identity from [chefId] by design (see
  /// this class's own doc comment: a removed/archived chef must show
  /// [PrivateChefNotFoundState], not stale data) — a preview needs to
  /// show a manager's *pending*, not-yet-published state, which has no id
  /// to resolve from at all, so the base [PrivateChef] itself has to be
  /// injectable too, not just its about text/photos. When supplied, the
  /// id-driven `getPrivateChefById` fetch is skipped and this is used
  /// directly; [chefId] is still used to fetch restaurant history,
  /// education and hosted events (venue-level content a visitor sees —
  /// not part of what's being previewed, so never skipped).
  final PrivateChef? chefOverride;

  /// Owner preview only — see RestaurantDetailScreen.aboutTextOverride's
  /// own doc comment, identical reasoning.
  final String? aboutTextOverride;

  /// Owner preview only — see RestaurantDetailScreen.photoUrlsOverride's
  /// own doc comment. Typed as [PrivateChefPhoto], not a bare URL list,
  /// because [PrivateChefHero]'s report-photo action reads
  /// `photos[i].id` — a preview caller supplies real submission ids here,
  /// not synthetic ones, and that action is inert anyway when
  /// [isPreview] is true (see [PrivateChefHero.isPreview]).
  final List<PrivateChefPhoto>? photosOverride;

  /// Owner preview only — see RestaurantDetailScreen.isPreview's own doc
  /// comment, identical reasoning. Restaurant history/education/hosted
  /// events are venue-level content a visitor sees, so — like award
  /// history/hosted events on the restaurant/hotel side — they are never
  /// gated by this flag; only follow-state (personal) is.
  final bool isPreview;

  /// Owner preview only — see RestaurantDetailScreen.previewIsStale's own
  /// doc comment, identical reasoning.
  final bool previewIsStale;

  /// Where this page was opened from, for analytics; null when unattributed.
  final AnalyticsOpenSource? openSource;

  /// The news article or event id when [openSource] is news or event.
  final String? openSourceId;

  const PrivateChefDetailScreen({
    super.key,
    required this.chefId,
    this.chefOverride,
    this.aboutTextOverride,
    this.photosOverride,
    this.isPreview = false,
    this.previewIsStale = false,
    this.openSource,
    this.openSourceId,
  });

  @override
  State<PrivateChefDetailScreen> createState() =>
      _PrivateChefDetailScreenState();
}

const _signInMessage = 'Sign in to follow private chefs.';

class _PrivateChefDetailScreenState extends State<PrivateChefDetailScreen> {
  late final _repo = PrivateChefRepository(Supabase.instance.client);
  late final _followRepo = FollowRepository(Supabase.instance.client);
  late final _eventsRepo = EventsRepository(Supabase.instance.client);
  late final _newsRepo = NewsRepository(Supabase.instance.client);
  late final _venueAboutRepo = VenueAboutRepository(Supabase.instance.client);
  late final _instagramRepo = VenueInstagramRepository(
    Supabase.instance.client,
  );
  // Events V2 Step 6 — never wired into a constructor param (matching
  // EventDetailScreen's own established seam). SupabaseAnalyticsService
  // persists only its own narrow set (the page open and the website tap
  // here) — see that class's own doc comment; follows stay discarded.
  late final AnalyticsService _analytics =
      SupabaseAnalyticsService.ofInstance();

  String? get _userId => Supabase.instance.client.auth.currentUser?.id;

  PrivateChef? _chef;
  List<PrivateChefRestaurantHistory> _history = const [];
  List<PrivateChefEducation> _education = const [];
  List<PrivateChefPhoto> _photos = const [];
  Map<String, VenueCountry> _countryNames = const {};
  bool _loading = true;
  bool _error = false;
  bool _notFound = false;
  bool _isFollowing = false;
  // Set once the member taps Follow here; see _load.
  bool _followTouched = false;
  bool _followBusy = false;

  // Events V2 Step 8B — loaded independently of _load()'s own critical
  // try/catch (below), on purpose: hosted Events are enhancement content
  // and must never flip this whole screen into its error state.
  // Production currently has zero event_chefs rows, so this stays empty
  // (section hidden) on every real device today.
  List<Event> _hostedEvents = const [];

  // Published articles linked to this chef (news_article_chefs). Loaded
  // and failing quietly exactly like _hostedEvents.
  List<NewsArticle> _newsArticles = const [];

  // venue_about_current for this chef — the latest APPROVED venue_about_
  // submissions row, a manager's own reviewed copy. Takes precedence over
  // chef.biography (a verified catalogue fact, loaded via _load() below,
  // untouched by this feature) when both exist — see _body's own comment
  // for why only one ever renders. Same "starts hidden, a failed lookup
  // stays hidden" shape as _hostedEvents just above, and loaded
  // independently for the same reason: this chef's own catalogue data
  // must never wait on, or be taken down by, an about-text lookup
  // failure.
  String? _aboutText;

  // The chef's own approved Instagram account (20261101170000). When there
  // is one it takes over from the catalogue's instagram_url: the venue's
  // own submission is the source, not a correction to defer to.
  String? _instagramHandle;

  @override
  void initState() {
    super.initState();
    // A visitor's page open — never the chef's own preview.
    if (!widget.isPreview) {
      _analytics.track(
        AnalyticsEvent.venueDetailOpened,
        AnalyticsProperties(
          entityType: AnalyticsEntityType.privateChef,
          entityId: widget.chefId,
          openSource: widget.openSource,
          openSourceId: widget.openSourceId,
        ),
      );
    }
    _load();
    _loadHostedEvents();
    _loadNewsArticles();
    if (widget.aboutTextOverride != null) {
      _aboutText = widget.aboutTextOverride;
    } else {
      _loadAboutText();
    }
    _loadInstagram();
  }

  Future<void> _loadInstagram() async {
    try {
      final handle = await _instagramRepo.loadCurrent(
        venueType: 'private_chef',
        venueId: widget.chefId,
      );
      if (!mounted) return;
      setState(() => _instagramHandle = handle);
    } catch (_) {
      // Fall back to the catalogue's own link.
    }
  }

  Future<void> _loadAboutText() async {
    try {
      final text = await _venueAboutRepo.loadCurrentText(
        venueType: 'private_chef',
        venueId: widget.chefId,
      );
      if (!mounted) return;
      setState(() => _aboutText = text);
    } catch (_) {
      // Leave the section hidden on a failed lookup — same reasoning as
      // _loadHostedEvents above.
    }
  }

  // Events V2 Step 8B — mirrors RestaurantDetailScreen/HotelDetailScreen's
  // own _loadHostedEvents exactly: a failed lookup (or zero qualifying
  // Events) silently leaves the section hidden, never surfaces an error,
  // and never blocks the chef's own catalogue data (_load, above) from
  // rendering.
  Future<void> _loadHostedEvents() async {
    try {
      final events = await _eventsRepo.loadHostedEventsForChef(widget.chefId);
      if (!mounted) return;
      setState(() => _hostedEvents = events);
    } catch (_) {
      // Leave the section hidden on a failed lookup.
    }
  }

  Future<void> _loadNewsArticles() async {
    try {
      final articles = await _newsRepo.loadArticlesForChef(widget.chefId);
      if (!mounted) return;
      setState(() => _newsArticles = articles);
    } catch (_) {
      // Leave the section hidden on a failed lookup.
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
      _notFound = false;
    });
    try {
      // All four requests fire immediately off the known chefId — never
      // one query waiting on another's result — matching
      // EventsRepository.loadLinkedVenues' "start together, await in
      // turn" shape. The history/education/photos results are simply
      // discarded if the chef itself doesn't resolve — and each is
      // `.ignore()`d at the point it's started, not just awaited below:
      // once any one of these already-in-flight futures is awaited and
      // rejects, the sequential awaits below never reach the later ones,
      // leaving them with no listener at all when they themselves later
      // reject. An unawaited rejection is an unhandled one in Dart
      // regardless of whether some other future in the batch is caught —
      // `.ignore()` is the stdlib's own tool for exactly this shape
      // (started speculatively, may or may not end up awaited).
      //
      // Owner preview: chefOverride/photosOverride, when supplied, replace
      // the corresponding fetch outright rather than racing it — history/
      // education still fire live either way (see widget.chefOverride's
      // own doc comment for why: they're venue-level content a visitor
      // sees, not part of what a preview is previewing).
      final chefFuture =
          widget.chefOverride != null
                ? Future.value(widget.chefOverride)
                : _repo.getPrivateChefById(widget.chefId)
            ..ignore();
      final historyFuture = _repo.getRestaurantHistory(widget.chefId)..ignore();
      final educationFuture = _repo.getEducationHistory(widget.chefId)
        ..ignore();
      final photosFuture =
          widget.photosOverride != null
                ? Future.value(widget.photosOverride!)
                : _repo.getChefPhotos(widget.chefId)
            ..ignore();
      final chef = await chefFuture;
      // Each dependent fetch below is defused with its own .catchError,
      // same "a failed lookup leaves this section empty, never takes
      // down the chef's own data" contract _loadHostedEvents/_loadAboutText
      // already use — chef resolution is the only thing that can land in
      // the outer catch and flip this screen into its error state.
      final history = chef == null
          ? const <PrivateChefRestaurantHistory>[]
          : await historyFuture.catchError(
              (_) => const <PrivateChefRestaurantHistory>[],
            );
      final education = chef == null
          ? const <PrivateChefEducation>[]
          : await educationFuture.catchError(
              (_) => const <PrivateChefEducation>[],
            );
      final photos = chef == null
          ? const <PrivateChefPhoto>[]
          : await photosFuture.catchError((_) => const <PrivateChefPhoto>[]);
      // Fired last since it needs the chef's own home_country_code — a
      // single-code lookup, not worth starting speculatively alongside
      // the other three futures above.
      final countryNames = chef == null
          ? const <String, VenueCountry>{}
          : await _repo
                .getCountryNames({
                  if ((chef.homeCountryCode ?? '').trim().isNotEmpty)
                    chef.homeCountryCode!.trim(),
                })
                .catchError((_) => const <String, VenueCountry>{});
      // Events V2 Step 6. Personal state (not signed in, or the follow
      // check itself failing) never blocks the chef's own catalogue data
      // from rendering — same "fall back to not yet" convention
      // RestaurantDetailScreen/HotelDetailScreen already use for their
      // own personal-state loads. Owner preview: follow-state is personal
      // (belongs to the viewer, not the venue), so it's skipped the same
      // way — see widget.isPreview's own doc comment.
      final uid = widget.isPreview ? null : _userId;
      // A failed follow check is "not yet", never an error for the
      // whole page — see RestaurantDetailScreen._loadPersonalState.
      final following = (chef == null || uid == null)
          ? false
          : await _followRepo
                .isFollowingPrivateChef(userId: uid, privateChefId: chef.id)
                .catchError((Object _) => false);
      if (!mounted) return;
      setState(() {
        _chef = chef;
        _history = history;
        _education = education;
        _photos = photos;
        _countryNames = countryNames;
        // A tap on Follow before this returned wins over its stale answer.
        if (!_followTouched) _isFollowing = following;
        _loading = false;
        _notFound = chef == null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  // [trackAs] null (Instagram) means "never track this open" — see
  // RestaurantDetailScreen._openUrl, identical boundary.
  Future<void> _openUrl(String url, {AnalyticsLinkDestination? trackAs}) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched && trackAs != null && !widget.isPreview) {
        _analytics.track(
          AnalyticsEvent.venueBookingLinkOpened,
          AnalyticsProperties(
            entityType: AnalyticsEntityType.privateChef,
            entityId: widget.chefId,
            linkDestination: trackAs,
            sourceScreen: AnalyticsVenueDetailScreen.privateChefDetail,
          ),
        );
      }
    }
  }

  void _showSnack(String message, {bool isError = false}) {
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

  // Events V2 Step 6 — mirrors RestaurantDetailScreen._toggleFollow
  // exactly: optimistic, analytics only after the write succeeds.
  Future<void> _toggleFollow() async {
    // Preview: the Follow control stays visible (a visitor sees it) but
    // does nothing — see widget.isPreview's own doc comment.
    if (widget.isPreview) return;
    final chef = _chef;
    final uid = _userId;
    if (chef == null) return;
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
        await _followRepo.unfollowPrivateChef(
          userId: uid,
          privateChefId: chef.id,
        );
      } else {
        await _followRepo.followPrivateChef(
          userId: uid,
          privateChefId: chef.id,
        );
      }
      if (!mounted) return;
      setState(() => _followBusy = false);
      _analytics.track(
        wasFollowing
            ? AnalyticsEvent.followRemoved
            : AnalyticsEvent.followAdded,
        AnalyticsProperties(
          entityType: AnalyticsEntityType.privateChef,
          entityId: chef.id,
        ),
      );
      if (!wasFollowing) {
        // The one place a follow can lead to notifications: a single
        // explanation the first time, nothing after (PushService).
        unawaited(
          PushService.instance.offerAfterFollow(context, chef.displayName),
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

  void _openRestaurant(PrivateChefRestaurantHistory history) {
    final restaurant = history.restaurant;
    if (restaurant == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RestaurantDetailScreen(
          restaurant: restaurant,
          openSource: AnalyticsOpenSource.venue,
        ),
      ),
    );
  }

  void _openArticle(NewsArticle article) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NewsArticleDetailScreen(article: article),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppColors.deepGreen,
        body: SafeArea(child: PrivateChefsLoadingState()),
      );
    }
    if (_error) {
      return Scaffold(
        backgroundColor: AppColors.deepGreen,
        body: SafeArea(child: PrivateChefsErrorState(onRetry: _load)),
      );
    }
    if (_notFound || _chef == null) {
      return const Scaffold(
        backgroundColor: AppColors.deepGreen,
        body: SafeArea(child: PrivateChefNotFoundState()),
      );
    }

    final chef = _chef!;
    final scaffold = Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: CustomScrollView(
        slivers: [
          PrivateChefHero(
            displayName: chef.displayName,
            businessName: chef.businessName,
            location: _location(chef),
            photos: _photos,
            profileImageUrl: chef.profileImageUrl,
            isFollowing: _isFollowing,
            followBusy: _followBusy,
            onTapFollow: _toggleFollow,
            isPreview: widget.isPreview,
            drawing: HeaderDrawing.privateChef(chef.id),
          ),
          SliverToBoxAdapter(
            child: ColoredBox(
              color: AppColors.ivory,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  CsSpacing.xl,
                  CsSpacing.pageHorizontal,
                  CsSpacing.section,
                ),
                child: _body(chef),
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

  String? _location(PrivateChef chef) => formatChefLocation(
    city: chef.homeCity,
    countryCode: chef.homeCountryCode,
    countryNames: _countryNames,
  );

  Widget _body(PrivateChef chef) {
    // venue_about_current wins whenever an approved submission exists —
    // chef.biography (a verified catalogue fact WE filled in) is a
    // starting value, not something Mantelier owns alongside the chef's
    // own words (CLAUDE.md's "Venue-supplied content" settled decision).
    // So this is one section with a precedence, not two rendered
    // together: the chef's own approved text, or — only until one
    // exists — the biography as a fallback. Never both. The biography
    // itself is never deleted or blanked when a submission is approved;
    // it simply stops being what's shown, and would resume being shown
    // again if the approved submission were ever withdrawn.
    final biography = (chef.biography ?? '').trim();
    final aboutText = (_aboutText ?? '').trim();
    final effectiveAboutText = aboutText.isNotEmpty
        ? aboutText
        : (biography.isNotEmpty ? biography : null);
    final hasBackground = _history.isNotEmpty || _education.isNotEmpty;
    final instagramUrl = _instagramHandle != null
        ? instagramProfileUri(_instagramHandle!).toString()
        : chef.instagramUrl?.trim();
    final hasInstagram = (instagramUrl ?? '').isNotEmpty;
    final hasWebsite = (chef.websiteUrl ?? '').trim().isNotEmpty;

    // Request an experience (2026-12-02, product owner: "Contact button
    // first"): the page's one filled button, at the top, as Tickets is on
    // an event. Until the in-app request form (Step 3,
    // private_chef_enquiries) exists it opens the chef's own website,
    // else their Instagram, and is left out when they have neither: never
    // a button that leads nowhere.
    final requestUrl = hasWebsite
        ? chef.websiteUrl!.trim()
        : (hasInstagram ? instagramUrl! : null);
    final requestButton = requestUrl == null
        ? null
        : PrimaryLinkButton(
            label: 'Request an experience',
            semanticsLabel: 'Request an experience with ${chef.displayName}',
            onTap: () => _openUrl(
              requestUrl,
              trackAs: hasWebsite ? AnalyticsLinkDestination.booking : null,
            ),
          );

    final sections = <Widget>[
      // Same default 'ABOUT' heading Restaurant/Hotel Detail use — no
      // third label invented for this screen.
      if (effectiveAboutText != null)
        VenueAboutSection(
          text: effectiveAboutText,
          heading: 'About',
          headingStyle: detailSectionHeadingStyle,
        ),
      if (hasBackground) _backgroundSection(),
      PrivateChefExperienceSection(chef: chef),
      if (hasInstagram || hasWebsite)
        PrivateChefConnectSection(
          onTapInstagram: hasInstagram ? () => _openUrl(instagramUrl!) : null,
          onTapWebsite: hasWebsite
              ? () => _openUrl(
                  chef.websiteUrl!,
                  trackAs: AnalyticsLinkDestination.website,
                )
              : null,
        ),
      // Events V2 Step 8B — appended after CONNECT, the least disruptive
      // placement relative to this screen's own documented canonical
      // hierarchy (HERO → ABOUT → BACKGROUND → THE EXPERIENCE → CONNECT).
      // Production currently has zero event_chefs rows, so this entry is
      // absent from the list entirely (not merely hidden) on every real
      // device today.
      if (_hostedEvents.isNotEmpty)
        HostedEventsSection(events: _hostedEvents, onTapEvent: _openEvent),
      // After EVENTS: what has been written about the chef, the reverse
      // of an article's own "IN THIS INTERVIEW".
      if (_newsArticles.isNotEmpty)
        NewsMentionsSection(
          articles: _newsArticles,
          onTapArticle: _openArticle,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (requestButton != null) ...[
          requestButton,
          const SizedBox(height: CsSpacing.xl),
        ],
        // Our own editorial voice (20261102150000), above ABOUT and never
        // mixed with it or the biography.
        VenueEditorNote(
          venueType: 'private_chef',
          venueId: chef.id,
          venueName: chef.displayName,
          allowEdit: !widget.isPreview,
          leadingDivider: false,
          trailingDivider: sections.isNotEmpty,
        ),
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SectionDivider(),
          sections[i],
        ],
      ],
    );
  }

  // Restaurant items first, then education items — matching the
  // approved worked example exactly (PRIVATE_CHEFS.md, Step 2B §12/§13).
  // No sub-headings between them; both read as one curated "Background"
  // list, distinguished purely by their own visual shape (a tappable row
  // with optional recognition for restaurant items, a plain institution/
  // program row for education items).
  Widget _backgroundSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const DetailSectionHeading('Background'),
      const SizedBox(height: CsSpacing.sm),
      for (final row in _history)
        PrivateChefProvenanceRow(
          history: row,
          onTap: row.isCanonical ? () => _openRestaurant(row) : null,
        ),
      for (final item in _education) PrivateChefEducationRow(education: item),
    ],
  );
}
