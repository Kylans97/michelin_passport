/// A restaurant's price category, as restaurant_price_bands derives it
/// (20261102340000): the lowest confirmed dinner menu the restaurant
/// itself publishes as per person and without drinks, checked in the last
/// twelve months (a lunch menu only when there is no dinner menu), and
/// the band its currency's scale puts it in. Never converted: the figure
/// is shown in the restaurant's own currency. [band] is null when that
/// currency has no scale yet; the figure still shows.
class RestaurantPriceBand {
  final int? band;
  final double fromAmount;
  final String currency;
  final bool isLunch;
  final DateTime checkedOn;

  const RestaurantPriceBand({
    required this.band,
    required this.fromAmount,
    required this.currency,
    required this.isLunch,
    required this.checkedOn,
  });

  factory RestaurantPriceBand.fromJson(Map<String, dynamic> json) =>
      RestaurantPriceBand(
        band: (json['band'] as num?)?.toInt(),
        fromAmount: (json['from_amount'] as num).toDouble(),
        currency: json['currency'] as String,
        isLunch: json['basis_kind'] == 'lunch_menu',
        checkedOn: DateTime.parse(json['checked_on'] as String),
      );

  /// "€105", "€99.50", "CHF 120": the amount as published, cents only
  /// when there are any.
  String get fromLabel => formatPrice(fromAmount, currency);

  /// "€€" for band 2 in euro; null without a band.
  String? get bandLabel =>
      band == null ? null : List.filled(band!, currencySymbol(currency)).join();

  /// "Menus from €105" or, when only lunch is priced, "Lunch from €59".
  String get headline => '${isLunch ? 'Lunch' : 'Menus'} from $fromLabel';

  /// "As published by the restaurant, December 2026".
  String get sourceLine =>
      'As published by the restaurant, ${_months[checkedOn.month - 1]} ${checkedOn.year}';
}

/// One price a restaurant publishes (restaurant_prices, 20261102340000):
/// a lunch or dinner menu, a pairing, or something else, as the venue's
/// own menu states it. Shown in the price sheet on the restaurant's page.
class RestaurantMenuPrice {
  /// 'dinner_menu', 'lunch_menu', 'pairing' or 'other'.
  final String kind;
  final String? menuName;
  final double amount;
  final String currency;
  final int? courses;

  const RestaurantMenuPrice({
    required this.kind,
    required this.amount,
    required this.currency,
    this.menuName,
    this.courses,
  });

  factory RestaurantMenuPrice.fromJson(Map<String, dynamic> json) =>
      RestaurantMenuPrice(
        kind: json['kind'] as String,
        menuName: json['menu_name'] as String?,
        amount: (json['amount'] as num).toDouble(),
        currency: json['currency'] as String,
        courses: (json['courses'] as num?)?.toInt(),
      );

  /// The venue's own name for it, else "Dinner, 5 courses" and the like.
  String get label {
    final name = menuName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final what = switch (kind) {
      'dinner_menu' => 'Dinner',
      'lunch_menu' => 'Lunch',
      'pairing' => 'Pairing',
      _ => 'Menu',
    };
    return courses == null ? what : '$what, $courses courses';
  }

  String get priceLabel => formatPrice(amount, currency);

  /// Dinner first, then lunch, pairings and the rest; cheapest first.
  static int compare(RestaurantMenuPrice a, RestaurantMenuPrice b) {
    int rank(String k) {
      final i = const ['dinner_menu', 'lunch_menu', 'pairing'].indexOf(k);
      return i < 0 ? 3 : i;
    }

    final byKind = rank(a.kind).compareTo(rank(b.kind));
    return byKind != 0 ? byKind : a.amount.compareTo(b.amount);
  }
}

/// The band's options in the Price filter: 1 to 4, shown in euro, the one
/// scale there is (see price_band_scales).
const priceBandOptions = [1, 2, 3, 4];

String priceBandLabel(int band) => List.filled(band, '€').join();

/// The range a band covers in euro, for the filter sheet.
String priceBandRange(int band) => switch (band) {
  1 => 'Under €75',
  2 => '€75 to €124',
  3 => '€125 to €199',
  _ => '€200 and above',
};

String currencySymbol(String currency) => switch (currency) {
  'EUR' => '€',
  'GBP' => '£',
  'USD' => r'$',
  'JPY' => '¥',
  _ => currency,
};

String formatPrice(double amount, String currency) {
  final whole = amount == amount.roundToDouble();
  final number = whole ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);
  final symbol = currencySymbol(currency);
  return symbol.length == 1 ? '$symbol$number' : '$symbol $number';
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
