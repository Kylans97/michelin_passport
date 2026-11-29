import 'package:flutter/material.dart';
import '../../models/cuisine_family.dart';
import '../constants/app_colors.dart';
import '../theme/cs_fonts.dart';
import '../theme/cs_surface_context.dart';

/// Explore's cuisine filter: one compact "All cuisines ▾" trigger beside
/// CountryFilterControl, never a permanent chip row. It opens a sheet of
/// cuisine families to tick (any number); the trigger itself is the
/// active-filter summary ("Japanese", "Japanese +1").
///
/// Styled exactly like CountryFilterControl on the same [surface]: dark
/// (Explore's deep green, the default) or light (the Guides' ivory). No
/// gold either way.
///
/// [counts], when given, puts the number of places beside each family in
/// the sheet (the Guides pass the families present in that guide, with
/// how many of its places each one has).
class CuisineFilterControl extends StatelessWidget {
  final Set<String> selected;
  final List<CuisineFamily> families;
  final ValueChanged<Set<String>> onChanged;
  final CsSurface surface;
  final Map<String, int>? counts;

  const CuisineFilterControl({
    super.key,
    required this.selected,
    required this.families,
    required this.onChanged,
    this.surface = CsSurface.dark,
    this.counts,
  });

  /// The trigger's label: "All cuisines", the one family's name, or the
  /// first chosen family (in [families] order) plus how many more.
  static String labelFor(Set<String> selected, List<CuisineFamily> families) {
    final chosen = [
      for (final f in families)
        if (selected.contains(f.slug)) f.name,
    ];
    if (chosen.isEmpty) return 'All cuisines';
    if (chosen.length == 1) return chosen.first;
    return '${chosen.first} +${chosen.length - 1}';
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CuisinePickerSheet(
        families: families,
        initial: selected,
        counts: counts,
      ),
    );
    // Dismissed without "Show restaurants": no change.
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: families.isEmpty ? null : () => _open(context),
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
              Icon(Icons.restaurant_menu_rounded, size: 15, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  labelFor(selected, families),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CsFonts.sans(
                    color: textColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.arrow_drop_down_rounded, color: color, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sheet behind [CuisineFilterControl]: every family as a tickable row,
/// "Clear" to untick all, and "Show restaurants" to apply. Pops the chosen
/// slugs; a dismiss pops null (no change). Same light modal as the country
/// picker. With [counts], each row shows its number of places.
class CuisinePickerSheet extends StatefulWidget {
  final List<CuisineFamily> families;
  final Set<String> initial;
  final Map<String, int>? counts;

  const CuisinePickerSheet({
    super.key,
    required this.families,
    required this.initial,
    this.counts,
  });

  @override
  State<CuisinePickerSheet> createState() => _CuisinePickerSheetState();
}

class _CuisinePickerSheetState extends State<CuisinePickerSheet> {
  late final Set<String> _selected = {...widget.initial};

  void _toggle(String slug) => setState(() {
    if (!_selected.remove(slug)) _selected.add(slug);
  });

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = (mediaQuery.size.height - mediaQuery.padding.top) * 0.9;
    final rowStyle = CsFonts.sans(
      color: AppColors.textPrimary,
      fontSize: 15,
      fontWeight: FontWeight.w500,
    );

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        // Material, not a decorated Container: the ListTiles paint their
        // ink on the nearest Material, which a coloured box would hide.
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
                padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Cuisine',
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
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: widget.families.length,
                  itemBuilder: (context, i) {
                    final family = widget.families[i];
                    final on = _selected.contains(family.slug);
                    final count = widget.counts?[family.slug];
                    final tick = Icon(
                      on
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: on
                          ? AppColors.forestGreen
                          : AppColors.textSecondary,
                      size: 22,
                    );
                    return ListTile(
                      onTap: () => _toggle(family.slug),
                      title: Text(family.name, style: rowStyle),
                      trailing: count == null
                          ? tick
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$count',
                                  style: CsFonts.sans(
                                    color: AppColors.taupe,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                tick,
                              ],
                            ),
                    );
                  },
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
      ),
    );
  }
}
