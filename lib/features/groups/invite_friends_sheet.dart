import 'package:flutter/material.dart';
import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/screen_usage.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_surface_context.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_content_sheet.dart';
import '../../core/widgets/cs_primary_button.dart';
import '../../data/repositories/group_repository.dart';
import '../../models/friendship.dart';
import '../friends/widgets/identity_row.dart';

/// Your accepted friends who are not in the group yet, to tick and
/// invite. Only friends can be invited (invite_to_group checks it too).
/// Returns how many were invited, or null when dismissed.
Future<int?> showInviteFriendsSheet(
  BuildContext context, {
  required GroupRepository repository,
  required String groupId,
  required Set<String> alreadyIn,
}) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _InviteFriendsSheet(
    repository: repository,
    groupId: groupId,
    alreadyIn: alreadyIn,
  ),
);

class _InviteFriendsSheet extends StatefulWidget {
  const _InviteFriendsSheet({
    required this.repository,
    required this.groupId,
    required this.alreadyIn,
  });

  final GroupRepository repository;
  final String groupId;
  final Set<String> alreadyIn;

  @override
  State<_InviteFriendsSheet> createState() => _InviteFriendsSheetState();
}

class _InviteFriendsSheetState extends State<_InviteFriendsSheet> {
  List<Friendship>? _friends;
  bool _hasFriends = false;
  bool _loadError = false;
  final _picked = <String>{};
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.repository
        .friends()
        .then((all) {
          if (!mounted) return;
          setState(() {
            _hasFriends = all.isNotEmpty;
            _friends =
                [
                  for (final f in all)
                    if (!widget.alreadyIn.contains(f.friendId)) f,
                ]..sort(
                  (a, b) =>
                      a.label.toLowerCase().compareTo(b.label.toLowerCase()),
                );
          });
        })
        .catchError((Object _) {
          if (mounted) setState(() => _loadError = true);
        });
  }

  Future<void> _send() async {
    if (_picked.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final n = await widget.repository.invite(
        widget.groupId,
        _picked.toList(),
      );
      if (n > 0) trackFeatureUsed(AnalyticsEvent.groupInviteSent);
      if (mounted) Navigator.pop(context, n);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = groupErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final friends = _friends;
    return CsContentSheet(
      child: Material(
        // The list tiles' ink, above the sheet's own background.
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  CsSpacing.md,
                  CsSpacing.pageHorizontal,
                  CsSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Invite friends', style: CsTypography.sectionTitle),
                    const SizedBox(height: CsSpacing.xs),
                    Text(
                      'They join once they accept.',
                      style: CsTypography.metadata,
                    ),
                  ],
                ),
              ),
              Flexible(
                child: _loadError
                    ? const _Note('Your friends could not be loaded.')
                    : friends == null
                    ? const Padding(
                        padding: EdgeInsets.all(CsSpacing.xl),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.forestGreen,
                            strokeWidth: 1.5,
                          ),
                        ),
                      )
                    : friends.isEmpty
                    ? _Note(
                        _hasFriends
                            ? 'All your friends are in this group or invited '
                                  'already.'
                            : 'Groups are for friends. Add friends first, then '
                                  'invite them here.',
                      )
                    : ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: CsSpacing.pageHorizontal,
                        ),
                        children: [
                          for (final f in friends)
                            CheckboxListTile(
                              value: _picked.contains(f.friendId),
                              onChanged: (on) => setState(() {
                                if (on == true) {
                                  _picked.add(f.friendId);
                                } else {
                                  _picked.remove(f.friendId);
                                }
                              }),
                              contentPadding: EdgeInsets.zero,
                              activeColor: AppColors.forestGreen,
                              secondary: IdentityAvatar(
                                label: f.label,
                                avatarUrl: f.avatarUrl,
                              ),
                              title: Text(f.label, style: CsTypography.body),
                            ),
                        ],
                      ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CsSpacing.pageHorizontal,
                    CsSpacing.sm,
                    CsSpacing.pageHorizontal,
                    0,
                  ),
                  child: Text(
                    _error!,
                    style: CsTypography.metadata.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  CsSpacing.md,
                  CsSpacing.pageHorizontal,
                  CsSpacing.xl,
                ),
                child: CsPrimaryButton(
                  label: _picked.length <= 1
                      ? 'Invite'
                      : 'Invite ${_picked.length} friends',
                  surface: CsSurface.light,
                  onTap: _picked.isEmpty || _sending ? null : _send,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: CsSpacing.pageHorizontal,
      vertical: CsSpacing.md,
    ),
    child: Text(text, style: CsTypography.body),
  );
}
