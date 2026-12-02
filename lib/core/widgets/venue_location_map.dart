import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_colors.dart';
import '../maps/maptiler_config.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// A small still map of where a venue is, with one pin (venue pages,
/// 2026-12-02, at the foot under "Location & contact"). It does not pan
/// or zoom; a tap opens directions. Renders nothing while the coordinates
/// load, when there are none, or when no MapTiler key is configured, so a
/// page never shows an empty frame.
class VenueLocationMap extends StatelessWidget {
  final Future<(double, double)?> point;
  final VoidCallback onTap;

  /// Overrides [MapTilerConfig.key], for tests.
  final String? mapTilerKey;

  const VenueLocationMap({
    super.key,
    required this.point,
    required this.onTap,
    this.mapTilerKey,
  });

  @override
  Widget build(BuildContext context) {
    final key = mapTilerKey ?? MapTilerConfig.key;
    if (key == null) return const SizedBox.shrink();
    return FutureBuilder<(double, double)?>(
      future: point,
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) return const SizedBox.shrink();
        final at = LatLng(p.$1, p.$2);
        return Padding(
          padding: const EdgeInsets.only(bottom: CsSpacing.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: 'Map. Open directions',
                child: GestureDetector(
                  onTap: onTap,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(CsRadius.medium),
                    child: SizedBox(
                      height: 170,
                      child: AbsorbPointer(
                        child: FlutterMap(
                          options: MapOptions(
                            initialCenter: at,
                            initialZoom: 15,
                            interactionOptions: const InteractionOptions(
                              flags: InteractiveFlag.none,
                            ),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: MapTilerConfig.urlTemplate(key),
                              retinaMode: RetinaMode.isHighDensity(context),
                              userAgentPackageName: 'app.mantelier',
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: at,
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.topCenter,
                                  child: const Icon(
                                    Icons.location_on,
                                    color: AppColors.forestGreen,
                                    size: 36,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: CsSpacing.xs),
              const VenueMapCredit(),
            ],
          ),
        );
      },
    );
  }
}

/// MapTiler's required credit, under the map in quiet type; each name
/// opens its copyright page.
class VenueMapCredit extends StatelessWidget {
  const VenueMapCredit({super.key});

  @override
  Widget build(BuildContext context) {
    final style = CsTypography.metadata.copyWith(
      color: AppColors.taupe,
      fontSize: 11,
    );
    Widget link(String label, Uri uri) => GestureDetector(
      onTap: () => launchUrl(uri, mode: LaunchMode.externalApplication),
      child: Text(label, style: style),
    );
    return Wrap(
      children: [
        link('© MapTiler', MapTilerConfig.maptilerCopyright),
        Text('  ', style: style),
        link(
          '© OpenStreetMap contributors',
          MapTilerConfig.openStreetMapCopyright,
        ),
      ],
    );
  }
}
