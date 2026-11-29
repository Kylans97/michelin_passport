import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../data/repositories/group_repository.dart';
import '../../../models/group.dart';
import '../../groups/group_screen.dart';
import '../../groups/groups_screen.dart';
import 'community_shared.dart';

/// Community → Friends: the member's groups (20261102130000), a few at a
/// time, with open invitations first, and the way to all of them or to
/// start one. Nothing on a server without groups.
class GroupsPreview extends StatefulWidget {
  const GroupsPreview({super.key, this.repository});

  final GroupRepository? repository;

  @override
  State<GroupsPreview> createState() => _GroupsPreviewState();
}

class _GroupsPreviewState extends State<GroupsPreview> {
  static const _previewCount = 3;

  // Null without a Supabase client (a widget test): nothing is shown.
  late final GroupRepository? _repo = widget.repository ?? _defaultRepo();

  static GroupRepository? _defaultRepo() {
    try {
      return GroupRepository(Supabase.instance.client);
    } catch (_) {
      return null;
    }
  }

  // Null: not loaded, or the server has no groups yet.
  List<GroupSummary>? _groups;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = _repo;
    if (repo == null) return;
    try {
      final groups = await repo.myGroups();
      if (mounted) setState(() => _groups = groups);
    } catch (_) {
      // Before the migration, or offline: the section stays out.
    }
  }

  Future<void> _openAll() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GroupsScreen(repository: widget.repository),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _open(GroupSummary g) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(groupId: g.id, repository: _repo),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    if (groups == null) return const SizedBox.shrink();
    final invites = groups.where((g) => g.isInvite).length;
    final shown = groups.take(_previewCount).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: CsSpacing.section),
        CommunitySectionTitle('Groups'),
        const SizedBox(height: CsSpacing.sm),
        if (groups.isEmpty)
          Text(
            'Share places, evenings and wines with a few friends, and keep '
            'lists together.',
            style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
          ),
        if (invites > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: CsSpacing.xs),
            child: Text(
              invites == 1
                  ? 'You have an invitation to a group.'
                  : 'You have $invites invitations to groups.',
              style: CsTypography.metadata.copyWith(
                color: AppColors.terracottaOnDark,
              ),
            ),
          ),
        for (final g in shown)
          GroupTile(group: g, onTap: g.isInvite ? _openAll : () => _open(g)),
        const SizedBox(height: CsSpacing.xs),
        CommunityActionLink(
          label: groups.isEmpty
              ? 'Start a group'
              : groups.length > _previewCount
              ? 'All ${groups.length} groups'
              : 'Your groups',
          onTap: _openAll,
        ),
      ],
    );
  }
}
