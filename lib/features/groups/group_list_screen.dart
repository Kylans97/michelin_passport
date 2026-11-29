import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/screen_usage.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/wishlist_repository.dart';
import '../../models/group.dart';
import '../../models/member_list.dart';
import '../../models/passport_venue.dart';
import '../friends/widgets/friend_profile_venue_picker_sheet.dart';
import '../lists/edit_member_list_sheet.dart' show showMemberListNoteSheet;
import '../lists/member_list_screen.dart' show openMemberListEntry;
import '../lists/widgets/member_list_entry_card.dart';
import '../lists/widgets/member_list_tile.dart';
import 'edit_group_sheet.dart';

/// A list kept in a group. Every member adds and removes places; each
/// place says who added it, and its note is changed by whoever added it.
/// Whoever started the list, or the group's creator, renames or deletes it.
class GroupListScreen extends StatefulWidget {
  const GroupListScreen({
    super.key,
    required this.listId,
    this.repository,
    this.pickVenue,
    this.openEntry,
  });

  final String listId;
  final GroupRepository? repository;

  /// For tests: picking a place to add.
  final Future<PassportVenue?> Function(BuildContext context)? pickVenue;

  /// For tests: opening a place.
  final Future<void> Function(BuildContext context, MemberListEntry entry)?
  openEntry;

  @override
  State<GroupListScreen> createState() => _GroupListScreenState();
}

class _GroupListScreenState extends State<GroupListScreen> {
  late final GroupRepository _repo =
      widget.repository ?? GroupRepository(Supabase.instance.client);

