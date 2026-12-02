// Covers editor's notes and hottest places (20261102150000) and the venue
// action row chosen on 2026-11-30: the note section on a venue page, the
// writer's link, the editor screen (draft, publish, remove, the hottest
// place switch), Review's list of notes to write, Community's Hottest
// Places hero (editorial picks first, the community's number one while
// there are none), and the quiet second row of member actions.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:michelin_passport/core/widgets/cs_header_drawing.dart';
import 'package:michelin_passport/core/widgets/editor_note_section.dart';
import 'package:michelin_passport/core/widgets/venue_utility_actions.dart';
import 'package:michelin_passport/data/repositories/editor_note_repository.dart';
import 'package:michelin_passport/data/repositories/hottest_places_repository.dart';
import 'package:michelin_passport/data/repositories/review_repository.dart';
import 'package:michelin_passport/features/community/community_screen.dart';
import 'package:michelin_passport/features/editor_notes/editor_note_editor_screen.dart';
import 'package:michelin_passport/features/editor_notes/venue_editor_note.dart';
import 'package:michelin_passport/features/review/review_queue_screen.dart';
import 'package:michelin_passport/models/ranking_entry.dart';
import 'package:michelin_passport/models/review_item.dart';

SupabaseClient _dummyClient() => SupabaseClient(
  'https://test.supabase.co',
  'test-anon-key',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

class _FakeNotes extends EditorNoteRepository {
  _FakeNotes({
    this.published,
    this.draft,
    this.canWriteNotes = false,
    this.tasks = const [],
  }) : super(_dummyClient());

  String? published;
  EditorNoteDraft? draft;
  final bool canWriteNotes;
  List<EditorNoteTask> tasks;
  final calls = <String>[];

  @override
  Future<String?> loadPublished({
    required String venueType,
    required String venueId,
  }) async => published;

  @override
  Future<bool> canWrite() async => canWriteNotes;

  @override
  Future<EditorNoteDraft?> loadDraft({
    required String venueType,
    required String venueId,
  }) async => draft;

  @override
  Future<void> save({
    required String venueType,
    required String venueId,
    required String body,
    required bool publish,
  }) async {
    calls.add('save:$venueType:$venueId:$body:$publish');
    if (publish) published = body;
  }

  @override
  Future<void> delete({
    required String venueType,
    required String venueId,
  }) async {
    calls.add('delete:$venueType:$venueId');
    published = null;
  }

  @override
  Future<List<EditorNoteTask>> loadTasks() async => tasks;
}

class _FakeHottest extends HottestPlacesRepository {
  _FakeHottest() : super(_dummyClient());
  bool hottest = false;
  final calls = <String>[];

  @override
  Future<List<HottestPlace>> loadCurrent() async => const [];

  @override
  Future<bool> isHottest(String restaurantId) async => hottest;

  @override
  Future<void> setHottest(String restaurantId, {required bool hottest}) async {
    calls.add('set:$restaurantId:$hottest');
    this.hottest = hottest;
  }
}

class _FakeReviewRepo extends ReviewRepository {
  _FakeReviewRepo() : super(_dummyClient());
  @override
  Future<List<ReviewItem>> loadQueue() async => const [];
}

Widget _page(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  group('EditorNoteSection', () {
    testWidgets('shows nothing without a note or a writer', (tester) async {
      await tester.pumpWidget(_page(const EditorNoteSection(text: '  ')));
      expect(find.text("EDITOR'S NOTE"), findsNothing);
      expect(find.byType(TextButton), findsNothing);
    });

    testWidgets('a published note is signed and shown', (tester) async {
      await tester.pumpWidget(
        _page(const EditorNoteSection(text: 'Go for the langoustine.')),
      );
      expect(find.text("EDITOR'S NOTE"), findsOneWidget);
      expect(find.text('Go for the langoustine.'), findsOneWidget);
      expect(find.text("Edit editor's note"), findsNothing);
    });

    testWidgets('a writer sees a link to write one when there is none', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page(EditorNoteSection(text: null, onEdit: () {})),
      );
      expect(find.text("Write an editor's note"), findsOneWidget);
      expect(find.text("EDITOR'S NOTE"), findsNothing);
    });

    // 2026-12-02: the note opens the venue page, so a long one folds.
    testWidgets('a short note shows whole, without Read more', (tester) async {
      await tester.pumpWidget(
        _page(const EditorNoteSection(text: 'Go for the langoustine.')),
      );
      expect(find.text('Read more'), findsNothing);
    });

    testWidgets('a long note folds to five lines and opens on Read more', (
      tester,
    ) async {
      final long = List.filled(
        40,
        'A memorable evening by the canal.',
      ).join(' ');
      await tester.pumpWidget(_page(EditorNoteSection(text: long)));
      expect(tester.widget<Text>(find.text(long)).maxLines, 5);
      await tester.tap(find.text('Read more'));
      await tester.pump();
      expect(tester.widget<Text>(find.text(long)).maxLines, isNull);
      expect(find.text('Show less'), findsOneWidget);
    });
  });

  group('VenueEditorNote', () {
    testWidgets('a member sees the published note, no writer link', (
      tester,
    ) async {
      final notes = _FakeNotes(published: 'Worth the trip.');
      await tester.pumpWidget(
        _page(
          VenueEditorNote(
            venueType: 'restaurant',
            venueId: 'r1',
            venueName: 'Parkheuvel',
            repository: notes,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Worth the trip.'), findsOneWidget);
      expect(find.text("Edit editor's note"), findsNothing);
    });

    testWidgets('nothing at all without a note, for a member', (tester) async {
      await tester.pumpWidget(
        _page(
          VenueEditorNote(
            venueType: 'hotel',
            venueId: 'h1',
            venueName: 'Aman',
            repository: _FakeNotes(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EditorNoteSection), findsNothing);
    });

    testWidgets('a writer gets the link, but not in a manager preview', (
      tester,
    ) async {
      final notes = _FakeNotes(canWriteNotes: true);
      await tester.pumpWidget(
        _page(
          VenueEditorNote(
            venueType: 'restaurant',
            venueId: 'r1',
            venueName: 'Parkheuvel',
            repository: notes,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("Write an editor's note"), findsOneWidget);

      await tester.pumpWidget(
        _page(
          VenueEditorNote(
            key: const ValueKey('preview'),
            venueType: 'restaurant',
            venueId: 'r1',
            venueName: 'Parkheuvel',
            allowEdit: false,
            repository: notes,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("Write an editor's note"), findsNothing);
    });
  });

  group('EditorNoteEditorScreen', () {
    testWidgets('publishes the text, and shows how it reads on the page', (
      tester,
    ) async {
      final notes = _FakeNotes();
      final hottest = _FakeHottest();
      await tester.pumpWidget(
        MaterialApp(
          home: EditorNoteEditorScreen(
            venueType: 'restaurant',
            venueId: 'r1',
            venueName: 'Parkheuvel',
            repository: notes,
            hottestRepository: hottest,
            isAdmin: () async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No note yet.'), findsOneWidget);
      expect(find.text('Remove note'), findsNothing);

      await tester.enterText(find.byType(TextField), '  On the river.  ');
      await tester.pump();
      expect(find.text('ON THE PAGE'), findsOneWidget);
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(notes.calls, ['save:restaurant:r1:On the river.:true']);
    });

    testWidgets('a draft can be saved, and an existing note removed', (
      tester,
    ) async {
      final notes = _FakeNotes(
        draft: EditorNoteDraft(
          body: 'Old text',
          publishedAt: DateTime(2026, 11, 30),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: EditorNoteEditorScreen(
            venueType: 'hotel',
            venueId: 'h1',
            venueName: 'Aman',
            repository: notes,
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Hotels have no hottest place switch.
      expect(find.text('Hottest place'), findsNothing);
      expect(find.text('Old text'), findsWidgets);
      expect(find.text('Take offline, keep as draft'), findsOneWidget);

      await tester.ensureVisible(find.text('Remove note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(notes.calls, ['delete:hotel:h1']);
    });

    testWidgets('the hottest place switch marks the restaurant', (
      tester,
    ) async {
      final hottest = _FakeHottest();
      await tester.pumpWidget(
        MaterialApp(
          home: EditorNoteEditorScreen(
            venueType: 'restaurant',
            venueId: 'r1',
            venueName: 'Parkheuvel',
            repository: _FakeNotes(),
            hottestRepository: hottest,
            isAdmin: () async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hottest place'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(hottest.calls, ['set:r1:true']);
    });

    testWidgets('an editor who is not an admin sees no hottest switch, and '
        'publishing a note marks nothing', (tester) async {
      final notes = _FakeNotes();
      final hottest = _FakeHottest();
      await tester.pumpWidget(
        MaterialApp(
          home: EditorNoteEditorScreen(
            venueType: 'restaurant',
            venueId: 'r1',
            venueName: 'Parkheuvel',
            repository: notes,
            hottestRepository: hottest,
            isAdmin: () async => false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hottest place'), findsNothing);
      expect(find.byType(Switch), findsNothing);

      await tester.enterText(find.byType(TextField), 'On the river.');
      await tester.pump();
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(notes.calls, ['save:restaurant:r1:On the river.:true']);
      expect(hottest.calls, isEmpty);
    });
  });

  group('Review', () {
    testWidgets('hottest places without a note are listed as tasks', (
      tester,
    ) async {
      final notes = _FakeNotes(
        canWriteNotes: true,
        tasks: const [
          EditorNoteTask(
            venueType: 'restaurant',
            venueId: 'r1',
            venueName: 'Parkheuvel',
            venueCity: 'Rotterdam',
          ),
          EditorNoteTask(
            venueType: 'restaurant',
            venueId: 'r2',
            venueName: 'Flore',
            venueCity: 'Amsterdam',
            hasDraft: true,
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ReviewQueueScreen(
            repository: _FakeReviewRepo(),
            editorNoteRepository: notes,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("EDITOR'S NOTES TO WRITE · 2"), findsOneWidget);
      expect(
        find.text('Hottest place · Rotterdam · no note yet'),
        findsOneWidget,
      );
      expect(
        find.text('Hottest place · Amsterdam · draft started'),
        findsOneWidget,
      );
      expect(find.text('Nothing waiting for review.'), findsNothing);

      // A task opens the editor for that venue.
      await tester.tap(find.text('Parkheuvel'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorNoteEditorScreen), findsOneWidget);
    });

    testWidgets('no tasks and no queue still says nothing is waiting', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ReviewQueueScreen(
            repository: _FakeReviewRepo(),
            editorNoteRepository: _FakeNotes(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nothing waiting for review.'), findsOneWidget);
    });
  });

  group('Community Hottest Places hero', () {
    const ranked = CommunityRankingEntry(
      restaurantId: 'r9',
      name: 'Maison Verte',
      city: 'Paris',
      countryFlag: '🇫🇷',
      michelinStars: 3,
      communityRating: 4.8,
      totalVisits: 42,
    );

    testWidgets('shows our picks, not the computed number one', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CommunityScreen(
            loadHottestPlaces: () async => const [
              HottestPlace(
                restaurantId: 'r1',
                name: 'Parkheuvel',
                city: 'Rotterdam',
                countryFlag: '🇳🇱',
                michelinStars: 2,
              ),
              HottestPlace(
                restaurantId: 'r2',
                name: 'Flore',
                city: 'Amsterdam',
                countryFlag: '🇳🇱',
                michelinStars: 2,
              ),
            ],
            loadCommunityRankings: () async => [ranked],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hottest Places'), findsOneWidget);
      expect(find.text('Parkheuvel'), findsOneWidget);
      expect(find.textContaining("Editor's pick"), findsOneWidget);
      expect(find.textContaining('Highest rated'), findsNothing);
      // The second pick is one swipe away.
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(find.text('Flore'), findsOneWidget);
    });

    // Product owner, 2026-12-01: no venue logos (rights); a pick without
    // a photo shows its line drawing, a photo wins.
    testWidgets('a pick without a photo shows a drawing; a photo wins', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CommunityScreen(
            loadHottestPlaces: () async => const [
              HottestPlace(
                restaurantId: 'r1',
                name: 'Tacite',
                city: 'Amsterdam',
                countryFlag: '🇳🇱',
                michelinStars: 0,
              ),
            ],
            loadCommunityRankings: () async => [ranked],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final drawing = tester.widget<CsHeaderDrawing>(
        find.byType(CsHeaderDrawing).first,
      );
      expect(drawing.drawing.pool, contains(HeaderDrawingScene.eveningRoom));
    });

    testWidgets('falls back to the community number one without picks', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CommunityScreen(
            loadHottestPlaces: () async => const [],
            loadCommunityRankings: () async => [ranked],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Highest rated by the community'),
        findsOneWidget,
      );
      expect(find.textContaining("Editor's pick"), findsNothing);
    });

    testWidgets('a failed picks load falls back too', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CommunityScreen(
            loadHottestPlaces: () async => throw Exception('no view yet'),
            loadCommunityRankings: () async => [ranked],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Highest rated'), findsOneWidget);
    });
  });

  group('VenueUtilityActions', () {
    testWidgets('member actions sit in one quiet row under the practical '
        'row, with full labels', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        _page(
          VenueUtilityActions(
            onOpenMaps: () => tapped.add('maps'),
            onOpenWebsite: () => tapped.add('web'),
            onCall: () => tapped.add('call'),
            secondary: [
              VenueSecondaryAction(
                icon: Icons.playlist_add_rounded,
                label: 'Add to a list',
                onTap: () => tapped.add('list'),
              ),
              VenueSecondaryAction(
                icon: Icons.ios_share_rounded,
                label: 'Share to a group',
                onTap: () => tapped.add('share'),
              ),
            ],
          ),
        ),
      );
      expect(find.byType(VenueSecondaryActionsRow), findsOneWidget);
      expect(find.text('More'), findsNothing);
      final directions = tester.getCenter(find.text('Directions'));
      final list = tester.getCenter(find.text('Add to a list'));
      expect(list.dy, greaterThan(directions.dy));

      await tester.tap(find.text('Add to a list'));
      await tester.tap(find.text('Share to a group'));
      expect(tapped, ['list', 'share']);
    });

    testWidgets('no member actions, no second row', (tester) async {
      await tester.pumpWidget(_page(VenueUtilityActions(onOpenMaps: () {})));
      expect(find.byType(VenueSecondaryActionsRow), findsNothing);
    });
  });
}
