import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/constants/app_colors.dart';
import '../../core/maps/maptiler_config.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_header_drawing.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../core/widgets/star_row.dart';
import '../../core/widgets/venue_thumbnail.dart';
import '../../data/repositories/editorial_selection_repository.dart';
import '../../data/repositories/map_repository.dart';
import '../../models/geo_coordinate.dart';
import '../../models/passport_venue.dart';
import '../../models/selection_category.dart';
import '../events/current_location_provider.dart';
import '../events/event_near_me_filtering.dart' show eventGeoDistanceKm;
import '../events/geolocator_current_location_provider.dart';
import '../restaurants/restaurant_detail_screen.dart';
import '../trips/trip_map/trip_map_items.dart';
import '../trips/trip_map/trip_map_screen.dart'
    show TripMapAttribution, TripMapClusteredMarkers, TripMapSpotSheet;

/// The Mantelier Selection on a map (product owner, 2026-12-19: "Dat je op
/// de kaart ziet waar jij bent en waar de Mantelier selection restaurants
/// zitten met als start bijvoorbeeld 2km om je heen. Dit kan je dan wel in
/// en uitzoomen").
///
/// Opens on the member's own location, framed to [nearbyRadiusKm] around
/// them, with a dot for where they are. Without a location (no permission,
/// or none to be had) it opens on the city with the most Selection places
/// and offers "Near me" to try again. Pins, names, clusters and the
/// MapTiler credit are the trip map's own (trip_map_screen.dart), so both
/// maps read the same. Never gold, apart from a restaurant's own stars on
/// its card.
///
/// The Selection is small: every place and its coordinates load at once
/// (MapRepository, restaurants_full's latitude/longitude); nothing new on
/// the server.
class SelectionMapScreen extends StatefulWidget {
  final List<SelectionEntry> entries;
  final List<SelectionCategory> categories;

  /// Test seams; the defaults read Supabase and the device.
  final Future<Map<String, (double, double)>> Function(List<String> ids)?
  loadCoordinates;
  final CurrentLocationProvider? locationProvider;

  const SelectionMapScreen({
    super.key,
    required this.entries,
    required this.categories,
    this.loadCoordinates,
    this.locationProvider,
  });

  @override
  State<SelectionMapScreen> createState() => _SelectionMapScreenState();
}

/// How far around the member the map opens.
const double nearbyRadiusKm = 2;

const double _maxZoom = 18;

class _SelectionMapScreenState extends State<SelectionMapScreen> {
  final _mapController = MapController();
  final _tileKey = MapTilerConfig.key;

