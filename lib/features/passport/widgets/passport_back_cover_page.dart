import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/cs_masthead_logo.dart';
import '../passport_filter_type.dart';
import '../../../core/theme/cs_fonts.dart';

/// The booklet's final page, right after the last stamp page — a way out
/// of the ink-stamp metaphor into a flat, searchable list of every visit:
/// a link to the complete list, a shortcut per [PassportFilterType], and
/// the closing editorial line. Only the current user's own booklet
/// includes this (see [PassportOpenBookPager.includeBackCoverPage] in
/// passport_open_book_pager.dart) — a friend's read-only booklet has no
/// equivalent screen to link to.
class PassportBackCoverPage extends StatelessWidget {
  final VoidCallback onViewAll;
  final ValueChanged<PassportFilterType> onFilterTap;
  final Size size;

  const PassportBackCoverPage({
    super.key,
    required this.onViewAll,
    required this.onFilterTap,
    this.size = const Size(320, 480),
  });

  static const _cornerLeft = 4.0;
  static const _cornerRight = 14.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(_cornerLeft),
          bottomLeft: Radius.circular(_cornerLeft),
          topRight: Radius.circular(_cornerRight),
          bottomRight: Radius.circular(_cornerRight),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(_cornerLeft),
          bottomLeft: Radius.circular(_cornerLeft),
          topRight: Radius.circular(_cornerRight),
          bottomRight: Radius.circular(_cornerRight),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 12),
                  CsMastheadLogo(size: 22, tint: AppColors.forestGreen),
                  const SizedBox(height: 20),
                  // A booklet's index page (2026-12-02): every visit, then
                  // each kind, as serif lines with hairlines between them,
                  // instead of an underlined link over a cluster of pills.
                  // Scales down on a small booklet rather than overflow.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: size.width - 48,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _IndexLine(
                              label: 'All your visits',
                              strong: true,
                              onTap: onViewAll,
                            ),
                            for (final type in PassportFilterType.values) ...[
                              Container(
                                height: 1,
                                color: AppColors.hairlineOnPaper,
                              ),
                              _IndexLine(
                                label: type.label,
                                onTap: () => onFilterTap(type),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Thank you for exploring your\ngastronomic journey with Mantelier',
                    textAlign: TextAlign.center,
                    style: CsFonts.serif(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 14,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0x33000000), Color(0x00000000)],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line of the back page's index: a serif label and a quiet chevron.
class _IndexLine extends StatelessWidget {
  final String label;
  final bool strong;
  final VoidCallback onTap;
  const _IndexLine({
    required this.label,
    required this.onTap,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: CsFonts.serif(
                    color: AppColors.forestGreen,
                    fontSize: strong ? 18 : 15.5,
                    fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
