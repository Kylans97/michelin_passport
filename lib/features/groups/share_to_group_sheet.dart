import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/screen_usage.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_content_sheet.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../core/widgets/cs_text_field.dart';
import '../../core/widgets/venue_thumbnail.dart';
import '../../data/repositories/group_repository.dart';
import '../../models/group.dart';
import 'groups_screen.dart';

/// Most photos one shared visit carries (share_to_group keeps 6).
const maxSharedPhotos = 6;

/// "Share to a group": pick one of your groups, add a note if you like,
/// and for one of your visits choose whether your own note and which
/// photos go along. Nothing enters a group any other way. Shows the
/// confirmation itself; returns whether something was shared.
Future<bool> showShareToGroupSheet(
  BuildContext context, {
  required GroupShareTarget target,
  GroupRepository? repository,
}) async {
  GroupRepository repo;
  try {
    repo = repository ?? GroupRepository(Supabase.instance.client);
  } catch (_) {
    return false;
  }
  final messenger = ScaffoldMessenger.maybeOf(context);
  final sharedWith = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ShareToGroupSheet(target: target, repository: repo),
  );
  if (sharedWith == null) return false;
  messenger?.showSnackBar(SnackBar(content: Text('Shared with $sharedWith.')));
  return true;
}

class ShareToGroupSheet extends StatefulWidget {
  const ShareToGroupSheet({
    super.key,
    required this.target,
    required this.repository,
  });

  final GroupShareTarget target;
  final GroupRepository repository;

  @override
  State<ShareToGroupSheet> createState() => _ShareToGroupSheetState();
}

class _ShareToGroupSheetState extends State<ShareToGroupSheet> {
  final _note = TextEditingController();
  List<GroupSummary>? _groups;
  bool _loadError = false;
  String? _groupId;

  bool get _isVisit => widget.target.kind == GroupShareKind.visit;
  List<ShareablePhoto> _photos = const [];
  final _pickedPhotos = <String>{};
  bool _includeVisitNote = true;

  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.repository
        .myGroups()
        .then((all) {
          if (!mounted) return;
          final mine = [
            for (final g in all)
              if (!g.isInvite) g,
          ];
          setState(() {
            _groups = mine;
            if (mine.length == 1) _groupId = mine.first.id;
          });
        })
        .catchError((Object _) {
          if (mounted) setState(() => _loadError = true);
        });
    if (_isVisit) {
      widget.repository
          .visitPhotos(widget.target.id)
          .then((photos) {
            if (!mounted) return;
            setState(() {
              _photos = photos;
              _pickedPhotos.addAll(
                photos.take(maxSharedPhotos).map((p) => p.id),
              );
            });
          })
          .catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final groupId = _groupId;
    if (groupId == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.repository.share(
        groupId: groupId,
        target: widget.target,
        note: _note.text,
        photoIds: _isVisit ? _pickedPhotos.toList() : const [],
        includeVisitNote: _includeVisitNote,
      );
      trackFeatureUsed(AnalyticsEvent.groupPostShared);
      if (!mounted) return;
      final name = _groups!.firstWhere((g) => g.id == groupId).name;
      Navigator.pop(context, name);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = groupErrorMessage(e);
        });
      }
    }
  }

  void _togglePhoto(String id) => setState(() {
    if (_pickedPhotos.contains(id)) {
      _pickedPhotos.remove(id);
    } else if (_pickedPhotos.length < maxSharedPhotos) {
      _pickedPhotos.add(id);
    }
  });

  void _openGroups() {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const GroupsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: CsContentSheet(
        child: Material(
          // The list tiles' ink, above the sheet's own background.
          type: MaterialType.transparency,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                CsSpacing.pageHorizontal,
                CsSpacing.md,
                CsSpacing.pageHorizontal,
                CsSpacing.xl,
              ),
              children: [
                Text('Share to a group', style: CsTypography.sectionTitle),
                const SizedBox(height: 2),
                Text(widget.target.label, style: CsTypography.metadata),
                const SizedBox(height: CsSpacing.lg),
                if (_loadError)
                  Text(
                    'Your groups could not be loaded. Please try again.',
                    style: CsTypography.body,
                  )
                else if (groups == null)
                  const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.forestGreen,
                      strokeWidth: 1.5,
                    ),
                  )
                else if (groups.isEmpty) ...[
                  Text(
                    'You are not in a group yet. Start one and invite your '
                    'friends, then share here.',
                    style: CsTypography.body,
                  ),
                  const SizedBox(height: CsSpacing.md),
                  CsPrimaryButton(
                    label: 'Go to Groups',
                    surface: CsSurface.light,
                    onTap: _openGroups,
                  ),
                ] else ...[
                  RadioGroup<String>(
                    groupValue: _groupId,
                    onChanged: (id) => setState(() => _groupId = id),
                    child: Column(
                      children: [
                        for (final g in groups)
                          RadioListTile<String>(
                            value: g.id,
                            contentPadding: EdgeInsets.zero,
                            activeColor: AppColors.forestGreen,
                            title: Text(g.name, style: CsTypography.body),
                            subtitle: Text(
                              membersLabel(g.memberCount),
                              style: CsTypography.metadata,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CsSpacing.md),
                  CsTextField(
                    label: 'A note (optional)',
                    controller: _note,
                    hintText: 'We have to go here',
                    surface: CsSurface.light,
                    maxLength: 280,
                    maxLines: 3,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  if (_isVisit) ..._visitChoices(),
                  if (_error != null) ...[
                    const SizedBox(height: CsSpacing.sm),
                    Text(
                      _error!,
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: CsSpacing.lg),
                  CsPrimaryButton(
                    label: 'Share',
                    surface: CsSurface.light,
                    onTap: _groupId == null || _sending ? null : _share,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _visitChoices() => [
    const SizedBox(height: CsSpacing.sm),
    SwitchListTile(
      value: _includeVisitNote,
      onChanged: (on) => setState(() => _includeVisitNote = on),
      contentPadding: EdgeInsets.zero,
      activeThumbColor: AppColors.forestGreen,
      title: Text('Include my note on the visit', style: CsTypography.body),
    ),
    if (_photos.isNotEmpty) ...[
      const SizedBox(height: CsSpacing.xs),
      Text(
        'Photos to include (up to $maxSharedPhotos)',
        style: CsTypography.bodyMedium,
      ),
      const SizedBox(height: CsSpacing.sm),
      Wrap(
        spacing: CsSpacing.xs,
        runSpacing: CsSpacing.xs,
        children: [
          for (final p in _photos)
            _PhotoChoice(
              photo: p,
              selected: _pickedPhotos.contains(p.id),
              onTap: () => _togglePhoto(p.id),
            ),
        ],
      ),
    ],
    const SizedBox(height: CsSpacing.sm),
    Text(
      'Members see the visit as it is now: the place, the date, your rating, '
      'and what you include here. Your visit itself stays as private as it '
      'is.',
      style: CsTypography.metadata,
    ),
  ];
}

class _PhotoChoice extends StatelessWidget {
  const _PhotoChoice({
    required this.photo,
    required this.selected,
    required this.onTap,
  });

  final ShareablePhoto photo;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: selected ? 'Photo included' : 'Photo left out',
    child: GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          Opacity(
            opacity: selected ? 1 : 0.4,
            child: VenueThumbnail(imageUrl: photo.thumbnailUrl, size: 64),
          ),
          Positioned(
            right: 4,
            top: 4,
            child: Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: selected ? AppColors.forestGreen : AppColors.ivory,
            ),
          ),
        ],
      ),
    ),
  );
}
