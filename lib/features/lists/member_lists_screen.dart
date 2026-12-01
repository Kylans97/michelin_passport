import '../../core/analytics/analytics_event.dart';
import '../../core/analytics/analytics_properties.dart';
import '../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/editorial_back_button.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/repositories/member_list_repository.dart';
import '../../models/member_list.dart';
import 'edit_member_list_sheet.dart';
import 'member_list_screen.dart';
import 'widgets/member_list_tile.dart';

/// Your lists: the member's own lists of favourite restaurants and
/// hotels, then the lists they follow. Opened from the Wishlist.
class MemberListsScreen extends StatefulWidget {
  const MemberListsScreen({super.key, this.repository, this.embedded = false});

  /// As Passport's Lists tab (2026-12-01): no back button, no page title
  /// (the tab bar names it), and no safe area of its own.
  final bool embedded;

  final MemberListRepository? repository;

  @override
  State<MemberListsScreen> createState() => _MemberListsScreenState();
}

class _MemberListsScreenState extends State<MemberListsScreen> {
  late final MemberListRepository _repo =
      widget.repository ?? MemberListRepository(Supabase.instance.client);

  List<MemberListSummary>? _mine;
  List<MemberListSummary> _followed = const [];
  bool _loadError = false;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.memberLists);
    _load();
  }

  Future<void> _load() async {
    try {
      final mineFuture = _repo.myLists();
      final followedFuture = _repo.followedLists().catchError(
        (Object _) => const <MemberListSummary>[],
      );
      final mine = await mineFuture;
      final followed = await followedFuture;
      if (!mounted) return;
      setState(() {
        _mine = mine;
        _followed = followed;
        _loadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = _mine == null);
    }
  }

  Future<void> _create() async {
    if (_creating) return;
    final draft = await showEditMemberListSheet(context);
    if (draft == null || !mounted) return;
    setState(() => _creating = true);
    try {
      final id = await _repo.create(
        title: draft.title,
        description: draft.description,
        visibility: draft.visibility,
      );
      trackFeatureUsed(AnalyticsEvent.memberListCreated);
      if (!mounted) return;
      await _open(id);
    } on PostgrestException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The list could not be made. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _open(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => MemberListScreen(listId: id, repository: _repo),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _embedded(context);
    return _page(context);
  }

  /// Passport's Lists tab: the intro with a New list button, then the
  /// lists, as on the page.
  Widget _embedded(BuildContext context) => RefreshIndicator(
    color: AppColors.textOnDark,
    backgroundColor: AppColors.forestGreen,
    onRefresh: _load,
    child: ListView(
      padding: EdgeInsets.only(bottom: floatingNavClearance(context)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            0,
            CsSpacing.sm,
            CsSpacing.lg,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'Your favourite restaurants and hotels, for yourself, your '
                  'friends, or anyone you send the link to.',
                  style: CsTypography.body.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'New list',
                onPressed: _mine == null ? null : _create,
                icon: const Icon(Icons.add_rounded, size: 26),
                color: AppColors.textOnDark,
              ),
            ],
          ),
        ),
        ..._body(),
      ],
    ),
  );

  Widget _page(BuildContext context) => Scaffold(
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
                    tooltip: 'New list',
                    onPressed: _mine == null ? null : _create,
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
                'Your lists',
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
              child: Text(
                'Your favourite restaurants and hotels, for yourself, your '
                'friends, or anyone you send the link to.',
                style: CsTypography.body.copyWith(
                  color: AppColors.secondaryOnDark,
                ),
              ),
            ),
            ..._body(),
          ],
        ),
      ),
    ),
  );

  List<Widget> _body() {
    final pad = const EdgeInsets.symmetric(
      horizontal: CsSpacing.pageHorizontal,
    );
    if (_loadError) {
      return [
        Padding(
          padding: pad,
          child: Text(
            'Your lists could not be loaded. Pull to try again.',
            style: CsTypography.body.copyWith(color: AppColors.textOnDark),
          ),
        ),
      ];
    }
    final mine = _mine;
    if (mine == null) {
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
    return [
      if (mine.isEmpty)
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No lists yet. Start one with +, or tap Add to a list on any '
                'restaurant or hotel.',
                style: CsTypography.body.copyWith(color: AppColors.textOnDark),
              ),
            ],
          ),
        ),
      for (final list in mine)
        Padding(
          padding: pad,
          child: MemberListTile(list: list, onTap: () => _open(list.id)),
        ),
      if (_followed.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CsSpacing.pageHorizontal,
            CsSpacing.xl,
            CsSpacing.pageHorizontal,
            CsSpacing.sm,
          ),
          child: Text(
            'FOLLOWING',
            style: CsTypography.eyebrow.copyWith(
              color: AppColors.secondaryOnDark,
            ),
          ),
        ),
        for (final list in _followed)
          Padding(
            padding: pad,
            child: MemberListTile(list: list, onTap: () => _open(list.id)),
          ),
      ],
    ];
  }
}
