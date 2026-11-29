import '../../groups/share_to_group_sheet.dart';
import '../../../models/group.dart'
    show GroupShareKind, GroupShareTarget, wineTitle;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/sheet_dismiss_handle.dart';
import '../../../core/widgets/venue_visit_row.dart' show formatVenueVisitDate;
import '../../../data/repositories/vineyard_repository.dart';
import '../../../data/repositories/visit_wine_repository.dart';
import '../../../models/vineyard.dart';
import '../../../models/visit_wine.dart';

/// One wine as it reads on a review, like a line on a wine list: the year
/// large in the serif, the wine beside it, producer and size underneath.
class WineRow extends StatelessWidget {
  const WineRow({
    super.key,
    required this.wine,
    this.onTap,
    this.showYearColumn = true,
    this.detail,
  });

  final VisitWine wine;
  final VoidCallback? onTap;

  /// A last quiet line: where and when, on a friend's Cellar.
  final String? detail;

  /// Kept when any wine in the list has a year, so the names line up.
  final bool showYearColumn;

  @override
  Widget build(BuildContext context) {
    final subtitle = wine.subtitle;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showYearColumn)
              SizedBox(
                width: 52,
                child: Text(
                  wine.yearLabel ?? '',
                  style: CsTypography.placeTitle.copyWith(
                    fontSize: 17.5,
                    color: AppColors.forestGreen,
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    wine.title,
                    style: CsTypography.placeTitle.copyWith(
                      fontSize: 15.5,
                      color: AppColors.forestGreen,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                  ],
                  if (wine.tastingNote != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      wine.tastingNote!,
                      style: CsTypography.body.copyWith(
                        fontStyle: FontStyle.italic,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (detail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail!,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (wine.verdict != null) ...[
              const SizedBox(width: CsSpacing.sm),
              _VerdictMark(verdict: wine.verdict!),
            ],
          ],
        ),
      ),
    );
  }
}

/// The verdict beside a wine: "Again" in claret for a wine the member
/// would drink again, quieter words for the others. Never gold.
class _VerdictMark extends StatelessWidget {
  const _VerdictMark({required this.verdict});

  final WineVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final again = verdict == WineVerdict.again;
    return Semantics(
      label: verdict.label,
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: again ? AppColors.claretTint : Colors.transparent,
          borderRadius: BorderRadius.circular(99),
          border: again ? null : Border.all(color: AppColors.cardBorder),
        ),
        child: Text(
          switch (verdict) {
            WineVerdict.again => 'Again',
            WineVerdict.fine => 'Fine',
            WineVerdict.notForMe => 'Not for me',
          },
          style: CsTypography.metadata.copyWith(
            fontSize: 11,
            color: again ? AppColors.claret : AppColors.taupe,
          ),
        ),
      ),
    );
  }
}

/// A list of [WineRow]s split by hairlines.
class WineList extends StatelessWidget {
  const WineList({
    super.key,
    required this.wines,
    this.onTapWine,
    this.details,
  });

  final List<VisitWine> wines;
  final ValueChanged<int>? onTapWine;

  /// One line per wine under its note, or null; see [WineRow.detail].
  final List<String?>? details;

  @override
  Widget build(BuildContext context) {
    final anyYear = wines.any((w) => w.yearLabel != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < wines.length; i++) ...[
          if (i > 0) Container(height: 1, color: AppColors.hairlineOnPaper),
          WineRow(
            wine: wines[i],
            showYearColumn: anyYear,
            onTap: onTapWine == null ? null : () => onTapWine!(i),
            detail: details?[i],
          ),
        ],
      ],
    );
  }
}

/// The quiet way to add one, in the review and on the visit page.
class AddWineButton extends StatelessWidget {
  const AddWineButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: AppColors.forestGreen,
      padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
    ),
    icon: const Icon(Icons.add_rounded, size: 18),
    label: Text(
      'Add a wine',
      style: CsTypography.bodyMedium.copyWith(color: AppColors.forestGreen),
    ),
  );
}

/// The wines on a visit page. Hidden for a friend when there are none;
/// silent while loading and on failure, like the other optional parts of
/// that page. RLS decides who gets rows at all.
class VisitWinesSection extends StatefulWidget {
  const VisitWinesSection({
    super.key,
    required this.visitId,
    required this.readOnly,
    this.repository,
  });

