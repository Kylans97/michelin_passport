import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_filter_chip.dart';
import '../../core/widgets/cs_search_field.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../models/passport_venue.dart';
import '../../models/venue_entry.dart';

/// Which places [VisitedPlacesScreen] shows.
enum VisitedFilter { all, restaurants, hotels }

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Visited": every restaurant and hotel the member has been to, one row
/// per place, every year, stamp or not (product owner, 2026-11-29: "We
/// moeten wel een manier vinden om makkelijk alle restaurants die iemand
/// bezocht heeft terug te vinden"). The booklet holds the stamps; this is
/// the complete record, searchable.
class VisitedPlacesScreen extends StatefulWidget {
  final List<VenueEntry> entries;
  final void Function(PassportVenue venue) onOpenVenue;

  const VisitedPlacesScreen({
    super.key,
    required this.entries,
    required this.onOpenVenue,
  });

  @override
  State<VisitedPlacesScreen> createState() => _VisitedPlacesScreenState();
}

/// The line under a place's name: city, visits, and when last.
String visitedPlaceSummary(VenueEntry entry) {
  final city = switch (entry.venue) {
    RestaurantVenue(:final restaurant) => restaurant.cityName,
    HotelVenue(:final hotel) => hotel.cityName,
  };
  final n = entry.visits.length;
  final last = entry.visits
      .map((v) => v.visitedOn)
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final noun = entry.venue is HotelVenue
      ? (n == 1 ? 'stay' : 'stays')
      : (n == 1 ? 'visit' : 'visits');
  return [
    if (city.isNotEmpty) city,
    '$n $noun',
    'last ${_months[last.month - 1]} ${last.year}',
  ].join(' · ');
}

/// Visited places in display order: most recent visit first.
List<VenueEntry> sortVisitedPlaces(Iterable<VenueEntry> entries) {
  DateTime last(VenueEntry e) =>
      e.visits.map((v) => v.visitedOn).reduce((a, b) => a.isAfter(b) ? a : b);
  return [
    for (final e in entries)
      if (e.visits.isNotEmpty) e,
  ]..sort((a, b) => last(b).compareTo(last(a)));
}

class _VisitedPlacesScreenState extends State<VisitedPlacesScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  VisitedFilter _filter = VisitedFilter.all;

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.visited);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<VenueEntry> get _shown {
    final q = _query.trim().toLowerCase();
    return [
      for (final e in sortVisitedPlaces(widget.entries))
        if (switch (_filter) {
              VisitedFilter.all => true,
              VisitedFilter.restaurants => e.venue is RestaurantVenue,
              VisitedFilter.hotels => e.venue is HotelVenue,
            } &&
            (q.isEmpty ||
                e.venue.name.toLowerCase().contains(q) ||
                visitedPlaceSummary(e).toLowerCase().contains(q)))
          e,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final total = sortVisitedPlaces(widget.entries).length;
    return Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.base,
                  CsSpacing.sm,
                  CsSpacing.base,
                  0,
                ),
                child: const Align(
                  alignment: Alignment.centerLeft,
                  child: EditorialBackButton(color: AppColors.ivory),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  CsSpacing.lg,
                  CsSpacing.pageHorizontal,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Visited',
                      style: CsTypography.screenTitle.copyWith(
                        color: AppColors.ivory,
                      ),
                    ),
                    const SizedBox(height: CsSpacing.xs),
                    Text(
                      total == 1
                          ? 'Every place you have been. 1 place.'
                          : 'Every place you have been. $total places.',
                      style: CsTypography.body.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    ),
                    const SizedBox(height: CsSpacing.lg),
                    CsSearchField(
                      controller: _searchCtrl,
                      hintText: 'Search by name or city…',
                      onChanged: (v) => setState(() => _query = v),
                      surface: CsSurface.dark,
                    ),
                    const SizedBox(height: CsSpacing.md),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (f, label) in const [
                          (VisitedFilter.all, 'All'),
                          (VisitedFilter.restaurants, 'Restaurants'),
                          (VisitedFilter.hotels, 'Hotels'),
                        ])
                          CsFilterChip(
                            label: label,
                            selected: _filter == f,
                            onTap: () => setState(() => _filter = f),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: CsSpacing.lg)),
            if (shown.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CsSpacing.pageHorizontal,
                  ),
                  child: Text(
                    total == 0 ? 'No visits yet.' : 'Nothing found.',
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  0,
                  CsSpacing.pageHorizontal,
                  CsSpacing.section,
                ),
                sliver: SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    color: AppColors.hairlineOnGreen,
                  ),
                  itemBuilder: (context, i) => _PlaceRow(
                    entry: shown[i],
                    onTap: () => widget.onOpenVenue(shown[i].venue),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  final VenueEntry entry;
  final VoidCallback onTap;
  const _PlaceRow({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final stamps = entry.visits.where((v) => v.earnsStamp).length;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.venue.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.bodyMedium.copyWith(
                      color: AppColors.textOnDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    visitedPlaceSummary(entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                ],
              ),
            ),
            if (stamps > 0) ...[
              const SizedBox(width: CsSpacing.sm),
              Text(
                stamps == 1 ? 'STAMP' : '$stamps STAMPS',
                style: CsTypography.editorialLabel().copyWith(
                  color: AppColors.secondaryOnDark,
                ),
              ),
            ],
            const SizedBox(width: CsSpacing.xs),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.secondaryOnDark,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
