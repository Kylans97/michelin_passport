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
import '../../data/repositories/group_repository.dart';
import '../../models/group.dart';
import 'edit_group_sheet.dart';
import 'group_screen.dart';

/// Your groups: open invitations first, then the groups you are in,
/// most recent activity first. Reached from Community, Friends.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key, this.repository, this.embedded = false});

  final GroupRepository? repository;

  /// Inside Community's Groups tab: no Scaffold, back button or page
  /// title, which the Community screen already shows; a "New group"
  /// button takes the place of the + in the top bar.
  final bool embedded;

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late final GroupRepository _repo =
      widget.repository ?? GroupRepository(Supabase.instance.client);

  List<GroupSummary>? _groups;
  bool _loadError = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.groups);
    _load();
  }

  Future<void> _load() async {
    try {
      final groups = await _repo.myGroups();
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _loadError = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = _groups == null);
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _create() async {
    if (_busy) return;
    final draft = await showEditGroupSheet(context);
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final id = await _repo.create(
        name: draft.name,
        description: draft.description,
      );
      trackFeatureUsed(AnalyticsEvent.groupCreated);
      if (!mounted) return;
      await _open(id, inviteOnOpen: true);
    } catch (e) {
      _say(groupErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respond(GroupSummary g, {required bool accept}) async {
    try {
      await _repo.respond(g.id, accept: accept);
      if (accept) trackFeatureUsed(AnalyticsEvent.groupInviteAccepted);
      if (accept && mounted) {
        await _open(g.id);
        return;
      }
    } catch (e) {
      _say(groupErrorMessage(e));
    }
    await _load();
  }

  Future<void> _open(String id, {bool inviteOnOpen = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(
          groupId: id,
          repository: _repo,
          inviteOnOpen: inviteOnOpen,
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) =>
      widget.embedded ? _embeddedList() : _standalone();

  Widget _intro() => Text(
    'Small circles of friends. Share places, evenings and wines, '
    'and keep lists together. Only members see what is shared.',
    style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
  );

  Widget _embeddedList() => RefreshIndicator(
    color: AppColors.textOnDark,
    backgroundColor: AppColors.forestGreen,
    onRefresh: _load,
    child: ListView(
      padding: EdgeInsets.only(
        top: CsSpacing.lg,
        bottom: floatingNavClearance(context),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CsSpacing.pageHorizontal,
          ),
          child: _intro(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal - 8,
            CsSpacing.sm,
            CsSpacing.pageHorizontal,
            CsSpacing.md,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _groups == null ? null : _create,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('New group'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textOnDark,
              ),
            ),
          ),
        ),
        ..._body(),
      ],
    ),
  );

  Widget _standalone() => Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.textOnDark,
        backgroundColor: AppColors.forestGreen,
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.only(bottom: floatingNavClearance(context)),
          children: [
            Padding(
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
                    tooltip: 'New group',
                    onPressed: _groups == null ? null : _create,
                    icon: const Icon(Icons.add_rounded, size: 26),
                    color: AppColors.textOnDark,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.lg,
                CsSpacing.pageHorizontal,
                CsSpacing.xs,
              ),
              child: Text(
                'Groups',
                style: CsTypography.screenTitle.copyWith(
                  color: AppColors.ivory,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                0,
                CsSpacing.pageHorizontal,
                CsSpacing.lg,
              ),
              child: _intro(),
            ),
            ..._body(),
          ],
        ),
      ),
    ),
  );

  List<Widget> _body() {
    const pad = EdgeInsets.symmetric(horizontal: CsSpacing.pageHorizontal);
    if (_loadError) {
      return [
        Padding(
          padding: pad,
          child: Text(
            'Your groups could not be loaded. Pull to try again.',
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        ),
      ];
    }
    final groups = _groups;
    if (groups == null) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: CsSpacing.xl),
          child: Center(
            child: CircularProgressIndicator(
              color: AppColors.textOnDark,
              strokeWidth: 1.5,
            ),
          ),
        ),
      ];
    }
    final invites = [
      for (final g in groups)
        if (g.isInvite) g,
    ];
    final mine = [
      for (final g in groups)
        if (!g.isInvite) g,
    ];
    return [
      if (invites.isNotEmpty) ...[
        const _Eyebrow('INVITATIONS'),
        for (final g in invites)
          Padding(
            padding: pad,
            child: GroupInviteTile(
              group: g,
              onOpen: () => _open(g.id),
              onAccept: () => _respond(g, accept: true),
              onDecline: () => _respond(g, accept: false),
            ),
          ),
        const SizedBox(height: CsSpacing.lg),
      ],
      if (mine.isEmpty)
        Padding(
          padding: pad,
          child: Text(
            widget.embedded
                ? 'No groups yet. Start one, then invite your friends.'
                : 'No groups yet. Start one with +, then invite your friends.',
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        )
      else ...[
        if (invites.isNotEmpty) const _Eyebrow('YOUR GROUPS'),
        for (final g in mine)
          Padding(
            padding: pad,
            child: GroupTile(group: g, onTap: () => _open(g.id)),
          ),
      ],
    ];
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CsSpacing.pageHorizontal,
      0,
      CsSpacing.pageHorizontal,
      CsSpacing.sm,
    ),
    child: Text(
      label,
      style: CsTypography.eyebrow.copyWith(color: AppColors.secondaryOnDark),
    ),
  );
}

/// The group's initial in a quiet ring, in place of a photo.
class GroupMonogram extends StatelessWidget {
  const GroupMonogram({super.key, required this.name, this.size = 44});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter = trimmed.isEmpty
        ? '·'
        : trimmed.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.secondaryOnDark, width: 1),
      ),
      child: Text(
        letter,
        style: CsTypography.placeTitle.copyWith(
          color: AppColors.ivory,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}

/// One group in the list: its initial, name, and how many members.
class GroupTile extends StatelessWidget {
  const GroupTile({super.key, required this.group, required this.onTap});

  final GroupSummary group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meta = [
      membersLabel(group.memberCount),
      if (group.muted) 'Muted',
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
        child: Row(
          children: [
            GroupMonogram(name: group.name),
            const SizedBox(width: CsSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CsTypography.bodyMedium.copyWith(
                      color: AppColors.ivory,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.secondaryOnDark,
            ),
          ],
        ),
      ),
    );
  }
}

/// An open invitation: who sent it, and the answer right there.
class GroupInviteTile extends StatelessWidget {
  const GroupInviteTile({
    super.key,
    required this.group,
    required this.onOpen,
    required this.onAccept,
    required this.onDecline,
  });

  final GroupSummary group;
  final VoidCallback onOpen;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onOpen,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GroupMonogram(name: group.name),
          const SizedBox(width: CsSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  style: CsTypography.bodyMedium.copyWith(
                    color: AppColors.ivory,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${group.invitedByName ?? 'A friend'} invited you',
                  style: CsTypography.metadata.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: onAccept,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.ivory,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Join'),
                    ),
                    const SizedBox(width: CsSpacing.lg),
                    TextButton(
                      onPressed: onDecline,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondaryOnDark,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Decline'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