  final String visitId;
  final bool readOnly;
  final VisitWineRepository? repository;

  @override
  State<VisitWinesSection> createState() => _VisitWinesSectionState();
}

class _VisitWinesSectionState extends State<VisitWinesSection> {
  late final VisitWineRepository _repo =
      widget.repository ?? VisitWineRepository(Supabase.instance.client);
  List<VisitWine> _wines = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final wines = await _repo.loadForVisit(widget.visitId);
      if (!mounted) return;
      setState(() {
        _wines = wines;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  String? get _userId => Supabase.instance.client.auth.currentUser?.id;

  void _failed() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not save that. Please try again.')),
    );
  }

  Future<void> _add() async {
    final userId = _userId;
    if (userId == null) return;
    await showWineSheet(
      context,
      suggestions: _loadSuggestions(userId),
      searchVineyards: searchVineyardsForWineSheet,
      onSave: (wine) async {
        try {
          final saved = await _repo.add(
            userId: userId,
            visitId: widget.visitId,
            wine: wine,
            displayOrder: _wines.length,
          );
          if (mounted) setState(() => _wines = [..._wines, saved]);
          return true;
        } catch (_) {
          _failed();
          return false;
        }
      },
    );
  }

  Future<void> _edit(int index) async {
    final userId = _userId;
    final existing = _wines[index];
    if (userId == null || existing.id == null) return;
    await showWineSheet(
      context,
      initial: existing,
      suggestions: _loadSuggestions(userId),
      searchVineyards: searchVineyardsForWineSheet,
      onSave: (wine) async {
        try {
          await _repo.update(existing.id!, wine, previous: existing);
          if (mounted) {
            setState(() {
              _wines = [
                for (var i = 0; i < _wines.length; i++)
                  i == index ? wine.copyWith(id: existing.id) : _wines[i],
              ];
            });
          }
          return true;
        } catch (_) {
          _failed();
          return false;
        }
      },
      onShare: () => showShareToGroupSheet(
        context,
        target: GroupShareTarget(
          kind: GroupShareKind.visitWine,
          id: existing.id!,
          label: wineTitle({
            'producer': existing.producer,
            'wine_name': existing.wineName,
            'vintage': existing.vintage,
            'non_vintage': existing.nonVintage,
          }),
        ),
      ),
      onDelete: () async {
        try {
          await _repo.delete(existing.id!);
          if (mounted) {
            setState(() {
              _wines = [
                for (final w in _wines)
                  if (w.id != existing.id) w,
              ];
            });
          }
        } catch (_) {
          _failed();
        }
      },
    );
  }

  Future<WineSuggestions> _loadSuggestions(String userId) => _repo
      .loadSuggestions(userId)
      .catchError((Object _) => const WineSuggestions());

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    if (_wines.isEmpty && widget.readOnly) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'WHAT WE DRANK',
            style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
          ),
          const SizedBox(height: 6),
          if (_wines.isNotEmpty)
            WineList(wines: _wines, onTapWine: widget.readOnly ? null : _edit),
          if (!widget.readOnly) AddWineButton(onTap: _add),
        ],
      ),
    );
  }
}

/// Looks up the estates a typed producer could be.
typedef VineyardSearch = Future<List<Vineyard>> Function(String query);

VineyardRepository? _wineSheetVineyards;

/// The estates the Producer field suggests for what is typed, from the
/// server's search (on the device before 20261101740000 is applied). Empty
/// on failure: the sheet then works exactly as it did before estates
/// existed.
Future<List<Vineyard>> searchVineyardsForWineSheet(String query) =>
    (_wineSheetVineyards ??= VineyardRepository(Supabase.instance.client))
        .search(query)
        .catchError((Object _) => const <Vineyard>[]);

