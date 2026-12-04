import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../data/repositories/venue_features_repository.dart';

/// "What guests can expect": a venue's manager answers yes, no or not sure
/// to a short list of facts about the venue (2026-12-04). These feed the
/// concierge's moods: a fireplace and candlelight for a cosy night, a
/// sommelier for wine first. The venue's own answer replaces what we found
/// on its site (CLAUDE.md, venue-supplied content) and goes live at once,
/// like opening hours; every change is logged.
class VenueFeaturesScreen extends StatefulWidget {
  const VenueFeaturesScreen({
    super.key,
    required this.venueType,
    required this.venueId,
    this.repository,
  });

  final String venueType;
  final String venueId;
  final VenueFeaturesRepository? repository;

  /// The row's summary on the venue page.
  static String summary(Map<String, VenueFeatureValue> features) {
    final fromVenue = features.values.where((f) => f.source == 'venue').length;
    if (features.isEmpty) return 'Not answered yet';
    if (fromVenue == 0) {
      return '${features.length} found on your website, not yet checked by you';
    }
    return '$fromVenue answered by you';
  }

  @override
  State<VenueFeaturesScreen> createState() => _VenueFeaturesScreenState();
}

/// One question: the feature, how it is asked, and its answers.
class _Question {
  const _Question(this.feature, this.label, [this.choices]);
  final String feature;
  final String label;

  /// For choice features, the stored values and their labels; null means
  /// yes or no.
  final List<(String, String)>? choices;
}

const _groups = <(String, List<_Question>)>[
  (
    'The room',
    [
      _Question('room_size', 'How big is the room?', [
        ('intimate', 'Intimate, about 30 seats or fewer'),
        ('medium', 'Medium'),
        ('large', 'Large, over 80 seats'),
      ]),
      _Question('candlelit', 'Candles on the tables in the evening'),
      _Question('fireplace', 'A fireplace in the dining room'),
      _Question(
        'warm_interior',
        'A warm interior: wood, soft light, a room to stay in',
      ),
      _Question('noise', 'How does the room sound?', [
        ('quiet', 'Quiet, easy to talk'),
        ('lively', 'Lively'),
      ]),
      _Question('terrace', 'A terrace'),
    ],
  ),
  (
    'Seating',
    [
      _Question('bar_seating', 'Seats at a bar or counter'),
      _Question('chefs_table', "A chef's table"),
      _Question('private_room', 'A private room'),
    ],
  ),
  (
    'Wine and drinks',
    [
      _Question('sommelier', 'A sommelier on the floor'),
      _Question('wine_list_size', 'How big is the wine list?', [
        ('small', 'Under 100 wines'),
        ('medium', '100 to 500 wines'),
        ('large', 'Over 500 wines'),
      ]),
      _Question('natural_wine_focus', 'A focus on natural wine'),
      _Question('cocktail_bar', 'A bar serving cocktails'),
      _Question('bar_after_dinner', 'The bar stays open after dinner'),
      _Question('dj', 'A DJ on some evenings'),
    ],
  ),
  (
    'Menu and booking',
    [
      _Question('a_la_carte', 'An à la carte menu'),
      _Question('short_menu', 'A menu of four courses or fewer'),
      _Question('walk_ins', 'Guests can walk in without booking'),
      _Question(
        'celebrations_welcome',
        'Birthdays and anniversaries are welcome',
      ),
    ],
  ),
  (
    'Vegetarian and vegan',
    [
      _Question('vegetarian_menu', 'A full vegetarian menu'),
      _Question('vegan_menu', 'A full vegan menu'),
      _Question(
        'vegetarian_on_request',
        'The menu can be adapted for vegetarians',
      ),
      _Question('fully_vegetarian', 'Everything is vegetarian'),
      _Question('fully_vegan', 'Everything is vegan'),
    ],
  ),
];

