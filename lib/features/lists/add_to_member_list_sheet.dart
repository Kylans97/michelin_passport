import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/cs_content_sheet.dart';
import '../../data/repositories/member_list_repository.dart';
import '../../models/member_list.dart';
import 'edit_member_list_sheet.dart';

/// "Add to a list" from a restaurant or hotel page: every list of the
/// member's with a tick where this venue already is; a tap adds or
/// removes it at once, and "New list" makes one with the venue on it.
Future<void> showAddToMemberListSheet(
  BuildContext context, {
  required String entityType,
  required String entityId,
  required String venueName,
  MemberListRepository? repository,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => AddToMemberListSheet(
    entityType: entityType,
    entityId: entityId,
    venueName: venueName,
    repository: repository ?? MemberListRepository(Supabase.instance.client),
  ),
);

class AddToMemberListSheet extends StatefulWidget {
  const AddToMemberListSheet({
    super.key,
    required this.entityType,
    required this.entityId,
    required this.venueName,
    required this.repository,
  });

  final String entityType;
  final String entityId;
  final String venueName;
  final MemberListRepository repository;

  @override
  State<AddToMemberListSheet> createState() => _AddToMemberListSheetState();
}

class _AddToMemberListSheetState extends State<AddToMemberListSheet> {
  List<MemberListSummary>? _lists;
  Set<String> _holding = {};
  final Set<String> _busy = {};
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final lists = await widget.repository.myLists();
      final holding = await widget.repository.listIdsHolding(
        entityType: widget.entityType,
        entityId: widget.entityId,
        listIds: lists.map((l) => l.id),
      );
      if (!mounted) return;
      setState(() {
        _lists = lists;
        _holding = holding;
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _toggle(MemberListSummary list) async {
    if (_busy.contains(list.id)) return;
    final adding = !_holding.contains(list.id);
    setState(() {
      _busy.add(list.id);
      adding ? _holding.add(list.id) : _holding.remove(list.id);
    });
    try {
      if (adding) {
        await widget.repository.addEntry(
          listId: list.id,
          entityType: widget.entityType,
          entityId: widget.entityId,
        );
        trackFeatureUsed(AnalyticsEvent.memberListEntryAdded);
      } else {
        await widget.repository.removeEntry(
          listId: list.id,
          entityType: widget.entityType,
          entityId: widget.entityId,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => adding ? _holding.remove(list.id) : _holding.add(list.id));
      _say(
        e is PostgrestException
            ? e.message
            : 'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy.remove(list.id));
    }
  }

  Future<void> _newList() async {
    final draft = await showEditMemberListSheet(context);
    if (draft == null || !mounted) return;
    try {
      final id = await widget.repository.create(
        title: draft.title,
        description: draft.description,
        visibility: draft.visibility,
      );
      await widget.repository.addEntry(
        listId: id,
        entityType: widget.entityType,
        entityId: widget.entityId,
      );
      trackFeatureUsed(AnalyticsEvent.memberListCreated);
      trackFeatureUsed(AnalyticsEvent.memberListEntryAdded);
      await _load();
    } catch (e) {
      if (!mounted) return;
      _say(
        e is PostgrestException
            ? e.message
            : 'The list could not be made. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lists = _lists;
    return CsContentSheet(
      // The tiles' ink needs a Material above them, under the sheet's
      // own coloured box.
      child: Material(
        type: MaterialType.transparency,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            CsSpacing.md,
            CsSpacing.pageHorizontal,
            CsSpacing.xl,
          ),
          children: [
            Text('Add to a list', style: CsTypography.sectionTitle),
            const SizedBox(height: 2),
            Text(widget.venueName, style: CsTypography.metadata),
            const SizedBox(height: CsSpacing.md),
            if (_loadError)
              Text('Your lists could not be loaded.', style: CsTypography.body)
            else if (lists == null)
              const Padding(
                padding: EdgeInsets.all(CsSpacing.lg),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.forestGreen,
                    strokeWidth: 1.5,
                  ),
                ),
              )
            else
              for (final list in lists)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _holding.contains(list.id),
                  onChanged: (_) => _toggle(list),
                  activeColor: AppColors.forestGreen,
                  title: Text(list.title, style: CsTypography.body),
                  subtitle: Text(
                    '${list.itemCount == 1 ? '1 place' : '${list.itemCount} places'}'
                    ' · ${list.visibility?.label ?? ''}',
                    style: CsTypography.metadata,
                  ),
                ),
            const SizedBox(height: CsSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.add_rounded,
                color: AppColors.forestGreen,
              ),
              title: Text('New list', style: CsTypography.bodyMedium),
              onTap: lists == null ? null : _newList,
            ),
          ],
        ),
      ),
    );
  }
}
