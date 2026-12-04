import '../../models/restaurant.dart';

/// The sixteen moods (public.concierge_moods, 20261102390000 and
/// 20261102420000), in the order the concierge shows them. Kept here as well so the screen draws at once; the
/// slugs must stay identical to the table's.
enum ConciergeMood {
  celebrate('celebrate', 'Celebrate'),
  dateNight('date_night', 'Date night'),
  cosyNight('cosy_night', 'Cosy night'),
  withFriends('with_friends', 'With friends'),
  businessLunch('business_lunch', 'Business lunch'),
  longLunch('long_lunch', 'A long lunch'),
  wineFirst('wine_first', 'Wine first'),
  // The slug stays front_row: it is the key in restaurant_moods. A chef's
  // table, or a counter seat at a tasting menu or a starred table.
  chefsTable('front_row', "Chef's table"),
  historicSetting('historic_setting', 'Historic setting'),
  somethingNew('something_new', 'Something new'),
  easyWeeknight('easy_weeknight', 'Easy weeknight'),
  lateTable('late_table', 'Late table'),
  worthTheJourney('worth_the_journey', 'Worth the journey'),
  cocktailsDance('cocktails_dance', 'Cocktails & dance');

  const ConciergeMood(this.slug, this.label);

  final String slug;
  final String label;

  static ConciergeMood? fromSlug(String? slug) {
    for (final m in values) {
      if (m.slug == slug) return m;
    }
    return null;
  }
}

/// The first question, what the occasion is: six answers, so they fit on
/// one screen without scrolling (product owner, 2026-12-04: "teveel
/// categorieen, wellicht opdelen in 2 stukken").
const conciergeOccasions = [
  ConciergeMood.celebrate,
  ConciergeMood.dateNight,
  ConciergeMood.withFriends,
  ConciergeMood.businessLunch,
  ConciergeMood.longLunch,
  ConciergeMood.easyWeeknight,
];

/// The rest, behind "Something in particular": a feeling or a kind of
/// place rather than an occasion. Still one answer, like the occasions.
const conciergeParticulars = [
  ConciergeMood.cosyNight,
  ConciergeMood.wineFirst,
  ConciergeMood.chefsTable,
  ConciergeMood.somethingNew,
  ConciergeMood.historicSetting,
  ConciergeMood.lateTable,
  ConciergeMood.worthTheJourney,
  ConciergeMood.cocktailsDance,
];

enum ConciergePlaceKind {
  near('near'),
  city('city'),
  trip('trip'),
  country('country'),
  anywhere('anywhere');

  const ConciergePlaceKind(this.wireName);
  final String wireName;
}

/// Where the evening is. Exactly one of a city, a point or a country, or
/// none for anywhere.
class ConciergePlace {
  const ConciergePlace._({
    required this.kind,
    required this.label,
    this.cityId,
    this.countryCode,
    this.latitude,
    this.longitude,
  });

  const ConciergePlace.anywhere()
    : this._(kind: ConciergePlaceKind.anywhere, label: 'Anywhere');

  const ConciergePlace.near({
    required double latitude,
    required double longitude,
  }) : this._(
         kind: ConciergePlaceKind.near,
         label: 'Near me',
         latitude: latitude,
         longitude: longitude,
       );

  const ConciergePlace.city({
    required String cityId,
    required String label,
    bool fromTrip = false,
  }) : this._(
         kind: fromTrip ? ConciergePlaceKind.trip : ConciergePlaceKind.city,
         label: label,
         cityId: cityId,
       );

  const ConciergePlace.country({
    required String countryCode,
    required String label,
  }) : this._(
         kind: ConciergePlaceKind.country,
         label: label,
         countryCode: countryCode,
       );

  final ConciergePlaceKind kind;
  final String label;
  final String? cityId;
  final String? countryCode;
  final double? latitude;
  final double? longitude;

  /// "Near me" looks within 40 km, as For you does for nearby places.
  double? get radiusKm => latitude == null ? null : 40;
}

enum ConciergeSlot {
  lunch('lunch', 'Lunch'),
  dinner('dinner', 'Dinner');

