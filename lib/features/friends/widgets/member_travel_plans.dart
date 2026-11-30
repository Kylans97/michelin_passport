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
import '../../../data/repositories/travel_plans_repository.dart';
import '../../../data/repositories/visited_repository.dart';
import '../../../models/member_travel_plan.dart';
import '../../../models/passport_venue.dart';
import '../friend_profile_data.dart' show wishlistVenueKey;
import 'friend_profile_widgets.dart';

/// A member's shown trips under "Travel plans" on their profile
/// (20261102270000): where and when, one line each. On a friend's profile
/// each trip offers "Suggest a place"; on your own, nothing to tap.
class MemberTravelPlansList extends StatelessWidget {
  final List<MemberTravelPlan> plans;

  /// Null on your own profile.
  final ValueChanged<MemberTravelPlan>? onSuggest;

  /// The viewer's today; tests pass a fixed one.
  final DateTime? today;

  const MemberTravelPlansList({
    super.key,
    required this.plans,
    this.onSuggest,
    this.today,
  });

  @override
  Widget build(BuildContext context) {
    final now = today ?? DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < plans.length; i++) ...[
          if (i > 0) const SizedBox(height: CsSpacing.base),
          _PlanRow(
            plan: plans[i],
            today: now,
            onSuggest: onSuggest == null ? null : () => onSuggest!(plans[i]),
          ),
        ],
      ],
    );
  }
}

class _PlanRow extends StatelessWidget {
  final MemberTravelPlan plan;
  final DateTime today;
  final VoidCallback? onSuggest;

  const _PlanRow({required this.plan, required this.today, this.onSuggest});

  @override
  Widget build(BuildContext context) {
    final tips = plan.tipsFromMe;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                travelPlanPlacesLabel(plan.places),
                style: CsTypography.editorialTitle(
                  size: 17,
                ).copyWith(color: AppColors.textOnDark),
              ),
              const SizedBox(height: 2),
              Text(
                travelPlanDatesLabel(plan, today),
                style: CsTypography.metadata.copyWith(
                  color: AppColors.secondaryOnDark,
                ),
              ),
              if (onSuggest != null && tips > 0) ...[
                const SizedBox(height: 2),
                Text(
                  tips == 1
                      ? 'You suggested 1 place'
                      : 'You suggested $tips places',
                  style: CsTypography.metadata.copyWith(
                    color: AppColors.terracottaOnDark,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onSuggest != null)
          Padding(
            padding: const EdgeInsets.only(left: CsSpacing.sm),
            child: TextButton(
              onPressed: onSuggest,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textOnDark,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(44, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: const BorderSide(color: AppColors.hairlineOnGreen),
                ),
              ),
              child: Text(
                tips > 0 ? 'Suggest more' : 'Suggest a place',
                style: CsTypography.metadata.copyWith(
                  color: AppColors.textOnDark,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Suggest a place" for a friend's trip: the places you've been there
/// first, then a search of the catalogue scoped to the trip's
/// destinations, then an optional note. True when a tip was sent.
Future<bool> showSuggestTripTipSheet(
  BuildContext context, {
  required MemberTravelPlan plan,
  required String memberId,
  required String memberFirstName,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.background,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _SuggestSheet(
      plan: plan,
      memberId: memberId,
      memberFirstName: memberFirstName,
    ),
  );
  return sent ?? false;
}

class _SuggestSheet extends StatefulWidget {
  final MemberTravelPlan plan;
  final String memberId;
  final String memberFirstName;

  const _SuggestSheet({
    required this.plan,
    required this.memberId,
    required this.memberFirstName,
  });

  @override
  State<_SuggestSheet> createState() => _SuggestSheetState();
}

class _SuggestSheetState extends State<_SuggestSheet> {
  late final _client = Supabase.instance.client;
  late final _restaurantRepo = RestaurantRepository(_client);
  late final _hotelRepo = HotelRepository(_client);
  late final _repo = TravelPlansRepository(_client);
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

  bool _inTrip(PassportVenue v) {
    final cityId = switch (v) {
      RestaurantVenue(:final restaurant) => restaurant.cityId,
      HotelVenue(:final hotel) => hotel.cityId,
    };
    for (final p in widget.plan.places) {
      if (p.cityId != null) {
        if (cityId == p.cityId) return true;
      } else if (v.countryCode.toUpperCase() == p.countryCode.toUpperCase()) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadBeenThere() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final entries = await VisitedRepository(_client).loadPassportVenues(uid);
      final seen = <String>{};
      final venues = <PassportVenue>[
        for (final e in entries)
          if (_inTrip(e.venue) && seen.add(wishlistVenueKey(e.venue))) e.venue,
      ];
      if (mounted) setState(() => _beenThere = venues);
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
        final restaurants = await _restaurantRepo.searchInPlaces(
          q,
          countryCodes: widget.plan.countryCodes,
          cityIds: widget.plan.cityIds,
        );
        final hotels = await _hotelRepo.searchInPlaces(
          q,
          countryCodes: widget.plan.countryCodes,
          cityIds: widget.plan.cityIds,
        );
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
      await _repo.suggest(
        tripId: widget.plan.tripId,
        memberId: widget.memberId,
        hotel: venue is HotelVenue,
        venueId: switch (venue) {
          RestaurantVenue(:final restaurant) => restaurant.id,
          HotelVenue(:final hotel) => hotel.id,
        },
        note: _noteCtrl.text,
      );
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.code == '54000'
            ? 'You can suggest up to 10 places for one trip.'
            : e.code == 'P0002'
            ? 'This trip is no longer shared.'
            : 'Could not send your suggestion. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'Could not send your suggestion. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final where = travelPlanPlacesLabel(widget.plan.places);
    final showingSearch = _query.length >= 2;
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
                    'A tip for ${widget.memberFirstName}',
                    style: CsTypography.editorialTitle(
                      size: 22,
                    ).copyWith(color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$where · ${travelPlanDatesLabel(widget.plan, DateTime.now())}',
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
                    hintText: 'Search restaurants and hotels there',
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
                            _hint('No places there match "$_query".')
                          else
                            for (final v in _results) _row(v),
                        ]
                      : [
                          if (_beenThere.isNotEmpty) ...[
                            _label("WHERE YOU'VE BEEN THERE"),
                            for (final v in _beenThere) _row(v),
                          ] else
                            _hint(
                              'Search for a restaurant or hotel in $where.',
                            ),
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
              hintText: 'Add a note (optional), like what to order',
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
            label: 'Send to ${widget.memberFirstName}',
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