  Map<String, (double, double)> _coordinates = const {};
  GeoCoordinate? _me;
  bool _loading = true;
  bool _locating = false;
  bool _failed = false;
  String? _selectedKey;
  Set<String> _categoryFilter = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final ids = [for (final e in widget.entries) e.restaurant.id];
      final load =
          widget.loadCoordinates ??
          MapRepository(Supabase.instance.client).loadRestaurantCoordinates;
      final (coordinates, me) = await (load(ids), _locate()).wait;
      if (!mounted) return;
      setState(() {
        _coordinates = coordinates;
        _me = me;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// The member's location once, or null when there is none to be had.
  Future<GeoCoordinate?> _locate() async {
    final provider =
        widget.locationProvider ?? GeolocatorCurrentLocationProvider();
    try {
      final result = await provider.getCurrentLocation();
      return switch (result) {
        CurrentLocationSuccess(:final coordinate) => coordinate,
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }

  Future<void> _nearMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    final me = await _locate();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _me = me ?? _me;
    });
    if (me == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "We couldn't find your location. You can allow it in Settings.",
          ),
        ),
      );
      return;
    }
    _mapController.fitCamera(nearbyFit(_point(me)));
  }

  static LatLng _point(GeoCoordinate c) => LatLng(c.latitude, c.longitude);

  List<TripMapVenueItem> get _items => [
    for (final e in widget.entries)
      if (_coordinates[e.restaurant.id] case (final lat, final lng))
        if (_categoryFilter.isEmpty ||
            e.restaurant.selectionCategorySlugs.any(_categoryFilter.contains))
          TripMapVenueItem(RestaurantVenue(e.restaurant), LatLng(lat, lng)),
  ];

  TripMapVenueItem? get _selected {
    for (final item in _items) {
      if (item.key == _selectedKey) return item;
    }
    return null;
  }

  void _tapCluster(TripMapCluster cluster) {
    if (cluster.items.length == 1) {
      setState(() => _selectedKey = cluster.items.single.key);
      return;
    }
    final camera = _mapController.camera;
    if (isTripMapSameSpot(cluster) || camera.zoom >= _maxZoom - 0.5) {
      _pickFromSpot(cluster);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: cluster.items.map((i) => i.point).toSet().toList(),
        padding: const EdgeInsets.all(72),
        maxZoom: 17,
      ),
    );
  }

  Future<void> _pickFromSpot(TripMapCluster cluster) async {
    final key = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.warmWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TripMapSpotSheet(items: cluster.items),
    );
    if (key != null && mounted) setState(() => _selectedKey = key);
  }

  Future<void> _chooseCategories() async {
    final chosen = await showModalBottomSheet<Set<String>>(
      context: context,
      backgroundColor: AppColors.warmWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CategorySheet(
        categories: widget.categories,
        selected: _categoryFilter,
      ),
    );
    if (chosen != null && mounted) {
      setState(() {
        _categoryFilter = chosen;
        _selectedKey = null;
      });
    }
  }

  void _open(TripMapVenueItem item) {
    final venue = item.venue;
    if (venue is! RestaurantVenue) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RestaurantDetailScreen(
          restaurant: venue.restaurant,
          openSource: AnalyticsOpenSource.guides,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: Column(
      children: [
        SafeArea(bottom: false, child: _header()),
        Expanded(child: _body()),
      ],
    ),
  );

  Widget _header() {
    final filtering = _categoryFilter.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.base,
        CsSpacing.sm,
        CsSpacing.base,
        CsSpacing.md,
      ),
      child: Row(
        children: [
          const EditorialBackButton(),
          const SizedBox(width: CsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'The Selection',
                  style: CsTypography.placeTitle.copyWith(
                    color: AppColors.textOnDark,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  (_me == null ? 'On the map' : 'Around you').toUpperCase(),
                  style: CsTypography.eyebrow.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
              ],
            ),
          ),
          if (widget.categories.isNotEmpty)
            TextButton.icon(
              onPressed: _chooseCategories,
              icon: Icon(
                Icons.tune_rounded,
                size: 18,
                color: filtering ? AppColors.ivory : AppColors.secondaryOnDark,
              ),
              label: Text(
                filtering ? 'Filters · ${_categoryFilter.length}' : 'Filters',
                style: CsTypography.metadata.copyWith(
                  color: filtering
                      ? AppColors.ivory
                      : AppColors.secondaryOnDark,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_tileKey == null) {
      return const _MapMessage("The map can't be shown right now.");
    }
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.textOnDark,
          strokeWidth: 1.5,
        ),
      );
    }
    if (_failed) {
      return const _MapMessage('Could not load the map. Please try again.');
    }
    final items = _items;
    final all = [
      for (final e in widget.entries)
        if (_coordinates[e.restaurant.id] case (final lat, final lng))
          LatLng(lat, lng),
    ];
    if (all.isEmpty) {
      return const _MapMessage('No Selection places on the map yet.');
    }
    final me = _me;
    final selected = _selected;
    final nearby = me == null
        ? null
        : items
              .where(
                (i) => distanceKm(_point(me), i.point) <= nearbyRadiusKm + 1e-9,
              )
              .length;
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCameraFit: me != null
                ? nearbyFit(_point(me))
                : CameraFit.coordinates(
                    coordinates: busiestCityPoints(
                      widget.entries,
                      _coordinates,
                    ),
                    padding: const EdgeInsets.fromLTRB(48, 48, 48, 160),
                    maxZoom: 15,
                  ),
            minZoom: 3,
            maxZoom: _maxZoom,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onTap: (_, _) => setState(() => _selectedKey = null),
          ),
          children: [
            TileLayer(
              urlTemplate: MapTilerConfig.urlTemplate(_tileKey),
              retinaMode: RetinaMode.isHighDensity(context),
              userAgentPackageName: 'app.mantelier',
            ),
            if (me != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _point(me),
                    width: 28,
                    height: 28,
                    child: const _MeDot(),
                  ),
                ],
              ),
            TripMapClusteredMarkers(
              items: items,
              selectedKey: _selectedKey,
              onTap: _tapCluster,
            ),
            TripMapAttribution(lifted: selected != null),
          ],
        ),
        if (selected == null)
          Positioned(
            right: CsSpacing.base,
            bottom: CsSpacing.xl + MediaQuery.paddingOf(context).bottom,
            child: _NearMeButton(busy: _locating, onTap: _nearMe),
          ),
        if (selected == null && nearby != null)
          Positioned(
            left: CsSpacing.base,
            bottom: CsSpacing.xl + MediaQuery.paddingOf(context).bottom,
            child: _NearbyLine(count: nearby),
          ),
        if (selected != null)
          Align(
            alignment: Alignment.bottomCenter,
            child: _PlaceCard(
              item: selected,
              categories: widget.categories,
              distance: me == null
                  ? null
                  : formatDistance(distanceKm(_point(me), selected.point)),
              onOpen: () => _open(selected),
            ),
          ),
      ],
    );
  }
}

