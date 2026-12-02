import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../features/reports/widgets/report_content_sheet.dart';
import '../../models/content_report.dart';
import '../../models/photo_framing.dart';
import '../../models/published_venue_photo.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';
import 'collapsed_app_bar_title.dart';
import 'editorial_back_button.dart';
import 'framed_image.dart';
import 'follow_toggle_button.dart';
import 'hero_photo_chevron.dart';
import 'app_network_image.dart';
import 'cs_header_drawing.dart';

/// The current-generation hero for Restaurant/Hotel Detail (UI Consistency
/// Step 1) — a fresh, Cs-token-based primitive, deliberately NOT a
/// modification of [DetailHero] (`detail_hero.dart`), which stays exactly
/// as it is: that widget is shared with Event Detail, both Award History
/// screens, and other screens explicitly out of scope for this redesign,
/// and editing it would risk changing their appearance too. This is a
/// parallel component for the two screens that are actually being
/// redesigned, following the exact same "one small primitive genuinely
/// reused twice" reasoning as everywhere else in this pass.
///
/// [imageUrls] is the venue's published photos, in display_order — resolved
/// by the caller (see RestaurantHero/HotelHero, whose own [photoUrls]
/// param falls back to the venue's single restaurants_full/hotels_full.
/// cover_photo_url while the Detail screen's independent full-set load is
/// still in flight) and passed down as plain URLs, not pre-built widgets,
/// so this class owns Image.network/BoxFit.cover/the error fallback in
/// exactly one place. Zero or one photo renders exactly as a single-image
/// hero always has — no PageView, no indicator, no gesture change — that
/// stays the overwhelmingly common case. Two or more enables a horizontal
/// swipe between them (a plain [PageView.builder], loading at most the
/// current photo plus the next via [precacheImage] — never all of them at
/// once) with a small chevron at each edge — no separate dot/count
/// indicator, since the chevrons alone already carry position (no left
/// chevron means the first photo, no right means the last).
/// The no-photo (and failed-load) state is a considered deep-green tonal
/// gradient, not a placeholder pretending to be a photo — the
/// scrim/legibility treatment already accounts for a photo being there
/// either way.
class VenueDetailHero extends StatefulWidget {
  final String title;

  /// The single primary recognition signal (Michelin stars for a
  /// restaurant, Keys for a hotel) — rendered large and alone, never
  /// competing with secondary badges. Omit entirely (pass null) rather
  /// than an empty row when there is no current recognition to show.
  final Widget? primaryRecognition;

  /// Secondary context chips — "World's 50 Best · #12", "Inside Aman
  /// Venice" — visually quieter than [primaryRecognition] by design.
  final List<Widget> secondaryBadges;

  final double expandedHeight;
  final List<String> imageUrls;

  /// The real published-photo rows backing [imageUrls], in the same order
  /// — never populated for the single cover-photo fallback (that string
  /// comes from `restaurants_full`/`hotels_full.cover_photo_url`, which
  /// has no `restaurant_photos`/`hotel_photos` row and therefore nothing
  /// to report). Empty by default, matching every pre-Report-action call
  /// site unchanged. The caller (RestaurantHero/HotelHero) owns keeping
  /// this aligned 1:1 with [imageUrls] — this widget trusts that
  /// invariant rather than re-deriving it, the same way it already
  /// trusts [imageUrls] itself to be in display_order.
  final List<PublishedVenuePhoto> photos;

  /// The manager's framing for each of [imageUrls], same order — the
  /// photos' own framing, or the cover's for the single cover-photo
  /// fallback. Missing entries render centred, as every photo did before
  /// framing existed (20261014120000).
  final List<PhotoFraming> imageFramings;

  /// Owner preview only — mirrors PrivateChefHero's own `isPreview` and
  /// its Report action exactly, rather than this hero's existing
  /// screen-owns-the-inertness pattern (Wishlist/Follow): unlike those
  /// two, this widget calls [showReportSheet] directly, using its own
  /// [BuildContext], since the Report action has no other state for a
  /// screen to own — there's nothing to toggle, no repository write this
  /// widget itself performs. Defaults to false; every existing call site
  /// is unaffected.
  final bool isPreview;

