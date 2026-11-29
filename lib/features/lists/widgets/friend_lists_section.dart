import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../data/repositories/member_list_repository.dart';
import '../../../models/member_list.dart';
import '../member_list_screen.dart';
import 'member_list_tile.dart';

/// A friend's lists on their profile: the ones they share with friends
/// or by link, and only those with something on them. Loads itself and
/// shows nothing at all when there are none, or when loading fails.
class FriendListsSection extends StatefulWidget {
  const FriendListsSection({
    super.key,
    required this.ownerId,
    required this.friendName,
    this.repository,
  });

  final String ownerId;
  final String friendName;
  final MemberListRepository? repository;

  @override
  State<FriendListsSection> createState() => _FriendListsSectionState();
}

class _FriendListsSectionState extends State<FriendListsSection> {
  MemberListRepository? _repo;
  List<MemberListSummary> _lists = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = _repo ??=
          widget.repository ?? MemberListRepository(Supabase.instance.client);
      final lists = await repo.listsOf(widget.ownerId);
      if (mounted) setState(() => _lists = lists);
    } catch (_) {
      // Lists are an extra on the profile: without them it is complete.
    }
  }

  Future<void> _open(MemberListSummary list) async {
    await Navigator.push(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => MemberListScreen(listId: list.id, repository: _repo),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_lists.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: CsSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${widget.friendName.toUpperCase()}'S LISTS",
            style: CsTypography.editorialLabel().copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
          const SizedBox(height: CsSpacing.xs),
          for (final list in _lists)
            MemberListTile(list: list, onTap: () => _open(list)),
        ],
      ),
    );
  }
}
