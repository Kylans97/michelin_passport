import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/analytics/analytics_properties.dart';
import '../../../core/analytics/screen_usage.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/editorial_back_button.dart';
import '../../../data/repositories/friend_asks_repository.dart';
import '../../../models/friend_ask.dart';
import '../../community/widgets/community_shared.dart';
import 'ask_friends_sheet.dart';
import 'friend_ask_screen.dart';

/// Community → Friends: "Ask your friends" (20261102500000). An invitation
/// to ask, then the open questions sent to you and your own. Hidden on a
/// server without the feature.
class FriendAsksSection extends StatefulWidget {
  /// Test seam; the default reads Supabase.
  final Future<List<FriendAsk>?> Function()? load;
  const FriendAsksSection({super.key, this.load});

  @override
  State<FriendAsksSection> createState() => _FriendAsksSectionState();
}

class _FriendAsksSectionState extends State<FriendAsksSection> {
  static const _preview = 3;
  late Future<List<FriendAsk>?> _future = _load();

  Future<List<FriendAsk>?> _load() async {
    if (widget.load != null) return widget.load!();
    final repo = FriendAsksRepository(Supabase.instance.client);
    try {
      if (!await repo.isAvailable()) return null;
      return await repo.list();
    } catch (_) {
      return const [];
    }
  }

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _ask() async {
    final id = await showAskFriendsSheet(context);
    if (id == null || !mounted) return;
    _reload();
    await _open(id);
  }

  Future<void> _open(String askId) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => FriendAskScreen(askId: askId)),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<FriendAsk>?>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      final all = snap.data;
      if (all == null) return const SizedBox.shrink();
      final shown = friendAsksToShow(all);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: CsSpacing.section),
          CommunitySectionTitle('Ask your friends'),
          const SizedBox(height: CsSpacing.xs),
          Text(
            'Not sure where to go? Ask, and friends answer with places '
            'they know.',
            style: CsTypography.body.copyWith(color: AppColors.secondaryOnDark),
          ),
          const SizedBox(height: CsSpacing.sm),
          for (final a in shown.take(_preview))
            FriendAskRow(ask: a, onTap: () => _open(a.id)),
          Wrap(
            spacing: CsSpacing.lg,
            children: [
              CommunityActionLink(label: 'Ask a question', onTap: _ask),
              if (all.isNotEmpty)
                CommunityActionLink(
                  label: 'All questions',
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const FriendAsksScreen(),
                      ),
                    );
                    if (mounted) _reload();
                  },
                ),
            ],
          ),
        ],
      );
    },
  );
}

/// What Community previews: open questions sent to you that you have not
/// answered or passed first, then your own open questions.
List<FriendAsk> friendAsksToShow(List<FriendAsk> all) => [
  for (final a in all)
    if (!a.isMine && a.isOpen && a.myAnswerCount == 0 && !a.passed) a,
  for (final a in all)
    if (a.isMine && a.isOpen) a,
];

/// One question as a row on the deep-green canvas.
class FriendAskRow extends StatelessWidget {
  final FriendAsk ask;
  final VoidCallback onTap;
  final bool light;
  const FriendAskRow({
    super.key,
    required this.ask,
    required this.onTap,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) {
    final ink = light ? AppColors.textPrimary : AppColors.ivory;
    final soft = light ? AppColors.taupe : AppColors.secondaryOnDark;
    final eyebrow = ask.isMine
        ? 'Your question'
        : '${ask.authorFirstName} asks';
    final meta = [
      ?ask.placeLabel,
      if (ask.isMine)
        ask.answerCount == 0
            ? 'No suggestions yet'
            : '${ask.answerCount} '
                  '${ask.answerCount == 1 ? 'suggestion' : 'suggestions'}'
      else if (ask.myAnswerCount > 0)
        'You suggested ${ask.myAnswerCount}',
      if (!ask.isOpen) 'Closed',
    ].join(' · ');
    return Semantics(
      button: true,
      label: meta.isEmpty
          ? '$eyebrow: ${ask.question}'
          : '$eyebrow: ${ask.question}. $meta',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CsSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CommunityAvatarCircle(
                  initials: initialsFor(
                    ask.authorDisplayName ?? ask.authorUsername ?? '?',
                  ),
                  avatarUrl: ask.authorAvatarUrl,
                  size: 40,
                ),
                const SizedBox(width: CsSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow.toUpperCase(),
                        style: CsTypography.editorialLabel().copyWith(
                          color: soft,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        ask.question,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.placeTitle.copyWith(color: ink),
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          meta,
                          style: CsTypography.metadata.copyWith(color: soft),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Every question: sent to you and your own, newest first.
class FriendAsksScreen extends StatefulWidget {
  const FriendAsksScreen({super.key});

  @override
  State<FriendAsksScreen> createState() => _FriendAsksScreenState();
}

class _FriendAsksScreenState extends State<FriendAsksScreen> {
  late final _repo = FriendAsksRepository(Supabase.instance.client);
  late Future<List<FriendAsk>> _future = _repo.list();

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.friendAsks);
  }

  void _reload() => setState(() {
    _future = _repo.list();
  });

  Future<void> _open(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => FriendAskScreen(askId: id)),
    );
    if (mounted) _reload();
  }

  Future<void> _ask() async {
    final id = await showAskFriendsSheet(context);
    if (id == null || !mounted) return;
    _reload();
    await _open(id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: FutureBuilder<List<FriendAsk>>(
        future: _future,
        builder: (context, snap) {
          final asks = snap.data ?? const <FriendAsk>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              CsSpacing.pageHorizontal,
              CsSpacing.sm,
              CsSpacing.pageHorizontal,
              CsSpacing.xxl,
            ),
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: EditorialBackButton(color: AppColors.textPrimary),
              ),
              const SizedBox(height: CsSpacing.lg),
              Text(
                'Questions',
                style: CsTypography.screenTitle.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: CsSpacing.sm),
              CommunityActionLink(
                label: 'Ask your friends',
                light: true,
                onTap: _ask,
              ),
              const SizedBox(height: CsSpacing.md),
              if (snap.connectionState != ConnectionState.done)
                const Padding(
                  padding: EdgeInsets.all(CsSpacing.xl),
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: AppColors.forestGreen,
                    ),
                  ),
                )
              else if (asks.isEmpty)
                Text(
                  'No questions yet. Ask your friends where to go, and '
                  'their suggestions land here.',
                  style: CsTypography.editorialLead().copyWith(
                    color: AppColors.taupe,
                  ),
                )
              else
                for (final a in asks)
                  FriendAskRow(ask: a, light: true, onTap: () => _open(a.id)),
            ],
          );
        },
      ),
    ),
  );
}
