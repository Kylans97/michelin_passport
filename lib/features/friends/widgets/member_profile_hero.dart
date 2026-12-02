import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/screen_usage.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/cs_image_placeholder.dart'
    show csMonogramSmallGreenAssetPath;
import '../../../core/theme/cs_fonts.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../data/repositories/hotel_repository.dart';
import '../../../data/repositories/member_social_repository.dart';
import '../../../data/repositories/restaurant_repository.dart';
import '../../../models/hotel.dart';
import '../../../models/member_travel_plan.dart';
import '../../../models/passport_venue.dart';
import '../../../models/restaurant.dart';
import '../../hotels/hotel_detail_screen.dart';
import '../../passport/widgets/venue_picker_parts.dart';
import '../../restaurants/restaurant_detail_screen.dart';
import 'member_instagram_link.dart';
import 'member_travel_plans.dart';
import '../../guides/widgets/guide_cuisine_filter.dart'
    show loadGuideCuisineCatalogue;

/// The top of a member's profile (product owner, 2026-11-30: "de profiel
/// pagina van users in deze stijl … Met zo'n grote foto bovenaan"): the
/// member's photo across the full width, fading into the page, with the
/// name and one quiet line over its lower edge. Without a photo, a calm
/// green panel with their initials, so the top never looks empty.
///
/// Used by your own Profile tab, a friend's profile and a non-friend's
/// profile, so all three read as the same page.
class MemberProfileHero extends StatelessWidget {
  final String? photoUrl;
  final String name;

  /// Under the name, e.g. "@SOPHIE · 34 STAMPS · 12 STARS".
  final String? line;

  /// Top left, e.g. a back button. Sits on the photo.
  final Widget? leading;

  /// Top right, e.g. Edit or the overflow menu. Sits on the photo.
  final Widget? trailing;

  /// Tapping the photo itself (your own profile: change it).
  final VoidCallback? onPhotoTap;

  /// Under the name and line, still over the photo's lower edge.
  final Widget? below;

  /// Whether a photo is on its way while [photoUrl] is still loading, so
  /// the hero doesn't open compact and then jump tall. Null: whether
  /// [photoUrl] is set.
  final bool? hasPhoto;

  const MemberProfileHero({
    super.key,
    required this.photoUrl,
    required this.name,
    this.line,
    this.leading,
    this.trailing,
    this.onPhotoTap,
    this.below,
    this.hasPhoto,
  });