  GroupListDetail? _list;
  bool _loading = true;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _repo.loadList(widget.listId);
      if (!mounted) return;
      setState(() {
        _list = list;
        _gone = list == null;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _gone = _list == null;
        });
      }
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<PassportVenue?> _defaultPick(BuildContext context) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    var mine = const <PassportVenue>[];
    if (userId != null) {
      try {
        mine = await WishlistRepository(
          Supabase.instance.client,
        ).loadWishlistVenues(userId);
      } catch (_) {}
    }
    if (!context.mounted) return null;
    return showVenuePickerSheet(
      context,
      sharedWishlist: const [],
      myWishlist: mine,
    );
  }

  Future<void> _addPlace() async {
    final list = _list;
    if (list == null) return;
    final venue = await (widget.pickVenue ?? _defaultPick)(context);
    if (venue == null || !mounted) return;
    final (type, id) = switch (venue) {
      RestaurantVenue(:final restaurant) => ('restaurant', restaurant.id),
      HotelVenue(:final hotel) => ('hotel', hotel.id),
    };
    if (list.entries.any(
      (e) => e.entry.entityType == type && e.entry.entityId == id,
    )) {
      _say('Already on this list.');
      return;
    }
    try {
      await _repo.addEntry(listId: list.id, entityType: type, entityId: id);
      trackFeatureUsed(AnalyticsEvent.groupListEntryAdded);
      await _load();
    } catch (e) {
      _say(groupErrorMessage(e));
    }
  }

  Future<void> _entryActions(GroupListEntry e) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.warmWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (e.canEditNote)
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: Text(e.entry.note == null ? 'Add a note' : 'Edit note'),
                onTap: () => Navigator.pop(sheetContext, 'note'),
              ),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline_rounded),
              title: const Text('Remove from list'),
              onTap: () => Navigator.pop(sheetContext, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'note') await _editNote(e);
    if (choice == 'remove') await _remove(e);
  }

  Future<void> _editNote(GroupListEntry e) async {
    final note = await showMemberListNoteSheet(
      context,
      venueName: e.entry.name,
      initial: e.entry.note,
    );
    if (note == null || !mounted) return;
    try {
      await _repo.setNote(e.entry.id, note);
      if (!mounted) return;
      setState(() {
        _list = _list!.copyWith(
          entries: [
            for (final x in _list!.entries)
              x.entry.id == e.entry.id ? x.withNote(note) : x,
          ],
        );
      });
    } catch (err) {
      _say(groupErrorMessage(err));
    }
  }

  Future<void> _remove(GroupListEntry e) async {
    final before = _list!;
    setState(() {
      _list = before.copyWith(
        entries: [
          for (final x in before.entries)
            if (x.entry.id != e.entry.id) x,
        ],
      );
    });
    try {
      await _repo.removeEntry(e.entry.id);
    } catch (err) {
      if (!mounted) return;
      setState(() => _list = before);
      _say(groupErrorMessage(err));
    }
  }

  Future<void> _manage() async {
    final list = _list;
    if (list == null) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.warmWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit list'),
              onTap: () => Navigator.pop(sheetContext, 'edit'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.error,
              ),
              title: const Text(
                'Delete list',
                style: TextStyle(color: AppColors.error),
              ),
              onTap: () => Navigator.pop(sheetContext, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'edit') {
      final draft = await showEditGroupSheet(
        context,
        forList: true,
        initial: GroupDraft(name: list.title, description: list.description),
      );
      if (draft == null || !mounted) return;
      try {
        await _repo.renameList(
          list.id,
          title: draft.name,
          description: draft.description,
        );
        await _load();
      } catch (e) {
        _say(groupErrorMessage(e));
      }
    }
    if (choice == 'delete' && mounted) {
      final ok =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text('Delete ${list.title}?'),
              content: const Text(
                'The list goes for everyone in the group. This cannot be undone.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  child: const Text('Delete'),
                ),
              ],
            ),
          ) ??
          false;
      if (!ok || !mounted) return;
      try {
        await _repo.deleteList(list.id);
        if (mounted) Navigator.pop(context);
      } catch (e) {
        _say(groupErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.deepGreen,
    body: SafeArea(
      bottom: false,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.textOnDark,
                strokeWidth: 1.5,
              ),
            )
          : RefreshIndicator(
              color: AppColors.textOnDark,
              backgroundColor: AppColors.forestGreen,
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.only(bottom: floatingNavClearance(context)),
                children: _children(),
              ),
            ),
    ),
  );

  List<Widget> _children() {
    const pad = EdgeInsets.symmetric(horizontal: CsSpacing.pageHorizontal);
    final list = _list;
    final top = Padding(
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
          if (list != null)
            IconButton(
              tooltip: 'Add a place',
              onPressed: _addPlace,
              icon: const Icon(Icons.add_rounded, size: 26),
              color: AppColors.textOnDark,
            ),
          if (list?.canManage == true)
            IconButton(
              tooltip: 'Edit or delete',
              onPressed: _manage,
              icon: const Icon(Icons.more_horiz_rounded),
              color: AppColors.textOnDark,
            ),
        ],
      ),
    );
    if (_gone || list == null) {
      return [
        top,
        Padding(
          padding: const EdgeInsets.all(CsSpacing.pageHorizontal),
          child: Text(
            'This list is no longer available.',
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        ),
      ];
    }
    return [
      top,
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.lg,
          CsSpacing.pageHorizontal,
          CsSpacing.xs,
        ),
        child: Text(
          list.title,
          style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
        ),
      ),
      if (list.description != null && list.description!.trim().isNotEmpty)
        Padding(
          padding: pad,
          child: Text(
            list.description!,
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.xs,
          CsSpacing.pageHorizontal,
          CsSpacing.lg,
        ),
        child: Text(
          [
            MemberListTile.placesLabel(list.entries.length),
            if (list.ownerName != null) 'started by ${list.ownerName}',
          ].join(', '),
          style: CsTypography.metadata.copyWith(
            color: AppColors.secondaryOnDark,
          ),
        ),
      ),
      if (list.entries.isEmpty)
        Padding(
          padding: pad,
          child: Text(
            'No places yet. Add one with +.',
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        ),
      for (final e in list.entries)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            0,
            CsSpacing.pageHorizontal,
            CsSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MemberListEntryCard(
                entry: e.entry,
                onTap: () =>
                    (widget.openEntry ?? openMemberListEntry)(context, e.entry),
                onMore: () => _entryActions(e),
              ),
              const SizedBox(height: CsSpacing.xs),
              Text(
                e.addedByLabel,
                style: CsTypography.metadata.copyWith(
                  color: AppColors.secondaryOnDark,
                ),
              ),
            ],
          ),
        ),
    ];
  }
}
