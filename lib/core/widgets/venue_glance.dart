import 'package:flutter/material.dart';
import '../../models/opening_hours.dart';
import '../../models/restaurant_price.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';
import 'venue_opening_hours_section.dart';

/// Today's hours and the price, near the top of a restaurant's page, where
/// someone deciding whether to go looks first (product owner, 2026-12-02:
/// "nu komen de opening hours en prijs helemaal onderaan te staan, maar is
/// dat logisch? Dat wil je juist wat sneller zien"). One quiet line each;
/// a tap opens the whole week, or every menu the restaurant publishes and
/// what the euro signs mean ("we zouden ook die 2 euro tekens klikbaar
/// kunnen maken"). Never gold. Nothing at all without hours or a price.
class VenueGlance extends StatelessWidget {
  final OpeningHours hours;

  /// Shown instead of [hours] when the restaurant gives only arrival times.
  final ArrivalTimes arrivals;
  final List<RestaurantClosure> closures;
  final RestaurantPriceBand? price;

  /// Every published price, loaded when the price sheet opens.
  final Future<List<RestaurantMenuPrice>> Function()? loadMenus;

  /// Today, for the hours line; the clock of the device. Tests pass one.
  final DateTime? today;

  const VenueGlance({
    super.key,
    required this.hours,
    this.arrivals = ArrivalTimes.empty,
    this.closures = const [],
    this.price,
    this.loadMenus,
    this.today,
  });

  static bool hasContent(
    OpeningHours hours,
    List<RestaurantClosure> closures,
    RestaurantPriceBand? price, [
    ArrivalTimes arrivals = ArrivalTimes.empty,
  ]) =>
      VenueOpeningHoursSection.hasContent(hours, closures, arrivals) ||
      price != null;

  /// "Today 12:00–14:00 · 18:00–20:30", "Closed today", or, when the
  /// restaurant gave only closures, the first of them.
  String? hoursLine(DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    final closedToday = closures.any(
      (c) => !day.isBefore(c.startsOn) && !day.isAfter(c.endsOn),
    );
    if (closedToday) return 'Closed today';
    if (hours.isEmpty && !arrivals.isEmpty) {
      final today = arrivals.dayLabel(now.weekday);
      return today == null ? 'Closed today' : 'Today, ${_lower(today)}';
    }
    if (hours.isEmpty) {
      return closures.isEmpty ? null : 'Closed ${closures.first.label}';
    }
    final ranges = hours.on(now.weekday);
    return ranges.isEmpty
        ? 'Closed today'
        : 'Today ${ranges.map((r) => r.label).join(' · ')}';
  }

  // "Arrival 18:30–20:00 · From 12:00" reads on after "Today, ".
  static String _lower(String s) =>
      s.replaceAll('Arrival', 'arrival').replaceAll('From', 'from');

  /// "€€ · Menus from €85", or the figure alone without a band.
  static String priceLine(RestaurantPriceBand price) => price.bandLabel == null
      ? price.headline
      : '${price.bandLabel} · ${price.headline}';

  @override
  Widget build(BuildContext context) {
    final hoursText = hoursLine(today ?? DateTime.now());
    final p = price;
    if (hoursText == null && p == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hoursText != null)
          _GlanceRow(
            icon: Icons.schedule_rounded,
            text: hoursText,
            semanticsLabel: '$hoursText. Opening hours',
            onTap: () => _openHours(context),
          ),
        if (p != null)
          _GlanceRow(
            icon: Icons.payments_outlined,
            text: priceLine(p),
            semanticsLabel: p.band == null
                ? '${p.headline}. Prices'
                : '${p.headline}. Price category ${p.band} of 4. Prices',
            onTap: () => _openPrice(context, p),
          ),
      ],
    );
  }

  void _openHours(BuildContext context) => _sheet(
    context,
    VenueOpeningHoursSection(
      hours: hours,
      closures: closures,
      arrivals: arrivals,
    ),
  );

  void _openPrice(BuildContext context, RestaurantPriceBand p) =>
      _sheet(context, _PriceSheetBody(price: p, menus: loadMenus?.call()));

  void _sheet(BuildContext context, Widget body) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.ivory,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            0,
            CsSpacing.pageHorizontal,
            CsSpacing.lg,
          ),
          child: body,
        ),
      ),
    ),
  );
}

class _GlanceRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final String semanticsLabel;
  final VoidCallback onTap;

  const _GlanceRow({
    required this.icon,
    required this.text,
    required this.semanticsLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semanticsLabel,
    child: ExcludeSemantics(
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.forestGreen.withValues(alpha: 0.08),
        highlightColor: AppColors.forestGreen.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.forestGreen),
              const SizedBox(width: CsSpacing.sm),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CsTypography.body.copyWith(
                    color: AppColors.forestGreen,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.taupe,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The price sheet: the figure, every menu the restaurant publishes, and
/// what the euro signs mean, with this restaurant's band marked.
class _PriceSheetBody extends StatelessWidget {
  final RestaurantPriceBand price;
  final Future<List<RestaurantMenuPrice>>? menus;

  const _PriceSheetBody({required this.price, this.menus});

  @override
  Widget build(BuildContext context) {
    final eyebrow = CsTypography.eyebrow.copyWith(color: AppColors.taupe);
    final body = CsTypography.body.copyWith(color: AppColors.forestGreen);
    final quiet = CsTypography.metadata.copyWith(color: AppColors.taupe);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('PRICE', style: eyebrow),
        const SizedBox(height: CsSpacing.xs),
        Text(VenueGlance.priceLine(price), style: CsTypography.placeTitle),
        const SizedBox(height: 2),
        Text(price.sourceLine, style: quiet),
        if (menus != null)
          FutureBuilder<List<RestaurantMenuPrice>>(
            future: menus,
            builder: (context, snap) {
              final list = snap.data ?? const <RestaurantMenuPrice>[];
              if (list.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: CsSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('MENUS', style: eyebrow),
                    const SizedBox(height: CsSpacing.sm),
                    for (final m in list)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: Text(m.label, style: body)),
                            const SizedBox(width: CsSpacing.md),
                            Text(m.priceLabel, style: body),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        // The scale is in euro, the one there is (price_band_scales).
        if (price.band != null && price.currency == 'EUR') ...[
          const SizedBox(height: CsSpacing.lg),
          Text('WHAT THE SIGNS MEAN', style: eyebrow),
          const SizedBox(height: CsSpacing.sm),
          for (final b in priceBandOptions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      priceBandLabel(b),
                      style: b == price.band
                          ? body.copyWith(fontWeight: FontWeight.w600)
                          : body.copyWith(color: AppColors.taupe),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      priceBandRange(b),
                      style: b == price.band
                          ? body.copyWith(fontWeight: FontWeight.w600)
                          : body.copyWith(color: AppColors.taupe),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: CsSpacing.sm),
          Text(
            'Per person, from the lowest dinner menu without drinks that the '
            'restaurant publishes; its lunch when it has no dinner menu.',
            style: quiet,
          ),
        ],
      ],
    );
  }
}