  static double heightFor(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return (width * 1.08).clamp(320.0, 480.0);
  }

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    // Without a photo, a compact hero (DESIGN.md, 2026-12-02: half the
    // screen of empty green with a large initial read as unfinished): a
    // round monogram beside the name, on the page's own green.
    if (url == null && hasPhoto != true) return _compact(context);
    final height = heightFor(context);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: onPhotoTap != null,
            label: onPhotoTap != null
                ? 'Change profile photo'
                : 'Photo of $name',
            child: GestureDetector(
              onTap: onPhotoTap,
              child: url == null
                  ? _InitialsPanel(name: name)
                  : Image.network(
                      url,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.3),
                      errorBuilder: (_, _, _) => _InitialsPanel(name: name),
                      loadingBuilder: (context, child, progress) =>
                          progress == null
                          ? child
                          : const ColoredBox(color: AppColors.brandGreenLight),
                    ),
            ),
          ),
          // Fades the photo into the page, so the name reads on any photo.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.18, 0.5, 0.82, 1],
                  colors: [
                    Color(0x66000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xB316302A),
                    AppColors.deepGreen,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: CsSpacing.pageHorizontal,
            right: CsSpacing.pageHorizontal,
            bottom: CsSpacing.base,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CsTypography.editorialTitle(
                    size: 34,
                  ).copyWith(color: AppColors.ivory, height: 1.08),
                ),
                if (line case final l? when l.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    l,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.editorialLabel().copyWith(
                      color: AppColors.ivory.withValues(alpha: 0.86),
                    ),
                  ),
                ],
                ?below,
              ],
            ),
          ),
          if (leading != null || trailing != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CsSpacing.pageHorizontal,
                    CsSpacing.sm,
                    CsSpacing.pageHorizontal,
                    0,
                  ),
                  child: Row(children: [?leading, const Spacer(), ?trailing]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

extension on MemberProfileHero {
  Widget _compact(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.sm,
        CsSpacing.pageHorizontal,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 38,
            child: Row(children: [?leading, const Spacer(), ?trailing]),
          ),
          const SizedBox(height: CsSpacing.lg),
          Row(
            children: [
              Semantics(
                button: onPhotoTap != null,
                label: onPhotoTap != null ? 'Add a profile photo' : name,
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: onPhotoTap,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.forestGreen,
                      border: Border.all(color: AppColors.hairlineOnGreen),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      memberInitials(name),
                      style: CsTypography.editorialTitle(
                        size: 26,
                      ).copyWith(color: AppColors.ivory.withValues(alpha: 0.8)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: CsSpacing.base),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.editorialTitle(
                        size: 30,
                      ).copyWith(color: AppColors.ivory, height: 1.08),
                    ),
                    if (line case final l? when l.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        l,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.editorialLabel().copyWith(
                          color: AppColors.ivory.withValues(alpha: 0.86),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (below case final b?) ...[const SizedBox(height: CsSpacing.sm), b],
        ],
      ),
    ),
  );
}

class _InitialsPanel extends StatelessWidget {
  final String name;
  const _InitialsPanel({required this.name});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.forestGreen,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 56),
        child: Text(
          memberInitials(name),
          style: CsTypography.editorialTitle(
            size: 88,
          ).copyWith(color: AppColors.ivory.withValues(alpha: 0.32)),
        ),
      ),
    ),
  );
}

/// "AB" from "Ada Boone" or "@adaboone", as MemberAvatar does.
String memberInitials(String label) {
  final source = label.startsWith('@') ? label.substring(1) : label;
  final words = source.trim().split(' ').where((w) => w.isNotEmpty);
  if (words.isEmpty) return '?';
  return words.map((w) => w[0]).take(2).join().toUpperCase();
}

/// The hero photo in small, for Edit profile: the same crop and fade
/// as across the top of the profile, with "Change photo" on it.
class ProfilePhotoPreview extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final VoidCallback onChange;

  const ProfilePhotoPreview({
    super.key,
    required this.photoUrl,
    required this.name,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    return Semantics(
      button: true,
      label: 'Change profile photo',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onChange,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(
              fit: StackFit.expand,
              children: [
                url == null
                    ? _InitialsPanel(name: name)
                    : Image.network(
                        url,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.3),
                        errorBuilder: (_, _, _) => _InitialsPanel(name: name),
                      ),
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Color(0x00000000), Color(0xB316302A)],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  bottom: 12,
                  right: 120,
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.editorialTitle(
                      size: 22,
                    ).copyWith(color: AppColors.ivory),
                  ),
                ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: HeroPillButton(
                    icon: Icons.photo_camera_outlined,
                    label: url == null ? 'Add photo' : 'Change photo',
                    onTap: onChange,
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

/// A round control on the hero photo: back, more.
class HeroRoundButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final double iconSize;

  const HeroRoundButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.iconSize = 18,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semanticLabel,
    excludeSemantics: true,
    child: Material(
      color: AppColors.deepGreen.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, size: iconSize, color: AppColors.ivory),
        ),
      ),
    ),
  );
}

