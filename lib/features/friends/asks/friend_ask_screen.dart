import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/analytics_properties.dart';
import '../../../core/analytics/screen_usage.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/cs_spacing.dart';
import '../../../core/theme/cs_surface_context.dart';
import '../../../core/theme/cs_typography.dart';
import '../../../core/widgets/cs_primary_button.dart';
import '../../../core/widgets/editorial_back_button.dart';
import '../../../data/repositories/friend_asks_repository.dart';
import '../../../data/repositories/wishlist_repository.dart';
import '../../../models/content_report.dart';
import '../../../models/friend_ask.dart';
import '../../../models/passport_venue.dart';
import '../../groups/group_post_open.dart' show openGroupVenue;
import '../../reports/widgets/report_content_sheet.dart';
import 'suggest_place_sheet.dart';

/// One question to friends (20261102500000): the question, a way to
/// suggest a place when it was sent to you, and every suggestion as a
/// card, the same place from several friends shown once.
class FriendAskScreen extends StatefulWidget {
  final String askId;
  const FriendAskScreen({super.key, required this.askId});

  @override
  State<FriendAskScreen> createState() => _FriendAskScreenState();
}

class _FriendAskScreenState extends State<FriendAskScreen> {
  late final _client = Supabase.instance.client;
  late final _repo = FriendAsksRepository(_client);
  late Future<(FriendAsk?, List<FriendAskAnswer>)> _future = _load();
  final Set<String> _saved = {};

  @override
  void initState() {
    super.initState();
    trackScreenOpened(AnalyticsScreen.friendAsk);
  }

  Future<(FriendAsk?, List<FriendAskAnswer>)> _load() async {
    final ask = await _repo.byId(widget.askId);
    if (ask == null) return (null, const <FriendAskAnswer>[]);
    return (ask, await _repo.answers(widget.askId));
  }

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _suggest(FriendAsk ask) async {
    final where = ask.placeLabel;
    final sent = await showSuggestPlaceSheet(
      context,
      title: 'A tip for ${ask.authorFirstName}',
      subtitle: where == null ? ask.question : '${ask.question} · $where',
      cityId: ask.cityId,
      countryCode: ask.cityId == null ? ask.countryCode : null,
      restaurants: ask.acceptsRestaurants,
      hotels: ask.acceptsHotels,
      sendLabel: 'Send to ${ask.authorFirstName}',
      onSend: (venue, note) async {
        await _repo.answer(
          askId: ask.id,
          hotel: venue is HotelVenue,
          venueId: switch (venue) {
            RestaurantVenue(:final restaurant) => restaurant.id,
            HotelVenue(:final hotel) => hotel.id,
          },
          note: note,
        );
        trackFeatureUsed(AnalyticsEvent.friendAskAnswered);
      },
      errorFor: (e) => friendAskErrorMessage(
        e,
        fallback: 'Could not send your suggestion. Please try again.',
      ),
    );
    if (sent && mounted) _reload();
  }

  Future<void> _pass(FriendAsk ask) async {
    try {
      await _repo.pass(ask.id);
      trackFeatureUsed(AnalyticsEvent.friendAskPassed);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      _snack('Could not update. Please try again.');
    }
  }

