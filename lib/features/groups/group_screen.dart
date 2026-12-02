import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/screen_usage.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/repositories/chapeau_repository.dart';
import '../../data/repositories/group_repository.dart';
import '../../models/booking_window.dart' show monthNames;
import '../../models/group.dart';
import '../community/challenges_screen.dart' show ProgressRing;
import '../friends/friend_profile_screen.dart';
import '../lists/widgets/member_list_tile.dart';
import 'edit_group_sheet.dart';
import 'group_list_screen.dart';
import 'group_post_open.dart';
import 'groups_screen.dart' show GroupMonogram;
import 'invite_friends_sheet.dart';
import 'widgets/group_post_card.dart';

enum GroupTab { shared, lists, challenges, members }

/// One group: what its members shared (newest first), its lists, and its
/// people. Someone invited and not yet in sees the invitation instead,
/// with who is in it, and answers here.
class GroupScreen extends StatefulWidget {
  const GroupScreen({
    super.key,
    required this.groupId,
    this.repository,
    this.chapeaus,
    this.inviteOnOpen = false,
    this.openPost,
  });

  final String groupId;
  final GroupRepository? repository;

  /// For tests: the Chapeau repository the posts read.
  final ChapeauRepository? chapeaus;

  /// A group just made: offer to invite friends straight away.
  final bool inviteOnOpen;

  /// For tests: what tapping a post does. Defaults to [openGroupPost].
  final Future<void> Function(BuildContext context, GroupPost post)? openPost;

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  late final GroupRepository _repo =
      widget.repository ?? GroupRepository(Supabase.instance.client);

  GroupDetail? _group;
  bool _gone = false;
  bool _loadError = false;
  bool _loading = true;

  List<GroupPost> _posts = const [];
  bool _hasMorePosts = false;
  bool _loadingMore = false;
  Map<String, String> _photoUrls = const {};

  List<GroupListSummary> _lists = const [];
  List<GroupChallengeProgress> _challenges = const [];