/// "Edit" on your own hero photo.
class HeroPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const HeroPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.deepGreen.withValues(alpha: 0.55),
    borderRadius: BorderRadius.circular(999),
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppColors.ivory),
            const SizedBox(width: 6),
            Text(
              label,
              style: CsFonts.sans(
                color: AppColors.ivory,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The labelled sections under the hero: Here for, About, Travel plans,
/// Favourites, Interests, Online. Each shows only when the member filled it in; with
/// nothing at all, nothing shows (or [emptyHint], on your own profile).
class MemberProfileSections extends StatelessWidget {
  final MemberAbout about;
  final MemberFavourites favourites;
  final String? instagramHandle;

  /// YouTube and TikTok, beside Instagram under Online (20261102160000).
  final MemberChannels channels;

  /// Trips the member shows to friends (20261102270000). [onSuggestTip]
  /// is null on your own profile.
  final List<MemberTravelPlan> travelPlans;
  final ValueChanged<MemberTravelPlan>? onSuggestTip;

  /// Your own profile only: shown when every section is empty.
  final Widget? emptyHint;

  /// Loads the favourite venues; tests pass fakes.
  final Future<Restaurant?> Function(String id)? loadRestaurant;
  final Future<Hotel?> Function(String id)? loadHotel;

  /// The cuisine families' names by slug, for the Cuisines section
  /// (20261102290000); tests pass their own.
  final Future<Map<String, String>> Function()? loadCuisineNames;

  const MemberProfileSections({
    super.key,
    required this.about,
    required this.favourites,
    this.instagramHandle,
    this.channels = MemberChannels.empty,
    this.travelPlans = const [],
    this.onSuggestTip,
    this.emptyHint,
    this.loadRestaurant,
    this.loadHotel,
    this.loadCuisineNames,
  });

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      if (about.hereFor.isNotEmpty)
        MemberProfileSection(
          label: 'Here for',
          child: Text(
            about.hereForLabels.join(', '),
            style: CsTypography.body.copyWith(
              color: AppColors.textOnDark,
              height: 1.45,
            ),
          ),
        ),
      if (about.occupation != null ||
          about.bio != null ||
          about.originLine != null)
        MemberProfileSection(
          label: 'About',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // What they do, where they live and where they're from, each
              // a line in reading type with a quiet icon (2026-12-02): as
              // grey metadata above the quote they fell away.
              if (about.occupation case final occupation?)
                _AboutFact(icon: Icons.work_outline_rounded, text: occupation),
              if (about.livesIn case final place?)
                _AboutFact(
                  icon: Icons.location_on_outlined,
                  text: 'Lives in $place',
                ),
              if (about.nationality case final nationality?)
                _AboutFact(icon: Icons.flag_outlined, text: nationality),
              if (about.bio case final bio?) ...[
                if (about.occupation != null || about.originLine != null)
                  const SizedBox(height: CsSpacing.lg),
                // Their own words, as a quote (DESIGN.md, 2026-12-01).
                Text(
                  bio,
                  style: CsTypography.editorialLead(
                    size: 18,
                  ).copyWith(color: AppColors.textOnDark),
                ),
              ],
            ],
          ),
        ),
      if (travelPlans.isNotEmpty)
        MemberProfileSection(
          label: 'Travel plans',
          child: MemberTravelPlansList(
            plans: travelPlans,
            onSuggest: onSuggestTip,
          ),
        ),
      if (!favourites.isEmpty)
        MemberProfileSection(
          label: 'Favourites',
          child: MemberFavouritesList(
            favourites: favourites,
            loadRestaurant: loadRestaurant,
            loadHotel: loadHotel,
          ),
        ),
      if (about.interests.isNotEmpty)
        MemberProfileSection(
          label: 'Interests',
          child: _ShownList(about.interestLabels),
        ),
      if (about.cuisineFamilies.isNotEmpty)
        MemberProfileSection(
          label: 'Cuisines',
          child: FutureBuilder<Map<String, String>>(
            future: (loadCuisineNames ?? _cuisineNames)(),
            builder: (context, snap) {
              final names = snap.data ?? const <String, String>{};
              return _ShownList([
                for (final slug in about.cuisineFamilies) ?names[slug],
              ]);
            },
          ),
        ),
      if (instagramHandle != null || !channels.isEmpty)
        MemberProfileSection(
          label: 'Online',
          child: Transform.translate(
            offset: const Offset(-8, 0),
            child: Wrap(
              spacing: 4,
              runSpacing: 2,
              children: [
                if (instagramHandle case final handle?)
                  MemberInstagramLink(handle: handle),
                if (channels.youtube case final handle?)
                  MemberChannelLink(
                    icon: Icons.play_circle_outline,
                    handle: handle,
                    service: 'YouTube',
                    uri: youtubeChannelUri(handle),
                  ),
                if (channels.tiktok case final handle?)
                  MemberChannelLink(
                    icon: Icons.music_note_outlined,
                    handle: handle,
                    service: 'TikTok',
                    uri: tiktokProfileUri(handle),
                  ),
              ],
            ),
          ),
        ),
    ];
    if (sections.isEmpty) return emptyHint ?? const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Space first, a hairline second (DESIGN.md, 2026-12-01).
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: CsSpacing.xl),
            const Divider(
              height: 1,
              thickness: 1,
              color: AppColors.hairlineOnGreen,
            ),
            const SizedBox(height: CsSpacing.xl),
          ],
          sections[i],
        ],
      ],
    );
  }
}

