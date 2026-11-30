import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import 'member_profile_hero.dart';

/// The scrolls-away top of the friend-profile header: the friend's photo
/// across the full width (2026-11-30, [MemberProfileHero]) with back,
/// "⋯", the name and the `@HANDLE · N STAMPS · N STARS` line on it, then
/// the friends line and the profile sections. The tab row itself is a
/// separate, PINNED sliver (see [FriendProfileTabBarDelegate]) — this
/// widget is only ever the part that scrolls out of view.
class FriendProfileHeaderTop extends StatelessWidget {
  /// The friend's small photo, shown until [heroPhotoUrl] has loaded.
  final String? friendPhoto;

  /// The friend's photo at full size for the hero (2026-11-30).
  final String? heroPhotoUrl;
  final String name;
  final String? username;
  final int stamps;
  final int stars;
  final VoidCallback onBack;
  final VoidCallback onRemoveFriend;
  final VoidCallback onBlock;
  final VoidCallback onReport;

  /// The friends line and the profile sections (About, Favourites,
  /// Interests, Online), under the photo.
  final Widget? extras;

  const FriendProfileHeaderTop({
    super.key,
    required this.friendPhoto,
    this.heroPhotoUrl,
    required this.name,
    required this.username,
    required this.stamps,
    required this.stars,
    required this.onBack,
    required this.onRemoveFriend,
    required this.onBlock,
    required this.onReport,
    this.extras,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MemberProfileHero(
        photoUrl: heroPhotoUrl ?? friendPhoto,
        name: name,
        line: [
          if (username != null) '@${username!.toUpperCase()}',
          '$stamps STAMPS',
          '$stars STARS',
        ].join(' · '),
        leading: HeroRoundButton(
          icon: Icons.arrow_back_ios_new_rounded,
          iconSize: 16,
          semanticLabel: 'Back',
          onTap: onBack,
        ),
        trailing: _OverflowButton(
          onRemoveFriend: onRemoveFriend,
          onBlock: onBlock,
          onReport: onReport,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.md,
          CsSpacing.pageHorizontal,
          CsSpacing.xl,
        ),
        child: extras,
      ),
    ],
  );
}

class _OverflowButton extends StatelessWidget {
  final VoidCallback onRemoveFriend;
  final VoidCallback onBlock;
  final VoidCallback onReport;

  const _OverflowButton({
    required this.onRemoveFriend,
    required this.onBlock,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    color: AppColors.card,
    onSelected: (value) => switch (value) {
      'remove' => onRemoveFriend(),
      'block' => onBlock(),
      'report' => onReport(),
      _ => null,
    },
    itemBuilder: (context) => const [
      PopupMenuItem(
        value: 'remove',
        child: Row(
          children: [
            Icon(
              Icons.person_remove_outlined,
              color: AppColors.textPrimary,
              size: 18,
            ),
            SizedBox(width: 10),
            Text('Remove friend'),
          ],
        ),
      ),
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

/// The PINNED tab row: `OVERVIEW · PASSPORT · TOGETHER · TASTE`, a
/// 1px ivory underline on the active tab (gold until 2026-11-22; the
/// product owner found it odd, and gold is kept for stars and Keys), a hairline beneath the whole
/// row. Sticks to the top once the scrolling header above it is gone —
/// [SliverPersistentHeaderDelegate] is the standard Flutter mechanism for
/// exactly this ("de tabrij wordt sticky zodra hij de bovenkant raakt").
class FriendProfileTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabController controller;
  static const _labels = [
    'OVERVIEW',
    'PASSPORT',
    'TOGETHER',
    'PALATE',
    'CELLAR',
  ];

  const FriendProfileTabBarDelegate({required this.controller});

  static const double _height = 52;

  @override
  double get minExtent => _height;
  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: AppColors.deepGreen,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TabBar(
            controller: controller,
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            labelPadding: const EdgeInsets.symmetric(horizontal: 11),
            indicatorSize: TabBarIndicatorSize.label,
            indicatorColor: AppColors.textOnDark,
            indicatorWeight: 1,
            dividerColor: Colors.transparent,
            labelColor: AppColors.textOnDark,
            unselectedLabelColor: AppColors.stone600OnGreen,
            labelStyle: CsTypography.editorialLabel(),
            unselectedLabelStyle: CsTypography.editorialLabel(),
            splashFactory: NoSplash.splashFactory,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            tabs: [for (final label in _labels) Tab(text: label)],
          ),
          Container(height: 1, color: AppColors.hairlineOnGreen),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant FriendProfileTabBarDelegate oldDelegate) =>
      oldDelegate.controller != controller;
}
