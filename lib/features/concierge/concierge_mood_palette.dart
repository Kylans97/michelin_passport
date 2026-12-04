import 'package:flutter/material.dart';

import 'concierge_models.dart';

/// Two colours per mood, the feeling of the occasion instead of a line of
/// words under it. Muted, so a screen of fourteen still reads calm on the
/// deep green. The first colour is the deeper one and sits behind the label:
/// ivory text keeps at least 4.5:1 on it. No gold or yellow: gold belongs to
/// MICHELIN stars and Keys alone.
class MoodColours {
  const MoodColours(this.deep, this.light);
  final Color deep;
  final Color light;
}

const moodColours = <ConciergeMood, MoodColours>{
  // Claret into rose: a glass raised.
  ConciergeMood.celebrate: MoodColours(Color(0xFF5E1A28), Color(0xFFA35A63)),
  // Midnight into plum: late, close, quiet.
  ConciergeMood.dateNight: MoodColours(Color(0xFF1B2140), Color(0xFF5B2F4F)),
  // Umber into terracotta: candle and hearth.
  ConciergeMood.cosyNight: MoodColours(Color(0xFF4A2418), Color(0xFF9E4F35)),
  // Deep teal into coral: a full, lively table.
  ConciergeMood.withFriends: MoodColours(Color(0xFF1E4A48), Color(0xFFB0614A)),
  // Slate into steel: composed, unhurried focus.
  ConciergeMood.businessLunch: MoodColours(
    Color(0xFF2B353D),
    Color(0xFF5E707B),
  ),
  // Olive into sage: daylight, a long afternoon.
  ConciergeMood.longLunch: MoodColours(Color(0xFF353F27), Color(0xFF7A8A63)),
  // Bordeaux into oak: the cellar.
  ConciergeMood.wineFirst: MoodColours(Color(0xFF4D1620), Color(0xFF7A5238)),
  // Charcoal into copper: fire and the pass.
  ConciergeMood.chefsTable: MoodColours(Color(0xFF242322), Color(0xFF8A4B2A)),
  // Umber into stone: old walls.
  ConciergeMood.historicSetting: MoodColours(
    Color(0xFF3A3129),
    Color(0xFF7A6E60),
  ),
  // Teal into seaglass: curiosity, something fresh.
  ConciergeMood.somethingNew: MoodColours(Color(0xFF1D4A4D), Color(0xFF5F9488)),
  // Denim into linen grey: easy, nothing planned.
  ConciergeMood.easyWeeknight: MoodColours(
    Color(0xFF2E4058),
    Color(0xFF6B7470),
  ),
  // Ink into violet: after hours.
  ConciergeMood.lateTable: MoodColours(Color(0xFF12182A), Color(0xFF44315F)),
  // Forest into horizon blue: the road out.
  ConciergeMood.worthTheJourney: MoodColours(
    Color(0xFF1C3A2D),
    Color(0xFF41677A),
  ),
  // Aubergine into berry: music, the night carries on.
  ConciergeMood.cocktailsDance: MoodColours(
    Color(0xFF341B42),
    Color(0xFF8A2F5E),
  ),
};
