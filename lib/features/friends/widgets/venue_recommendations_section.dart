import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/screen_usage.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_surface_context.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_friends_stack.dart';
import '../../../core/widgets/cs_primary_button.dart';
import '../../../core/widgets/section_divider.dart';
import '../../../data/repositories/venue_recommendation_repository.dart';
import '../../community/widgets/community_shared.dart' show initialsFor;

/// "Recommended by your friends" on Restaurant/Hotel Detail (testers,
/// 2026-11-29: "Aanbevolen door iemand die ik volg, met een persoonlijke
/// boodschap daaronder"). Friends' notes with their names; other members
/// only as a count ("12 members recommend it", shown from 3 up); and,
/// for a member who has been here, their own note to write or change.
///
/// Product owner, 2026-11-29: friends by name, everyone else only a
/// count. RLS on venue_recommendations decides who reads which note.
///
/// Renders nothing at all, divider included, when there is nothing to
/// show and nothing the member can add.
class VenueRecommendationsSection extends StatefulWidget {
  /// `restaurant` or `hotel`.
  final String entityType;
  final String entityId;

  /// Whether the member has a visit or stay here: only then can they
  /// recommend it (the database checks this too).
  final bool canRecommend;

  /// Test seams; default to [VenueRecommendationRepository].
  final Future<VenueRecommendations> Function()? load;
  final Future<void> Function(String note)? save;
  final Future<void> Function()? remove;

  const VenueRecommendationsSection({
    super.key,
    required this.entityType,
    required this.entityId,
    required this.canRecommend,
    this.load,
    this.save,
    this.remove,
  });

  /// How many friends' notes show before "and N more".
  static const shownNotes = 3;

  @override
  State<VenueRecommendationsSection> createState() =>
      _VenueRecommendationsSectionState();
}

/// "12 members recommend it".
String memberRecommendationLabel(int count) => '$count members recommend it';

class _VenueRecommendationsSectionState
    extends State<VenueRecommendationsSection> {
  VenueRecommendations _data = VenueRecommendations.empty;

  late final _repo = VenueRecommendationRepository(Supabase.instance.client);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final load =
          widget.load ??
          () => _repo.forVenue(
            entityType: widget.entityType,
            entityId: widget.entityId,
          );
      final data = await load();
      if (mounted) setState(() => _data = data);
    } catch (_) {
      // Recommendations are optional: a failure leaves them out.
    }
  }

  Future<void> _openEditor() async {
    final result = await showModalBottomSheet<_EditorResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.ivory,
      showDragHandle: true,
      builder: (_) => _RecommendationEditor(initial: _data.mine),
    );
    if (result == null || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      if (result.remove) {
        await (widget.remove ??
            () => _repo.remove(
              entityType: widget.entityType,
              entityId: widget.entityId,
            ))();
      } else {
        await (widget.save ??
            (note) => _repo.save(
              entityType: widget.entityType,
              entityId: widget.entityId,
              note: note,
            ))(result.note);
        trackFeatureUsed(AnalyticsEvent.venueRecommendationSaved);
      }
      if (!mounted) return;
      setState(
        () => _data = VenueRecommendations(
          friends: _data.friends,
          mine: result.remove ? null : result.note.trim(),
          memberCount: _data.memberCount,
        ),
      );
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Your recommendation could not be saved. Try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final hasFriends = data.friends.isNotEmpty;
    final count = data.memberCount;
    final mine = data.mine;
    if (!hasFriends && count == null && mine == null && !widget.canRecommend) {
      return const SizedBox.shrink();
    }
    final shown = data.friends.take(VenueRecommendationsSection.shownNotes);
    final more = data.friends.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionDivider(),
        if (hasFriends) ...[
          Text(
            'RECOMMENDED BY YOUR FRIENDS',
            style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
          ),
          const SizedBox(height: CsSpacing.md),
          for (final rec in shown) _FriendNote(rec),
          if (more > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: CsSpacing.sm),
              child: Text(
                more == 1 ? 'And 1 more friend' : 'And $more more friends',
                style: CsTypography.metadata.copyWith(color: AppColors.taupe),
              ),
            ),
        ],
        if (count != null)
          Padding(
            padding: const EdgeInsets.only(bottom: CsSpacing.sm),
            child: Text(
              memberRecommendationLabel(count),
              style: CsTypography.metadata.copyWith(color: AppColors.taupe),
            ),
          ),
        if (mine != null) ...[
          Text(
            'YOUR RECOMMENDATION',
            style: CsTypography.eyebrow.copyWith(color: AppColors.taupe),
          ),
          const SizedBox(height: CsSpacing.xs),
          Text(
            '“$mine”',
            style: CsTypography.body.copyWith(
              color: AppColors.forestGreen,
              fontStyle: FontStyle.italic,
            ),
          ),
          _QuietAction(label: 'Edit', onTap: _openEditor),
        ] else if (widget.canRecommend)
          _QuietAction(
            label: 'Recommend it to your friends',
            onTap: _openEditor,
          ),
      ],
    );
  }
}

class _FriendNote extends StatelessWidget {
  final FriendRecommendation rec;
  const _FriendNote(this.rec);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: CsSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '“${rec.note}”',
          style: CsTypography.body.copyWith(
            color: AppColors.forestGreen,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: CsSpacing.xs),
        FriendsStack(
          friends: [
            CsFriendAvatar(
              id: rec.friend.friendId,
              initials: initialsFor(rec.friend.label),
              photoUrl: rec.friend.avatarUrl,
            ),
          ],
          label: rec.friend.label,
          size: 22,
          ringColor: AppColors.ivory,
          labelColor: AppColors.taupe,
        ),
      ],
    ),
  );
}

class _QuietAction extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _QuietAction({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: CsSpacing.xs),
        foregroundColor: AppColors.forestGreen,
      ),
      child: Text(
        label,
        style: CsTypography.metadata.copyWith(
          color: AppColors.forestGreen,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _EditorResult {
  final String note;
  final bool remove;
  const _EditorResult(this.note, {this.remove = false});
}

class _RecommendationEditor extends StatefulWidget {
  final String? initial;
  const _RecommendationEditor({this.initial});

  @override
  State<_RecommendationEditor> createState() => _RecommendationEditorState();
}

class _RecommendationEditorState extends State<_RecommendationEditor> {
  late final _controller = TextEditingController(text: widget.initial ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text.trim();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        CsSpacing.pageHorizontal,
        0,
        CsSpacing.pageHorizontal,
        MediaQuery.viewInsetsOf(context).bottom + CsSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Recommend to your friends', style: CsTypography.placeTitle),
          const SizedBox(height: CsSpacing.xs),
          Text(
            'Your friends see your words and your name. Other members only '
            'see how many people recommend it.',
            style: CsTypography.metadata.copyWith(color: AppColors.taupe),
          ),
          const SizedBox(height: CsSpacing.md),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 4,
            minLines: 2,
            maxLength: venueRecommendationMaxLength,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'What makes it special?',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: CsSpacing.md),
          CsPrimaryButton(
            label: 'Save',
            surface: CsSurface.light,
            onTap: text.isEmpty
                ? null
                : () => Navigator.pop(context, _EditorResult(text)),
          ),
          if (widget.initial != null) ...[
            const SizedBox(height: CsSpacing.sm),
            CsSecondaryButton(
              label: 'Remove my recommendation',
              surface: CsSurface.light,
              onTap: () =>
                  Navigator.pop(context, const _EditorResult('', remove: true)),
            ),
          ],
        ],
      ),
    );
  }
}
