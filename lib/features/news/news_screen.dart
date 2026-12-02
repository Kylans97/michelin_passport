import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/cs_spacing.dart';
import '../../core/theme/cs_typography.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../data/repositories/news_repository.dart';
import '../../models/news_article.dart';
import 'news_article_detail_screen.dart';
import '../../core/widgets/app_network_image.dart';

const _monthNames = [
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

String formatNewsDate(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

/// What kind of piece, in words: the label before the date on the
/// overview and on the article (2026-12-02, the same on both).
String newsSectionLabel(NewsSection section) => switch (section) {
  NewsSection.about => 'From the founder',
  NewsSection.interview => 'Interview',
  NewsSection.story => 'Story',
};

/// "Interview · 6 November 2026".
String newsMetaLine(NewsArticle article) =>
    '${newsSectionLabel(article.section)} · '
    '${formatNewsDate(article.publishedAt)}';

/// The tab's order since 2026-12-02: the newest interview or story leads,
/// the rest follow newest first, and the founder's piece closes the tab
/// rather than standing on top of everything new. [articles] arrive newest
/// first already; this keeps that order and only sets [about] aside.
({NewsArticle? lead, List<NewsArticle> rest, NewsArticle? about})
composeNewsFeed(List<NewsArticle> articles) {
  final about = articles
      .where((a) => a.section == NewsSection.about)
      .firstOrNull;
  final pieces = [
    for (final a in articles)
      if (a.section != NewsSection.about) a,
  ];
  return (
    lead: pieces.firstOrNull,
    rest: pieces.length > 1 ? pieces.sublist(1) : const [],
    about: about,
  );
}

/// Up to [count] other pieces to read after [current], newest first, the
/// founder's piece last; used by the article's "More from News".
List<NewsArticle> moreNewsAfter(
  NewsArticle current,
  List<NewsArticle> articles, {
  int count = 2,
}) {
  final others = [
    for (final a in articles)
      if (a.id != current.id && a.section != NewsSection.about) a,
    for (final a in articles)
      if (a.id != current.id && a.section == NewsSection.about) a,
  ];
  return others.take(count).toList();
}

/// News (2026-12-02, see [composeNewsFeed]): the newest interview or
/// story as a full-width image card, the rest as rows under "Earlier",
/// and the founder's "Why I built Mantelier" as a quiet row at the foot.
/// From 20261101270000 until then: the "Why Mantelier" article on top,
/// then Interviews as a horizontal row, then Stories as a list. Before the sections, News
/// V1 was a plain list, newest first (`published_at desc`, not
/// `created_at`, so an article can be scheduled ahead of its actual
/// authoring date). No categories, tags, comments, or read state —
/// deliberately out of scope for V1. A bottom-tab body (no own
/// [Scaffold], matching [ExploreScreen]/[PassportScreen]'s established
/// convention — the shared tab shell in `app.dart` already provides
/// one).
///
/// [loadArticles] is an optional, zero-argument DI seam — same
/// convention as [PrivacySettingsScreen]'s own
/// [loadDiscoverable]/[setDiscoverable] — so this screen's real
/// load/render behavior can be tested without a live Supabase session.
class NewsScreen extends StatefulWidget {
  final Future<List<NewsArticle>> Function()? loadArticles;

  const NewsScreen({super.key, this.loadArticles});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  late Future<List<NewsArticle>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final load =
        widget.loadArticles ??
        () => NewsRepository(Supabase.instance.client).getPublishedArticles();
    setState(() {
      _future = load();
    });
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.deepGreen,
    child: Column(
      // Stretch, as Passport's does: without it the header shrinks to its
      // text and sits centred, so "News" started right of Explore's and
      // Passport's titles.
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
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
                  'News',
                  style: CsTypography.screenTitle.copyWith(
                    color: AppColors.ivory,
                  ),
                ),
                const SizedBox(height: CsSpacing.xs),
                Text(
                  'Stories, interviews and the world of Mantelier.',
                  style: CsTypography.body.copyWith(
                    color: AppColors.secondaryOnDark,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<NewsArticle>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.secondaryOnDark,
                    strokeWidth: 1.5,
                  ),
                );
              }
              if (snap.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Could not load News',
                        style: CsTypography.body.copyWith(
                          color: AppColors.secondaryOnDark,
                        ),
                      ),
                      const SizedBox(height: CsSpacing.md),
                      TextButton(
                        onPressed: _load,
                        child: Text(
                          'Retry',
                          style: CsTypography.bodyMedium.copyWith(
                            color: AppColors.ivory,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              final articles = snap.data ?? const [];
              if (articles.isEmpty) {
                return Center(
                  child: Text(
                    'No stories yet.',
                    style: CsTypography.body.copyWith(
                      color: AppColors.secondaryOnDark,
                    ),
                  ),
                );
              }
              final feed = composeNewsFeed(articles);
              void open(NewsArticle article) => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NewsArticleDetailScreen(
                    article: article,
                    moreArticles: moreNewsAfter(article, articles),
                    onOpenArticle: open,
                  ),
                ),
              );
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  CsSpacing.pageHorizontal,
                  0,
                  CsSpacing.pageHorizontal,
                  floatingNavClearance(context),
                ),
                children: [
                  if (feed.lead case final lead?)
                    NewsLeadCard(article: lead, onTap: () => open(lead)),
                  if (feed.rest.isNotEmpty) ...[
                    const SizedBox(height: CsSpacing.section),
                    const _NewsHeading('Earlier'),
                    const SizedBox(height: CsSpacing.sm),
                    for (final article in feed.rest)
                      NewsArticleRow(
                        article: article,
                        onTap: () => open(article),
                      ),
                  ],
                  if (feed.about case final about?) ...[
                    SizedBox(height: feed.lead == null ? 0 : CsSpacing.section),
                    NewsArticleRow(
                      article: about,
                      onTap: () => open(about),
                      lastHairline: true,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// A sentence-case heading in the serif (2026-12-02; the tab had
/// uppercase INTERVIEWS and STORIES labels).
class _NewsHeading extends StatelessWidget {
  final String text;
  const _NewsHeading(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: CsTypography.placeTitle.copyWith(
      color: AppColors.textOnDark,
      fontSize: 20,
    ),
  );
}

/// The newest piece, full width: its photo with the kind of piece, the
/// title in the serif and the date over a soft fade at the foot, the
/// editorial image card of DESIGN.md. Without a photo, the same card on
/// forest green.
class NewsLeadCard extends StatelessWidget {
  final NewsArticle article;
  final VoidCallback onTap;

  const NewsLeadCard({super.key, required this.article, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasImage = (article.imageUrl ?? '').isNotEmpty;
    return Semantics(
      button: true,
      label: '${newsSectionLabel(article.section)}: ${article.shortTitle}',
      excludeSemantics: true,
      child: AspectRatio(
        // Shorter without a photo: a tall green block with a title at its
        // foot would read as a missing image.
        aspectRatio: hasImage ? 4 / 5 : 16 / 10,
        child: Material(
          color: AppColors.forestGreen,
          borderRadius: BorderRadius.circular(CsRadius.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasImage)
                  AppNetworkImage(
                    article.imageUrl!,
                    fit: BoxFit.cover,
                    alignment: Alignment(
                      article.alignmentX,
                      article.alignmentY,
                    ),
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.45, 1],
                      colors: [Colors.transparent, AppColors.heroGradientEnd],
                    ),
                  ),
                ),
                Positioned(
                  left: CsSpacing.lg,
                  right: CsSpacing.lg,
                  bottom: CsSpacing.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        newsSectionLabel(article.section).toUpperCase(),
                        style: CsTypography.eyebrow.copyWith(
                          color: AppColors.terracottaOnDark,
                        ),
                      ),
                      const SizedBox(height: CsSpacing.xs),
                      Text(
                        article.shortTitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.placeTitle.copyWith(
                          fontSize: 26,
                          height: 1.15,
                          color: AppColors.ivory,
                        ),
                      ),
                      const SizedBox(height: CsSpacing.xs),
                      Text(
                        formatNewsDate(article.publishedAt),
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.secondaryOnDark,
                        ),
                      ),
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

/// One piece as a row on the green: its photo (none when it has none),
/// the title in the serif and "Interview · 6 November 2026" under it, a
/// hairline above. [lastHairline] also draws one below, for a row that
/// stands on its own (the founder's piece at the foot of the tab).
class NewsArticleRow extends StatelessWidget {
  final NewsArticle article;
  final VoidCallback onTap;
  final bool lastHairline;

  const NewsArticleRow({
    super.key,
    required this.article,
    required this.onTap,
    this.lastHairline = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = (article.imageUrl ?? '').isNotEmpty;
    const hairline = BorderSide(color: AppColors.hairlineOnGreen);
    return Semantics(
      button: true,
      label: '${article.shortTitle}, ${newsMetaLine(article)}',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                top: hairline,
                bottom: lastHairline ? hairline : BorderSide.none,
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: CsSpacing.md),
            child: Row(
              children: [
                if (hasImage) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: AppNetworkImage(
                        article.imageUrl!,
                        fit: BoxFit.cover,
                        alignment: Alignment(
                          article.alignmentX,
                          article.alignmentY,
                        ),
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: AppColors.forestGreen),
                      ),
                    ),
                  ),
                  const SizedBox(width: CsSpacing.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        article.shortTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.placeTitle.copyWith(
                          fontSize: 17,
                          color: AppColors.ivory,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        newsMetaLine(article),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CsTypography.metadata.copyWith(
                          color: AppColors.secondaryOnDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.secondaryOnDark,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