  GroupTab _tab = GroupTab.shared;

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.group);
    _load().then((_) {
      if (widget.inviteOnOpen && mounted && _group?.isInvite == false) {
        _invite();
      }
    });
  }

  Future<void> _load() async {
    try {
      final group = await _repo.load(widget.groupId);
      if (!mounted) return;
      if (group == null) {
        setState(() {
          _gone = true;
          _loading = false;
        });
        return;
      }
      List<GroupPost> posts = const [];
      List<GroupListSummary> lists = const [];
      List<GroupChallengeProgress> challenges = const [];
      if (!group.isInvite) {
        final results = await Future.wait([
          _repo.feed(group.id),
          _repo.lists(group.id).catchError((Object _) => <GroupListSummary>[]),
          _repo
              .challenges(group.id)
              .catchError((Object _) => <GroupChallengeProgress>[]),
        ]);
        posts = results[0] as List<GroupPost>;
        lists = results[1] as List<GroupListSummary>;
        challenges = results[2] as List<GroupChallengeProgress>;
      }
      if (!mounted) return;
      setState(() {
        _group = group;
        _posts = posts;
        _hasMorePosts = posts.length == GroupRepository.feedPageSize;
        _lists = lists;
        _challenges = challenges;
        _loading = false;
        _loadError = false;
      });
      _resolvePhotos(posts);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = _group == null;
        });
      }
    }
  }

  Future<void> _resolvePhotos(List<GroupPost> posts) async {
    final paths = [
      for (final p in posts) ...p.photoPaths,
    ].where((p) => !_photoUrls.containsKey(p)).toList();
    if (paths.isEmpty) return;
    try {
      final urls = await _repo.photoUrls(paths);
      if (mounted) setState(() => _photoUrls = {..._photoUrls, ...urls});
    } catch (_) {
      // The card falls back to its drawing.
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMorePosts || _posts.isEmpty) return;
    _loadingMore = true;
    try {
      final more = await _repo.feed(
        widget.groupId,
        before: _posts.last.createdAt,
      );
      if (!mounted) return;
      setState(() {
        _posts = [..._posts, ...more];
        _hasMorePosts = more.length == GroupRepository.feedPageSize;
      });
      _resolvePhotos(more);
    } catch (_) {
      // Reaching the end again retries.
    } finally {
      _loadingMore = false;
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      _say(groupErrorMessage(e));
    }
  }

  // ── Actions ──────────────────────────────────────────────────────────

  Future<void> _respond(bool accept) => _run(() async {
    await _repo.respond(widget.groupId, accept: accept);
    if (accept) {
      trackFeatureUsed(AnalyticsEvent.groupInviteAccepted);
      await _load();
    } else if (mounted) {
      Navigator.pop(context);
    }
  });

  Future<void> _invite() async {
    final group = _group;
    if (group == null) return;
    final n = await showInviteFriendsSheet(
      context,
      repository: _repo,
      groupId: group.id,
      alreadyIn: {for (final m in group.members) m.userId},
    );
    if (n == null || !mounted) return;
    _say(
      n == 0
          ? 'Nobody new was invited.'
          : n == 1
          ? 'Invitation sent.'
          : '$n invitations sent.',
    );
    await _load();
  }

  Future<void> _edit() async {
    final group = _group;
    if (group == null) return;
    final draft = await showEditGroupSheet(
      context,
      initial: GroupDraft(name: group.name, description: group.description),
    );
    if (draft == null || !mounted) return;
    await _run(() async {
      await _repo.update(
        group.id,
        name: draft.name,
        description: draft.description,
      );
      await _load();
    });
  }

  Future<void> _toggleMute() async {
    final group = _group;
    if (group == null) return;
    await _run(() async {
      await _repo.setMuted(group.id, !group.muted);
      if (!mounted) return;
      setState(() => _group = group.copyWith(muted: !group.muted));
      _say(
        group.muted
            ? 'You will hear about this group again.'
            : 'Muted. Nothing from this group reaches your notifications.',
      );
    });
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _leave() async {
    final group = _group;
    if (group == null) return;
    final ok = await _confirm(
      'Leave ${group.name}?',
      group.isOwner && group.joined.length > 1
          ? 'What you shared here leaves with you. The member who has been '
                'here longest takes over the group.'
          : 'What you shared here leaves with you.',
      'Leave',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await _repo.leave(group.id);
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _delete() async {
    final group = _group;
    if (group == null) return;
    final ok = await _confirm(
      'Delete ${group.name}?',
      'Everything shared here and every list in it goes, for everyone. '
          'This cannot be undone.',
      'Delete',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await _repo.delete(group.id);
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _removeMember(GroupMember member) async {
    final ok = await _confirm(
      member.isInvited
          ? 'Withdraw the invitation to ${member.name}?'
          : 'Remove ${member.name}?',
      member.isInvited
          ? 'They can be invited again later.'
          : 'What they shared here leaves with them.',
      member.isInvited ? 'Withdraw' : 'Remove',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await _repo.removeMember(widget.groupId, member.userId);
      await _load();
    });
  }

  Future<void> _deletePost(GroupPost post) async {
    final ok = await _confirm(
      'Remove this from the group?',
      'It disappears for everyone in the group.',
      'Remove',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await _repo.deletePost(post.id);
      if (mounted) {
        setState(
          () => _posts = [
            for (final p in _posts)
              if (p.id != post.id) p,
          ],
        );
      }
    });
  }

  Future<void> _openPost(GroupPost post) =>
      (widget.openPost ?? openGroupPost)(context, post);

  void _openMember(String userId) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => FriendProfileScreen(userId: userId),
    ),
  );

  Future<void> _newList() async {
    final draft = await showEditGroupSheet(context, forList: true);
    if (draft == null || !mounted) return;
    await _run(() async {
      final id = await _repo.createList(
        widget.groupId,
        title: draft.name,
        description: draft.description,
      );
      trackFeatureUsed(AnalyticsEvent.groupListCreated);
      if (!mounted) return;
      await _openList(id);
    });
  }

  Future<void> _openList(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GroupListScreen(listId: id, repository: _repo),
      ),
    );
    if (!mounted) return;
    try {
      final lists = await _repo.lists(widget.groupId);
      if (mounted) setState(() => _lists = lists);
    } catch (_) {}
  }

  // ── Build ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: SafeArea(bottom: false, child: _body()),
  );

  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.textOnDark,
          strokeWidth: 1.5,
        ),
      );
    }
    if (_gone || _loadError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(CsSpacing.base, CsSpacing.sm, 0, 0),
            child: EditorialBackButton(),
          ),
          Padding(
            padding: const EdgeInsets.all(CsSpacing.pageHorizontal),
            child: Text(
              _gone
                  ? 'This group is no longer available.'
                  : 'This group could not be loaded. Please try again.',
              style: CsTypography.body.copyWith(color: AppColors.textOnDark),
            ),
          ),
        ],
      );
    }
    final group = _group!;
    if (group.isInvite) return _invitation(group);
    return RefreshIndicator(
      color: AppColors.textOnDark,
      backgroundColor: AppColors.forestGreen,
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.only(bottom: floatingNavClearance(context)),
        children: [
          _topBar(group),
          _header(group),
          _tabs(),
          const SizedBox(height: CsSpacing.lg),
          ...switch (_tab) {
            GroupTab.shared => _sharedTab(),
            GroupTab.lists => _listsTab(),
            GroupTab.challenges => _challengesTab(),
            GroupTab.members => _membersTab(group),
          },
        ],
      ),
    );
  }

  Widget _topBar(GroupDetail group) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CsSpacing.base,
      CsSpacing.sm,
      CsSpacing.sm,
      0,
    ),
    child: Row(
      children: [
        const EditorialBackButton(),
        const Spacer(),
        IconButton(
          tooltip: 'Invite friends',
          onPressed: _invite,
          icon: const Icon(Icons.person_add_alt_rounded, size: 22),
          color: AppColors.textOnDark,
        ),
        PopupMenuButton<String>(
          tooltip: 'More',
          icon: const Icon(Icons.more_horiz_rounded),
          iconColor: AppColors.textOnDark,
          color: AppColors.card,
          onSelected: (value) => switch (value) {
            'invite' => _invite(),
            'mute' => _toggleMute(),
            'edit' => _edit(),
            'leave' => _leave(),
            'delete' => _delete(),
            _ => null,
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'invite', child: Text('Invite friends')),
            PopupMenuItem(
              value: 'mute',
              child: Text(group.muted ? 'Unmute' : 'Mute notifications'),
            ),
            if (group.isOwner)
              const PopupMenuItem(value: 'edit', child: Text('Edit group')),
            const PopupMenuItem(value: 'leave', child: Text('Leave group')),
            if (group.isOwner)
              const PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Delete group',
                  style: TextStyle(color: AppColors.error),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _header(GroupDetail group) {
    final names = group.joined.map((m) => m.name).toList();
    final meta = [
      membersLabel(names.length),
      if (group.muted) 'Muted',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.lg,
        CsSpacing.pageHorizontal,
        CsSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            group.name,
            style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
          ),
          if (group.description != null &&
              group.description!.trim().isNotEmpty) ...[
            const SizedBox(height: CsSpacing.xs),
            Text(
              group.description!,
              style: CsTypography.body.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
          ],
          const SizedBox(height: CsSpacing.sm),
          Text(
            meta,
            style: CsTypography.metadata.copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: CsSpacing.pageHorizontal),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final t in GroupTab.values) ...[
              _TabLabel(
                label: switch (t) {
                  GroupTab.shared => 'Shared',
                  GroupTab.lists => 'Lists',
                  GroupTab.challenges => 'Challenges',
                  GroupTab.members => 'Members',
                },
                selected: _tab == t,
                onTap: () => setState(() => _tab = t),
              ),
              const SizedBox(width: CsSpacing.lg),
            ],
          ],
        ),
        Container(
          height: 1,
          color: AppColors.secondaryOnDark.withValues(alpha: 0.25),
        ),
      ],
    ),
  );

  static const _pad = EdgeInsets.symmetric(
    horizontal: CsSpacing.pageHorizontal,
  );

  List<Widget> _sharedTab() {
    if (_posts.isEmpty) {
      return [
        Padding(
          padding: _pad,
          child: Text(
            'Nothing shared yet. Open a restaurant, hotel, event, one of your '
            'visits or a wine in your Cellar and choose Share to a group.',
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        ),
      ];
    }
    return [
      for (final post in _posts)
        Padding(
          padding: _pad,
          child: GroupPostCard(
            post: post,
            photoUrls: _photoUrls,
            chapeaus: widget.chapeaus,
            onOpen: () => _openPost(post),
            onTapAuthor: () => _openMember(post.authorId),
            onDelete: post.canDelete ? () => _deletePost(post) : null,
          ),
        ),
      if (_hasMorePosts) _LoadMore(onVisible: _loadMore),
    ];
  }

  List<Widget> _listsTab() => [
    Padding(
      padding: _pad,
      child: Text(
        'Lists everyone in the group can add to.',
        style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
      ),
    ),
    const SizedBox(height: CsSpacing.md),
    for (final list in _lists)
      Padding(
        padding: _pad,
        child: MemberListTile(
          list: list.asMemberList,
          onTap: () => _openList(list.id),
        ),
      ),
    Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.sm,
        CsSpacing.pageHorizontal,
        0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _newList,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.ivory,
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text('New list'),
        ),
      ),
    ),
  ];

  // Challenges the group reaches together (20261102320000). Only visits
  // shared here count, so the line above the list says how to take part.
  List<Widget> _challengesTab() {
    final items = [
      for (final c in _challenges)
        if (c.target != null) c,
    ];
    return [
      Padding(
        padding: _pad,
        child: Text(
          'Reached together. Every visit shared here counts, by its date.',
          style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
        ),
      ),
      const SizedBox(height: CsSpacing.md),
      if (items.isEmpty)
        Padding(
          padding: _pad,
          child: Text(
            'Group challenges will appear here.',
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        )
      else
        for (final c in items)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.sm,
              CsSpacing.pageHorizontal,
              CsSpacing.sm,
            ),
            child: Row(
              children: [
                ProgressRing(progress: c.progress, target: c.target!, size: 52),
                const SizedBox(width: CsSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.challenge.title,
                        style: CsTypography.bodyMedium.copyWith(
                          color: AppColors.ivory,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        c.challenge.description,
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.secondaryOnDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        c.completedOn == null
                            ? c.challenge.periodLabel
                            : 'Done together on ${c.completedOn!.day} '
                                  '${monthNames[c.completedOn!.month - 1]}',
                        style: CsTypography.metadata.copyWith(
                          color: c.completed
                              ? AppColors.terracottaOnDark
                              : AppColors.secondaryOnDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
    ];
  }

  List<Widget> _membersTab(GroupDetail group) => [
    for (final m in group.members)
      Padding(
        padding: _pad,
        child: _MemberRow(
          member: m,
          onTap: () => _openMember(m.userId),
          onRemove: group.isOwner && !m.isOwner ? () => _removeMember(m) : null,
        ),
      ),
    Padding(
      padding: const EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        CsSpacing.sm,
        CsSpacing.pageHorizontal,
        0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _invite,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.ivory,
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(Icons.person_add_alt_rounded, size: 20),
          label: const Text('Invite friends'),
        ),
      ),
    ),
  ];

  Widget _invitation(GroupDetail group) => ListView(
    padding: EdgeInsets.only(bottom: floatingNavClearance(context)),
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(CsSpacing.base, CsSpacing.sm, 0, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: EditorialBackButton(),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(CsSpacing.pageHorizontal),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GroupMonogram(name: group.name, size: 56),
            const SizedBox(height: CsSpacing.lg),
            Text(
              '${group.invitedByName ?? 'A friend'} invited you to',
              style: CsTypography.body.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
            const SizedBox(height: CsSpacing.xs),
            Text(
              group.name,
              style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
            ),
            if (group.description != null &&
                group.description!.trim().isNotEmpty) ...[
              const SizedBox(height: CsSpacing.sm),
              Text(
                group.description!,
                style: CsTypography.body.copyWith(color: AppColors.textOnDark),
              ),
            ],
            const SizedBox(height: CsSpacing.lg),
            Text(
              'IN THE GROUP',
              style: CsTypography.eyebrow.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
            const SizedBox(height: CsSpacing.xs),
            Text(
              group.joined.map((m) => m.name).join(', '),
              style: CsTypography.body.copyWith(color: AppColors.textOnDark),
            ),
            const SizedBox(height: CsSpacing.lg),
            Text(
              'Members see what is shared in the group: places, events, '
              'evenings and wines, and the group\'s lists. Nothing of yours '
              'enters it unless you share it.',
              style: CsTypography.metadata.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
            const SizedBox(height: CsSpacing.xl),
            Row(
              children: [
                FilledButton(
                  onPressed: () => _respond(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ivory,
                    foregroundColor: AppColors.forestGreen,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Join the group'),
                ),
                const SizedBox(width: CsSpacing.lg),
                TextButton(
                  onPressed: () => _respond(false),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.secondaryOnDark,
                  ),
                  child: const Text('Decline'),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class _TabLabel extends StatelessWidget {
  const _TabLabel({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.ivory : Colors.transparent,
              width: 1.5,
            ),
          ),
        ),
        child: Text(
          label,
          style: CsTypography.bodyMedium.copyWith(
            color: selected ? AppColors.ivory : AppColors.secondaryOnDark,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    ),
  );
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.onTap, this.onRemove});

  final GroupMember member;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final meta = member.isOwner
        ? 'Runs the group'
        : member.isInvited
        ? 'Invited'
        : null;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.name,
                    style: CsTypography.bodyMedium.copyWith(
                      color: member.isInvited
                          ? AppColors.secondaryOnDark
                          : AppColors.ivory,
                    ),
                  ),
                  if (meta != null)
                    Text(
                      meta,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.secondaryOnDark,
                      ),
                    ),
                ],
              ),
            ),
            if (onRemove != null)
              IconButton(
                tooltip: member.isInvited ? 'Withdraw invitation' : 'Remove',
                onPressed: onRemove,
                icon: const Icon(Icons.close_rounded, size: 18),
                color: AppColors.secondaryOnDark,
              ),
          ],
        ),
      ),
    );
  }
}

/// The end of a feed with older posts: asks for the next page as soon as
/// it is built and shows a quiet spinner meanwhile.
class _LoadMore extends StatefulWidget {
  const _LoadMore({required this.onVisible});
  final Future<void> Function() onVisible;

  @override
  State<_LoadMore> createState() => _LoadMoreState();
}

class _LoadMoreState extends State<_LoadMore> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onVisible());
  }

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: CsSpacing.md),
    child: Center(
      child: SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(
          color: AppColors.textOnDark,
          strokeWidth: 1.5,
        ),
      ),
    ),
  );
}
