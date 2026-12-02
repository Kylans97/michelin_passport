// News in three parts and the article page with a photo band, Q&A and
// inline photos (20261101270000_add_news_sections_and_photos.sql).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/core/theme/cs_spacing.dart';
import 'package:michelin_passport/core/analytics/analytics_service.dart';
import 'package:michelin_passport/data/repositories/news_repository.dart';
import 'package:michelin_passport/features/news/news_article_detail_screen.dart';
import 'package:michelin_passport/features/news/news_screen.dart';
import 'package:michelin_passport/features/news/widgets/news_mentions_section.dart';
import 'package:michelin_passport/core/widgets/venue_thumbnail.dart';
import 'package:michelin_passport/models/news_article.dart';
import 'package:michelin_passport/models/private_chef.dart';
import 'package:michelin_passport/models/private_chef_photo.dart';

NewsArticle _article({
  String id = 'a1',
  String title = 'A Story',
  String body = 'Body text.',
  NewsSection section = NewsSection.story,
  DateTime? publishedAt,
}) => NewsArticle(
  id: id,
  title: title,
  body: body,
  section: section,
  publishedAt: publishedAt ?? DateTime(2026, 9, 1),
);

NewsArticlePhoto _photo(
  String id,
  int after, {
  int order = 0,
  String? caption,
}) => NewsArticlePhoto(
  id: id,
  imageUrl: 'https://example.test/$id.jpg',
  afterParagraph: after,
  displayOrder: order,
  caption: caption,
);

const _noVenues = NewsArticleVenues(restaurants: [], hotels: [], chefs: []);

