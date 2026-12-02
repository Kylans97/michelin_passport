import 'package:flutter/material.dart';
import '../../../core/widgets/venue_utility_actions.dart';

/// Chef Detail's "CONNECT" section — reuses [SubtleTextAction] (the same
/// understated "Label →" affordance Restaurant/Hotel Detail already use
/// for their own secondary entry points), never a large social-media
/// button treatment. URL opening itself is the caller's responsibility
/// (same inline `_openUrl` pattern RestaurantDetailScreen/
/// HotelDetailScreen already use — see Chef Detail's own screen file) —
/// this widget stays presentation-only and pure/testable. Omits itself
/// entirely when neither [onTapInstagram] nor [onTapWebsite] is supplied.
///
/// Passes [SubtleTextAction]'s own [CsTypography.metadata] override — see
/// that widget's doc comment for why: at the widget's default 12px, these
/// two links (rendered here as plain stacked text, no icon or toolbar
/// grid) read as uncomfortably small.
class PrivateChefConnectSection extends StatelessWidget {
  final VoidCallback? onTapInstagram;
  final VoidCallback? onTapWebsite;

  const PrivateChefConnectSection({
    super.key,
    this.onTapInstagram,
    this.onTapWebsite,
  });

  // The same icon row as Directions, Website and Call on a venue page
  // (2026-12-02), without a CONNECT label over two loose links.
  @override
  Widget build(BuildContext context) {
    if (onTapInstagram == null && onTapWebsite == null) {
      return const SizedBox.shrink();
    }
    return VenueUtilityActions(
      onOpenMaps: null,
      onOpenInstagram: onTapInstagram,
      onOpenWebsite: onTapWebsite,
    );
  }
}
