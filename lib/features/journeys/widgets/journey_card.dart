import 'package:flutter/material.dart';
import '../../../core/widgets/cs_header_drawing.dart';
import '../../../models/journey.dart';
import '../../explore/widgets/explore_discovery_cards.dart'
    show ExploreImageCard;

class JourneyCard extends StatelessWidget {
  final Journey journey;
  final VoidCallback onTap;

  const JourneyCard({super.key, required this.journey, required this.onTap});

  // The editorial image card of Explore and the Events list since
  // 2026-12-02, on the green: the line drawing filling the card with the
  // kind and operator, the name and where it runs over a soft fade. Before, an ivory card with a border around a
  // smaller drawing and the text under it, one per screen.
  @override
  Widget build(BuildContext context) {
    // No summary on the card: over the drawing it ran into the train or
    // ship; it opens the detail page instead.
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: ExploreImageCard(
        cardWidth: double.infinity,
        imageUrl: null,
        drawing: HeaderDrawing.journey(
          journey.id,
          journey.kind,
          shipType: journey.shipType,
          code: journey.journeyCode,
        ),
        name: journey.name,
        label: '${journey.kindLabel} · ${journey.operatorName}',
        location: journey.whereLine ?? '',
        onTap: onTap,
      ),
    );
  }
}
