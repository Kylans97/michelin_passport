import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// The compact "icon above label" utility row shared by Restaurant and
/// Hotel Detail, per the Clove Club reference's "DIRECTIONS · WEBSITE ·
/// CALL" pattern (UI Consistency Step 1D — final action alignment). Share
/// is deliberately not offered (`share_plus` is not a dependency).
///
/// Only real, currently-available actions are ever shown — never a dead/
/// disabled button pretending to be real. [onOpenMaps] is the only
/// required callback (every venue can always be located); [onOpenWebsite]
/// and [onCall] are each omitted individually when that
/// action isn't available. [onCall] was a prepared seam until Restaurant
/// Enrichment Step 1D added `phone` to [Restaurant] — RestaurantDetailScreen
/// now wires a real callback whenever `buildTelUri` resolves one; Hotel
/// Detail still passes `null` (no `phone` field on [Hotel] yet, a natural
/// future follow-up, not implemented in Step 1D). The row already renders
/// correctly with 1, 2 or 3 actions and rebalances automatically, so
/// Hotel's own day-phone-data-lands change would only touch its call site.
/// Existing URL-generation logic is untouched — this widget only ever
/// receives already-resolved callbacks.
///
/// The guide pages (MICHELIN, World's 50 Best, Gault&Millau) used to be
/// actions here too, and on a venue with every award the row grew to six.
/// They moved to VenueGuideLinks beside Award history (2026-10-30), so
/// this row is only ever the practical Directions · Website · Call, plus
/// Instagram when the venue has an approved account (20261101170000).
class VenueUtilityActions extends StatelessWidget {
  /// Null hides Directions (a private chef has no address to go to).
  final VoidCallback? onOpenMaps;
  final VoidCallback? onOpenWebsite;
  final VoidCallback? onOpenInstagram;
  final VoidCallback? onCall;

  /// The member's own actions on this venue (Add to a list, Share to a
  /// group): one quiet line under the practical row, chosen by the
  /// product owner on 2026-11-30 over a single icon row and a "More"
  /// sheet. Empty shows none.
  final List<VenueSecondaryAction> secondary;

  const VenueUtilityActions({
    super.key,
    required this.onOpenMaps,
    this.onOpenWebsite,
    this.onOpenInstagram,
    this.onCall,
    this.secondary = const [],
  });

  @override
  Widget build(BuildContext context) {
    final primary = Row(
      children: [
        if (onOpenMaps != null)
          Expanded(
            child: _UtilityAction(
              icon: Icons.directions_rounded,
              label: 'Directions',
              onTap: onOpenMaps!,
            ),
          ),
        if (onOpenWebsite != null)
          Expanded(
            child: _UtilityAction(
              icon: Icons.language_rounded,
              label: 'Website',
              onTap: onOpenWebsite!,
            ),
          ),
        if (onOpenInstagram != null)
          Expanded(
            child: _UtilityAction(
              glyph: const InstagramGlyph(color: AppColors.forestGreen),
              label: 'Instagram',
              onTap: onOpenInstagram!,
            ),
          ),
        if (onCall != null)
          Expanded(
            child: _UtilityAction(
              icon: Icons.call_rounded,
              label: 'Call',
              onTap: onCall!,
            ),
          ),
      ],
    );
    if (secondary.isEmpty) {
      return primary;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        primary,
        const SizedBox(height: CsSpacing.sm),
        VenueSecondaryActionsRow(actions: secondary),
      ],
    );
  }
}

/// One of the member's own actions on a venue or event.
class VenueSecondaryAction {
  final IconData? icon;

  /// Drawn instead of [icon], for a mark Material has no icon for (the
  /// Instagram glyph on an event page).
  final Widget? leading;

  final String label;
  final VoidCallback onTap;

  /// What a screen reader says instead of [label], when the label alone
  /// leaves out what it is for ("Official website for" plus the event name).
  final String? semanticsLabel;

