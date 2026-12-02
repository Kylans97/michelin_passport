import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/cs_spacing.dart';
import '../theme/cs_typography.dart';

/// A venue's address and phone, shown right above Directions and Call
/// (2026-12-02) instead of in a separate Practical information block at
/// the foot of the page, so where it is and how to reach it read as one.
/// Renders nothing when there is neither.
class VenueAddressLines extends StatelessWidget {
  final String address;
  final String? phone;

  const VenueAddressLines({super.key, required this.address, this.phone});

  @override
  Widget build(BuildContext context) {
    final a = address.trim();
    final p = phone?.trim() ?? '';
    if (a.isEmpty && p.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: CsSpacing.base),
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (a.isNotEmpty)
              Text(
                a,
                style: CsTypography.body.copyWith(color: AppColors.forestGreen),
              ),
            if (p.isNotEmpty) ...[
              if (a.isNotEmpty) const SizedBox(height: 2),
              Text(
                p,
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