class _VenueFeaturesScreenState extends State<VenueFeaturesScreen> {
  late final VenueFeaturesRepository _repo =
      widget.repository ?? VenueFeaturesRepository(Supabase.instance.client);

  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  Map<String, VenueFeatureValue> _stored = const {};
  final Map<String, String?> _answers = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final stored = await _repo.load(
        venueType: widget.venueType,
        venueId: widget.venueId,
      );
      if (!mounted) return;
      setState(() {
        _stored = stored;
        _answers
          ..clear()
          ..addAll({for (final e in stored.entries) e.key: e.value.value});
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Map<String, String?> get _changes => {
    for (final group in _groups)
      for (final q in group.$2)
        if (_answers[q.feature] != _stored[q.feature]?.value ||
            (_answers[q.feature] != null &&
                _stored[q.feature]?.source != 'venue'))
          q.feature: _answers[q.feature],
  };

  Future<void> _save() async {
    final changes = _changes;
    if (changes.isEmpty) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _saving = true);
    try {
      await _repo.save(
        venueType: widget.venueType,
        venueId: widget.venueId,
        answers: changes,
      );
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).maybePop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.warmWhite,
    appBar: AppBar(
      title: Text(
        'What guests can expect',
        style: CsTypography.placeTitle.copyWith(
          color: AppColors.forestGreen,
          fontSize: 18,
        ),
      ),
      backgroundColor: AppColors.warmWhite,
      surfaceTintColor: Colors.transparent,
      iconTheme: const IconThemeData(color: AppColors.forestGreen),
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(
              color: AppColors.forestGreen,
              strokeWidth: 1.5,
            ),
          )
        : _loadFailed
        ? Center(
            child: TextButton(
              onPressed: _load,
              child: Text(
                'Could not load this. Tap to try again.',
                style: CsTypography.body.copyWith(color: AppColors.taupe),
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.md,
              CsSpacing.pageHorizontal,
              CsSpacing.xl,
            ),
            children: [
              Text(
                'Members ask our concierge for a date night, a cosy evening or a wine dinner. '
                'Your answers decide when we suggest you. Answer what you know; '
                '"Not sure" leaves it out. Where we found something on your website, '
                'it is filled in for you to check.',
                style: CsTypography.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              for (final (title, questions) in _groups) ...[
                const SizedBox(height: CsSpacing.xl),
                Text(
                  title,
                  style: CsTypography.sectionTitle.copyWith(
                    color: AppColors.forestGreen,
                  ),
                ),
                for (final q in questions)
                  _QuestionRow(
                    question: q,
                    value: _answers[q.feature],
                    fromSite:
                        _stored[q.feature] != null &&
                        _stored[q.feature]!.source != 'venue',
                    onChanged: (v) => setState(() => _answers[q.feature] = v),
                  ),
              ],
              const SizedBox(height: CsSpacing.xl),
              CsPrimaryButton(
                label: 'Save',
                onTap: _saving ? () {} : _save,
                loading: _saving,
                surface: CsSurface.light,
              ),
            ],
          ),
  );
}

class _QuestionRow extends StatelessWidget {
  const _QuestionRow({
    required this.question,
    required this.value,
    required this.fromSite,
    required this.onChanged,
  });

  final _Question question;
  final String? value;
  final bool fromSite;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = question.choices ?? const [('yes', 'Yes'), ('no', 'No')];
    return Padding(
      padding: const EdgeInsets.only(top: CsSpacing.base),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question.label,
            style: CsTypography.bodyMedium.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          if (fromSite)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'From your website. Please check.',
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
            ),
          const SizedBox(height: CsSpacing.sm),
          Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            children: [
              for (final (v, label) in options)
                _Answer(
                  label: label,
                  selected: value == v,
                  onTap: () => onChanged(v),
                ),
              _Answer(
                label: 'Not sure',
                selected: value == null,
                onTap: () => onChanged(null),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(
          horizontal: CsSpacing.base,
          vertical: CsSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.forestGreen
                : AppColors.subtleBorderLight,
          ),
        ),
        child: Text(
          label,
          style: CsTypography.body.copyWith(
            color: selected ? AppColors.ivory : AppColors.forestGreen,
          ),
        ),
      ),
    ),
  );
}
