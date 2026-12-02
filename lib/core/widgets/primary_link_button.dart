import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// The one filled button on a detail page, for the step the page exists
/// for: Tickets on an event, Request an experience on a private chef
/// (2026-12-02). Deep green with ivory text and an outward arrow, since
/// it leaves the app. Never gold.
class PrimaryLinkButton extends StatelessWidget {
  final String label;
  final String semanticsLabel;
  final VoidCallback onTap;

  const PrimaryLinkButton({
    super.key,
    required this.label,
    required this.semanticsLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticsLabel,
    button: true,
    child: ExcludeSemantics(
      child: Material(
        color: AppColors.deepGreen,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.lg,
                vertical: CsSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CsTypography.bodyMedium.copyWith(
                        color: AppColors.textOnDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: CsSpacing.sm),
                  const Icon(
                    Icons.north_east_rounded,
                    color: AppColors.textOnDark,
                    size: 17,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