/// "@handle" for a member's YouTube or TikTok, opening the app when it's
/// installed, otherwise the website. Styled as [MemberInstagramLink].
class MemberChannelLink extends StatelessWidget {
  final IconData icon;
  final String handle;
  final String service;
  final Uri uri;

  const MemberChannelLink({
    super.key,
    required this.icon,
    required this.handle,
    required this.service,
    required this.uri,
  });

  Future<void> _open() async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened) trackFeatureUsed(AnalyticsEvent.memberChannelOpened);
    } catch (_) {
      // Nothing to open: the handle itself is still shown.
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    label: '$handle on $service',
    excludeSemantics: true,
    child: InkWell(
      onTap: _open,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppColors.textOnDark),
            const SizedBox(width: 6),
            Text(
              '@$handle',
              style: CsTypography.metadata.copyWith(
                color: AppColors.textOnDark,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.textOnDark.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A small, quiet label over a profile section. Secondary ivory rather
/// than terracotta (DESIGN.md, 2026-12-01): with one on every section,
/// terracotta stopped being an accent.
class MemberProfileSection extends StatelessWidget {
  final String label;
  final Widget child;
  const MemberProfileSection({
    super.key,
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        style: CsTypography.editorialLabel().copyWith(
          color: AppColors.secondaryOnDark,
        ),
      ),
      const SizedBox(height: CsSpacing.md),
      child,
    ],
  );
}

/// One fact under About: a quiet icon and the words in reading type.
class _AboutFact extends StatelessWidget {
  final IconData icon;
  final String text;
  const _AboutFact({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: AppColors.secondaryOnDark),
        ),
        const SizedBox(width: CsSpacing.md),
        Expanded(
          child: Text(
            text,
            style: CsTypography.body.copyWith(
              color: AppColors.textOnDark,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Interests or cuisines, only shown, so a line of text rather than a row
/// of chips (DESIGN.md, 2026-12-01: chips are for choosing).
class _ShownList extends StatelessWidget {
  final List<String> labels;
  const _ShownList(this.labels);

  @override
  Widget build(BuildContext context) => Text(
    labels.join('  ·  '),
    style: CsTypography.body.copyWith(color: AppColors.textOnDark, height: 1.6),
  );
}

/// The favourite restaurant, hotel and wine as rows. A venue opens its
/// own page; one that can't be loaded (left the catalogue) simply drops.
class MemberFavouritesList extends StatefulWidget {
  final MemberFavourites favourites;
  final Future<Restaurant?> Function(String id)? loadRestaurant;
  final Future<Hotel?> Function(String id)? loadHotel;

  const MemberFavouritesList({
    super.key,
    required this.favourites,
    this.loadRestaurant,
    this.loadHotel,
  });

  @override
  State<MemberFavouritesList> createState() => _MemberFavouritesListState();
}

class _MemberFavouritesListState extends State<MemberFavouritesList> {
  Restaurant? _restaurant;
  Hotel? _hotel;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MemberFavouritesList old) {
    super.didUpdateWidget(old);
    if (old.favourites != widget.favourites) _load();
  }

  Future<Restaurant?> _getRestaurant(String id) =>
      (widget.loadRestaurant ??
      RestaurantRepository(Supabase.instance.client).getById)(id);

  Future<Hotel?> _getHotel(String id) =>
      (widget.loadHotel ?? HotelRepository(Supabase.instance.client).getById)(
        id,
      );

  void _load() {
    final f = widget.favourites;
    if (f.restaurantId != _restaurant?.id) _restaurant = null;
    if (f.hotelId != _hotel?.id) _hotel = null;
    if (f.restaurantId case final id? when _restaurant == null) {
      _getRestaurant(id)
          .then((r) {
            if (mounted && widget.favourites.restaurantId == id) {
              setState(() => _restaurant = r);
            }
          })
          .catchError((_) {});
    }
    if (f.hotelId case final id? when _hotel == null) {
      _getHotel(id)
          .then((h) {
            if (mounted && widget.favourites.hotelId == id) {
              setState(() => _hotel = h);
            }
          })
          .catchError((_) {});
    }
  }

  void _open(Widget screen) {
    trackFeatureUsed(AnalyticsEvent.memberFavouriteOpened);
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final wine = widget.favourites.wine;
    return PickerRowList(
      children: [
        if (_restaurant case final r?)
          _Labelled(
            label: 'Restaurant',
            child: VenuePickerRow(
              venue: RestaurantVenue(r),
              placeholder: const FavouriteVenueMark(),
              onTap: () => _open(RestaurantDetailScreen(restaurant: r)),
            ),
          ),
        if (_hotel case final h?)
          _Labelled(
            label: 'Hotel',
            child: VenuePickerRow(
              venue: HotelVenue(h),
              placeholder: const FavouriteVenueMark(),
              onTap: () => _open(HotelDetailScreen(hotel: h)),
            ),
          ),
        if (wine != null)
          _Labelled(
            label: 'Wine',
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 8,
                horizontal: pickerRowBleed,
              ),
              child: Row(
                children: [
                  const FavouriteWineMark(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      wine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsFonts.serif(
                        color: AppColors.textOnDark,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Labelled extends StatelessWidget {
  final String label;
  final Widget child;
  const _Labelled({required this.label, required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Favourite ${label.toLowerCase()}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: pickerRowBleed, top: 4),
          child: Text(
            label,
            style: CsTypography.metadata.copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

/// The square beside a favourite restaurant or hotel without a photo:
/// ivory, with the green Mantelier mark, so it stands out on the green
/// profile beside the wine's claret square (product owner, 2026-12-01:
/// the green placeholder "valt best wel weg").
class FavouriteVenueMark extends StatelessWidget {
  final double size;
  const FavouriteVenueMark({super.key, this.size = 52});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppColors.ivory,
      borderRadius: BorderRadius.circular(4),
    ),
    alignment: Alignment.center,
    child: SvgPicture.asset(
      csMonogramSmallGreenAssetPath,
      width: size * 0.46,
      height: size * 0.46,
    ),
  );
}

/// The square beside a favourite wine: claret, with a glass.
class FavouriteWineMark extends StatelessWidget {
  final double size;
  const FavouriteWineMark({super.key, this.size = 52});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppColors.claret,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Icon(
      Icons.wine_bar_outlined,
      color: AppColors.claretTint,
      size: size * 0.42,
    ),
  );
}

/// Every cuisine family's name by slug, read once per run (shared with
/// the guides); empty when it can't be read.
Future<Map<String, String>> _cuisineNames() async => {
  for (final f in await loadGuideCuisineCatalogue()) f.slug: f.name,
};
