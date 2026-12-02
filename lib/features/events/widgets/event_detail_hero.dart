import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_header_drawing.dart' show HeaderDrawingPalette;
import '../../../core/widgets/collapsed_app_bar_title.dart';
import '../../../core/widgets/editorial_back_button.dart';

/// The current-generation hero for Event Detail (Events UI Consistency
/// Step 1) — a fresh, Cs-token-based primitive, deliberately NOT a
/// modification of [DetailHero] (`detail_hero.dart`), which stays exactly
/// as it is: that widget is also shared with both Award History screens
/// and every other screen still out of scope for this redesign, and
/// editing it would risk changing their appearance too. This is a
/// parallel component, mirroring [VenueDetailHero]'s own "one small
/// primitive genuinely reused twice" reasoning from the Restaurant/Hotel
/// Detail redesign.
///
/// EVENT WISHLIST V1: this hero now DOES carry one overlay action — the
/// same wishlist heart convention [VenueDetailHero] already established
/// for Restaurant/Hotel Detail (unsaved/saved via the outline-vs-filled
/// icon shape alone, ivory regardless of state — never color, matching
/// Step 1B's gold-reservation rule). [isWishlisted]/[wishlistSaving]/
/// [onTapWishlist] are optional and default to not rendering the action
/// at all, so this hero's own direct tests (and any future caller with no
/// wishlist concept) are unaffected. Built as independent code here
/// rather than reaching into [VenueDetailHero]'s own private toggle
/// button — the same "don't share a sibling file's private widget"
/// precedent [VenueDetailHero] itself already set by not reusing
/// `detail_hero.dart`'s [HeroIconButton].
///
/// Unlike [VenueDetailHero] (whose no-photo fallback is a plain gradient,
/// since no restaurant/hotel photo exists in the catalogue at all today),
/// events already have a real `image_url` column. The caller supplies
/// [backgroundImage]: a real `Image.network`, or the event type's line
/// drawing ([CsHeaderDrawing], since 2026-11-20; the monogram
/// placeholder before) when there is no URL or it fails to load. This
/// hero always renders whatever [backgroundImage] it's given, photo or
/// drawing alike, under the same legibility vignette.
///
/// Deliberately minimal: image/placeholder and a back action, nothing
/// else in real Event Detail usage — no badge stack, no gold, no
/// marketplace-style pricing chip. "Curated," not "ticket marketplace."
///
/// Events V2 Time Precision Phase B — Event Detail Hierarchy UX
/// correction: [eventTypeLabel] and [dateRangeLine] are optional, and the
/// production call site (`event_detail_screen.dart`) no longer supplies
/// either — that information moved to Event Essentials, directly below
/// the hero.
///
/// Events V2 Time Precision Phase B — hero/Essentials title correction
/// (physical-device finding on the first genuine date-only pilot): [title]
/// and [cityCountryLine] are now ALSO optional, and the production call
/// site no longer supplies either — the Event name itself moved to Event
/// Essentials (as its first element, directly below the hero, rendered at
/// [CsTypography.placeTitle]), so there is exactly ONE visible Event
/// title in the whole top hierarchy rather than one here and a second one
/// in Essentials. All four text parameters stay supported (not removed
/// outright) so this widget's own direct tests, and any future caller
/// with a genuine reason to show more identity text in the hero, are not
/// forced into a wider redesign of this primitive to do so.
///
/// Editorial Hero + Essentials/Actions polish pass (a further
/// physical-device finding on the same pilot): [eventTypeLabel] moved
/// BACK into real Event Detail usage — the production call site now
/// supplies exactly this one field and nothing else — as a subtle
/// editorial category eyebrow near the lower-left of the hero ("DINNER",
/// not a chip/badge, no gold, no icon). Title/date/venue/admission still
/// never appear here; the hero stays photography-ready in every respect
/// except this one small, deliberately quiet category label. The
/// bottom-weighted vignette is a lighter, shorter treatment than the
/// title-era version above it (lower peak opacity, a shorter transition
/// zone) — "the smallest solution consistent with existing design
/// patterns," proportional to a single small text line rather than a
/// multi-line title block; still present at all, even with only
/// [eventTypeLabel] showing, because a real photo benefits from the same
/// legibility treatment once Event photography exists.
class EventDetailHero extends StatelessWidget {
  Widget _toolbarTitle(Widget text) =>
      titleInToolbar ? text : CollapsedAppBarTitle(child: text);

  final String? title;
  final String? eventTypeLabel;
  final String? cityCountryLine;
  final String? dateRangeLine;
  final Widget backgroundImage;
  final double expandedHeight;

  // EVENT WISHLIST V1 — null (the default) renders no wishlist action at
  // all, exactly like [VenueDetailHero.onTapFollow]'s own "omit the
  // callback, omit the control" convention.
  final bool isWishlisted;
  final bool wishlistSaving;
  final VoidCallback? onTapWishlist;

  /// The ground the hero sits on: the same palette as the event's card in
  /// the list (claret for wine, umber for festivals, green otherwise), so
  /// the card and its page read as one (2026-12-02).
  final HeaderDrawingPalette palette;

  /// Whether [title] also shows in the toolbar while the hero is open.
  /// Real Event Detail usage (2026-12-02) passes false: the toolbar then
  /// shows the name only once the hero has scrolled away, so the name is
  /// never on screen twice.
  final bool titleInToolbar;