  final bool isWishlisted;
  final bool wishlistSaving;
  final VoidCallback onTapWishlist;

  /// Events V2 Step 6. [onTapFollow] is deliberately nullable and defaults
  /// to null — when omitted, no Follow control renders at all, so every
  /// existing call site (and every existing test) that predates Follow
  /// keeps its exact prior rendering with zero changes required. Only
  /// Restaurant/Hotel Detail (the two screens that wire a real callback)
  /// show the second hero icon.
  final bool isFollowing;
  final bool followBusy;
  final VoidCallback? onTapFollow;

  /// True for a `permanently_closed` venue — DATA_UPDATE_PROCESS.md §7's
  /// "renders greyed". No catalogue table carries a restaurant/hotel
  /// photo today (see this class's own doc comment), so there is nothing
  /// to desaturate with a ColorFilter yet — a real photo pipeline should
  /// apply one to [imageUrls] specifically when it lands. Until then this
  /// swaps the no-photo gradient for a neutral grey one and mutes the
  /// title, which is the entire visible hero surface today.
  final bool isClosed;

  /// The line drawing shown when there is no photo, or the photo fails to
  /// load — `HeaderDrawing.restaurant(id)`/`.hotel(id)`. Null keeps the
  /// plain gradient (every call site that predates the drawings).
  final HeaderDrawing? drawing;

  /// Called once, when the hero goes away, with the ids of the [photos]
  /// that were on screen during this visit — the first one always, then
  /// every one swiped to. Never called in a preview or without [photos].
  final ValueChanged<List<String>>? onPhotosSeen;

  const VenueDetailHero({
    super.key,
    required this.title,
    this.primaryRecognition,
    this.secondaryBadges = const [],
    // Generous enough for the realistic worst case — a long, wrapped
    // 2-line title alongside 3-star/3-Key primary recognition and two
    // wrapped secondary badges — to fit without clipping even at 1.6x
    // text scale (§18). The SingleChildScrollView below is a defensive
    // second layer, not the primary fix: it guarantees no RenderFlex
    // overflow ever throws, but sizing this generously means it's never
    // actually needed for realistic content.
    this.expandedHeight = 300,
    this.imageUrls = const [],
    this.photos = const [],
    this.imageFramings = const [],
    this.isPreview = false,
    required this.isWishlisted,
    required this.wishlistSaving,
    required this.onTapWishlist,
    this.isFollowing = false,
    this.followBusy = false,
    this.onTapFollow,
    this.isClosed = false,
    this.drawing,
    this.onPhotosSeen,
  });

  @override
  State<VenueDetailHero> createState() => _VenueDetailHeroState();
}

class _VenueDetailHeroState extends State<VenueDetailHero> {
  // Only meaningful once widget.imageUrls.length > 1 — the chevrons read
  // this to decide which edge (if either) to show; a single-or-zero-photo
  // hero never touches it, so that case stays
  // pixel-for-pixel identical to before this feature existed.
  int _currentPage = 0;

  // Owned here (not by a separate gallery widget) so the chevrons — a
  // sibling of the PageView in the same Stack, not a descendant of it —
  // can drive the exact same controller a swipe does, through the exact
  // same onPageChanged path (no duplicated page-tracking logic).
  final _pageController = PageController();

