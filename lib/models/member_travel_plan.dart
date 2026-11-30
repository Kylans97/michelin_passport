// A trip a member shows on their profile (20261102270000,
// get_member_travel_plans). Only the dates and the destinations: never the
// trip's title, notes, plans or who else is going.

class MemberTravelPlan {
  final String tripId;
  final DateTime startDate;
  final DateTime endDate;

  /// In itinerary order. Leg dates are null on a one-leg trip.
  final List<TravelPlanPlace> places;

  /// How many places the viewer has already suggested for this trip.
  final int tipsFromMe;

  const MemberTravelPlan({
    required this.tripId,
    required this.startDate,
    required this.endDate,
    required this.places,
    this.tipsFromMe = 0,
  });

  factory MemberTravelPlan.fromRow(Map<String, dynamic> row) {
    final raw = row['destinations'];
    return MemberTravelPlan(
      tripId: row['trip_id'] as String,
      startDate: DateTime.parse(row['start_date'] as String),
      endDate: DateTime.parse(row['end_date'] as String),
      places: [
        if (raw is List)
          for (final d in raw.whereType<Map<String, dynamic>>())
            TravelPlanPlace.fromJson(d),
      ],
      tipsFromMe: (row['tips_from_me'] as num?)?.toInt() ?? 0,
    );
  }

  /// Still to come or under way on [today] (the viewer's own calendar).
  /// The server keeps one extra day for timezones behind UTC.
  bool isCurrentOn(DateTime today) =>
      !_dateOnly(endDate).isBefore(_dateOnly(today));

  bool isUnderWayOn(DateTime today) =>
      isCurrentOn(today) && !_dateOnly(startDate).isAfter(_dateOnly(today));

  /// The destinations as catalogue codes, for a search scoped to them.
  List<String> get countryCodes =>
      {for (final p in places) p.countryCode}.toList();
  List<String> get cityIds => {
    for (final p in places)
      if (p.cityId != null) p.cityId!,
  }.toList();

  MemberTravelPlan withTipsFromMe(int count) => MemberTravelPlan(
    tripId: tripId,
    startDate: startDate,
    endDate: endDate,
    places: places,
    tipsFromMe: count,
  );
}

/// One destination of a shown trip.
class TravelPlanPlace {
  final String countryCode;
  final String countryName;
  final String? cityId;
  final String? cityName;

  const TravelPlanPlace({
    required this.countryCode,
    required this.countryName,
    this.cityId,
    this.cityName,
  });

  factory TravelPlanPlace.fromJson(Map<String, dynamic> json) {
    final code = ((json['country_code'] as String?) ?? '').trim();
    final name = (json['country_name'] as String?)?.trim();
    final city = (json['city_name'] as String?)?.trim();
    return TravelPlanPlace(
      countryCode: code,
      countryName: (name == null || name.isEmpty) ? code : name,
      cityId: json['city_id'] as String?,
      cityName: (city == null || city.isEmpty) ? null : city,
    );
  }
}

/// "Lisbon and Porto, Portugal", "Paris, France and Milan, Italy",
/// "Portugal": where a trip goes, in one line. A place named twice
/// (Paris, Reims, Paris) is named once.
String travelPlanPlacesLabel(List<TravelPlanPlace> places) {
  if (places.isEmpty) return '';
  final countries = <String>{for (final p in places) p.countryName};
  final names = <String>[];
  void add(String n) {
    if (!names.contains(n)) names.add(n);
  }

  if (countries.length == 1) {
    final cities = [
      for (final p in places)
        if (p.cityName != null) p.cityName!,
    ];
    // A whole-country leg beside city legs: the country alone says it.
    if (cities.isEmpty || cities.length < places.length) {
      return countries.first;
    }
    for (final c in cities) {
      add(c);
    }
    return '${joinWithAnd(names)}, ${countries.first}';
  }
  for (final p in places) {
    add(p.cityName == null ? p.countryName : '${p.cityName}, ${p.countryName}');
  }
  return joinWithAnd(names);
}

/// "A", "A and B", "A, B and C".
String joinWithAnd(List<String> parts) {
  if (parts.length <= 1) return parts.join();
  return '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
}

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

/// "12–16 Mar", "28 Nov – 2 Dec", "28 Dec 2026 – 3 Jan 2027"; the year
/// only when the trip isn't in [today]'s year. Under way: "Now, until 16
/// Mar". Calendar dates as stored, never shifted into a timezone.
String travelPlanDatesLabel(MemberTravelPlan plan, DateTime today) {
  final s = plan.startDate;
  final e = plan.endDate;
  String day(DateTime d, {bool year = false}) =>
      '${d.day} ${_months[d.month - 1]}${year ? ' ${d.year}' : ''}';
  if (plan.isUnderWayOn(today)) {
    return 'Now, until ${day(e, year: e.year != today.year)}';
  }
  if (s.year != e.year) {
    return '${day(s, year: true)} – ${day(e, year: true)}';
  }
  final withYear = s.year != today.year;
  final yearSuffix = withYear ? ' ${s.year}' : '';
  if (s.month == e.month) {
    return s.day == e.day
        ? '${day(s)}$yearSuffix'
        : '${s.day}–${e.day} ${_months[s.month - 1]}$yearSuffix';
  }
  return '${day(s)} – ${day(e)}$yearSuffix';
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