  const EventDetailHero({
    super.key,
    this.title,
    this.eventTypeLabel,
    this.cityCountryLine,
    this.dateRangeLine,
    required this.backgroundImage,
    this.expandedHeight = 300,
    this.isWishlisted = false,
    this.wishlistSaving = false,
    this.onTapWishlist,
    this.palette = HeaderDrawingPalette.green,
    this.titleInToolbar = true,
  });

  @override
  Widget build(BuildContext context) {
    final hasOverlayText =
        title != null ||
        eventTypeLabel != null ||
        cityCountryLine != null ||
        dateRangeLine != null;
    final ground = palette == HeaderDrawingPalette.green
        ? AppColors.deepGreen
        : palette.tones.$1;
    final fade = palette == HeaderDrawingPalette.green
        ? AppColors.brandGreen
        : palette.fade;
    return SliverAppBar(
      expandedHeight: expandedHeight,
      pinned: true,
      // Light: the theme's default is for its ivory app bars, and left the
      // time and battery dark on this green.
      systemOverlayStyle: SystemUiOverlayStyle.light,
      backgroundColor: ground,
      foregroundColor: AppColors.textOnDark,
      leadingWidth: 56,
      leading: const Padding(
        padding: EdgeInsets.only(left: CsSpacing.sm),
        child: EditorialBackButton(onPhoto: true),
      ),
      actions: onTapWishlist == null
          ? null
          : [
              Padding(
                padding: const EdgeInsets.only(right: CsSpacing.sm),
                child: _EventWishlistButton(
                  isWishlisted: isWishlisted,
                  onTap: wishlistSaving ? null : onTapWishlist,
                ),
              ),
            ],
      title: title == null
          ? null
          : _toolbarTitle(
              Text(
                title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CsTypography.bodyMedium.copyWith(
                  color: AppColors.textOnDark,
                ),
              ),
            ),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Stack(
          fit: StackFit.expand,
          children: [
            backgroundImage,
            // Bottom-weighted vignette so the eyebrow label stays legible
            // over a real photo or the line drawing alike —
            // deliberately lighter and shorter than an earlier title-era
            // version of this same gradient: a single small eyebrow line
            // doesn't need anywhere near as much of the image darkened as
            // a multi-line title block once did. Kept even with no
            // overlay text at all (EventType.other), since a real photo
            // still benefits from the same bottom-weighted legibility
            // treatment once Event photography exists.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    fade.withValues(alpha: 0.4),
                    fade.withValues(alpha: 0.8),
                  ],
                  stops: const [0.0, 0.7, 1.0],
                ),
              ),
            ),
            if (hasOverlayText)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CsSpacing.pageHorizontal,
                    CsSpacing.hero,
                    CsSpacing.pageHorizontal,
                    CsSpacing.lg,
                  ),
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    // Prevents a landmine, not a fix for an observed bug:
                    // this box is stretched to the full hero by the parent
                    // Stack's StackFit.expand, and Scrollable's hit-test
                    // behaviour defaults to opaque regardless of
                    // NeverScrollableScrollPhysics — combined with Stack
                    // hit-testing stopping at the first child that reports
                    // a hit (topmost first), that would silently swallow
                    // every pointer down over the background before
                    // anything behind this box ever saw it. Nothing behind
                    // it needs gestures today (backgroundImage is static,
                    // the real Wishlist control lives in the SliverAppBar's
                    // actions, outside this Stack) — this is the same
                    // mechanism that broke the swipe on VenueDetailHero and
                    // PrivateChefHero's photo galleries, fixed here before
                    // Event Detail grows one of its own.
                    hitTestBehavior: HitTestBehavior.translucent,
                    reverse: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (eventTypeLabel != null) ...[
                          Text(
                            eventTypeLabel!,
                            style: CsTypography.smallLabel.copyWith(
                              color: AppColors.textOnDark.withValues(
                                alpha: 0.75,
                              ),
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: CsSpacing.xs),
                        ],
                        if (title != null) ...[
                          Text(
                            title!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.displayHero.copyWith(
                              color: AppColors.textOnDark,
                              fontSize: 27.5,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: CsSpacing.sm),
                        ],
                        if (cityCountryLine != null) ...[
                          Text(
                            cityCountryLine!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.bodyMedium.copyWith(
                              color: AppColors.textOnDark.withValues(
                                alpha: 0.85,
                              ),
                              fontSize: 14.5,
                            ),
                          ),
                        ],
                        if (dateRangeLine != null) ...[
                          const SizedBox(height: CsSpacing.xs),
                          Text(
                            dateRangeLine!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.smallLabel.copyWith(
                              color: AppColors.textOnDark.withValues(
                                alpha: 0.7,
                              ),
                            ),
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

/// The overlay wishlist toggle — same "translucent disc over the hero"
/// treatment [VenueDetailHero]'s own private toggle button uses, rebuilt
/// as independent code per this file's own class doc.
class _EventWishlistButton extends StatelessWidget {
  final bool isWishlisted;
  final VoidCallback? onTap;

  const _EventWishlistButton({required this.isWishlisted, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: isWishlisted ? 'Remove from wishlist' : 'Add to wishlist',
    excludeSemantics: true,
    child: Material(
      color: Colors.black.withValues(alpha: 0.24),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(
            isWishlisted
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            // Step 1B color rule: gold is reserved for Michelin stars/Keys
            // only. Wishlist state reads through the filled-vs-outline
            // icon shape alone, not color — both states stay ivory-on-dark.
            color: AppColors.textOnDark,
            size: 19,
          ),
        ),
      ),
    ),
  );
}
