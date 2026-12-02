import 'package:flutter/material.dart';
import '../../models/restaurant_price.dart';
import '../constants/app_colors.dart';
import '../theme/cs_fonts.dart';
import '../theme/cs_surface_context.dart';

/// Explore's price filter: a compact "Any price ▾" trigger beside the
/// country and cuisine controls, styled exactly like them, never a chip
/// row. It opens a sheet of the four categories to tick (any number); the
/// trigger is its own active-filter summary ("€€", "€€ +1").
///
/// Narrowing only: it runs before the Step 8A ranking and never reorders
/// it (CLAUDE.md). A restaurant without a current confirmed price has no
/// category, so choosing one leaves it out, as choosing a cuisine leaves
/// out a place without one. No gold.
class PriceFilterControl extends StatelessWidget {
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;
  final CsSurface surface;

  const PriceFilterControl({
    super.key,
    required this.selected,
    required this.onChanged,
    this.surface = CsSurface.dark,
  });

  static String labelFor(Set<int> selected) {
    final chosen = selected.toList()..sort();
    if (chosen.isEmpty) return 'Any price';
    final first = priceBandLabel(chosen.first);
    return chosen.length == 1 ? first : '$first +${chosen.length - 1}';
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PricePickerSheet(initial: selected),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final active = selected.isNotEmpty;
    final onLight = surface == CsSurface.light;
    final color = onLight
        ? (active ? AppColors.forestGreen : AppColors.taupe)
        : (active ? AppColors.textOnDark : AppColors.secondaryOnDark);
    final textColor = onLight ? AppColors.forestGreen : AppColors.textOnDark;
    return Semantics(
      button: true,
      label: active ? 'Price, ${labelFor(selected)}' : 'Price, any',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _open(context),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: onLight
                    ? AppColors.subtleBorderLight
                    : AppColors.subtleBorderDark,
                width: 0.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.payments_outlined, size: 15, color: color),
                const SizedBox(width: 6),
                Text(
                  labelFor(selected),
                  maxLines: 1,
                  style: CsFonts.sans(
                    color: textColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.arrow_drop_down_rounded, color: color, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The sheet behind [PriceFilterControl]: the four categories with what
/// each covers, "Clear", and "Show restaurants". Pops the chosen bands; a
/// dismiss pops null (no change). Same light modal as the cuisine picker.
class PricePickerSheet extends StatefulWidget {
  final Set<int> initial;

  const PricePickerSheet({super.key, required this.initial});

  @override
  State<PricePickerSheet> createState() => _PricePickerSheetState();
}

class _PricePickerSheetState extends State<PricePickerSheet> {
  late final Set<int> _selected = {...widget.initial};

  void _toggle(int band) => setState(() {
    if (!_selected.remove(band)) _selected.add(band);
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Material(
        color: AppColors.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Price',
                      style: CsFonts.sans(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => setState(_selected.clear),
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'By the lowest dinner menu each restaurant publishes, per '
                'person, without drinks.',
                style: CsFonts.sans(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
            for (final band in priceBandOptions)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ListTile(
                  onTap: () => _toggle(band),
                  title: Text(
                    priceBandLabel(band),
                    style: CsFonts.sans(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    priceBandRange(band),
                    style: CsFonts.sans(color: AppColors.taupe, fontSize: 13.5),
                  ),
                  trailing: Icon(
                    _selected.contains(band)
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: _selected.contains(band)
                        ? AppColors.forestGreen
                        : AppColors.textSecondary,
                    size: 22,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.forestGreen,
                    foregroundColor: AppColors.textOnDark,
                  ),
                  onPressed: () => Navigator.pop(context, {..._selected}),
                  child: const Text('Show restaurants'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
