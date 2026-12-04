import '../../models/restaurant.dart';

/// The sixteen moods (public.concierge_moods, 20261102390000 and
/// 20261102420000), in the order the concierge shows them. Kept here as well so the screen draws at once; the
/// slugs must stay identical to the table's.
enum ConciergeMood {
  celebrate('celebrate', 'Celebrate', 'A birthday, an anniversary, good news'),
  dateNight('date_night', 'Date night', 'Intimate, a room you can talk in'),
  cosyNight('cosy_night', 'Cosy night', 'Warm, candlelit, unhurried'),
  withFriends('with_friends', 'With friends', 'A big table, dishes to share'),
  businessLunch(
    'business_lunch',
    'Business lunch',
    'A quiet room, a lunch that fits the day',
  ),
  longLunch('long_lunch', 'A long lunch', 'Saturday or Sunday, no hurry'),
  wineFirst('wine_first', 'Wine first', 'A serious list, a sommelier'),
  frontRow('front_row', 'Front row', "A seat at the counter or chef's table"),
  aView('a_view', 'A view', 'Water, city or countryside'),
  historicSetting(
    'historic_setting',
    'Historic setting',
    'A protected historic building',
  ),
  dinnerAndRoom(
    'dinner_and_room',
    'Dinner and a room',
    'Stay the night after dinner',
  ),
  somethingNew('something_new', 'Something new', 'Opened in the last year'),
  easyWeeknight(
    'easy_weeknight',
    'Easy weeknight',
    'Relaxed, no planning ahead',
  ),
  lateTable('late_table', 'Late table', 'Open until 23:00 or later'),
  worthTheJourney(
    'worth_the_journey',
    'Worth the journey',
    'A place to travel for',
  ),
  cocktailsDance(
    'cocktails_dance',
    'Cocktails & dance',
    'The evening carries on',
  );

  const ConciergeMood(this.slug, this.label, this.hint);

  final String slug;
  final String label;
  final String hint;

  static ConciergeMood? fromSlug(String? slug) {
    for (final m in values) {
      if (m.slug == slug) return m;
    }
    return null;
  }
}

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

/// What the member answered. A null mood is "Surprise me"; an empty set
/// of cuisine families is "Anything". [vegetarian] and [vegan] null mean
/// "use my own preference".
class ConciergeAnswers {
  const ConciergeAnswers({
    this.mood,
    this.cuisineFamilies = const {},
    this.place = const ConciergePlace.anywhere(),
    this.vegetarian,
    this.vegan,
  });

  final ConciergeMood? mood;
  final Set<String> cuisineFamilies;
  final ConciergePlace place;
  final bool? vegetarian;
  final bool? vegan;

  ConciergeAnswers copyWith({
    ConciergeMood? Function()? mood,
    Set<String>? cuisineFamilies,
    ConciergePlace? place,
    bool? Function()? vegetarian,
    bool? Function()? vegan,
  }) => ConciergeAnswers(
    mood: mood == null ? this.mood : mood(),
    cuisineFamilies: cuisineFamilies ?? this.cuisineFamilies,
    place: place ?? this.place,
    vegetarian: vegetarian == null ? this.vegetarian : vegetarian(),
    vegan: vegan == null ? this.vegan : vegan(),
  );
}

class ConciergeSuggestion {
  const ConciergeSuggestion({
    required this.restaurant,
    required this.rank,
    required this.reason,
  });

  final Restaurant restaurant;
  final int rank;

  /// One short line on why it fits, or null when there is none to give.
  final String? reason;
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
      if (n <= 1) return '$friendName loved it';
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
        ConciergeMood.frontRow => 'A seat close to the cooks',
        ConciergeMood.aView => 'A table with a view',
        ConciergeMood.historicSetting => 'In a historic building',
        ConciergeMood.dinnerAndRoom => 'Rooms to stay the night',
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