/// The short sheet that adds or edits one wine. [onSave] returns true when
/// the wine was taken. A new wine can be followed by another without
/// leaving the sheet. [searchVineyards] (or, in tests, a fixed list of
/// [vineyards]) gives the estates the Producer field may suggest; the
/// member picks one or keeps what they wrote.
Future<void> showWineSheet(
  BuildContext context, {
  VisitWine? initial,
  Future<WineSuggestions>? suggestions,
  Future<List<Vineyard>>? vineyards,
  VineyardSearch? searchVineyards,
  required Future<bool> Function(VisitWine wine) onSave,
  Future<void> Function()? onDelete,
  VoidCallback? onShare,
  bool keptWithoutVisit = false,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  // With the verdict and, for a kept wine, where and when, the sheet can
  // be taller than the screen; it stops below the status bar.
  useSafeArea: true,
  backgroundColor: AppColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (_) => WineSheet(
    initial: initial,
    suggestions: suggestions,
    vineyards: vineyards,
    searchVineyards: searchVineyards,
    onSave: onSave,
    onDelete: onDelete,
    onShare: onShare,
    keptWithoutVisit: keptWithoutVisit,
  ),
);

class WineSheet extends StatefulWidget {
  const WineSheet({
    super.key,
    this.initial,
    this.suggestions,
    this.vineyards,
    this.searchVineyards,
    required this.onSave,
    this.onDelete,
    this.onShare,
    this.keptWithoutVisit = false,
  });

  /// A wine kept in the Cellar without a visit: the sheet also asks where
  /// and when it was drunk.
  final bool keptWithoutVisit;

  final VisitWine? initial;
  final Future<WineSuggestions>? suggestions;
  final Future<List<Vineyard>>? vineyards;

  /// Searched as the producer is typed. When given, it is the source of
  /// the suggestions and [vineyards] is not used for them.
  final VineyardSearch? searchVineyards;
  final Future<bool> Function(VisitWine wine) onSave;
  final Future<void> Function()? onDelete;

  /// "Share to a group" (20261102130000), for a wine already saved. The
  /// sheet closes first; the caller opens the share sheet.
  final VoidCallback? onShare;

  @override
  State<WineSheet> createState() => _WineSheetState();
}

class _WineSheetState extends State<WineSheet> {
  final _producer = TextEditingController();
  final _name = TextEditingController();
  final _year = TextEditingController();
  final _producerFocus = FocusNode();
  final _note = TextEditingController();
  final _place = TextEditingController();
  bool _nonVintage = false;
  WineSize? _size;
  WineVerdict? _verdict;
  WineSetting _setting = WineSetting.home;
  DateTime? _drunkOn;
  bool _saving = false;
  int _added = 0;
  WineSuggestions _suggestions = const WineSuggestions();
  List<Vineyard> _vineyards = const [];

  /// The last search's answer and what was typed for it.
  List<Vineyard> _found = const [];
  String _foundFor = '';
  Timer? _searchDelay;

  /// The estate the member picked for the producer. Cleared as soon as the
  /// producer no longer reads as that estate's name.
  Vineyard? _linked;

  /// The producer text the member chose to keep as written, so the estate
  /// suggestions stay away for it.
  String? _keptAsWritten;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final w = widget.initial;
    if (w != null) {
      _producer.text = w.producer ?? '';
      _name.text = w.wineName ?? '';
      _year.text = w.vintage?.toString() ?? '';
      _nonVintage = w.nonVintage;
      _size = w.size;
      _verdict = w.verdict;
      _note.text = w.tastingNote ?? '';
      _setting = w.setting ?? WineSetting.home;
      _place.text = w.place ?? '';
      _drunkOn = w.drunkOn;
      _linked = w.vineyard;
      if (w.vineyardId == null && w.producer != null) {
        _keptAsWritten = w.producer;
      }
    }
    unawaited(
      widget.suggestions?.then((s) {
        if (mounted) setState(() => _suggestions = s);
      }),
    );
    unawaited(
      widget.vineyards?.then((list) {
        if (!mounted) return;
        setState(() {
          _vineyards = list;
          // A wine read without its estate embed: find it in the list.
          final id = widget.initial?.vineyardId;
          if (_linked == null && id != null) {
            _linked = list.where((v) => v.id == id).firstOrNull;
          }
        });
      }),
    );
  }

  @override
  void dispose() {
    _searchDelay?.cancel();
    _producer.dispose();
    _name.dispose();
    _year.dispose();
    _note.dispose();
    _place.dispose();
    _producerFocus.dispose();
    super.dispose();
  }

  String? _clean(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  VisitWine get _draft => VisitWine(
    producer: _clean(_producer),
    wineName: _clean(_name),
    vintage: int.tryParse(_year.text.trim()),
    nonVintage: _nonVintage,
    size: _size,
    vineyardId: _linked?.id ?? _unresolvedVineyardId,
    vineyard: _linked,
    verdict: _verdict,
    tastingNote: _clean(_note),
    setting: widget.keptWithoutVisit ? _setting : null,
    place: widget.keptWithoutVisit && _setting != WineSetting.home
        ? _clean(_place)
        : null,
    drunkOn: widget.keptWithoutVisit ? _drunkOn : null,
  );

  /// An edited wine's estate before the estate list has arrived: kept, so
  /// saving early never drops a link the member made.
  String? get _unresolvedVineyardId {
    final initial = widget.initial;
    if (initial?.vineyardId == null || _linked != null) return null;
    if (widget.searchVineyards == null && _vineyards.isNotEmpty) return null;
    return _clean(_producer) == initial!.producer ? initial.vineyardId : null;
  }

  void _onProducerChanged(String text) {
    setState(() {
      final linked = _linked;
      if (linked != null && text.trim() != linked.name) _linked = null;
    });
    _searchSoon(text.trim());
  }

  /// Asks the server once typing pauses, and keeps only the answer for
  /// what is still typed.
  void _searchSoon(String typed) {
    final search = widget.searchVineyards;
    if (search == null) return;
    _searchDelay?.cancel();
    if (foldForSearch(typed).length < 2 || typed == _keptAsWritten) return;
    _searchDelay = Timer(const Duration(milliseconds: 250), () async {
      final found = await search(typed);
      if (!mounted || _producer.text.trim() != typed) return;
      setState(() {
        _found = found;
        _foundFor = typed;
      });
    });
  }

  void _pickVineyard(Vineyard vineyard) => setState(() {
    _linked = vineyard;
    _keptAsWritten = null;
    _producer.text = vineyard.name;
    _producer.selection = TextSelection.collapsed(offset: vineyard.name.length);
  });

  void _keepAsWritten() =>
      setState(() => _keptAsWritten = _producer.text.trim());

  List<Vineyard> get _estateOptions {
    final typed = _producer.text.trim();
    if (_linked != null || typed.isEmpty || typed == _keptAsWritten) {
      return const [];
    }
    if (widget.searchVineyards != null) {
      // While the answer for the latest letters is on its way, the previous
      // one narrows on the device rather than flickering away.
      return typed == _foundFor ? _found : matchingVineyards(_found, typed);
    }
    return matchingVineyards(_vineyards, typed);
  }

  bool get _yearOk => isValidWineYear(_draft.vintage);
  bool get _canSave => !_saving && !_draft.isEmpty && _yearOk;

  Future<void> _save({required bool another}) async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final ok = await widget.onSave(_draft);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    if (!another) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _added++;
      _linked = null;
      _keptAsWritten = null;
      _producer.clear();
      _name.clear();
      _year.clear();
      _nonVintage = false;
      _size = null;
      _verdict = null;
      _note.clear();
    });
    _producerFocus.requestFocus();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _drunkOn ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null) setState(() => _drunkOn = picked);
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: CsTypography.metadata.copyWith(color: AppColors.taupe),
    ),
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    FocusNode? focusNode,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    ValueChanged<String>? onChanged,
    int maxLength = 120,
    int maxLines = 1,
    TextCapitalization? capitalization,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: CsTypography.metadata.copyWith(color: AppColors.taupe),
      ),
      const SizedBox(height: 4),
      TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        inputFormatters: formatters,
        textCapitalization:
            capitalization ??
            (keyboardType == null
                ? TextCapitalization.words
                : TextCapitalization.none),
        maxLength: keyboardType == null ? maxLength : null,
        minLines: 1,
        maxLines: maxLines,
        buildCounter:
            (_, {required currentLength, required isFocused, maxLength}) =>
                null,
        onChanged: onChanged ?? (_) => setState(() {}),
        style: CsTypography.body.copyWith(color: AppColors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          filled: true,
          fillColor: AppColors.background,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.cardBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.cardBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.forestGreen),
          ),
        ),
      ),
    ],
  );

  Widget _suggestionRow(List<String> options, TextEditingController target) {
    if (options.isEmpty) return const SizedBox(height: CsSpacing.md);
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: CsSpacing.md),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final option in options)
            _Chip(
              label: option,
              selected: false,
              onTap: () => setState(() {
                target.text = option;
                target.selection = TextSelection.collapsed(
                  offset: option.length,
                );
              }),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            CsSpacing.lg,
            CsSpacing.pageHorizontal,
            CsSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // The sheet can fill the screen, leaving no backdrop to tap
              // and a scroll view that takes the swipe, so it needs its
              // own Close. Pops with no result: nothing is saved.
              SheetDismissHandle(
                onClose: () => Navigator.pop(context),
                color: AppColors.textPrimary,
              ),
              const SizedBox(height: CsSpacing.sm),
              Text(
                _editing ? 'Edit wine' : 'Add a wine',
                style: CsTypography.placeTitle.copyWith(
                  fontSize: 20,
                  color: AppColors.forestGreen,
                ),
              ),
              const SizedBox(height: CsSpacing.md),
              if (widget.keptWithoutVisit) ...[
                _label('Where did you drink it?'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final setting in WineSetting.values)
                      _Chip(
                        label: setting.label,
                        selected: _setting == setting,
                        onTap: () => setState(() => _setting = setting),
                      ),
                  ],
                ),
                if (_setting != WineSetting.home) ...[
                  const SizedBox(height: CsSpacing.md),
                  _field(
                    _setting == WineSetting.estate ? 'Which estate' : 'Where',
                    _place,
                    hint: _setting == WineSetting.estate
                        ? 'Link it under Producer, or write it here'
                        : 'A wine bar, a friend\'s table',
                  ),
                ],
                const SizedBox(height: CsSpacing.md),
                _label('When'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _Chip(
                    label: _drunkOn == null
                        ? 'Pick a day'
                        : formatVenueVisitDate(_drunkOn!),
                    selected: _drunkOn != null,
                    onTap: _pickDay,
                  ),
                ),
                const SizedBox(height: CsSpacing.md),
              ],
              _field(
                'Producer',
                _producer,
                focusNode: _producerFocus,
                onChanged: _onProducerChanged,
              ),
              if (_linked != null)
                _LinkedEstate(
                  vineyard: _linked!,
                  onUnlink: () => setState(() {
                    _keptAsWritten = _producer.text.trim();
                    _linked = null;
                  }),
                )
              else if (_estateOptions.isNotEmpty)
                _EstateSuggestions(
                  options: _estateOptions,
                  typed: _producer.text.trim(),
                  onPick: _pickVineyard,
                  onKeep: _keepAsWritten,
                ),
              _suggestionRow(
                matchingWineNames(_suggestions.producers, _producer.text),
                _producer,
              ),
              _field('Wine', _name),
              _suggestionRow(
                matchingWineNames(
                  _suggestions.namesFor(_producer.text),
                  _name.text,
                ),
                _name,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SizedBox(
                    width: 110,
                    child: _field(
                      'Year',
                      _year,
                      keyboardType: TextInputType.number,
                      formatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      onChanged: (v) => setState(() {
                        if (v.isNotEmpty) _nonVintage = false;
                      }),
                    ),
                  ),
                  const SizedBox(width: CsSpacing.sm),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _Chip(
                      label: 'No year',
                      selected: _nonVintage,
                      onTap: () => setState(() {
                        _nonVintage = !_nonVintage;
                        if (_nonVintage) _year.clear();
                      }),
                    ),
                  ),
                ],
              ),
              if (!_yearOk)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    "That year doesn't look right.",
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              const SizedBox(height: CsSpacing.md),
              Text(
                'Size',
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final size in WineSize.values)
                    _Chip(
                      label: size.label,
                      selected: _size == size,
                      onTap: () =>
                          setState(() => _size = _size == size ? null : size),
                    ),
                ],
              ),
              const SizedBox(height: CsSpacing.lg),
              _label('How was it?'),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final verdict in WineVerdict.values)
                    _Chip(
                      label: verdict.label,
                      selected: _verdict == verdict,
                      selectedColor: AppColors.claret,
                      onTap: () => setState(
                        () => _verdict = _verdict == verdict ? null : verdict,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: CsSpacing.md),
              _field(
                'A line to remember it by',
                _note,
                maxLength: 280,
                maxLines: 3,
                capitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: CsSpacing.md),
              Text(
                _added > 0
                    ? '$_added added. Fill in what you remember; all of it is optional.'
                    : 'Fill in what you remember. All of it is optional.',
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
              const SizedBox(height: CsSpacing.md),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _canSave ? () => _save(another: false) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.forestGreen,
                    foregroundColor: AppColors.textOnDark,
                    disabledBackgroundColor: AppColors.forestGreen.withValues(
                      alpha: 0.4,
                    ),
                    disabledForegroundColor: AppColors.textOnDark,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(_editing ? 'Save' : 'Add'),
                ),
              ),
              if (!_editing)
                TextButton(
                  onPressed: _canSave ? () => _save(another: true) : null,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.forestGreen,
                  ),
                  child: const Text('Add and another'),
                ),
              if (widget.onShare != null)
                TextButton(
                  onPressed: _saving
                      ? null
                      : () {
                          Navigator.pop(context);
                          widget.onShare!();
                        },
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.forestGreen,
                  ),
                  child: const Text('Share to a group'),
                ),
              if (widget.onDelete != null)
                TextButton(
                  onPressed: _saving
                      ? null
                      : () async {
                          await widget.onDelete!();
                          if (context.mounted) Navigator.pop(context);
                        },
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  child: const Text('Remove this wine'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor = AppColors.forestGreen,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? selectedColor : Colors.transparent,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? selectedColor : AppColors.subtleBorderLight,
          ),
        ),
        child: Text(
          label,
          style: CsTypography.metadata.copyWith(
            color: selected ? AppColors.ivory : AppColors.forestGreen,
          ),
        ),
      ),
    ),
  );
}