  // Indexes into widget.photos shown during this visit, for onPhotosSeen.
  final Set<int> _seenPages = {0};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _precacheNext(0));
  }

  @override
  void dispose() {
    _reportPhotosSeen();
    _pageController.dispose();
    super.dispose();
  }

  void _reportPhotosSeen() {
    final onPhotosSeen = widget.onPhotosSeen;
    final photos = widget.photos;
    if (onPhotosSeen == null || widget.isPreview || photos.isEmpty) return;
    onPhotosSeen([
      for (final i in _seenPages)
        if (i < photos.length) photos[i].id,
    ]);
  }

  void _precacheNext(int currentIndex) {
    final nextIndex = currentIndex + 1;
    if (!mounted || nextIndex >= widget.imageUrls.length) return;
    // onError is required here: a failed precache (offline, a bad URL) must
    // never surface as an uncaught exception — the swipe/chevron still
    // works, that photo's own Image.network just falls back to the
    // gradient via errorBuilder when its page is actually built.
    precacheImage(
      appImageProvider(
        widget.imageUrls[nextIndex],
        longEdgePx: _variantSize(_framingAt(nextIndex)),
      ),
      context,
      onError: (_, _) {},
    );
  }

  void _onGalleryPageChanged(int index) {
    setState(() => _currentPage = index);
    _seenPages.add(index);
    _precacheNext(index);
  }

  void _goToNextPhoto() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _goToPreviousPhoto() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// No photo, or a photo that failed to load: the venue's line drawing
  /// when the screen passed one, else the gradient. Loading keeps the
  /// plain gradient, so a photo never appears to replace a picture.
  Widget _noPhoto(bool isClosed) {
    final drawing = widget.drawing;
    if (drawing == null) return _FallbackGradient(isClosed: isClosed);
    return CsHeaderDrawing(
      drawing: drawing,
      muted: isClosed,
      belowToolbar: true,
      bottomInset: CsHeaderDrawing.heroTextBand,
    );
  }

  // One variant size for the shown photo and the precached next one, so
  // the precache fills the cache entry the page then reads — measured from
  // the screen, since the hero spans it at [VenueDetailHero.expandedHeight].
  int _variantSize(PhotoFraming framing) => displayImageSizeFor(
    context,
    math.max(MediaQuery.sizeOf(context).width, widget.expandedHeight),
    zoom: framing.zoom,
  );

  PhotoFraming _framingAt(int index) => index < widget.imageFramings.length
      ? widget.imageFramings[index]
      : PhotoFraming.center;

  @override
  Widget build(BuildContext context) {
    final imageUrls = widget.imageUrls;
    final hasPhoto = imageUrls.isNotEmpty;
    // A drawing needs the photo's lighter vignette too: the no-photo
    // vignette fades to solid green and would hide its lower half.
    final hasBackdrop = hasPhoto || widget.drawing != null;
    final isGallery = imageUrls.length > 1;
    final title = widget.title;
    final isClosed = widget.isClosed;

    return SliverAppBar(
      expandedHeight: widget.expandedHeight,
      pinned: true,
      // Light: the theme's default is for its ivory app bars, and left the
      // time and battery dark on this green.
      systemOverlayStyle: SystemUiOverlayStyle.light,
      backgroundColor: AppColors.deepGreen,
      foregroundColor: AppColors.textOnDark,
      leadingWidth: 56,
      leading: Padding(
        padding: const EdgeInsets.only(left: CsSpacing.sm),
        child: EditorialBackButton(onPhoto: true),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: CsSpacing.sm),
          child: _HeroToggleButton(
            icon: widget.isWishlisted
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            active: widget.isWishlisted,
            onTap: widget.wishlistSaving ? null : widget.onTapWishlist,
          ),
        ),
        if (widget.onTapFollow != null)
          Padding(
            padding: const EdgeInsets.only(right: CsSpacing.sm),
            // Centred: the pill is shorter than the toolbar, and an
            // action is otherwise laid out at the toolbar's full height.
            child: Center(
              child: FollowToggleButton(
                isFollowing: widget.isFollowing,
                busy: widget.followBusy,
                onTap: widget.onTapFollow,
                entityName: title,
              ),
            ),
          ),
      ],
      // Only once the hero's own large name has scrolled away
      // (2026-12-02): never the name twice on one screen.
      title: CollapsedAppBarTitle(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CsTypography.bodyMedium.copyWith(color: AppColors.textOnDark),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (isGallery)
              // Two or more photos: a swipeable set, built inline (not a
              // separate widget) so the chevrons below can drive the exact
              // same PageController a swipe does.
              PageView.builder(
                controller: _pageController,
                itemCount: imageUrls.length,
                onPageChanged: _onGalleryPageChanged,
                itemBuilder: (context, index) => FramedImage(
                  framing: _framingAt(index),
                  builder: (alignment) => AppNetworkImage(
                    imageUrls[index],
                    longEdgePx: _variantSize(_framingAt(index)),
                    fit: BoxFit.cover,
                    alignment: alignment,
                    loadingBuilder: (_, child, progress) => progress == null
                        ? child
                        : _FallbackGradient(isClosed: isClosed),
                    errorBuilder: (_, _, _) => _noPhoto(isClosed),
                  ),
                ),
              )
            else if (hasPhoto)
              FramedImage(
                framing: _framingAt(0),
                builder: (alignment) => AppNetworkImage(
                  imageUrls.first,
                  longEdgePx: _variantSize(_framingAt(0)),
                  fit: BoxFit.cover,
                  alignment: alignment,
                  // While it loads, the same gradient the no-photo state
                  // uses — never a spinner or a blank frame.
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : _FallbackGradient(isClosed: isClosed),
                  // A failed load falls back to the exact same gradient the
                  // no-photo state uses — never a broken-image icon, and
                  // never a different treatment than "no photo yet".
                  errorBuilder: (_, _, _) => _noPhoto(isClosed),
                ),
              )
            else
              _noPhoto(isClosed),
            // Bottom-weighted vignette so the title/badges stay legible
            // regardless of whether there's a photo underneath.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    AppColors.deepGreen.withValues(
                      alpha: hasBackdrop ? 0.55 : 0,
                    ),
                    AppColors.deepGreen.withValues(
                      alpha: hasBackdrop ? 0.9 : 1,
                    ),
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
            if (isGallery && _currentPage > 0)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: HeroPhotoChevron(
                    icon: Icons.chevron_left_rounded,
                    onTap: _goToPreviousPhoto,
                  ),
                ),
              ),
            if (isGallery && _currentPage < imageUrls.length - 1)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: HeroPhotoChevron(
                    icon: Icons.chevron_right_rounded,
                    onTap: _goToNextPhoto,
                  ),
                ),
              ),
            // Manager-submitted UGC (real restaurant_photos/hotel_photos
            // rows, never the cover-fallback) — Apple's user-generated-
            // content requirement applies to it the moment it's visible.
            // Mirrors PrivateChefHero's own _ReportPhotoButton exactly,
            // including calling showReportSheet directly rather than
            // delegating through a callback: bottom-right, clear of the
            // chevrons (vertically centred) and the identity text
            // (bottom-left) below.
            if (widget.photos.isNotEmpty)
              Positioned(
                right: CsSpacing.pageHorizontal,
                bottom: CsSpacing.lg,
                child: SafeArea(
                  top: false,
                  child: _ReportPhotoButton(
                    // Preview: stays visible (a visitor sees it) but does
                    // nothing — see widget.isPreview's own doc comment.
                    onTap: widget.isPreview
                        ? () {}
                        : () => showReportSheet(
                            context,
                            contentType: ReportContentType.photo,
                            contentId: widget.photos[_currentPage].id,
                          ),
                  ),
                ),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  CsSpacing.hero,
                  CsSpacing.pageHorizontal,
                  CsSpacing.lg,
                ),
                // A defensive second layer against overflow, not the
                // primary fix (see [expandedHeight]'s doc comment): giving
                // the column unconstrained height means even a pathological
                // combination of a very long title and several long badge
                // labels clips gracefully at the bottom rather than
                // throwing a RenderFlex overflow error.
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  // Mechanism: this box is stretched to the FULL hero area
                  // by the parent Stack's StackFit.expand (not just the
                  // bottom strip where its text visually sits), and
                  // Scrollable's own hit-test behaviour defaults to
                  // HitTestBehavior.opaque. Stack hit-testing
                  // (RenderBox.defaultHitTestChildren) walks children
                  // topmost-first and STOPS at the first one that reports a
                  // hit — so this box, being the last/topmost Stack child,
                  // was silently absorbing every pointer down across the
                  // whole photo (including over the gallery beneath it)
                  // before the PageView ever saw it, even though
                  // NeverScrollableScrollPhysics means it has zero
                  // registered drag recognizers of its own to actually do
                  // anything with that pointer. translucent still lets
                  // this box report itself as hit (so it stays part of the
                  // tree normally) without stopping the Stack from also
                  // testing the sibling behind it.
                  hitTestBehavior: HitTestBehavior.translucent,
                  reverse: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.primaryRecognition != null) ...[
                        Opacity(
                          opacity: isClosed ? 0.5 : 1,
                          child: widget.primaryRecognition,
                        ),
                        const SizedBox(height: CsSpacing.sm),
                      ],
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.displayHero.copyWith(
                          color: AppColors.textOnDark.withValues(
                            alpha: isClosed ? 0.7 : 1,
                          ),
                          fontSize: 27.5,
                          height: 1.1,
                        ),
                      ),
                      if (widget.secondaryBadges.isNotEmpty) ...[
                        const SizedBox(height: CsSpacing.sm),
                        Wrap(
                          spacing: CsSpacing.sm,
                          runSpacing: CsSpacing.sm,
                          children: widget.secondaryBadges,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Identical to PrivateChefHero's own private `_ReportPhotoButton` —
/// deliberately not extracted into a shared widget the two heroes both
/// import, matching this codebase's established "a small genuinely
/// hero-specific primitive, not a shared one" precedent for everything
/// else in this file ([_FallbackGradient], [_HeroToggleButton]).
class _ReportPhotoButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ReportPhotoButton({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Report this photo',
    excludeSemantics: true,
    child: Material(
      // Quiet since 2026-12-02: no dark disc, a small faint flag. It is
      // for the rare visitor who needs it, not a control every visitor
      // should notice; the tap area stays 44.
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Icon(
            Icons.flag_outlined,
            color: AppColors.textOnDark.withValues(alpha: 0.6),
            size: 16,
          ),
        ),
      ),
    ),
  );
}

