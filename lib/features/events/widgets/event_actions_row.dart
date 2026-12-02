import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/venue_utility_actions.dart';

/// Events V2 Time Precision Phase B — Event Detail Hierarchy UX
/// correction: the external-link action area directly below Event
/// Essentials — Tickets (or the admission-aware "Optional ticket" label)
/// and Official website. Moved up from the former LOCATION section, which
/// now owns only physical-location facts — actionable links no longer sit
/// buried near the bottom of the screen.
///
/// Editorial Hero + Essentials/Actions polish pass (physical-device
/// finding on the real date-only pilot): refined from a pair of loose
/// "Label →" text links ([SubtleTextAction], still used elsewhere on
/// Restaurant/Hotel Detail — unchanged there) into deliberate full-width
/// action rows — label left, chevron right, a consistent row height, and
/// a single restrained hairline between the two when both exist. Still no
/// card, no filled CTA block, no gold — dark-green (forest green)
/// typography and iconography directly on the page's own ivory
/// background, "understated luxury," not a marketplace button.
///
/// Tickets renders FIRST when both exist — "slightly stronger priority"
/// per the correction's own instruction, expressed purely through
/// top-to-bottom reading order, never a second, louder row style.
///
/// When [ticketUrl] and [officialUrl] are the exact same URL — a real
/// production case, not a hypothetical: Vergeet Mij Niet Gala's own
/// official site doubles as its ticket page — only ONE action renders
/// (Tickets, the more specific of the two intents), never two
/// visually-duplicated rows pointing at the identical destination.
///
/// Renders nothing at all when neither URL exists — never an empty
/// action row taking up space.
///
/// Event page pass (product owner, 2026-12-02, "Eventpagina eerst"): the
/// first link (Tickets, else Official website) is now the one filled
/// button on the page, deep green with ivory text, since getting in is
/// what the page is for. Official website, when there is also a ticket
/// link, and any [extraActions] (Share to a group) sit under it as the
/// same quiet row the venue pages use. Still never gold.

class EventActionsRow extends StatelessWidget {
  final String? ticketUrl;
  final String? officialUrl;
  final String ticketLabel;
  final String eventName;
  final ValueChanged<String> onTapUrl;

  /// Quiet actions after the links (Event Detail: Share to a group).
  final List<VenueSecondaryAction> extraActions;

  const EventActionsRow({
    super.key,
    required this.ticketUrl,
    required this.officialUrl,
    required this.ticketLabel,
    required this.eventName,
    required this.onTapUrl,
    this.extraActions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final hasTickets = ticketUrl != null && ticketUrl!.isNotEmpty;
    var hasWebsite = officialUrl != null && officialUrl!.isNotEmpty;
    if (hasTickets && hasWebsite && officialUrl == ticketUrl) {
      hasWebsite = false;
    }
    final secondary = [
      if (hasTickets && hasWebsite)
        VenueSecondaryAction(
          icon: Icons.language_rounded,
          label: 'Official website',
          semanticsLabel: 'Official website for $eventName',
          onTap: () => onTapUrl(officialUrl!),
        ),
      ...extraActions,
    ];
    if (!hasTickets && !hasWebsite && secondary.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasTickets)
          _PrimaryLink(
            label: ticketLabel,
            semanticsLabel: '$ticketLabel for $eventName',
            onTap: () => onTapUrl(ticketUrl!),
          )
        else if (hasWebsite)
          _PrimaryLink(
            label: 'Official website',
            semanticsLabel: 'Official website for $eventName',
            onTap: () => onTapUrl(officialUrl!),
          ),
        if (secondary.isNotEmpty) ...[
          if (hasTickets || hasWebsite) const SizedBox(height: CsSpacing.md),
          VenueSecondaryActionsRow(actions: secondary),
        ],
      ],
    );
  }
}

class _PrimaryLink extends StatelessWidget {
  final String label;
  final String semanticsLabel;
  final VoidCallback onTap;

  const _PrimaryLink({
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
