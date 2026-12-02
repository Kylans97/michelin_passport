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
