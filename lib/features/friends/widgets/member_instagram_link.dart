import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../data/repositories/venue_instagram_repository.dart'
    show instagramProfileUri;

/// "@handle on Instagram" under a member's name (20261101900000). Opens
/// the Instagram app when it's installed, otherwise instagram.com.
class MemberInstagramLink extends StatelessWidget {
  final String handle;
  final bool onDark;

  const MemberInstagramLink({
    super.key,
    required this.handle,
    this.onDark = true,
  });

  Future<void> _open() async {
    final uri = instagramProfileUri(handle);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened) trackFeatureUsed(AnalyticsEvent.memberInstagramOpened);
    } catch (_) {
      // Nothing to open: the handle itself is still shown.
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = onDark ? AppColors.textOnDark : AppColors.forestGreen;
    return Semantics(
      link: true,
      label: '$handle on Instagram',
      excludeSemantics: true,
      child: InkWell(
        onTap: _open,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.camera_alt_outlined, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                '@$handle',
                style: CsTypography.metadata.copyWith(
                  color: color,
                  decoration: TextDecoration.underline,
                  decorationColor: color.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