/// The camera that shows [nearbyRadiusKm] around [center] on every side.
CameraFit nearbyFit(LatLng center) {
  const kmPerDegree = 111.32;
  final dLat = nearbyRadiusKm / kmPerDegree;
  final dLng =
      nearbyRadiusKm /
      (kmPerDegree * math.max(0.01, math.cos(center.latitude * math.pi / 180)));
  return CameraFit.bounds(
    bounds: LatLngBounds(
      LatLng(center.latitude - dLat, center.longitude - dLng),
      LatLng(center.latitude + dLat, center.longitude + dLng),
    ),
    padding: const EdgeInsets.all(16),
  );
}

/// Kilometres between two points on the map.
double distanceKm(LatLng a, LatLng b) => eventGeoDistanceKm(
  GeoCoordinate(latitude: a.latitude, longitude: a.longitude),
  GeoCoordinate(latitude: b.latitude, longitude: b.longitude),
);

/// "650 m" under a kilometre (to the nearest 50), "2.4 km" under ten, "14
/// km" beyond.
String formatDistance(double km) {
  if (km < 1) {
    final m = math.max(50, (km * 1000 / 50).round() * 50);
    return m >= 1000 ? '1 km' : '$m m';
  }
  if (km < 10) return '${km.toStringAsFixed(1)} km';
  return '${km.round()} km';
}

/// The points of the city with the most Selection places: where the map
/// opens when it does not know where the member is.
List<LatLng> busiestCityPoints(
  List<SelectionEntry> entries,
  Map<String, (double, double)> coordinates,
) {
  final byCity = <String, List<LatLng>>{};
  for (final e in entries) {
    if (coordinates[e.restaurant.id] case (final lat, final lng)) {
      final city = '${e.restaurant.countryCode}:${e.restaurant.cityName}';
      byCity.putIfAbsent(city, () => []).add(LatLng(lat, lng));
    }
  }
  if (byCity.isEmpty) return const [];
  return byCity.values.reduce((a, b) => b.length > a.length ? b : a);
}

class _MeDot extends StatelessWidget {
  const _MeDot();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'You are here',
    child: Center(
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.terracotta.withValues(alpha: 0.18),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.terracotta,
            border: Border.all(color: AppColors.ivory, width: 2.5),
          ),
        ),
      ),
    ),
  );
}

