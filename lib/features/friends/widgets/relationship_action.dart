import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../models/profile_identity.dart';

/// What a member row offers for this relationship: "Add", or where the
/// relationship stands. Shared by Find friends, People you may know and
/// a friend's friend list.
class RelationshipAction extends StatelessWidget {
  final RelationshipStatus status;
  final bool justSent;
  final VoidCallback onAdd;
  const RelationshipAction({
    super.key,
    required this.status,
    required this.justSent,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    if (justSent || status == RelationshipStatus.pendingSent) {
      return Text(
        'Request sent',
        style: CsTypography.metadata.copyWith(color: AppColors.taupe),
      );
    }
    switch (status) {
      case RelationshipStatus.accepted:
        return Text(
          'Friends',
          style: CsTypography.metadata.copyWith(color: AppColors.taupe),
        );
      case RelationshipStatus.pendingReceived:
        return Text(
          'Respond in requests',
          style: CsTypography.metadata.copyWith(color: AppColors.taupe),
        );
      case RelationshipStatus.declined:
        return Text(
          'Unavailable',
          style: CsTypography.metadata.copyWith(color: AppColors.taupe),
        );
      case RelationshipStatus.none:
      case RelationshipStatus.pendingSent:
        // An icon with the word, so adding someone is easy to find on a
        // long list (2026-12-02).
        return TextButton.icon(
          onPressed: onAdd,
          style: TextButton.styleFrom(foregroundColor: AppColors.forestGreen),
          icon: const Icon(Icons.person_add_alt_rounded, size: 18),
          label: Text(
            'Add',
            style: CsTypography.metadata.copyWith(
              color: AppColors.forestGreen,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
    }
  }
}
