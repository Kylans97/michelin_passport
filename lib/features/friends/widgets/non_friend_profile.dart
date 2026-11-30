import 'package:flutter/material.dart';
import 'member_profile_hero.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_primary_button.dart';
import '../../../models/profile_identity.dart';

/// The profile of someone who is not (yet) a friend — reached from Find
/// friends, a request or a notification. Redesigned 2026-10-31 (product
/// owner: the old half-green, half-ivory screen with the name pushed left
/// read as unfinished): one deep-green page, everything centred — the
/// member's photo, name and @username, a short warm line about what
/// becomes possible together, and one calm friendship action.
///
/// Shows only the minimal identity a non-friend can already see (photo,
/// name, username — FRIENDS_PRIVACY_COMMUNITY_INTELLIGENCE.md §4.2): no
/// stamps, stars, visits or wishlist, which stay behind an accepted
/// friendship. The copy describes what friends share in general, never
/// anything about this member.
class NonFriendProfile extends StatelessWidget {
  final ProfileIdentity identity;

  /// The viewer's own profile: no overflow menu and no action.
  final bool isSelf;
  final VoidCallback onSendRequest;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onBlock;
  final VoidCallback onReport;

  /// Their photo at full size for the hero (2026-11-30); the small
  /// [ProfileIdentity.avatarUrl] until it loads.
  final String? heroPhotoUrl;

  /// The friends line and the profile sections (About, Favourites,
  /// Interests, Online), under the photo.
  final Widget? extras;

  const NonFriendProfile({
    super.key,
    required this.identity,
    required this.isSelf,
    required this.onSendRequest,
    required this.onAccept,
    required this.onDecline,
    required this.onBlock,
    required this.onReport,
    this.heroPhotoUrl,
    this.extras,
  });

  String get _name => identity.displayName?.trim().isNotEmpty == true
      ? identity.displayName!.trim()
      : identity.label;

  String get _firstName => _name.split(' ').first;

  /// (headline, supporting line) for the invitation, by relationship.
  (String, String)? get _invitation => switch (identity.relationshipStatus) {
    RelationshipStatus.none => (
      'Start enjoying the Mantelier journey together.',
      'Friends see the stamps and verdicts the other chooses to share, '
          'and each other\'s wishlists.',
    ),
    RelationshipStatus.pendingSent => (
      'Your invitation is on its way.',
      'Once $_firstName accepts, you\'ll see each other\'s shared journey.',
    ),
    RelationshipStatus.pendingReceived => (
      '$_firstName would like to share the journey with you.',
      'Accept to see each other\'s shared stamps, verdicts and wishlists.',
    ),
    RelationshipStatus.accepted || RelationshipStatus.declined => null,
  };

  @override
  Widget build(BuildContext context) {
    final invitation = isSelf ? null : _invitation;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: CsSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MemberProfileHero(
            photoUrl: heroPhotoUrl ?? identity.avatarUrl,
            name: _name,
            line: identity.username == null
                ? null
                : '@${identity.username!.toUpperCase()}',
            leading: HeroRoundButton(
              icon: Icons.arrow_back_ios_new_rounded,
              iconSize: 16,
              semanticLabel: 'Back',
              onTap: () => Navigator.maybePop(context),
            ),
            trailing: isSelf
                ? null
                : _OverflowMenu(onBlock: onBlock, onReport: onReport),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.lg,
              CsSpacing.pageHorizontal,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?extras,
                const SizedBox(height: CsSpacing.xl),
                Center(
                  child: Container(
                    width: 32,
                    height: 1,
                    color: AppColors.hairlineOnGreen,
                  ),
                ),
                if (invitation != null) ...[
                  const SizedBox(height: CsSpacing.xl),
                  Text(
                    invitation.$1,
                    textAlign: TextAlign.center,
                    style: CsTypography.editorialTitle(
                      size: 22,
                      italic: true,
                    ).copyWith(color: AppColors.textOnDark),
                  ),
                  const SizedBox(height: CsSpacing.sm),
                  Text(
                    invitation.$2,
                    textAlign: TextAlign.center,
                    style: CsTypography.body.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                ],
                const SizedBox(height: CsSpacing.xl),
                if (!isSelf)
                  Center(
                    child: NonFriendAction(
                      status: identity.relationshipStatus,
                      onSendRequest: onSendRequest,
                      onAccept: onAccept,
                      onDecline: onDecline,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The one friendship action, by relationship: "Add friend", a quiet
/// "Request sent", or Accept with a quieter Decline beneath.
class NonFriendAction extends StatelessWidget {
  final RelationshipStatus status;
  final VoidCallback onSendRequest;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const NonFriendAction({
    super.key,
    required this.status,
    required this.onSendRequest,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) => switch (status) {
    RelationshipStatus.none => SizedBox(
      width: double.infinity,
      child: CsPrimaryButton(
        label: 'Add friend',
        icon: Icons.person_add_alt_1_rounded,
        onTap: onSendRequest,
      ),
    ),
    RelationshipStatus.pendingSent => Container(
      padding: const EdgeInsets.symmetric(
        horizontal: CsSpacing.lg,
        vertical: CsSpacing.sm,
      ),
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: BorderSide(color: AppColors.hairlineOnGreen),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_rounded,
            size: 16,
            color: AppColors.secondaryOnDark,
          ),
          const SizedBox(width: 6),
          Text(
            'Request sent',
            style: CsTypography.bodyMedium.copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
        ],
      ),
    ),
    RelationshipStatus.pendingReceived => Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: CsPrimaryButton(label: 'Accept', onTap: onAccept),
        ),
        const SizedBox(height: CsSpacing.sm),
        TextButton(
          onPressed: onDecline,
          child: Text(
            'Decline',
            style: CsTypography.bodyMedium.copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
        ),
      ],
    ),
    RelationshipStatus.accepted => const SizedBox.shrink(),
    RelationshipStatus.declined => Text(
      'Unavailable',
      style: CsTypography.bodyMedium.copyWith(color: AppColors.secondaryOnDark),
    ),
  };
}

class _OverflowMenu extends StatelessWidget {
  final VoidCallback onBlock;
  final VoidCallback onReport;
  const _OverflowMenu({required this.onBlock, required this.onReport});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    color: AppColors.card,
    tooltip: 'More',
    onSelected: (value) {
      if (value == 'block') onBlock();
      if (value == 'report') onReport();
    },
    itemBuilder: (context) => const [
      PopupMenuItem(
        value: 'report',
        child: Row(
          children: [
            Icon(Icons.flag_outlined, color: AppColors.textPrimary, size: 18),
            SizedBox(width: 10),
            Text('Report profile'),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'block',
        child: Row(
          children: [
            Icon(Icons.block_rounded, color: AppColors.error, size: 18),
            SizedBox(width: 10),
            Text('Block', style: TextStyle(color: AppColors.error)),
          ],
        ),
      ),
    ],
    // Sits on the member's photo (2026-11-30), so filled, not outlined.
    child: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.deepGreen.withValues(alpha: 0.55),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.more_horiz_rounded,
        color: AppColors.ivory,
        size: 20,
      ),
    ),
  );
}