void main() {
  group('NewsArticle', () {
    test('section reads from the wire, unknown values as a story', () {
      expect(NewsSection.fromWire('about'), NewsSection.about);
      expect(NewsSection.fromWire('interview'), NewsSection.interview);
      expect(NewsSection.fromWire('story'), NewsSection.story);
      expect(NewsSection.fromWire(null), NewsSection.story);
      expect(NewsSection.fromWire('podcast'), NewsSection.story);
      final parsed = NewsArticle.fromJson({
        'id': 'x',
        'title': 'T',
        'body': 'B',
        'published_at': '2026-11-02T10:00:00Z',
        'section': 'interview',
      });
      expect(parsed.section, NewsSection.interview);
    });

    test('a card shows card_title, or the title when there is none', () {
      final parsed = NewsArticle.fromJson({
        'id': 'x',
        'title': 'Fine Dining, Wherever You Are: A Conversation',
        'card_title': 'Fine Dining, Wherever You Are',
        'body': 'B',
        'published_at': '2026-11-06T10:00:00Z',
      });
      expect(parsed.title, 'Fine Dining, Wherever You Are: A Conversation');
      expect(parsed.shortTitle, 'Fine Dining, Wherever You Are');
      expect(_article(title: 'Only one').shortTitle, 'Only one');
      expect(
        NewsArticle(
          id: 'y',
          title: 'Kept',
          cardTitle: '  ',
          body: 'B',
          publishedAt: DateTime(2026, 11, 6),
        ).shortTitle,
        'Kept',
      );
    });

    test('blocks read the Q: and > prefixes, everything else is text', () {
      final a = _article(
        body:
            'Intro.\n\nQ: Where does a menu start?\n\nWith a product.\n\n'
            '> Every plate starts at the market.\n\nQuiet text with Q: inside.',
      );
      expect(a.blocks.map((b) => b.kind).toList(), [
        NewsBlockKind.text,
        NewsBlockKind.question,
        NewsBlockKind.text,
        NewsBlockKind.quote,
        NewsBlockKind.text,
      ]);
      expect(a.blocks[1].text, 'Where does a menu start?');
      expect(a.blocks[3].text, 'Every plate starts at the market.');
      expect(a.blocks[4].text, 'Quiet text with Q: inside.');
    });

    test('photos group by place and order; past the end goes to the end', () {
      final groups = groupNewsPhotos([
        _photo('c', 2, order: 1),
        _photo('a', 0),
        _photo('b', 2),
        _photo('z', 9),
      ], 3);
      expect(groups.keys.toList(), [0, 2, 3]);
      expect(groups[2]!.map((p) => p.id), ['b', 'c']);
      expect(groups[3]!.map((p) => p.id), ['z']);
    });
  });

  group('NewsScreen', () {
    // 2026-12-02: the newest interview or story leads as an image card,
    // the rest follow under "Earlier", the founder's piece closes the tab.
    testWidgets('newest piece leads, then Earlier, the founder last', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: NewsScreen(
            loadArticles: () async => [
              _article(
                id: 'w',
                title: 'Why we built it',
                section: NewsSection.about,
              ),
              _article(
                id: 'i',
                title: 'An interview',
                section: NewsSection.interview,
              ),
              _article(id: 's', title: 'A story'),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(NewsLeadCard), findsOneWidget);
      expect(
        tester.widget<NewsLeadCard>(find.byType(NewsLeadCard)).article.id,
        'i',
      );
      final story = tester.getTopLeft(find.text('A story')).dy;
      final why = tester.getTopLeft(find.text('Why we built it')).dy;
      expect(tester.getTopLeft(find.text('Earlier')).dy, lessThan(story));
      expect(story, lessThan(why));
      expect(find.text('From the founder · 1 September 2026'), findsOneWidget);
      expect(find.text('WHY MANTELIER'), findsNothing);
    });

    test('composeNewsFeed and moreNewsAfter', () {
      final about = _article(id: 'w', section: NewsSection.about);
      final a = _article(id: 'a');
      final b = _article(id: 'b', section: NewsSection.interview);
      final c = _article(id: 'c');
      final feed = composeNewsFeed([about, a, b, c]);
      expect(feed.lead?.id, 'a');
      expect(feed.rest.map((x) => x.id), ['b', 'c']);
      expect(feed.about?.id, 'w');
      expect(composeNewsFeed([about]).lead, isNull);
      expect(moreNewsAfter(a, [about, a, b, c]).map((x) => x.id), ['b', 'c']);
      expect(moreNewsAfter(c, [about, a, c]).map((x) => x.id), ['a', 'w']);
    });

    testWidgets('the title starts at the page margin, as on Explore and '
        'Passport', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: NewsScreen(loadArticles: () async => [])),
      );
      await tester.pump();
      expect(tester.getTopLeft(find.text('News')).dx, CsSpacing.pageHorizontal);
      expect(
        tester
            .getTopLeft(
              find.text('Stories, interviews and the world of Mantelier.'),
            )
            .dx,
        CsSpacing.pageHorizontal,
      );
    });
  });

  group('NewsArticleDetailScreen', () {
    Future<void> pumpDetail(
      WidgetTester tester,
      NewsArticle article,
      List<NewsArticlePhoto> photos,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NewsArticleDetailScreen(
            article: article,
            analytics: NoopAnalyticsService(),
            loadVenues: () async => _noVenues,
            loadPhotos: () async => photos,
          ),
        ),
      );
      await tester.pump();
    }

    // 2026-12-02: one meta line for every kind, and More from News.
    testWidgets('meta line and More from News, which opens the next piece', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      NewsArticle? opened;
      final next = _article(id: 'n', title: 'Next one');
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NewsArticleDetailScreen(
                      article: _article(
                        title: 'Why',
                        section: NewsSection.about,
                      ),
                      analytics: NoopAnalyticsService(),
                      loadVenues: () async => _noVenues,
                      loadPhotos: () async => const [],
                      moreArticles: [next],
                      onOpenArticle: (a) => opened = a,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('FROM THE FOUNDER · 1 SEPTEMBER 2026'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Next one'), 300);
      expect(find.text('More from News'), findsOneWidget);
      await tester.tap(find.text('Next one'));
      await tester.pumpAndSettle();
      expect(opened?.id, 'n');
    });

    // 2026-12-02: a chef's face is in private_chef_photos, not
    // profile_image_url; the mention row showed the line drawing.
    testWidgets('a mentioned chef shows their photo, not the drawing', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: NewsArticleDetailScreen(
            article: _article(section: NewsSection.interview),
            analytics: NoopAnalyticsService(),
            loadPhotos: () async => const [],
            loadVenues: () async => const NewsArticleVenues(
              restaurants: [],
              hotels: [],
              chefs: [
                PrivateChef(
                  id: 'c1',
                  slug: 'lucas',
                  displayName: 'Lucas de Jager',
                  homeCity: 'Breda',
                  travelAvailable: true,
                  priceOnRequest: true,
                ),
              ],
              chefPhotos: {
                'c1': PrivateChefPhoto(
                  id: 'p1',
                  privateChefId: 'c1',
                  imageUrl: 'https://example.test/lucas.jpg',
                ),
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.scrollUntilVisible(find.text('Lucas de Jager'), 300);
      expect(find.text('Private chef · Breda'), findsOneWidget);
      final thumb = tester.widget<VenueThumbnail>(find.byType(VenueThumbnail));
      expect(thumb.imageUrl, 'https://example.test/lucas.jpg');
    });

    testWidgets('an interview shows its questions, quote and photos in place', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        _article(
          title: 'At the table',
          section: NewsSection.interview,
          body:
              'Intro.\n\nQ: Where does it start?\n\nAt the market.\n\n> A quote.',
        ),
        [
          _photo('p1', 1, caption: 'The dining room'),
          _photo('g1', 3),
          _photo('g2', 3, order: 1),
        ],
      );
      expect(find.textContaining('INTERVIEW'), findsOneWidget);
      expect(find.text('Where does it start?'), findsOneWidget);
      expect(find.text('A quote.'), findsOneWidget);
      expect(find.text('The dining room'), findsOneWidget);
      // One single photo and one two-photo gallery.
      expect(find.byType(PageView), findsOneWidget);
      // The single photo sits between the intro and the question.
      final intro = tester.getTopLeft(find.text('Intro.')).dy;
      final caption = tester.getTopLeft(find.text('The dining room')).dy;
      final question = tester.getTopLeft(find.text('Where does it start?')).dy;
      expect(intro, lessThan(caption));
      expect(caption, lessThan(question));
    });

    testWidgets('each question has its own rule above it, answers none', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        _article(
          section: NewsSection.interview,
          body: 'Intro.\n\nQ: One?\n\nAnswer.\n\nQ: Two?\n\nAnswer two.',
        ),
        const [],
      );
      final rules = find.byKey(const ValueKey('news-question-rule'));
      expect(rules, findsNWidgets(2));
      final rule = tester.getTopLeft(rules.first).dy;
      final question = tester.getTopLeft(find.text('One?')).dy;
      final intro = tester.getBottomLeft(find.text('Intro.')).dy;
      expect(intro, lessThan(rule));
      expect(rule, lessThan(question));
    });

    testWidgets('small photos sit as one row of squares with their credit '
        'said once', (tester) async {
      await pumpDetail(tester, _article(body: 'One.\n\nTwo.'), [
        for (var i = 0; i < 4; i++)
          NewsArticlePhoto(
            id: 's$i',
            imageUrl: 'https://example.test/s$i.jpg',
            afterParagraph: 9,
            displayOrder: i,
            caption: 'Photos: a chef',
            isSmall: true,
          ),
      ]);
      expect(find.byType(PageView), findsNothing);
      expect(find.text('Photos: a chef'), findsOneWidget);
      final two = tester.getTopLeft(find.text('Two.')).dy;
      final credit = tester.getTopLeft(find.text('Photos: a chef')).dy;
      expect(two, lessThan(credit));
    });

    testWidgets('a failed photo lookup still shows the article', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: NewsArticleDetailScreen(
            article: _article(title: 'Still here'),
            analytics: NoopAnalyticsService(),
            loadVenues: () async => _noVenues,
            loadPhotos: () async => throw Exception('offline'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Still here'), findsOneWidget);
      expect(find.text('Body text.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('NewsMentionsSection', () {
    testWidgets('lists the short title and opens the article on a tap', (
      tester,
    ) async {
      NewsArticle? opened;
      final article = NewsArticle(
        id: 'i',
        title: 'A long title: with a conversation after it',
        cardTitle: 'A long title',
        body: 'B',
        section: NewsSection.interview,
        publishedAt: DateTime(2026, 11, 6),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewsMentionsSection(
              articles: [article],
              onTapArticle: (a) => opened = a,
            ),
          ),
        ),
      );
      expect(find.text('In the news'), findsOneWidget);
      expect(find.text('A long title'), findsOneWidget);
      expect(find.textContaining('Interview · '), findsOneWidget);
      await tester.tap(find.text('A long title'));
      expect(opened, same(article));
    });

    testWidgets('renders nothing without articles', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewsMentionsSection(articles: const [], onTapArticle: (_) {}),
          ),
        ),
      );
      expect(find.text('In the news'), findsNothing);
    });
  });
}
