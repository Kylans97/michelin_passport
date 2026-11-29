import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/cs_surface_context.dart';
import '../../../core/widgets/cuisine_filter_control.dart';
import '../../../data/repositories/restaurant_repository.dart';
import '../../../models/cuisine_family.dart';
import '../../../models/restaurant.dart';

// Cuisine in the restaurant Guides and the Mantelier Selection: the same
// cuisine families Explore filters on (restaurants_full.
// cuisine_family_slugs, MICHELIN first, then World's 50 Best, then our
// own sourced choice), never a second list.
//
// The filter runs on the device, over the places a guide already loaded
// for its search, country, year or star filters, so the picker can list
// only the families present in that guide, each with its count. A place
// without a cuisine shows whenever no cuisine is chosen, and only then.

/// True when [restaurant] belongs to any of the [selected] families, or
/// when nothing is selected.
bool matchesGuideCuisines(Restaurant restaurant, Set<String> selected) =>
    selected.isEmpty || restaurant.cuisineFamilySlugs.any(selected.contains);

/// How many of [restaurants] each family covers. A restaurant counts once
/// per family, however many of its cuisines fall in it.
Map<String, int> guideCuisineCounts(Iterable<Restaurant> restaurants) {
  final counts = <String, int>{};
  for (final r in restaurants) {
    for (final slug in r.cuisineFamilySlugs.toSet()) {
      counts[slug] = (counts[slug] ?? 0) + 1;
    }
  }
  return counts;
}

/// The families to offer, in [catalogue] order: those with at least one
/// place in [counts], plus any already [selected] (so a choice never
/// disappears from the sheet when another filter leaves it with nothing).
List<CuisineFamily> guideCuisineOptions(
  List<CuisineFamily> catalogue,
  Map<String, int> counts,
  Set<String> selected,
) => [
  for (final f in catalogue)
    if ((counts[f.slug] ?? 0) > 0 || selected.contains(f.slug)) f,
];

/// Every cuisine family, read once per app run and shared by the guides.
/// A failed read is not kept, so the next guide opened tries again.
Future<List<CuisineFamily>>? _catalogue;

Future<List<CuisineFamily>> loadGuideCuisineCatalogue() {
  // Future.sync: a client that cannot even be built (no Supabase, as in a
  // widget test) reads as no families, so the control stays hidden and
  // the guide works exactly as before.
  return _catalogue ??=
      Future.sync(
        () => RestaurantRepository(
          Supabase.instance.client,
        ).getCuisineFamilyCatalogue(),
      ).catchError((Object _) {
        _catalogue = null;
        return const <CuisineFamily>[];
      });
}

/// The guide's "All cuisines ▾" trigger on the ivory body, beside the
/// country control. Hidden while the families load and when the loaded
/// places have no cuisine at all; the trigger's own label is the active
/// filter summary ("Japanese", "Japanese +1").
class GuideCuisineFilter extends StatelessWidget {
  final Future<List<CuisineFamily>> catalogue;

  /// The places before the cuisine filter, which the counts come from.
  final Iterable<Restaurant> restaurants;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  const GuideCuisineFilter({
    super.key,
    required this.catalogue,
    required this.restaurants,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<CuisineFamily>>(
    future: catalogue,
    builder: (context, snap) {
      final counts = guideCuisineCounts(restaurants);
      final options = guideCuisineOptions(
        snap.data ?? const [],
        counts,
        selected,
      );
      if (options.isEmpty) return const SizedBox.shrink();
      return CuisineFilterControl(
        selected: selected,
        families: options,
        counts: counts,
        onChanged: onChanged,
        surface: CsSurface.light,
      );
    },
  );
}