  const VenueSecondaryAction({
    this.icon,
    this.leading,
    required this.label,
    required this.onTap,
    this.semanticsLabel,
  }) : assert(icon != null || leading != null);
}

/// The member's own actions as one quiet line: equal halves, icon and
/// label in the page's green, under a hairline so the line reads as one
/// set with the row above rather than loose links. The section divider
/// that follows closes it.
class VenueSecondaryActionsRow extends StatelessWidget {
  final List<VenueSecondaryAction> actions;
  const VenueSecondaryActionsRow({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    final rule = Divider(
      color: AppColors.taupe.withValues(alpha: 0.25),
      thickness: 0.5,
      height: 0.5,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rule,
        IntrinsicHeight(
          child: Row(
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0)
                  VerticalDivider(
                    width: 0.5,
                    thickness: 0.5,
                    indent: 10,
                    endIndent: 10,
                    color: AppColors.taupe.withValues(alpha: 0.25),
                  ),
                Expanded(child: _QuietAction(action: actions[i])),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _QuietAction extends StatelessWidget {
  final VenueSecondaryAction action;
  const _QuietAction({required this.action});

  @override
  Widget build(BuildContext context) {
    final semantics = action.semanticsLabel;
    final row = _row();
    return semantics == null
        ? row
        : Semantics(
            label: semantics,
            button: true,
            child: ExcludeSemantics(child: row),
          );
  }

  Widget _row() => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: action.onTap,
      splashColor: AppColors.forestGreen.withValues(alpha: 0.08),
      highlightColor: AppColors.forestGreen.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.md),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            action.leading ??
                Icon(action.icon, size: 17, color: AppColors.forestGreen),
            const SizedBox(width: CsSpacing.sm),
            Flexible(
              child: Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CsTypography.smallLabel.copyWith(
                  color: AppColors.forestGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The member's own actions as one row of icons over labels (venue
/// pages, 2026-12-02): Been here, Plan, Add to list, Share, right under
/// the introduction. The practical Directions, Website and Call moved to
/// the foot of the page.
class VenueIconActions extends StatelessWidget {
  final List<VenueSecondaryAction> actions;
  const VenueIconActions({super.key, required this.actions});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final a in actions)
        Expanded(
          child: Semantics(
            label: a.semanticsLabel,
            child: _UtilityAction(icon: a.icon, label: a.label, onTap: a.onTap),
          ),
        ),
    ],
  );
}

class _UtilityAction extends StatelessWidget {
  final IconData? icon;

  /// A drawn icon in place of [icon], for a mark Material doesn't have.
  final Widget? glyph;
  final String label;
  final VoidCallback onTap;

  const _UtilityAction({
    this.icon,
    this.glyph,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CsRadius.medium),
      splashColor: AppColors.forestGreen.withValues(alpha: 0.08),
      highlightColor: AppColors.forestGreen.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            glyph ?? Icon(icon, color: AppColors.forestGreen, size: 20),
            const SizedBox(height: CsSpacing.xs),
            // Scales down rather than truncating, should a label ever be
            // too wide for its share of a narrow phone.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: CsTypography.smallLabel.copyWith(
                  color: AppColors.forestGreen,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Instagram's camera mark, drawn in the row's own colour and size:
/// Material has no Instagram icon, and the brand's own gradient logo
/// would be the one coloured thing in a calm row.
class InstagramGlyph extends StatelessWidget {
  final Color color;
  final double size;

  const InstagramGlyph({super.key, required this.color, this.size = 20});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _InstagramPainter(color));
}

class _InstagramPainter extends CustomPainter {
  final Color color;
  const _InstagramPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 20;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7 * s;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(2 * s, 2 * s, 16 * s, 16 * s),
        Radius.circular(4.5 * s),
      ),
      stroke,
    );
    canvas.drawCircle(Offset(10 * s, 10 * s), 3.6 * s, stroke);
    canvas.drawCircle(
      Offset(14.4 * s, 5.6 * s),
      1.1 * s,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_InstagramPainter old) => old.color != color;
}