/// Under the Producer field while it reads as an estate's name: the estates
/// it could be, and "Keep as written". A name only proposes; nothing links
/// until the member taps an estate.
class _EstateSuggestions extends StatelessWidget {
  const _EstateSuggestions({
    required this.options,
    required this.typed,
    required this.onPick,
    required this.onKeep,
  });

  final List<Vineyard> options;
  final String typed;
  final ValueChanged<Vineyard> onPick;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final vineyard in options) ...[
            _EstateOption(vineyard: vineyard, onTap: () => onPick(vineyard)),
            Container(height: 1, color: AppColors.hairlineOnPaper),
          ],
          InkWell(
            onTap: onKeep,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: AppColors.taupe,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Keep \u201c$typed\u201d as written',
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _EstateOption extends StatelessWidget {
  const _EstateOption({required this.vineyard, required this.onTap});

  final Vineyard vineyard;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final where = [
      'Wine estate',
      if (vineyard.placeLine.isNotEmpty) vineyard.placeLine,
      if ((vineyard.countryName ?? '').isNotEmpty) vineyard.countryName!,
    ].join(' · ');
    return Semantics(
      button: true,
      label: 'Link to ${vineyard.name}, $where',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const _EstateIcon(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vineyard.name,
                      style: CsTypography.placeTitle.copyWith(
                        fontSize: 15.5,
                        color: AppColors.forestGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      where,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The chosen estate under the Producer field, with a way back to a
/// producer kept as written.
class _LinkedEstate extends StatelessWidget {
  const _LinkedEstate({required this.vineyard, required this.onUnlink});

  final Vineyard vineyard;
  final VoidCallback onUnlink;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 2),
    child: Row(
      children: [
        const _EstateIcon(),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            [
              'Linked to the estate',
              if (vineyard.region != null) vineyard.region!,
            ].join(' · '),
            style: CsTypography.metadata.copyWith(color: AppColors.claret),
          ),
        ),
        TextButton(
          onPressed: onUnlink,
          style: TextButton.styleFrom(foregroundColor: AppColors.taupe),
          child: const Text('Unlink'),
        ),
      ],
    ),
  );
}

class _EstateIcon extends StatelessWidget {
  const _EstateIcon();

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: const BoxDecoration(
      color: AppColors.claretTint,
      shape: BoxShape.circle,
    ),
    child: const Icon(
      Icons.wine_bar_outlined,
      size: 17,
      color: AppColors.claret,
    ),
  );
}