  const ConciergeSlot(this.wireName, this.label);
  final String wireName;
  final String label;
}

/// What the member answered. A null mood is "Surprise me"; an empty set
/// of cuisine families is "Anything". [vegetarian] and [vegan] null mean
/// "use my own preference". A null [date] is "any day": no hours or
/// closures are checked against a day.
class ConciergeAnswers {
  const ConciergeAnswers({
    this.mood,
    this.cuisineFamilies = const {},
    this.place = const ConciergePlace.anywhere(),
    this.vegetarian,
    this.vegan,
    this.date,
    this.slot = ConciergeSlot.dinner,
    this.partySize = 2,
  });

  final ConciergeMood? mood;
  final Set<String> cuisineFamilies;
  final ConciergePlace place;
  final bool? vegetarian;
  final bool? vegan;
  final DateTime? date;
  final ConciergeSlot slot;
  final int partySize;

  ConciergeAnswers copyWith({
    ConciergeMood? Function()? mood,
    Set<String>? cuisineFamilies,
    ConciergePlace? place,
    bool? Function()? vegetarian,
    bool? Function()? vegan,
    DateTime? Function()? date,
    ConciergeSlot? slot,
    int? partySize,
  }) => ConciergeAnswers(
    mood: mood == null ? this.mood : mood(),
    cuisineFamilies: cuisineFamilies ?? this.cuisineFamilies,
    place: place ?? this.place,
    vegetarian: vegetarian == null ? this.vegetarian : vegetarian(),
    vegan: vegan == null ? this.vegan : vegan(),
    date: date == null ? this.date : date(),
    slot: slot ?? this.slot,
    partySize: partySize ?? this.partySize,
  );
}

/// What a suggestion's day looks like, as the venue states it.
enum ConciergeOpenState { open, unknown }

class ConciergeSuggestion {
  const ConciergeSuggestion({
    required this.restaurant,
    required this.rank,
    required this.reason,
    this.reasonKind,
    this.openState,
    this.timesKind,
    this.timesFrom,
    this.timesUntil,
    this.friendCount = 0,
    this.friendAvg,
    this.memberCount,
    this.memberAvg,
    this.priceHeadline,
  });

  final Restaurant restaurant;
  final int rank;

  /// One short line on why it fits, or null when there is none to give.
  final String? reason;

  /// What [reason] rests on (friends_loved, members_rate, mood, ...), so
  /// the line under it does not say the same thing again.
  final String? reasonKind;

  /// For the chosen day: open (its own hours or arrival times show a
  /// service) or unknown (it publishes neither). Null without a day.
  final ConciergeOpenState? openState;

  /// 'hours', 'arrival' or 'start', with "HH:MM" times as stored.
  final String? timesKind;
  final String? timesFrom;
  final String? timesUntil;

  /// Friends who rated it and their average; members' only from three
  /// non-friends (the database leaves them null otherwise).
  final int friendCount;
  final double? friendAvg;
  final int? memberCount;
  final double? memberAvg;

  /// "Menus from €85", from the restaurant's confirmed prices.
  final String? priceHeadline;
}

