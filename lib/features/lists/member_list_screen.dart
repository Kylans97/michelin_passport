import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/repositories/hotel_repository.dart';
import '../../data/repositories/member_list_repository.dart';
import '../../data/repositories/restaurant_repository.dart';
import '../../data/repositories/wishlist_repository.dart';
import '../../models/member_list.dart';
import '../../models/passport_venue.dart';
import '../friends/friend_profile_screen.dart';
import '../friends/widgets/friend_profile_venue_picker_sheet.dart';
import '../hotels/hotel_detail_screen.dart';
import '../restaurants/restaurant_detail_screen.dart';
import 'edit_member_list_sheet.dart';
import 'share_member_list.dart';
import 'widgets/member_list_entry_card.dart';
import 'widgets/member_list_tile.dart';

/// Picks a venue to add; returns it, or null when dismissed. The default
/// is the same picker "Plan a dinner" uses: the wishlist first, then the
/// catalogue search.
typedef MemberListVenuePicker =
    Future<PassportVenue?> Function(BuildContext context);

/// One list: the member's own (edit, reorder, notes, share, add places)
/// or someone else's (follow, save a copy). Opened by id, or by the
/// token of a mantelier.app/l/ link.
class MemberListScreen extends StatefulWidget {
  const MemberListScreen({
    super.key,
    this.listId,
    this.token,
    this.repository,
    this.openEntry,
    this.pickVenue,
  }) : assert(listId != null || token != null);

  final String? listId;
  final String? token;
  final MemberListRepository? repository;

  /// Opens an entry's page. Defaults to the restaurant or hotel page.
  final Future<void> Function(BuildContext context, MemberListEntry entry)?
  openEntry;

  final MemberListVenuePicker? pickVenue;

  @override
  State<MemberListScreen> createState() => _MemberListScreenState();
}

class _MemberListScreenState extends State<MemberListScreen> {
  late final MemberListRepository _repo =
      widget.repository ?? MemberListRepository(Supabase.instance.client);

  MemberListDetail? _list;
  bool _loading = true;
  bool _loadError = false;
  bool _reordering = false;
  bool _busy = false;

