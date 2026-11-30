import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../data/repositories/travel_plans_repository.dart';
import '../../../models/passport_venue.dart';
import '../../friends/widgets/friend_profile_widgets.dart';

/// "Show on my profile" on a trip (20261102270000): friends then see where
/// and when, never the title, notes, plans or who else is going.
class TripOnProfileRow extends StatelessWidget {
  final bool value;

  /// False when Edit profile has travel plans switched off: the trip is
  /// chosen but nothing shows until that is on again.
  final bool profileShowsPlans;
  final ValueChanged<bool>? onChanged;

  const TripOnProfileRow({
    super.key,
    required this.value,
    required this.onChanged,
    this.profileShowsPlans = true,
  });

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    value: value,
    activeThumbColor: AppColors.deepGreen,
    activeTrackColor: AppColors.ivory,
    inactiveThumbColor: AppColors.secondaryOnDark,
    inactiveTrackColor: Colors.transparent,
    trackOutlineColor: const WidgetStatePropertyAll(AppColors.subtleBorderDark),
    title: Text(
      'Show on my profile',
      style: CsTypography.body.copyWith(color: AppColors.textOnDark),
    ),
    subtitle: Text(
      value && !profileShowsPlans
          ? 'Travel plans are off in Edit profile, so friends see nothing yet.'
          : 'Friends see where and when, and can suggest places.',
      style: CsTypography.metadata.copyWith(color: AppColors.secondaryOnDark),
    ),
    onChanged: onChanged,
  );
}

/// One friend's tip under "Tips from friends".
class TripTipRow extends StatelessWidget {
  final TripTip tip;
  final PassportVenue venue;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const TripTipRow({
    super.key,
    required this.tip,
    required this.venue,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final city = switch (venue) {
      RestaurantVenue(:final restaurant) => restaurant.cityName,
      HotelVenue(:final hotel) => hotel.cityName,
    };
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PhotoOrTile(
              photoUrl: venue.cardImageUrl,
              venueName: venue.name,
              width: 56,
              height: 56,
            ),
            const SizedBox(width: CsSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    venue.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.editorialTitle(
                      size: 16,
                    ).copyWith(color: AppColors.textOnDark),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    city.isEmpty
                        ? 'From ${tip.authorName}'
                        : '$city · from ${tip.authorName}',
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                  if (tip.note case final note?) ...[
                    const SizedBox(height: 4),
                    Text(
                      '“$note”',
                      style: CsTypography.body.copyWith(
                        color: AppColors.textOnDark,
                        fontStyle: FontStyle.italic,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Remove tip',
              onPressed: onRemove,
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.secondaryOnDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
