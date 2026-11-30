import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_fonts.dart';
import '../../../data/repositories/hotel_repository.dart';
import '../../../data/repositories/restaurant_repository.dart';
import '../../../data/repositories/visit_wine_repository.dart';
import '../../../models/passport_venue.dart';
import '../../../models/visit_wine.dart';
import '../../friends/widgets/member_profile_hero.dart';
import '../../passport/widgets/venue_picker_parts.dart';

/// Picks a favourite restaurant ([hotels] false) or hotel from the
/// catalogue, with the same name-or-city search Explore uses
/// (20261102160000). Null when dismissed.
Future<PassportVenue?> showFavouriteVenuePicker(
  BuildContext context, {
  required bool hotels,
  Future<List<PassportVenue>> Function(String query)? search,
}) => showModalBottomSheet<PassportVenue>(
  context: context,
  isScrollControlled: true,
  // Keeps the sheet below the status bar when the keyboard pushes it up.
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _FavouritePickerFrame(
    title: hotels ? 'Your favourite hotel' : 'Your favourite restaurant',
    child: _VenueSearch(
      hotels: hotels,
      search:
          search ??
          (q) async {
            final client = Supabase.instance.client;
            return hotels
                ? [
                    for (final h in await HotelRepository(client).search(q))
                      HotelVenue(h),
                  ]
                : [
                    for (final r in await RestaurantRepository(
                      client,
                    ).search(q))
                      RestaurantVenue(r),
                  ];
          },
    ),
  ),
);

/// Picks a wine from the member's own Cellar and returns it as one line
/// for the favourite wine field: "Producer, Wine 2019". Null when
/// dismissed.
Future<String?> showFavouriteWineFromCellar(
  BuildContext context, {
  required String userId,
  Future<List<CellarWine>> Function()? loadCellar,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  // Keeps the sheet below the status bar when the keyboard pushes it up.
  useSafeArea: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _FavouritePickerFrame(
    title: 'From your Cellar',
    child: _CellarList(
      load:
          loadCellar ??
          () =>
              VisitWineRepository(Supabase.instance.client).loadCellar(userId),
    ),
  ),
);

/// One line for a wine: producer, then the wine's name and year.
String favouriteWineLine(VisitWine w) {
  final name = [?w.wineName, ?w.yearLabel].join(' ');
  final parts = [?w.producer, if (name.isNotEmpty) name];
  final line = parts.join(', ');
  return line.length <= 120 ? line : line.substring(0, 120).trimRight();
}

class _FavouritePickerFrame extends StatelessWidget {
  final String title;
  final Widget child;
  const _FavouritePickerFrame({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    // 85% of the screen, but never under the status bar once the
    // keyboard pushes the sheet up.
    final media = MediaQuery.of(context);
    final room =
        media.size.height - media.viewInsets.bottom - media.padding.top - 12;
    final height = (media.size.height * 0.85).clamp(0.0, room);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: height,
        decoration: const BoxDecoration(
          color: AppColors.deepGreen,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textOnDark.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              style: CsFonts.serif(
                color: AppColors.textOnDark,
                fontSize: 28,
                fontWeight: FontWeight.w600,
                height: 1.05,
              ),
            ),
            const SizedBox(height: 14),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _VenueSearch extends StatefulWidget {
  final bool hotels;
  final Future<List<PassportVenue>> Function(String query) search;
  const _VenueSearch({required this.hotels, required this.search});

  @override
  State<_VenueSearch> createState() => _VenueSearchState();
}

class _VenueSearchState extends State<_VenueSearch> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _searching = false;
  bool _failed = false;
  List<PassportVenue> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    setState(() {
      _query = q;
      _failed = false;
      if (q.length < 2) _results = const [];
    });
    if (q.length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => _searching = true);
      try {
        final results = await widget.search(q);
        if (!mounted || _query != q) return;
        setState(() {
          _results = results;
          _searching = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _searching = false;
          _failed = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _ctrl,
        onChanged: _onChanged,
        autofocus: true,
        style: CsFonts.sans(color: AppColors.textOnDark, fontSize: 15),
        cursorColor: AppColors.textOnDark,
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          hintText: 'Search by name or city',
          hintStyle: CsFonts.serif(
            color: AppColors.secondaryOnDark,
            fontStyle: FontStyle.italic,
            fontSize: 14.5,
          ),
          enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.hairlineOnGreen),
          ),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.textOnDark),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Expanded(child: _body()),
    ],
  );

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: CsFonts.sans(color: AppColors.secondaryOnDark, fontSize: 13.5),
    ),
  );

  Widget _body() {
    if (_query.length < 2) {
      return _note(
        widget.hotels
            ? 'Search for the hotel you love most.'
            : 'Search for the restaurant you love most.',
      );
    }
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              color: AppColors.textOnDark,
              strokeWidth: 1.5,
            ),
          ),
        ),
      );
    }
    if (_failed) return _note('Search is not available right now.');
    if (_results.isEmpty) return _note('Nothing found for "$_query".');
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: PickerRowList(
        children: [
          for (final v in _results)
            VenuePickerRow(venue: v, onTap: () => Navigator.pop(context, v)),
        ],
      ),
    );
  }
}

class _CellarList extends StatefulWidget {
  final Future<List<CellarWine>> Function() load;
  const _CellarList({required this.load});

  @override
  State<_CellarList> createState() => _CellarListState();
}

class _CellarListState extends State<_CellarList> {
  late final Future<List<CellarWine>> _future = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<CellarWine>>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                color: AppColors.textOnDark,
                strokeWidth: 1.5,
              ),
            ),
          ),
        );
      }
      // One row per wine as it would read on the profile, so the same
      // wine drunk twice shows once.
      final seen = <String>{};
      final wines = [
        for (final c in snap.data ?? const <CellarWine>[])
          if (favouriteWineLine(c.wine) case final line
              when line.isNotEmpty && seen.add(line))
            (line: line, wine: c.wine),
      ];
      if (wines.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            snap.hasError
                ? 'Your Cellar is not available right now.'
                : 'Your Cellar has no wines yet. You can type your favourite instead.',
            textAlign: TextAlign.center,
            style: CsFonts.sans(
              color: AppColors.secondaryOnDark,
              fontSize: 13.5,
            ),
          ),
        );
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 28),
        child: PickerRowList(
          children: [
            for (final w in wines)
              PickerRow(
                thumbnail: const FavouriteWineMark(),
                title: w.wine.title,
                detail: Text(
                  [
                    if (w.wine.wineName != null) ?w.wine.producer,
                    ?w.wine.yearLabel,
                    ?w.wine.vineyard?.cardPlaceLabel,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CsFonts.sans(
                    color: AppColors.secondaryOnDark,
                    fontSize: 12.5,
                  ),
                ),
                onTap: () => Navigator.pop(context, w.line),
              ),
          ],
        ),
      );
    },
  );
}