/// The two gradient washes VenueDetailHero falls back to — factored out
/// once so a failed Image.network load (see [VenueDetailHero.build]'s own
/// errorBuilder) renders identically to the no-photo state, rather than
/// duplicating either gradient's colors a second time.
class _FallbackGradient extends StatelessWidget {
  final bool isClosed;
  const _FallbackGradient({required this.isClosed});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: isClosed
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF5A564D), Color(0xFF3E3B35), Color(0xFF26241F)],
            )
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.brandGreenLight,
                AppColors.deepGreen,
                AppColors.heroGradientEnd,
              ],
            ),
    ),
  );
}

/// The overlay wishlist toggle — same "translucent disc over the hero"
/// visual idea the previous generation used, rebuilt as independent code
/// rather than reusing `HeroIconButton` from `detail_hero.dart` (kept
/// fully untouched — see this file's own class doc).
class _HeroToggleButton extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback? onTap;

  const _HeroToggleButton({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: 0.24),
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Icon(
          icon,
          // Step 1B color rule: gold is reserved for Michelin stars/Keys
          // only. Wishlist state reads through the filled-vs-outline icon
          // shape alone (favorite_rounded vs favorite_border_rounded), not
          // color — both states stay ivory-on-dark.
          color: AppColors.textOnDark,
          size: 19,
        ),
      ),
    ),
  );
}

/// A small translucent secondary badge for hero-overlaid context —
/// "World's 50 Best · #12", "Inside Aman Venice". The Cs-token twin of
/// `HeroBadge` (`detail_hero.dart`), rebuilt independently for the same
/// "don't touch the shared component" reason as the rest of this file.
class VenueHeroBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  const VenueHeroBadge({super.key, required this.icon, required this.label});

  @override
  // Plain text with its small icon since 2026-12-02, no pill around it:
  // it is only shown, nothing is chosen (DESIGN.md, Chips).
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.secondaryOnDark),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CsTypography.metadata.copyWith(
              color: AppColors.textOnDark.withValues(alpha: 0.88),
            ),
          ),
        ),
      ],
    ),
  );
}
