import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_surface_context.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_editorial_glyphs.dart';
import '../../../core/widgets/cs_primary_button.dart';
import '../../../data/repositories/hotel_repository.dart';
import '../../../data/repositories/restaurant_repository.dart';
import '../../../data/repositories/visited_repository.dart';
import '../../../models/passport_venue.dart';
import '../friend_profile_data.dart' show wishlistVenueKey;
import '../widgets/friend_profile_widgets.dart';

/// Suggest a place for a friend's question (20261102500000): the places
/// you've been first (in the question's city or country when it has one),
/// then a search of the catalogue, then an optional line. Shaped like the
/// trip tip sheet in member_travel_plans.dart. True when it was sent.
///
/// [onSend] throws to show [errorFor]'s message under the note.
Future<bool> showSuggestPlaceSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  String? cityId,
  String? countryCode,
  bool restaurants = true,
  bool hotels = true,
  required String sendLabel,
  required Future<void> Function(PassportVenue venue, String note) onSend,
  required String Function(Object error) errorFor,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.background,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _SuggestPlaceSheet(
      title: title,
      subtitle: subtitle,
      cityId: cityId,
      countryCode: countryCode,
      restaurants: restaurants,
      hotels: hotels,
      sendLabel: sendLabel,
      onSend: onSend,
      errorFor: errorFor,
    ),
  );
  return sent ?? false;
}

class _SuggestPlaceSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final String? cityId;
  final String? countryCode;
  final bool restaurants;
  final bool hotels;
  final String sendLabel;
  final Future<void> Function(PassportVenue venue, String note) onSend;
  final String Function(Object error) errorFor;

  const _SuggestPlaceSheet({
    required this.title,
    required this.subtitle,
    required this.cityId,
    required this.countryCode,
    required this.restaurants,
    required this.hotels,
    required this.sendLabel,
    required this.onSend,
    required this.errorFor,
  });

  @override
  State<_SuggestPlaceSheet> createState() => _SuggestPlaceSheetState();
}

class _SuggestPlaceSheetState extends State<_SuggestPlaceSheet> {
  late final _client = Supabase.instance.client;
  late final _restaurantRepo = RestaurantRepository(_client);
  late final _hotelRepo = HotelRepository(_client);
  final _searchCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _searching = false;
  List<PassportVenue> _results = const [];
  List<PassportVenue> _beenThere = const [];
  PassportVenue? _chosen;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBeenThere();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  bool _fits(PassportVenue v) {
    if (v is HotelVenue && !widget.hotels) return false;
    if (v is RestaurantVenue && !widget.restaurants) return false;
    final cityId = switch (v) {
      RestaurantVenue(:final restaurant) => restaurant.cityId,
      HotelVenue(:final hotel) => hotel.cityId,
    };
    if (widget.cityId != null) return cityId == widget.cityId;
    if (widget.countryCode != null) {
      return v.countryCode.toUpperCase() == widget.countryCode!.toUpperCase();
    }
    return true;
  }

