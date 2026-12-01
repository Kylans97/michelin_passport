import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:michelin_passport/data/repositories/member_list_repository.dart';
import 'package:michelin_passport/features/lists/add_to_member_list_sheet.dart';
import 'package:michelin_passport/features/lists/member_list_screen.dart';
import 'package:michelin_passport/features/lists/member_lists_screen.dart';
import 'package:michelin_passport/features/lists/pending_list_link.dart';
import 'package:michelin_passport/features/lists/share_member_list.dart';
import 'package:michelin_passport/models/member_list.dart';

SupabaseClient _dummyClient() => SupabaseClient(
  'https://test.supabase.co',
  'test-anon-key',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

Map<String, dynamic> _entry(
  String id,
  String name, {
  String type = 'restaurant',
  String? note,
  int? stars,
  int? keys,
}) => {
  'id': id,
  'entity_type': type,
  'entity_id': 'venue-$id',
  'note': note,
  'name': name,
  'city': 'Antwerp',
  'country': 'Belgium',
  'michelin_stars': stars,
  'michelin_keys': keys,
  'card_photo_url': null,
};

MemberListDetail _detail({
  String access = 'owner',
  String visibility = 'private',
  bool following = false,
  List<Map<String, dynamic>>? items,
}) => MemberListDetail.fromJson({
  'id': 'list-1',
  'title': 'Antwerp favourites',
  'description': 'For a long weekend',
  'updated_at': '2026-11-29T10:00:00Z',
  'access': access,
  'is_owner': access == 'owner',
  'owner_id': access == 'owner' || access == 'friend' ? 'user-a' : null,
  'owner_name': access == 'owner' || access == 'friend'
      ? 'Elise Laurent'
      : 'Elise',
  'visibility': access == 'owner' ? visibility : null,
  'share_token': access == 'owner' ? 'abcdefghijklmnopqrstuv' : null,
  'follower_count': access == 'owner' ? 2 : null,
  'is_following': following,
  'items':
      items ??
      [
        _entry('e1', 'Zilte', stars: 2, note: 'Order the langoustine'),
        _entry('e2', 'August', type: 'hotel', keys: 1),
      ],
});

class _Repo extends MemberListRepository {
  _Repo({this.detail, this.mine = const [], this.followed = const []})
    : super(_dummyClient());

  MemberListDetail? detail;
  List<MemberListSummary> mine;
  List<MemberListSummary> followed;
  Set<String> holding = {};
  final calls = <String>[];

  @override
  Future<MemberListDetail?> load({String? id, String? token}) async {
    calls.add('load ${id ?? ''}${token ?? ''}');
    return detail;
  }

  @override
  Future<List<MemberListSummary>> myLists() async => mine;

  @override
  Future<List<MemberListSummary>> followedLists() async => followed;

  @override
  Future<Set<String>> listIdsHolding({
    required String entityType,
    required String entityId,
    required Iterable<String> listIds,
  }) async => holding;

  @override
  Future<void> addEntry({
    required String listId,
    required String entityType,
    required String entityId,
    String? note,
  }) async => calls.add('add $listId $entityType $entityId');

  @override
  Future<void> removeEntry({
    required String listId,
    required String entityType,
    required String entityId,
  }) async => calls.add('remove $listId $entityType $entityId');

  @override
  Future<void> removeEntryById(String entryId) async =>
      calls.add('removeEntry $entryId');

  @override
  Future<void> setVisibility(
    String listId,
    MemberListVisibility visibility,
  ) async => calls.add('visibility $listId ${visibility.wire}');

  @override
  Future<void> follow(String listId, {String? token}) async =>
      calls.add('follow $listId ${token ?? '-'}');

  @override
  Future<void> unfollow(String listId) async => calls.add('unfollow $listId');

  @override
  Future<String> copy(String listId, {String? token}) async {
    calls.add('copy $listId ${token ?? '-'}');
    return 'copy-1';
  }
}

MemberListSummary _summary(
  String id,
  String title, {
  String? visibility,
  String? owner,
  int count = 3,
}) => MemberListSummary.fromRow({
  'id': id,
  'title': title,
  'item_count': count,
  'updated_at': '2026-11-29T10:00:00Z',
  'visibility': ?visibility,
  'owner_name': owner,
}, following: owner != null);

Widget _app(Widget child) => MaterialApp(home: child);

void main() {
  group('model', () {
    test('finds the token in a list link and nowhere else', () {
      expect(
        memberListTokenFrom(
          'Antwerp favourites: https://mantelier.app/l/abcdefghijklmnopqrstuv',
        ),
        'abcdefghijklmnopqrstuv',
      );
      expect(
        memberListTokenFrom('https://mantelier.app/i/abcdefghijklmnop'),
        isNull,
      );
      expect(memberListTokenFrom(null), isNull);
      // The list page's Open in the app button uses the app's own scheme.
      expect(
        memberListTokenFrom('mantelier://l/abcdefghijklmnopqrstuv'),
        'abcdefghijklmnopqrstuv',
      );
      expect(memberListTokenFrom('mantelier://i/abcdefghijklmnop'), isNull);
      expect(
        memberListUrl('abcdefghijklmnopqrstuv'),
        'https://mantelier.app/l/abcdefghijklmnopqrstuv',
      );
    });

    test('reads a list and writes a share message without dashes', () {
      final d = _detail();
      expect(d.isOwner, isTrue);
      expect(d.entries.length, 2);
      expect(d.entries.first.note, 'Order the langoustine');
      expect(d.entries.last.isHotel, isTrue);
      expect(d.entries.first.place, 'Antwerp, Belgium');
      final message = d.shareMessage(memberListUrl(d.shareToken!));
      expect(
        message,
        '${d.ownerName!.split(' ').first} wants to share a list with you on '
        'Mantelier: Antwerp favourites (2 places)\n'
        'https://mantelier.app/l/abcdefghijklmnopqrstuv',
      );
      expect(message.contains(' - '), isFalse);
      expect(message.contains('—'), isFalse);
    });

    test('someone else\'s list carries no owner-only fields', () {
      final d = _detail(access: 'link');
      expect(d.isOwner, isFalse);
      expect(d.ownerId, isNull);
      expect(d.ownerName, 'Elise');
      expect(d.shareToken, isNull);
      expect(d.visibility, isNull);
    });

    test('visibility copy uses no dashes', () {
      for (final v in MemberListVisibility.values) {
        expect('${v.label} ${v.explanation}'.contains('—'), isFalse);
        expect('${v.label} ${v.explanation}'.contains(' - '), isFalse);
      }
    });
  });

  group('MemberListScreen', () {
    testWidgets('the owner sees entries, notes and Add a place', (
      tester,
    ) async {
      final repo = _Repo(detail: _detail());
      await tester.pumpWidget(
        _app(MemberListScreen(listId: 'list-1', repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Antwerp favourites'), findsOneWidget);
      expect(find.text('For a long weekend'), findsOneWidget);
      expect(find.text('Zilte'), findsOneWidget);
      expect(find.text('August'), findsOneWidget);
      expect(find.text('Order the langoustine'), findsOneWidget);
      expect(find.text('2 places · Only you · 2 following'), findsOneWidget);
      expect(find.byTooltip('Share list'), findsOneWidget);
      expect(find.text('Follow'), findsNothing);
      await tester.scrollUntilVisible(find.text('Add a place'), 200);
      expect(find.text('Add a place'), findsOneWidget);
    });

    testWidgets('the owner removes an entry from its menu', (tester) async {
      final repo = _Repo(detail: _detail());
      await tester.pumpWidget(
        _app(MemberListScreen(listId: 'list-1', repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Note or remove').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from list'));
      await tester.pumpAndSettle();
      expect(find.text('Zilte'), findsNothing);
      expect(repo.calls, contains('removeEntry e1'));
    });

    testWidgets('a friend follows and saves a copy', (tester) async {
      final repo = _Repo(detail: _detail(access: 'friend'));
      await tester.pumpWidget(
        _app(MemberListScreen(listId: 'list-1', repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.text('A list by Elise Laurent'), findsOneWidget);
      expect(find.byTooltip('Share list'), findsNothing);
      expect(find.byTooltip('Note or remove'), findsNothing);
      expect(find.text('Add a place'), findsNothing);

      await tester.tap(find.text('Follow'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('follow list-1 -'));
      expect(find.text('Following'), findsOneWidget);

      await tester.tap(find.text('Save a copy'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('copy list-1 -'));
      expect(
        find.text('Saved as your own list. Only you see it.'),
        findsOneWidget,
      );
    });

    testWidgets('a link holder follows with the token and sees a first name', (
      tester,
    ) async {
      final repo = _Repo(detail: _detail(access: 'link'));
      await tester.pumpWidget(
        _app(
          MemberListScreen(token: 'abcdefghijklmnopqrstuv', repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.calls.first, 'load abcdefghijklmnopqrstuv');
      expect(find.text('A list by Elise'), findsOneWidget);
      await tester.tap(find.text('Follow'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('follow list-1 abcdefghijklmnopqrstuv'));
    });

    testWidgets('a list that is not shared says so', (tester) async {
      final repo = _Repo();
      await tester.pumpWidget(
        _app(
          MemberListScreen(token: 'abcdefghijklmnopqrstuv', repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('This list is not shared with you, or no longer exists.'),
        findsOneWidget,
      );
    });
  });

  group('shareMemberList', () {
    testWidgets('a private list asks first, becomes a link list, then shares', (
      tester,
    ) async {
      final repo = _Repo();
      ShareParams? shared;
      MemberListDetail? result;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await shareMemberList(
                  context,
                  list: _detail(),
                  repository: repo,
                  share: (p) async => shared = p,
                );
              },
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Share with a link?'), findsOneWidget);
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['visibility list-1 link']);
      expect(result?.visibility, MemberListVisibility.link);
      expect(
        shared?.text,
        contains('https://mantelier.app/l/abcdefghijklmnopqrstuv'),
      );
    });

    testWidgets('Cancel shares nothing and changes nothing', (tester) async {
      final repo = _Repo();
      ShareParams? shared;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => shareMemberList(
                context,
                list: _detail(visibility: 'friends'),
                repository: repo,
                share: (p) async => shared = p,
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      expect(shared, isNull);
    });

    testWidgets('a link list shares straight away', (tester) async {
      final repo = _Repo();
      ShareParams? shared;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => shareMemberList(
                context,
                list: _detail(visibility: 'link'),
                repository: repo,
                share: (p) async => shared = p,
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Share with a link?'), findsNothing);
      expect(repo.calls, isEmpty);
      expect(shared, isNotNull);
    });
  });

  group('MemberListsScreen', () {
    testWidgets('shows the member\'s lists, then the ones they follow', (
      tester,
    ) async {
      final repo = _Repo(
        mine: [_summary('m1', 'Antwerp favourites', visibility: 'friends')],
        followed: [_summary('f1', 'Paris bistros', owner: 'Julien')],
      );
      await tester.pumpWidget(_app(MemberListsScreen(repository: repo)));
      await tester.pumpAndSettle();
      expect(find.text('Your lists'), findsOneWidget);
      expect(find.text('Antwerp favourites'), findsOneWidget);
      expect(find.text('3 places · Your friends'), findsOneWidget);
      expect(find.text('FOLLOWING'), findsOneWidget);
      expect(find.text('Julien · 3 places'), findsOneWidget);
    });

    testWidgets('with no lists it says how to start one', (tester) async {
      await tester.pumpWidget(_app(MemberListsScreen(repository: _Repo())));
      await tester.pumpAndSettle();
      expect(find.textContaining('No lists yet.'), findsOneWidget);
      expect(find.text('FOLLOWING'), findsNothing);
    });
  });

  group('AddToMemberListSheet', () {
    testWidgets('ticks the lists that hold the venue and toggles at once', (
      tester,
    ) async {
      final repo = _Repo(
        mine: [
          _summary('m1', 'Antwerp favourites', visibility: 'private'),
          _summary('m2', 'Birthdays', visibility: 'link'),
        ],
      )..holding = {'m1'};
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: AddToMemberListSheet(
              entityType: 'restaurant',
              entityId: 'r1',
              venueName: 'Zilte',
              repository: repo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boxes = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      expect(boxes.map((b) => b.value), [true, false]);

      await tester.tap(find.text('Birthdays'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Antwerp favourites'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['add m2 restaurant r1', 'remove m1 restaurant r1']);
      expect(find.text('New list'), findsOneWidget);
    });
  });

  group('MemberListLinkGate', () {
    testWidgets('a list link opens the list over the app', (tester) async {
      final pending = PendingListLink.instance;
      await tester.pumpWidget(
        _app(
          MemberListLinkGate(
            pending: pending,
            buildScreen: (token) => Scaffold(body: Text('list $token')),
            child: const Scaffold(body: Text('home')),
          ),
        ),
      );
      expect(find.text('home'), findsOneWidget);
      pending.token.value = 'abcdefghijklmnopqrstuv';
      await tester.pumpAndSettle();
      expect(find.text('list abcdefghijklmnopqrstuv'), findsOneWidget);
      expect(pending.token.value, isNull);
    });
  });
}
