// Explore made personal (testers, 2026-11-29: "Op dit moment voelt Explore
// vrij algemeen. Iedereen krijgt dezelfde soort presentatie te zien").
// Product owner, same day: reorder the existing rails rather than add a
// section, rank on the server, one quiet reason per card, upcoming trips
// first and then habits.
//
// The ranking itself is get_explore_for_you_restaurants/_hotels
// (20261101950000), which reads only the member's own data. This file
// turns its structured reasons into copy and merges its picks into the
// rails the feed already has. Events are untouched: What's On keeps its
// own ranking (CLAUDE.md, Step 8A).

/// One venue the server ranked for this member, best first.
class PersonalPick {
  final String venueId;

  /// `trip_tip` (a friend's tip for your trip, 20261102270000),
  /// `trip_city`, `trip_country`, `loved`, `cuisine`, `interest`, `home`,
  /// `country`, or null when nothing personal matched (reorder mode only).
  final String? reason;

  /// The friend's name, a city name, a country code, a restaurant name or
  /// a cuisine family name, depending on [reason].
  final String? reasonRef;

  /// The trip's first day, for the three trip reasons.
  final DateTime? reasonDate;

  const PersonalPick({
    required this.venueId,
    this.reason,
    this.reasonRef,
    this.reasonDate,
  });

  factory PersonalPick.fromRow(Map<String, dynamic> row, String idColumn) =>
      PersonalPick(
        venueId: row[idColumn] as String,
        reason: row['reason'] as String?,
        reasonRef: row['reason_ref'] as String?,
        reasonDate: row['reason_date'] == null
            ? null
            : DateTime.parse(row['reason_date'] as String),
      );
}

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The one quiet line under a card saying why it is there, or null.
/// [countryName] is the venue's own country: every country reason is
/// about the venue's country, so the code in [PersonalPick.reasonRef]
/// never needs a lookup.
String? personalReasonLabel(PersonalPick pick, {required String countryName}) {
  final ref = pick.reasonRef;
  final month = pick.reasonDate == null
      ? ''
      : ' in ${_monthNames[pick.reasonDate!.month - 1]}';
  return switch (pick.reason) {
    'trip_tip' when ref != null => 'Suggested by $ref for your trip',
    'trip_city' when ref != null => 'For your trip to $ref$month',
    'trip_country' when countryName.isNotEmpty =>
      'For your trip to $countryName$month',
    'loved' when ref != null => 'You loved $ref',
    'cuisine' when ref != null => '$ref, as you often choose',
    'interest' when ref != null => '$ref, from your interests',
    'favourite_cuisine' when ref != null => '$ref, one of your cuisines',
    'home' => 'Close to home',
    'country' when countryName.isNotEmpty =>
      'In $countryName, where you often travel',
    _ => null,
  };
}

/// Whether [reason] still holds on a rail that exists for another reason.
/// New at Mantelier is there because a place is new, not because the
/// member loved a place like it (product owner, 2026-12-02: "die plekken
/// staan er toch juist omdat ze nieuw zijn en niet omdat ik Tacite top
/// vond?"). A trip still matters on any card, so only those reasons stay.
bool isTripReason(String? reason) =>
    reason == 'trip_tip' || reason == 'trip_city' || reason == 'trip_country';

/// The feed's own [editorial] rail with this member's [personal] picks
/// put first, each venue once, at most [limit]. With no personal picks
/// the rail is exactly what it was.
List<T> personalFirst<T>({
  required List<T> personal,
  required List<T> editorial,
  required String Function(T) idOf,
  int limit = 10,
}) {
  if (personal.isEmpty) return editorial;
  final seen = <String>{};
  return [
    for (final item in [...personal, ...editorial])
      if (seen.add(idOf(item))) item,
  ].take(limit).toList();
}

/// [items] in the order of [picks] (the server's order for exactly these
/// ids); anything the server didn't return keeps its place after them.
List<T> orderByPicks<T>(
  List<T> items,
  List<PersonalPick> picks,
  String Function(T) idOf,
) {
  if (picks.isEmpty) return items;
  final rank = {for (var i = 0; i < picks.length; i++) picks[i].venueId: i};
  final indexed = [for (var i = 0; i < items.length; i++) (i, items[i])];
  indexed.sort((a, b) {
    final ra = rank[idOf(a.$2)] ?? picks.length + a.$1;
    final rb = rank[idOf(b.$2)] ?? picks.length + b.$1;
    return ra.compareTo(rb);
  });
  return [for (final (_, item) in indexed) item];
}