  /// Whether anything changed that the screen behind should reload for.
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.memberList);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _list == null;
      _loadError = false;
    });
    try {
      final list = await _repo.load(
        id: _list?.id ?? widget.listId,
        token: _list == null ? widget.token : null,
      );
      if (!mounted) return;
      setState(() {
        _list = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = true;
      });
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String _messageOf(Object e) => e is PostgrestException
      ? e.message
      : 'Something went wrong. Please try again.';

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) _say(_messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── Owner ──────────────────────────────────────────────────────────────

  Future<void> _edit() async {
    final list = _list!;
    final draft = await showEditMemberListSheet(
      context,
      initial: MemberListDraft(
        title: list.title,
        description: list.description,
        visibility: list.visibility ?? MemberListVisibility.private,
      ),
    );
    if (draft == null || !mounted) return;
    await _run(() async {
      await _repo.update(
        list.id,
        title: draft.title,
        description: draft.description,
        visibility: draft.visibility,
      );
      _changed = true;
      setState(() {
        _list = list.copyWith(
          title: draft.title,
          description: draft.description,
          clearDescription: draft.description == null,
          visibility: draft.visibility,
        );
      });
    });
  }

  Future<void> _share() async {
    final list = _list!;
    await _run(() async {
      final now = await shareMemberList(context, list: list, repository: _repo);
      if (now != null && mounted) {
        _changed = true;
        setState(() => _list = now);
      }
    });
  }

  Future<void> _resetLink() async {
    final ok = await _confirm(
      title: 'Make a new link?',
      body:
          'The link you sent before stops working, also for anyone who '
          'followed the list through it. Your friends keep seeing the list.',
      action: 'New link',
    );
    if (ok != true) return;
    await _run(() async {
      final token = await _repo.resetLink(_list!.id);
      if (!mounted) return;
      setState(() => _list = _list!.copyWith(shareToken: token));
      _say('New link made. Share it again to send it.');
    });
  }

  Future<void> _delete() async {
    final ok = await _confirm(
      title: 'Delete this list?',
      body:
          'The list and your notes are gone for good, also for anyone who '
          'follows it. Copies others saved stay theirs.',
      action: 'Delete',
    );
    if (ok != true) return;
    await _run(() async {
      await _repo.delete(_list!.id);
      if (mounted) Navigator.pop(context, true);
    });
  }

  Future<bool?> _confirm({
    required String title,
    required String body,
    required String action,
  }) => showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.warmWhite,
      title: Text(title, style: CsTypography.sectionTitle),
      content: Text(body, style: CsTypography.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(action),
        ),
      ],
    ),
  );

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
    final venue = await (widget.pickVenue ?? _defaultPick)(context);
    if (venue == null || !mounted) return;
    final (type, id) = switch (venue) {
      RestaurantVenue(:final restaurant) => ('restaurant', restaurant.id),
      HotelVenue(:final hotel) => ('hotel', hotel.id),
    };
    if (_list!.entries.any((e) => e.entityType == type && e.entityId == id)) {
      _say('Already on this list.');
      return;
    }
    await _run(() async {
      await _repo.addEntry(listId: _list!.id, entityType: type, entityId: id);
      _changed = true;
      await _load();
    });
  }

  Future<void> _entryActions(MemberListEntry entry) async {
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
              leading: const Icon(Icons.edit_note_rounded),
              title: Text(entry.note == null ? 'Add a note' : 'Edit note'),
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
    if (choice == 'note') await _editNote(entry);
    if (choice == 'remove') await _removeEntry(entry);
  }

  Future<void> _editNote(MemberListEntry entry) async {
    final note = await showMemberListNoteSheet(
      context,
      venueName: entry.name,
      initial: entry.note,
    );
    if (note == null || !mounted) return;
    await _run(() async {
      await _repo.setNote(entry.id, note);
      _changed = true;
      setState(() {
        _list = _list!.copyWith(
          entries: [
            for (final e in _list!.entries)
              e.id == entry.id ? e.withNote(note) : e,
          ],
        );
      });
    });
  }

  Future<void> _removeEntry(MemberListEntry entry) async {
    final before = _list!;
    setState(() {
      _list = before.copyWith(
        entries: [
          for (final e in before.entries)
            if (e.id != entry.id) e,
        ],
      );
    });
    try {
      await _repo.removeEntryById(entry.id);
      _changed = true;
    } catch (e) {
      if (!mounted) return;
      setState(() => _list = before);
      _say(_messageOf(e));
    }
  }

  // onReorderItem gives the index after the item was taken out.
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final before = _list!;
    final entries = List.of(before.entries);
    entries.insert(newIndex, entries.removeAt(oldIndex));
    setState(() => _list = before.copyWith(entries: entries));
    try {
      await _repo.reorder(before.id, [for (final e in entries) e.id]);
      _changed = true;
    } catch (e) {
      if (!mounted) return;
      setState(() => _list = before);
      _say(_messageOf(e));
    }
  }

  // ── Someone else's ─────────────────────────────────────────────────────

  Future<void> _toggleFollow() async {
    final list = _list!;
    await _run(() async {
      if (list.isFollowing) {
        await _repo.unfollow(list.id);
      } else {
        await _repo.follow(list.id, token: widget.token);
      }
      _changed = true;
      if (mounted) {
        setState(() => _list = list.copyWith(isFollowing: !list.isFollowing));
      }
    });
  }

  Future<void> _saveCopy() async {
    final list = _list!;
    await _run(() async {
      final id = await _repo.copy(list.id, token: widget.token);
      if (!mounted) return;
      _changed = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Saved as your own list. Only you see it.'),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MemberListScreen(listId: id, repository: _repo),
              ),
            ),
          ),
        ),
      );
    });
  }

  Future<void> _openOwner() async {
    final ownerId = _list?.ownerId;
    if (ownerId == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => FriendProfileScreen(userId: ownerId),
      ),
    );
  }

  Future<void> _open(MemberListEntry entry) async {
    if (_reordering) return;
    final open = widget.openEntry ?? openMemberListEntry;
    await open(context, entry);
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) Navigator.pop(context, _changed);
    },
    child: Scaffold(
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
            : _loadError
            ? _Message(
                text: 'The list could not be loaded.',
                action: 'Try again',
                onAction: _load,
              )
            : _list == null
            ? const _Message(
                text: 'This list is not shared with you, or no longer exists.',
              )
            : _content(_list!),
      ),
    ),
  );

  Widget _topBar(MemberListDetail list) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CsSpacing.base,
      CsSpacing.sm,
      CsSpacing.sm,
      0,
    ),
    child: Row(
      children: [
        EditorialBackButton(onTap: () => Navigator.pop(context, _changed)),
        const Spacer(),
        if (list.isOwner && _reordering)
          TextButton(
            onPressed: () => setState(() => _reordering = false),
            child: Text(
              'Done',
              style: CsTypography.bodyMedium.copyWith(
                color: AppColors.textOnDark,
              ),
            ),
          )
        else if (list.isOwner) ...[
          IconButton(
            tooltip: 'Share list',
            onPressed: _busy ? null : _share,
            icon: const Icon(Icons.ios_share_rounded),
            color: AppColors.textOnDark,
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(
              Icons.more_horiz_rounded,
              color: AppColors.textOnDark,
            ),
            color: AppColors.warmWhite,
            onSelected: (v) => switch (v) {
              'edit' => _edit(),
              'reorder' => setState(() => _reordering = true),
              'link' => _resetLink(),
              'delete' => _delete(),
              _ => null,
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit list')),
              if (list.entries.length > 1)
                const PopupMenuItem(
                  value: 'reorder',
                  child: Text('Change order'),
                ),
              if (list.visibility == MemberListVisibility.link)
                const PopupMenuItem(
                  value: 'link',
                  child: Text('Make a new link'),
                ),
              const PopupMenuItem(value: 'delete', child: Text('Delete list')),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _header(MemberListDetail list) {
    final places = MemberListTile.placesLabel(list.entries.length);
    final followers = list.followerCount ?? 0;
    final meta = list.isOwner
        ? [
            places,
            list.visibility!.label,
            if (followers > 0) '$followers following',
          ].join(' · ')
        : places;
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
            list.title,
            style: CsTypography.screenTitle.copyWith(color: AppColors.ivory),
          ),
          if (!list.isOwner && (list.ownerName ?? '').isNotEmpty) ...[
            const SizedBox(height: CsSpacing.xs),
            GestureDetector(
              onTap: list.ownerId == null ? null : _openOwner,
              child: Text(
                'A list by ${list.ownerName}',
                style: CsTypography.bodyMedium.copyWith(
                  color: AppColors.textOnDark,
                  decoration: list.ownerId == null
                      ? null
                      : TextDecoration.underline,
                  decorationColor: AppColors.secondaryOnDark,
                ),
              ),
            ),
          ],
          if ((list.description ?? '').isNotEmpty) ...[
            const SizedBox(height: CsSpacing.sm),
            Text(
              list.description!,
              style: CsTypography.reading.copyWith(color: AppColors.textOnDark),
            ),
          ],
          const SizedBox(height: CsSpacing.sm),
          Text(
            meta,
            style: CsTypography.metadata.copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
          if (!list.isOwner) ...[
            const SizedBox(height: CsSpacing.md),
            Row(
              children: [
                Expanded(
                  child: CsSecondaryButton(
                    label: list.isFollowing ? 'Following' : 'Follow',
                    icon: list.isFollowing
                        ? Icons.check_rounded
                        : Icons.add_rounded,
                    onTap: _busy ? null : _toggleFollow,
                  ),
                ),
                const SizedBox(width: CsSpacing.sm),
                Expanded(
                  child: CsSecondaryButton(
                    label: 'Save a copy',
                    icon: Icons.library_add_outlined,
                    onTap: _busy ? null : _saveCopy,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _content(MemberListDetail list) {
    final entries = list.entries;
    final bottom = floatingNavClearance(context);
    if (_reordering) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _topBar(list),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.md,
              CsSpacing.pageHorizontal,
              CsSpacing.md,
            ),
            child: Text(
              'Hold and drag to change the order.',
              style: CsTypography.metadata.copyWith(
                color: AppColors.secondaryOnDark,
              ),
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                0,
                CsSpacing.pageHorizontal,
                bottom,
              ),
              itemCount: entries.length,
              onReorderItem: _onReorder,
              itemBuilder: (context, i) => Padding(
                key: ValueKey(entries[i].id),
                padding: const EdgeInsets.only(bottom: CsSpacing.md),
                child: MemberListEntryCard(
                  entry: entries[i],
                  dragHandle: ReorderableDragStartListener(
                    index: i,
                    child: const Padding(
                      padding: EdgeInsets.all(CsSpacing.sm),
                      child: Icon(
                        Icons.drag_handle_rounded,
                        color: AppColors.taupe,
                        semanticLabel: 'Drag to move',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return RefreshIndicator(
      color: AppColors.textOnDark,
      backgroundColor: AppColors.forestGreen,
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.only(bottom: bottom),
        children: [
          _topBar(list),
          _header(list),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CsSpacing.pageHorizontal,
              ),
              child: Text(
                list.isOwner
                    ? 'No places yet. Add one below, or tap Add to a list on '
                          'any restaurant or hotel.'
                    : 'No places on this list yet.',
                style: CsTypography.body.copyWith(
                  color: AppColors.secondaryOnDark,
                ),
              ),
            ),
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                0,
                CsSpacing.pageHorizontal,
                CsSpacing.md,
              ),
              child: MemberListEntryCard(
                entry: entry,
                onTap: () => _open(entry),
                onMore: list.isOwner ? () => _entryActions(entry) : null,
              ),
            ),
          if (list.isOwner)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.sm,
                CsSpacing.pageHorizontal,
                CsSpacing.lg,
              ),
              child: CsSecondaryButton(
                label: 'Add a place',
                icon: Icons.add_rounded,
                surface: CsSurface.dark,
                onTap: _busy ? null : _addPlace,
              ),
            ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(CsSpacing.base, CsSpacing.sm, 0, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: EditorialBackButton(),
        ),
      ),
      Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(CsSpacing.pageHorizontal),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: CsTypography.body.copyWith(
                    color: AppColors.textOnDark,
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(height: CsSpacing.md),
                  CsSecondaryButton(label: action!, onTap: onAction),
                ],
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

/// Opens a list entry's own page: the restaurant or hotel.
Future<void> openMemberListEntry(
  BuildContext context,
  MemberListEntry entry,
) async {
  final client = Supabase.instance.client;
  final Widget? page;
  if (entry.isHotel) {
    final hotel = await HotelRepository(client).getById(entry.entityId);
    page = hotel == null ? null : HotelDetailScreen(hotel: hotel);
  } else {
    final restaurant = await RestaurantRepository(
      client,
    ).getById(entry.entityId);
    page = restaurant == null
        ? null
        : RestaurantDetailScreen(restaurant: restaurant);
  }
  if (page == null || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page!));
}