  Future<void> _loadBeenThere() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final entries = await VisitedRepository(_client).loadPassportVenues(uid);
      // Most recent first, so "anywhere" starts with what's fresh.
      entries.sort((a, b) {
        DateTime last(e) => e.visits.isEmpty
            ? DateTime(1900)
            : e.visits
                  .map<DateTime>((v) => v.visitedOn)
                  .reduce((x, y) => x.isAfter(y) ? x : y);
        return last(b).compareTo(last(a));
      });
      final seen = <String>{};
      final venues = <PassportVenue>[
        for (final e in entries)
          if (_fits(e.venue) && seen.add(wishlistVenueKey(e.venue))) e.venue,
      ];
      if (mounted) setState(() => _beenThere = venues.take(30).toList());
    } catch (_) {
      // Search still works.
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    setState(() => _query = value.trim());
    if (_query.length < 2) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => _searching = true);
      final q = _query;
      try {
        final scoped = widget.cityId != null || widget.countryCode != null;
        final restaurants = !widget.restaurants
            ? const []
            : scoped
            ? await _restaurantRepo.searchInPlaces(
                q,
                countryCodes: [?widget.countryCode],
                cityIds: [?widget.cityId],
              )
            : await _restaurantRepo.search(q);
        final hotels = !widget.hotels
            ? const []
            : scoped
            ? await _hotelRepo.searchInPlaces(
                q,
                countryCodes: [?widget.countryCode],
                cityIds: [?widget.cityId],
              )
            : await _hotelRepo.search(q);
        if (!mounted || q != _query) return;
        setState(() {
          _results = [
            for (final r in restaurants.take(30)) RestaurantVenue(r),
            for (final h in hotels.take(15)) HotelVenue(h),
          ];
          _searching = false;
        });
      } catch (_) {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  Future<void> _send() async {
    final venue = _chosen;
    if (venue == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.onSend(venue, _noteCtrl.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = widget.errorFor(e);
      });
    }
  }

  String get _what => widget.restaurants && widget.hotels
      ? 'restaurants and hotels'
      : widget.hotels
      ? 'hotels'
      : 'restaurants';

  @override
  Widget build(BuildContext context) {
    final showingSearch = _query.length >= 2;
    final scoped = widget.cityId != null || widget.countryCode != null;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.hairlineOnPaper,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.md,
                CsSpacing.pageHorizontal,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: CsTypography.editorialTitle(
                      size: 22,
                    ).copyWith(color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.subtitle,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                ],
              ),
            ),
            if (_chosen case final chosen?)
              Expanded(child: _noteStep(chosen, scrollController))
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  CsSpacing.md,
                  CsSpacing.pageHorizontal,
                  CsSpacing.sm,
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onQueryChanged,
                  style: CsTypography.editorialBody.copyWith(
                    color: AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: scoped
                        ? 'Search $_what there'
                        : 'Search $_what',
                    hintStyle: CsTypography.editorialBody.copyWith(
                      color: AppColors.taupe,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppColors.taupe,
                      size: 20,
                    ),
                    filled: true,
                    fillColor: AppColors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: CsSpacing.pageHorizontal,
                  ).copyWith(bottom: CsSpacing.xxl),
                  children: showingSearch
                      ? [
                          if (_searching)
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: CsSpacing.lg,
                              ),
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: AppColors.forestGreen,
                                ),
                              ),
                            )
                          else if (_results.isEmpty)
                            _hint('No places match "$_query".')
                          else
                            for (final v in _results) _row(v),
                        ]
                      : [
                          if (_beenThere.isNotEmpty) ...[
                            _label(
                              scoped
                                  ? "WHERE YOU'VE BEEN THERE"
                                  : "WHERE YOU'VE BEEN",
                            ),
                            for (final v in _beenThere) _row(v),
                          ] else
                            _hint('Search for a place you would recommend.'),
                        ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _noteStep(PassportVenue chosen, ScrollController controller) =>
      ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.lg,
          CsSpacing.pageHorizontal,
          CsSpacing.xxl,
        ),
        children: [
          _row(chosen, onTap: () => setState(() => _chosen = null)),
          const SizedBox(height: CsSpacing.md),
          TextField(
            controller: _noteCtrl,
            maxLength: 280,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: CsTypography.editorialBody.copyWith(
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'Add a line (optional), like what to order',
              hintStyle: CsTypography.editorialBody.copyWith(
                color: AppColors.taupe,
              ),
              filled: true,
              fillColor: AppColors.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: CsSpacing.sm),
            Text(
              _error!,
              style: CsTypography.metadata.copyWith(color: AppColors.error),
            ),
          ],
          const SizedBox(height: CsSpacing.lg),
          CsPrimaryButton(
            label: widget.sendLabel,
            surface: CsSurface.light,
            loading: _sending,
            onTap: _send,
          ),
        ],
      );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
    child: Text(
      text,
      style: CsTypography.editorialLabel().copyWith(color: AppColors.taupe),
    ),
  );

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: CsSpacing.lg),
    child: Text(
      text,
      style: CsTypography.editorialLead().copyWith(color: AppColors.taupe),
    ),
  );

  Widget _row(PassportVenue venue, {VoidCallback? onTap}) {
    final (cityName, award) = switch (venue) {
      RestaurantVenue(:final restaurant) => (
        restaurant.cityName,
        restaurant.hasMichelinStar
            ? CsEditorialStarRow(count: restaurant.michelinStars!, size: 12)
            : null,
      ),
      HotelVenue(:final hotel) => (
        hotel.cityName,
        hotel.hasMichelinKeys
            ? CsEditorialKeyRow(count: hotel.michelinKeys!, size: 12)
            : null,
      ),
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap ?? () => setState(() => _chosen = venue),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
          child: Row(
            children: [
              PhotoOrTile(
                photoUrl: venue.cardImageUrl,
                venueName: venue.name,
                width: 48,
                height: 48,
              ),
              const SizedBox(width: CsSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      venue.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.editorialTitle(
                        size: 15.5,
                      ).copyWith(color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: CsCountryLabel(
                            cityName: cityName,
                            countryCode: venue.countryCode,
                            style: CsTypography.editorialBody.copyWith(
                              color: AppColors.taupe,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        if (award != null) ...[const SizedBox(width: 6), award],
                      ],
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Text(
                  'Change',
                  style: CsTypography.metadata.copyWith(
                    color: AppColors.terracotta,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
