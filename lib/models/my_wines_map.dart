import '../data/repositories/visit_wine_repository.dart';

/// Where an estate sits, as far as the catalogue knows it: its wine region
/// and, where the region's official list has more than one unit, its
/// village (`vineyards.wine_region_id` / `commune_code`, 20261101740000).
class EstatePlace {
  final String vineyardId;
  final String regionId;
  final String? villageCode;
  final String? villageName;

  const EstatePlace({
    required this.vineyardId,
    required this.regionId,
    this.villageCode,
    this.villageName,
  });

  /// A `vineyards_full` row; null when the estate has no region yet.
  static EstatePlace? fromRow(Map<String, dynamic> row) {
    final region = row['wine_region_id'] as String?;
    if (region == null) return null;
    final code = row['commune_code'] as String?;
    return EstatePlace(
      vineyardId: row['id'] as String,
      regionId: region,
      villageCode: code,
      villageName: code == null ? null : row['commune_name'] as String?,
    );
  }
}

/// The wines of one village (or, with a null [code], of the region as a
/// whole: estates whose village isn't recorded, or a one-unit region).
class MyWinesVillage {
  final String? code;
  final String? name;
  final List<CellarWine> wines;

  /// The village's centre (`wine_region_communes`), for its dot on the
  /// globe; null for the region-wide group and while no centre is loaded.
  final double? latitude;
  final double? longitude;

  const MyWinesVillage({
    this.code,
    this.name,
    required this.wines,
    this.latitude,
    this.longitude,
  });

  bool get hasCentre => latitude != null && longitude != null;
}

/// `region id|commune code` → centre, the key [MyWinesMap.build] reads.
String villageKey(String regionId, String code) => '$regionId|$code';

/// A member's wines placed on the globe: per wine region, per village.
///
/// A wine is placed only through the estate it was linked to: never by
/// matching a producer's name, so a wine with only a free-text producer,
/// or linked to an estate without a region yet, counts as [unplaced] and
/// is said so in one quiet line rather than guessed onto the map.
class MyWinesMap {
  /// Region id → its villages, the named ones alphabetically, the
  /// region-wide group last.
  final Map<String, List<MyWinesVillage>> regions;
  final int unplaced;

  const MyWinesMap({required this.regions, required this.unplaced});

  static const empty = MyWinesMap(regions: {}, unplaced: 0);

  bool get isEmpty => regions.isEmpty && unplaced == 0;

  int countIn(String regionId) => [
    for (final v in regions[regionId] ?? const <MyWinesVillage>[])
      v.wines.length,
  ].fold(0, (a, b) => a + b);

  int get placed =>
      [for (final id in regions.keys) countIn(id)].fold(0, (a, b) => a + b);

  /// Groups [wines] (newest first, as [VisitWineRepository.loadCellar]
  /// returns them; the order is kept inside each village) by [places],
  /// keyed by vineyard id.
  /// [centres] by [villageKey]; a village without one gets no dot.
  factory MyWinesMap.build(
    List<CellarWine> wines,
    Map<String, EstatePlace> places, {
    Map<String, (double, double)> centres = const {},
  }) {
    var unplaced = 0;
    // region → village code ('' for region-wide) → wines
    final grouped = <String, Map<String, List<CellarWine>>>{};
    final names = <String, String?>{};
    for (final w in wines) {
      final place = places[w.wine.vineyardId];
      if (place == null) {
        unplaced++;
        continue;
      }
      final key = place.villageCode ?? '';
      names[key] = place.villageName;
      grouped
          .putIfAbsent(place.regionId, () => {})
          .putIfAbsent(key, () => [])
          .add(w);
    }
    return MyWinesMap(
      unplaced: unplaced,
      regions: {
        for (final MapEntry(key: region, value: villages) in grouped.entries)
          region: [
            for (final MapEntry(:key, :value) in villages.entries)
              MyWinesVillage(
                code: key.isEmpty ? null : key,
                name: key.isEmpty ? null : names[key],
                wines: value,
                latitude: centres[villageKey(region, key)]?.$1,
                longitude: centres[villageKey(region, key)]?.$2,
              ),
          ]..sort(_villageOrder),
      },
    );
  }
}

int _villageOrder(MyWinesVillage a, MyWinesVillage b) {
  if (a.code == null) return b.code == null ? 0 : 1;
  if (b.code == null) return -1;
  return (a.name ?? a.code!).compareTo(b.name ?? b.code!);
}

/// "3 wines not on the map yet", or null when every wine is placed.
String? unplacedLine(int unplaced) => switch (unplaced) {
  0 => null,
  1 => '1 wine not on the map yet',
  _ => '$unplaced wines not on the map yet',
};
