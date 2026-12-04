import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_surface_context.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_primary_button.dart';
import '../../../data/repositories/visit_mood_repository.dart';
import '../../../models/visit.dart';
import '../../concierge/concierge_models.dart';

/// The moods a member can give an evening they had. The moods that rest on
/// a fact rather than a feeling (an opening date, a view, a historic
/// building, rooms, late hours) are left out: a member's evening can't
/// change those.
const _factMoods = {
  ConciergeMood.somethingNew,
  ConciergeMood.aView,
  ConciergeMood.historicSetting,
  ConciergeMood.dinnerAndRoom,
  ConciergeMood.lateTable,
};

final visitMoodChoices = [
  for (final m in ConciergeMood.values)
    if (!_factMoods.contains(m)) m,
];

/// After a new restaurant visit (and its stamp), one optional question:
/// what was the evening like? The answers teach the concierge which
/// places fit which mood (visit_moods, 20261102400000). Skipping is as
/// easy as answering, and nothing is asked for hotel stays or edits.
Future<void> askVisitMood(
  BuildContext context,
  Visit visit, {
  VisitMoodRepository? repository,
}) async {
  if (visit.entityType != 'restaurant' || !context.mounted) return;
  final moods = await showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.warmWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const VisitMoodSheet(),
  );
  if (moods == null || moods.isEmpty) return;
  await (repository ?? VisitMoodRepository(Supabase.instance.client)).save(
    visitId: visit.id,
    moods: moods,
  );
}

class VisitMoodSheet extends StatefulWidget {
  const VisitMoodSheet({super.key});

  @override
  State<VisitMoodSheet> createState() => _VisitMoodSheetState();
}

class _VisitMoodSheetState extends State<VisitMoodSheet> {
  final Set<String> _picked = {};

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.lg,
        CsSpacing.pageHorizontal,
        CsSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What was the evening like?',
            style: CsTypography.placeTitle.copyWith(
              color: AppColors.forestGreen,
            ),
          ),
          const SizedBox(height: CsSpacing.xs),
          Text(
            'Pick any that fit. It helps us suggest the right places, '
            'to you and to other members.',
            style: CsTypography.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: CsSpacing.base),
          Wrap(
            spacing: CsSpacing.sm,
            runSpacing: CsSpacing.sm,
            children: [
              for (final m in visitMoodChoices)
                _MoodChip(
                  label: m.label,
                  selected: _picked.contains(m.slug),
                  onTap: () => setState(() {
                    if (!_picked.remove(m.slug)) _picked.add(m.slug);
                  }),
                ),
            ],
          ),
          const SizedBox(height: CsSpacing.lg),
          CsPrimaryButton(
            label: 'Done',
            onTap: _picked.isEmpty
                ? null
                : () => Navigator.of(context).pop(Set.of(_picked)),
            surface: CsSurface.light,
          ),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Skip',
                style: CsTypography.body.copyWith(color: AppColors.taupe),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({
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
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(
          horizontal: CsSpacing.base,
          vertical: CsSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.forestGreen : AppColors.cardBorder,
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