  Future<void> _save(FriendAskAnswer a) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    final repo = WishlistRepository(_client);
    try {
      if (a.isHotel) {
        await repo.addHotel(userId: uid, hotelId: a.entityId);
      } else {
        await repo.add(userId: uid, restaurantId: a.entityId);
      }
      trackFeatureUsed(AnalyticsEvent.friendAskAnswerSaved);
      if (mounted) setState(() => _saved.add(a.venueKey));
    } catch (_) {
      _snack('Could not save. It may already be on your wishlist.');
    }
  }

  Future<void> _remove(FriendAskAnswer a) async {
    try {
      await _repo.removeAnswer(a.id);
      _reload();
    } catch (_) {
      _snack('Could not remove. Please try again.');
    }
  }

  Future<void> _close(FriendAsk ask) async {
    try {
      await _repo.close(ask.id);
      _reload();
    } catch (_) {
      _snack('Could not close. Please try again.');
    }
  }

  Future<void> _delete(FriendAsk ask) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this question?'),
        content: const Text(
          'Its suggestions go with it, for you and your friends.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.delete(ask.id);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      _snack('Could not delete. Please try again.');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: FutureBuilder<(FriendAsk?, List<FriendAskAnswer>)>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: AppColors.forestGreen,
              ),
            );
          }
          if (snap.hasError) {
            return _Message(
              text: 'Could not load this question.',
              onRetry: _reload,
            );
          }
          final (ask, answers) = snap.data ?? (null, const <FriendAskAnswer>[]);
          if (ask == null) {
            return const _Message(text: 'This question is no longer here.');
          }
          return _body(ask, answers);
        },
      ),
    ),
  );

  Widget _body(FriendAsk ask, List<FriendAskAnswer> answers) {
    final suggestions = groupFriendAskAnswers(answers);
    final where = ask.placeLabel;
    final status = ask.isOpen ? 'Open until ${_date(ask.closesAt)}' : 'Closed';
    final canSuggest = !ask.isMine && ask.isOpen;
    return RefreshIndicator(
      color: AppColors.forestGreen,
      onRefresh: () async => _reload(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.sm,
          CsSpacing.pageHorizontal,
          CsSpacing.xxl,
        ),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const EditorialBackButton(color: AppColors.textPrimary),
              if (ask.isMine)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz, color: AppColors.taupe),
                  onSelected: (v) => v == 'close' ? _close(ask) : _delete(ask),
                  itemBuilder: (_) => [
                    if (ask.isOpen)
                      const PopupMenuItem(
                        value: 'close',
                        child: Text('Close question'),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete question'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: CsSpacing.lg),
          Text(
            ask.isMine
                ? 'YOUR QUESTION'
                : '${ask.authorFirstName.toUpperCase()} ASKS',
            style: CsTypography.editorialLabel().copyWith(
              color: AppColors.terracotta,
            ),
          ),
          const SizedBox(height: CsSpacing.sm),
          Text(
            ask.question,
            style: CsTypography.editorialTitle(
              size: 28,
            ).copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: CsSpacing.sm),
          Text(
            [?where, ask.wantsLabel, status].join(' · '),
            style: CsTypography.metadata.copyWith(color: AppColors.taupe),
          ),
          if (canSuggest) ...[
            const SizedBox(height: CsSpacing.lg),
            CsPrimaryButton(
              label: ask.myAnswerCount == 0
                  ? 'Suggest a place'
                  : 'Suggest another place',
              surface: CsSurface.light,
              onTap: () => _suggest(ask),
            ),
            if (ask.myAnswerCount == 0 && !ask.passed)
              Center(
                child: TextButton(
                  onPressed: () => _pass(ask),
                  child: Text(
                    'No idea',
                    style: CsTypography.bodyMedium.copyWith(
                      color: AppColors.taupe,
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: CsSpacing.xl),
          Text(
            suggestions.isEmpty
                ? 'SUGGESTIONS'
                : '${suggestions.length} '
                      '${suggestions.length == 1 ? 'SUGGESTION' : 'SUGGESTIONS'}',
            style: CsTypography.editorialLabel().copyWith(
              color: AppColors.taupe,
            ),
          ),
          const SizedBox(height: CsSpacing.sm),
          if (suggestions.isEmpty)
            Text(
              ask.isMine
                  ? 'No suggestions yet. Your friends have your question.'
                  : 'No suggestions yet. Yours could be the first.',
              style: CsTypography.editorialLead().copyWith(
                color: AppColors.taupe,
              ),
            )
          else
            for (final s in suggestions)
              _SuggestionCard(
                suggestion: s,
                askerFirstName: ask.isMine ? 'you' : ask.authorFirstName,
                canSave: ask.isMine,
                saved: _saved.contains(s.first.venueKey),
                onOpen: () => openGroupVenue(
                  context,
                  s.first.entityType,
                  s.first.entityId,
                ),
                onSave: () => _save(s.first),
                onRemove: (a) => _remove(a),
                onReport: (a) => showReportSheet(
                  context,
                  contentType: ReportContentType.friendAskAnswer,
                  contentId: a.id,
                ),
                canRemoveOthers: ask.isMine,
              ),
        ],
      ),
    );
  }

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  String _date(DateTime d) {
    final local = d.toLocal();
    return '${local.day} ${_months[local.month - 1]}';
  }
}

class _SuggestionCard extends StatelessWidget {
  final FriendAskSuggestion suggestion;
  final String askerFirstName;
  final bool canSave;
  final bool saved;
  final bool canRemoveOthers;
  final VoidCallback onOpen;
  final VoidCallback onSave;
  final void Function(FriendAskAnswer) onRemove;
  final void Function(FriendAskAnswer) onReport;

  const _SuggestionCard({
    required this.suggestion,
    required this.askerFirstName,
    required this.canSave,
    required this.saved,
    required this.canRemoveOthers,
    required this.onOpen,
    required this.onSave,
    required this.onRemove,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    final first = suggestion.first;
    final notes = [
      for (final a in suggestion.answers)
        if (a.note != null && a.note!.isNotEmpty) a,
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: CsSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.subtleBorderLight),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(CsSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            first.venueName,
                            style: CsTypography.editorialTitle(
                              size: 18,
                            ).copyWith(color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              first.isHotel ? 'Hotel' : 'Restaurant',
                              ?first.venueCity,
                            ].join(' · '),
                            style: CsTypography.metadata.copyWith(
                              color: AppColors.taupe,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canSave)
                      TextButton.icon(
                        onPressed: saved ? null : onSave,
                        icon: Icon(
                          saved ? Icons.bookmark : Icons.bookmark_border,
                          size: 18,
                          color: AppColors.forestGreen,
                        ),
                        label: Text(
                          saved ? 'Saved' : 'Save',
                          style: CsTypography.metadata.copyWith(
                            color: AppColors.forestGreen,
                          ),
                        ),
                      ),
                    _AnswerMenu(
                      answers: suggestion.answers,
                      canRemoveOthers: canRemoveOthers,
                      onRemove: onRemove,
                      onReport: onReport,
                    ),
                  ],
                ),
                const SizedBox(height: CsSpacing.sm),
                Text(
                  'Suggested by ${suggestion.byLine(askerFirstName)}',
                  style: CsTypography.metadata.copyWith(
                    color: AppColors.forestGreen,
                  ),
                ),
                for (final a in notes) ...[
                  const SizedBox(height: CsSpacing.sm),
                  Text(
                    '“${a.note}”',
                    style: CsTypography.editorialBody.copyWith(
                      color: AppColors.textPrimary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  if (suggestion.answers.length > 1)
                    Text(
                      a.isMine || a.authorId != null
                          ? a.authorLabel
                          : 'A friend of $askerFirstName',
                      style: CsTypography.metadata.copyWith(
                        color: AppColors.taupe,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Remove your own suggestion (or, for the asker, any), or report one.
class _AnswerMenu extends StatelessWidget {
  final List<FriendAskAnswer> answers;
  final bool canRemoveOthers;
  final void Function(FriendAskAnswer) onRemove;
  final void Function(FriendAskAnswer) onReport;

  const _AnswerMenu({
    required this.answers,
    required this.canRemoveOthers,
    required this.onRemove,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    final items = <PopupMenuEntry<(String, FriendAskAnswer)>>[];
    for (final a in answers) {
      final who = answers.length > 1 ? ' (${a.authorLabel})' : '';
      if (a.isMine || canRemoveOthers) {
        items.add(
          PopupMenuItem(
            value: ('remove', a),
            child: Text(a.isMine ? 'Remove my suggestion' : 'Remove$who'),
          ),
        );
      }
      if (!a.isMine) {
        items.add(
          PopupMenuItem(value: ('report', a), child: Text('Report$who')),
        );
      }
    }
    if (items.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<(String, FriendAskAnswer)>(
      icon: const Icon(Icons.more_horiz, color: AppColors.taupe, size: 20),
      onSelected: (v) => v.$1 == 'remove' ? onRemove(v.$2) : onReport(v.$2),
      itemBuilder: (_) => items,
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  final VoidCallback? onRetry;
  const _Message({required this.text, this.onRetry});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(
          CsSpacing.pageHorizontal,
          CsSpacing.sm,
          CsSpacing.pageHorizontal,
          0,
        ),
        child: EditorialBackButton(color: AppColors.textPrimary),
      ),
      Expanded(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: CsTypography.body.copyWith(color: AppColors.taupe),
              ),
              if (onRetry != null)
                TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    ],
  );
}