class _NearMeButton extends StatelessWidget {
  final bool busy;
  final VoidCallback onTap;
  const _NearMeButton({required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Near me',
    child: Material(
      color: AppColors.warmWhite,
      shape: const CircleBorder(),
      elevation: 3,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: busy ? null : onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: AppColors.forestGreen,
                  ),
                )
              : const Icon(
                  Icons.my_location_rounded,
                  color: AppColors.forestGreen,
                  size: 22,
                ),
        ),
      ),
    ),
  );
}

class _NearbyLine extends StatelessWidget {
  final int count;
  const _NearbyLine({required this.count});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.warmWhite.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(999),
      boxShadow: [
        BoxShadow(
          color: AppColors.charcoal.withValues(alpha: 0.15),
          blurRadius: 6,
        ),
      ],
    ),
    child: Text(
      count == 0 ? 'None within 2 km' : '$count within 2 km',
      style: CsTypography.metadata.copyWith(color: AppColors.forestGreen),
    ),
  );
}

class _PlaceCard extends StatelessWidget {
  final TripMapVenueItem item;
  final List<SelectionCategory> categories;
  final String? distance;
  final VoidCallback onOpen;

  const _PlaceCard({
    required this.item,
    required this.categories,
    required this.distance,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final r = (item.venue as RestaurantVenue).restaurant;
    final kinds = [
      for (final slug in r.selectionCategorySlugs)
        for (final c in categories)
          if (c.slug == slug) c.name,
    ];
    final meta = [
      if (kinds.isNotEmpty) kinds.join(' · ') else ?r.cuisineLabel,
      ?distance,
    ].join(' · ');
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.base,
        CsSpacing.pageHorizontal,
        CsSpacing.base + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.warmWhite,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: AppColors.charcoal.withValues(alpha: 0.2),
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              VenueThumbnail(
                imageUrl: r.cardImageUrl,
                framing: r.cardFraming,
                drawing: HeaderDrawing.restaurant(r.id),
                size: 60,
                borderRadius: BorderRadius.circular(10),
              ),
              const SizedBox(width: CsSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.placeTitle.copyWith(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        // A star is still a star: the only gold here.
                        if (r.hasMichelinStar) ...[
                          StarRow(count: r.michelinStars!, size: 12),
                          const SizedBox(width: CsSpacing.sm),
                        ],
                        Flexible(
                          child: Text(
                            meta.isEmpty ? r.cityName : meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: CsSpacing.base),
          SizedBox(
            width: double.infinity,
            child: CsPrimaryButton(
              label: 'View restaurant',
              onTap: onOpen,
              surface: CsSurface.light,
              height: 46,
            ),
          ),
        ],
      ),
    );
  }
}

/// The kinds of place to show, chosen together: one Filters sheet rather
/// than a row of chips over the map.
class _CategorySheet extends StatefulWidget {
  final List<SelectionCategory> categories;
  final Set<String> selected;
  const _CategorySheet({required this.categories, required this.selected});

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final Set<String> _chosen = {...widget.selected};

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.lg,
        CsSpacing.pageHorizontal,
        CsSpacing.base,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kinds of place',
            style: CsTypography.editorialTitle(
              size: 20,
            ).copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: CsSpacing.sm),
          for (final c in widget.categories)
            CheckboxListTile(
              value: _chosen.contains(c.slug),
              onChanged: (v) => setState(() {
                if (v ?? false) {
                  _chosen.add(c.slug);
                } else {
                  _chosen.remove(c.slug);
                }
              }),
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.forestGreen,
              title: Text(
                c.name,
                style: CsTypography.bodyMedium.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          const SizedBox(height: CsSpacing.md),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context, <String>{}),
                child: Text(
                  'Show all',
                  style: CsTypography.bodyMedium.copyWith(
                    color: AppColors.taupe,
                  ),
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 160,
                child: CsPrimaryButton(
                  label: 'Show',
                  surface: CsSurface.light,
                  height: 46,
                  onTap: () => Navigator.pop(context, _chosen),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _MapMessage extends StatelessWidget {
  final String message;
  const _MapMessage(this.message);

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(CsSpacing.pageHorizontal),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
      ),
    ),
  );
}