String _hm(String? t) =>
    t == null || t.length < 5 ? (t ?? '') : t.substring(0, 5);

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// The practical line under a suggestion: that day's service as the venue
/// states it, then its menu price. "Hours not published" rather than a
/// guess; nothing about the day when no day was chosen.
String? conciergeFactsLine(ConciergeSuggestion s, DateTime? date) {
  final parts = <String>[];
  if (date != null && s.openState != null) {
    final day = _weekdays[date.weekday - 1];
    final from = _hm(s.timesFrom);
    final until = _hm(s.timesUntil);
    parts.add(switch (s.timesKind) {
      'hours' when from.isNotEmpty && until.isNotEmpty =>
        'Open $day $from–$until',
      'arrival' when from.isNotEmpty && until.isNotEmpty && from != until =>
        '$day, arrival $from–$until',
      'arrival' when from.isNotEmpty && from == until =>
        '$day, arrival at $from',
      'arrival' || 'start' when from.isNotEmpty => '$day from $from',
      _ when s.openState == ConciergeOpenState.open => 'Open $day',
      _ => 'Hours for $day not published',
    });
  }
  if (s.priceHeadline != null) parts.add(s.priceHeadline!);
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Friends and members, shown apart: "2 friends · 8.7  Members 9.0 (14)".
String? conciergeSignalLine(ConciergeSuggestion s) {
  final parts = <String>[];
  if (s.friendCount > 0 && s.friendAvg != null) {
    // "A friend loved it" already says how many: then only their score.
    parts.add(
      s.reasonKind == 'friends_loved'
          ? 'Friends ${s.friendAvg!.toStringAsFixed(1)}'
          : '${s.friendCount} ${s.friendCount == 1 ? 'friend' : 'friends'} · '
                '${s.friendAvg!.toStringAsFixed(1)}',
    );
  }
  if (s.memberCount != null &&
      s.memberAvg != null &&
      s.reasonKind != 'members_rate') {
    parts.add('Members ${s.memberAvg!.toStringAsFixed(1)} (${s.memberCount})');
  }
  return parts.isEmpty ? null : parts.join('    ');
}

enum ConciergeAction {
  opened('opened'),
  saved('saved'),
  bookingOpened('booking_opened'),
  shared('shared');

  const ConciergeAction(this.wireName);
  final String wireName;
}

const _months = [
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

/// The reason line for a suggestion, from the function's reason kind
/// (20261102390000). Plain and short; null when the kind is unknown or a
/// name it needs is missing, rather than a line that guesses.
String? conciergeReasonLine({
  required String? kind,
  String? ref,
  double? value,
  String? friendName,
  String? lovedName,
  DateTime? when,
}) {
  switch (kind) {
    case 'friend_recommended':
      return friendName == null
          ? 'Recommended by a friend'
          : 'Recommended by $friendName';
    case 'friends_loved':
      final n = value?.round() ?? 1;
      if (friendName == null) {
        return n > 1 ? '$n friends loved it' : 'A friend loved it';
      }
      if (n <= 1) {
        return when == null
            ? '$friendName loved it'
            : '$friendName loved it in ${_months[when.month - 1]}';
      }
      final others = n - 1;
      return '$friendName and $others ${others == 1 ? 'friend' : 'friends'} loved it';
    case 'members_rate':
      return value == null
          ? null
          : 'Members rate it ${value.toStringAsFixed(1)}';
    case 'like_loved':
      return lovedName == null ? null : 'Like $lovedName, which you loved';
    case 'mood':
      return switch (ConciergeMood.fromSlug(ref)) {
        ConciergeMood.celebrate => 'Made for a celebration',
        ConciergeMood.dateNight => 'Right for a date night',
        ConciergeMood.cosyNight => 'Right for a cosy night',
        ConciergeMood.wineFirst => 'Serious about wine',
        ConciergeMood.somethingNew => 'Opened in the last year',
        ConciergeMood.easyWeeknight => 'Easy on a weeknight',
        ConciergeMood.worthTheJourney => 'Worth the journey',
        ConciergeMood.cocktailsDance => 'Cocktails after dinner',
        ConciergeMood.withFriends => 'Made for a table of friends',
        ConciergeMood.businessLunch => 'Right for a business lunch',
        ConciergeMood.longLunch => 'Right for a long lunch',
        ConciergeMood.chefsTable => 'A seat close to the cooks',
        ConciergeMood.historicSetting => 'In a historic building',
        ConciergeMood.lateTable => 'Open late',
        null => null,
      };
    case 'stars':
      final n = value?.round();
      if (n == null || n < 1) return null;
      return n == 1
          ? 'One MICHELIN star'
          : '${n == 2 ? 'Two' : 'Three'} MICHELIN stars';
    case 'worlds_50_best':
      return "On The World's 50 Best";
    case 'selection':
      return 'In the Mantelier Selection';
    case 'opened':
      final date = ref == null ? null : DateTime.tryParse(ref);
      return date == null
          ? null
          : 'Opened in ${_months[date.month - 1]} ${date.year}';
  }
  return null;
}
