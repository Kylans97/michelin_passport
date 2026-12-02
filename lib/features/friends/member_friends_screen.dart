import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_search_field.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../data/repositories/friendship_repository.dart';
import '../../data/repositories/member_social_repository.dart';
import '../../models/profile_identity.dart';
import '../community/widgets/community_shared.dart';
import 'friend_profile_screen.dart';
import 'widgets/identity_row.dart';
import 'widgets/relationship_action.dart';

/// Which list [MemberFriendsScreen] shows.
enum MemberFriendsMode {
  /// Every friend of the member: only for the member's own friends
  /// (20261101910000, product owner: "Only their friends").
  all,

  /// The viewer's friends who are also the member's friends.
  inCommon,
}

/// A member's friends, or the friends you have in common with them, with
/// a search across the list. Every row opens that member's profile and
/// offers "Add" where it makes sense.
class MemberFriendsScreen extends StatefulWidget {
  final String userId;

  /// First name for the title, e.g. "Pieter's friends".
  final String ownerName;
  final MemberFriendsMode mode;

  /// Test seams; default to the real repositories.
  final Future<List<ProfileIdentity>> Function(String userId)? loadFriends;
  final Future<void> Function(String targetUserId)? sendFriendRequest;

  const MemberFriendsScreen({
    super.key,
    required this.userId,
    required this.ownerName,
    this.mode = MemberFriendsMode.all,
    this.loadFriends,
    this.sendFriendRequest,
  });

  @override
  State<MemberFriendsScreen> createState() => _MemberFriendsScreenState();
}

class _MemberFriendsScreenState extends State<MemberFriendsScreen> {
  final _searchCtrl = TextEditingController();
  late Future<List<ProfileIdentity>> _future;
  final Set<String> _sentTo = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.memberFriends);
    _future = _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<List<ProfileIdentity>> _load() {
    if (widget.loadFriends case final load?) return load(widget.userId);
    final repo = MemberSocialRepository(Supabase.instance.client);
    return widget.mode == MemberFriendsMode.all
        ? repo.memberFriends(widget.userId)
        : repo.mutualFriends(widget.userId);
  }

  Future<void> _send(ProfileIdentity target) async {
    try {
      final send =
          widget.sendFriendRequest ??
          FriendshipRepository(Supabase.instance.client).sendRequest;
      await send(target.id);
      if (mounted) setState(() => _sentTo.add(target.id));
    } on PostgrestException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message,
            style: CsTypography.metadata.copyWith(color: AppColors.textOnDark),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  List<ProfileIdentity> _filter(List<ProfileIdentity> all) {
    final q = _query.trim().toLowerCase().replaceFirst('@', '');
    if (q.isEmpty) return all;
    return [
      for (final p in all)
        if ((p.displayName ?? '').toLowerCase().contains(q) ||
            (p.username ?? '').toLowerCase().contains(q))
          p,
    ];
  }

  /// A member's whole list puts the friends you share first, under "In
  /// common", then the rest under "Other friends" (2026-12-02), so you
  /// see who you both know and who you could add. The in-common list, and
  /// a list with only one kind, has no headings.
  List<Object> _sections(List<ProfileIdentity> shown) {
    if (widget.mode != MemberFriendsMode.all) return shown;
    final shared = [
      for (final p in shown)
        if (p.relationshipStatus == RelationshipStatus.accepted) p,
    ];
    final others = [
      for (final p in shown)
        if (p.relationshipStatus != RelationshipStatus.accepted) p,
    ];
    if (shared.isEmpty || others.isEmpty) return shown;
    return ['In common', ...shared, 'Other friends', ...others];
  }

  Widget _row(ProfileIdentity p) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FriendProfileScreen(userId: p.id)),
    ),
    child: CommunityIvoryCard(
      padding: const EdgeInsets.symmetric(
        horizontal: CsSpacing.md,
        vertical: CsSpacing.xs,
      ),
      child: IdentityRow(
        label: p.label,
        username: p.username,
        avatarUrl: p.avatarUrl,
        trailing: RelationshipAction(
          status: p.relationshipStatus,
          justSent: _sentTo.contains(p.id),
          onAdd: () => _send(p),
        ),
      ),
    ),
  );

  String get _title => widget.mode == MemberFriendsMode.all
      ? "${widget.ownerName}'s friends"
      : 'Friends in common';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: SafeArea(
        child: FutureBuilder<List<ProfileIdentity>>(
          future: _future,
          builder: (context, snap) {
            final all = snap.data ?? const <ProfileIdentity>[];
            final shown = _filter(all);
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CsSpacing.base,
                      CsSpacing.sm,
                      CsSpacing.base,
                      0,
                    ),
                    child: const Align(
                      alignment: Alignment.centerLeft,
                      child: EditorialBackButton(color: AppColors.ivory),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CsSpacing.pageHorizontal,
                      CsSpacing.lg,
                      CsSpacing.pageHorizontal,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title,
                          style: CsTypography.screenTitle.copyWith(
                            color: AppColors.ivory,
                          ),
                        ),
                        if (snap.hasData) ...[
                          const SizedBox(height: CsSpacing.xs),
                          Text(
                            all.length == 1
                                ? '1 member'
                                : '${all.length} members',
                            style: CsTypography.body.copyWith(
                              color: AppColors.secondaryOnDark,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (all.length > 6)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        CsSpacing.pageHorizontal,
                        CsSpacing.lg,
                        CsSpacing.pageHorizontal,
                        0,
                      ),
                      child: CsSearchField(
                        controller: _searchCtrl,
                        hintText: 'Search by name or username…',
                        onChanged: (v) => setState(() => _query = v),
                        surface: CsSurface.dark,
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: CsSpacing.lg)),
                if (snap.connectionState == ConnectionState.waiting)
                  const SliverToBoxAdapter(
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.secondaryOnDark,
                        strokeWidth: 1.5,
                      ),
                    ),
                  )
                else if (snap.hasError || shown.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CsSpacing.pageHorizontal,
                      ),
                      child: Text(
                        snap.hasError
                            ? 'Could not load this list.'
                            : all.isEmpty
                            ? 'No friends to show yet.'
                            : 'No members found.',
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.secondaryOnDark,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      CsSpacing.pageHorizontal,
                      0,
                      CsSpacing.pageHorizontal,
                      CsSpacing.section,
                    ),
                    sliver: SliverList.list(
                      children: [
                        for (final item in _sections(shown))
                          if (item is String)
                            _SectionHeading(item)
                          else
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: CsSpacing.sm,
                              ),
                              child: _row(item as ProfileIdentity),
                            ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// "In common" or "Other friends" above their part of the list.
class _SectionHeading extends StatelessWidget {
  final String label;
  const _SectionHeading(this.label);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, CsSpacing.md, 0, CsSpacing.sm),
    child: Text(
      label,
      style: CsTypography.bodyMedium.copyWith(color: AppColors.ivory),
    ),
  );
}
