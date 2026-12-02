// Groups (supabase/migrations/20261102130000_add_groups.sql). Product
// owner, 2026-11-29: "I want to be able to make groups and invite friends
// to the group. Here I want to share venues, events, wines I had and
// respond with Chapeau's." and "In those groups I also want to make
// shared lists with the people in the group".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/chapeau_repository.dart';
import 'package:michelin_passport/data/repositories/group_repository.dart';
import 'package:michelin_passport/features/groups/group_list_screen.dart';
import 'package:michelin_passport/features/groups/group_screen.dart';
import 'package:michelin_passport/features/groups/groups_screen.dart';
import 'package:michelin_passport/features/groups/share_to_group_sheet.dart';
import 'package:michelin_passport/features/groups/widgets/group_post_card.dart';
import 'package:michelin_passport/features/notifications/notifications_screen.dart'
    show groupShareDescription;
import 'package:michelin_passport/features/notifications/push_service.dart';
import 'package:michelin_passport/models/app_notification.dart';
import 'package:michelin_passport/models/friendship.dart';
import 'package:michelin_passport/models/group.dart';

// ── Fakes ────────────────────────────────────────────────────────────────

class _FakeGroups implements GroupRepository {
  @override
  Future<List<GroupChallengeProgress>> challenges(String groupId) async =>
      groupChallenges;

  List<GroupChallengeProgress> groupChallenges = const [];

  _FakeGroups({
    this.groups = const [],
    this.detail,
    this.posts = const [],
    this.groupLists = const [],
    this.list,
    this.friendsList = const [],
    this.photos = const [],
  });

  List<GroupSummary> groups;
  GroupDetail? detail;
  List<GroupPost> posts;
  List<GroupListSummary> groupLists;
  GroupListDetail? list;
  List<Friendship> friendsList;
  List<ShareablePhoto> photos;
  final calls = <String>[];

  @override
  Future<List<GroupSummary>> myGroups() async => groups;

  @override
  Future<GroupDetail?> load(String groupId) async => detail;

  @override
  Future<List<GroupPost>> feed(String groupId, {DateTime? before}) async =>
      before == null ? posts : const [];

  @override
  Future<List<GroupListSummary>> lists(String groupId) async => groupLists;

  @override
  Future<GroupListDetail?> loadList(String listId) async => list;

  @override
  Future<Map<String, String>> photoUrls(List<String> paths) async => const {};

  @override
  Future<List<Friendship>> friends() async => friendsList;

  @override
  Future<List<ShareablePhoto>> visitPhotos(String visitId) async => photos;

  @override
  Future<void> respond(String groupId, {required bool accept}) async =>
      calls.add('respond $groupId $accept');

  @override
  Future<int> invite(String groupId, List<String> userIds) async {
    calls.add('invite $groupId ${userIds.join(',')}');
    return userIds.length;
  }

  @override
  Future<void> removeEntry(String entryId) async =>
      calls.add('removeEntry $entryId');

  @override
  Future<String> share({
    required String groupId,
    required GroupShareTarget target,
    String? note,
    List<String> photoIds = const [],
    bool includeVisitNote = true,
  }) async {
    calls.add(
      'share $groupId ${target.kind.wire} ${target.id} '
      'note=${note ?? ''} photos=${photoIds.join(',')} '
      'visitNote=$includeVisitNote',
    );
    return 'post-new';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChapeaus implements ChapeauRepository {
  _FakeChapeaus(this.answer);
  final ChapeauSummary answer;

  @override
  Future<ChapeauSummary> summary(ChapeauSubject subject, String id) async =>
      answer;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ── Fixtures ─────────────────────────────────────────────────────────────

GroupSummary _summary(
  String id,
  String name, {
  String status = 'member',
  int members = 3,
  bool owner = false,
  bool muted = false,
  String? invitedBy,
}) => GroupSummary.fromRow({
  'id': id,
  'name': name,
  'description': null,
  'status': status,
  'is_owner': owner,
  'muted': muted,
  'member_count': members,
  'updated_at': '2026-11-29T10:00:00Z',
  'invited_by': invitedBy == null ? null : 'u-$invitedBy',
  'invited_by_name': invitedBy,
});

GroupDetail _detail({String status = 'member', bool owner = true}) =>
    GroupDetail.fromJson({
      'id': 'g1',
      'name': 'Supper Club',
      'description': 'Thursdays',
      'status': status,
      'is_owner': owner,
      'muted': false,
      'invited_by_name': status == 'invited' ? 'Anna' : null,
      'members': [
        {
          'user_id': 'u-me',
          'name': 'Kylan',
          'status': 'member',
          'is_owner': owner,
        },
        {'user_id': 'u-anna', 'name': 'Anna', 'status': 'member'},
        if (status == 'member')
          {'user_id': 'u-piet', 'name': 'Pieter', 'status': 'invited'},
      ],
    });

GroupPost _post(
  String id,
  String kind,
  Map<String, dynamic> subject, {
  String? note,
  bool canDelete = false,
}) => GroupPost.fromRow({
  'id': id,
  'author_id': 'u-anna',
  'author_name': 'Anna',
  'kind': kind,
  'subject_id': 'subject-$id',
  'note': note,
  'created_at': '2026-11-29T09:00:00Z',
  'subject': subject,
  'photo_paths': <String>[],
  'can_delete': canDelete,
});

final _restaurantPost = _post('p1', 'restaurant', {
  'entity_type': 'restaurant',
  'entity_id': 'r1',
  'name': 'Hof van Cleve',
  'city': 'Kruishoutem',
  'michelin_stars': 3,
}, note: 'We have to go');

final _visitPost = _post('p2', 'visit', {
  'entity_type': 'restaurant',
  'entity_id': 'r1',
  'venue_name': 'Zilte',
  'visited_on': '2026-11-01',
  'rating': 9,
  'visit_note': 'The langoustine',
  'can_open_visit': false,
});

final _winePost = _post('p3', 'wine', {
  'source': 'cellar',
  'producer': 'Domaine Leflaive',
  'wine_name': 'Puligny-Montrachet',
  'vintage': 2019,
  'verdict': 'again',
  'tasting_note': 'Stony and long',
  'setting': 'home',
  'drunk_on': '2026-11-20',
});

Widget _app(Widget child) => MaterialApp(home: child);

/// Sheets are tall; give them a phone-shaped screen to open on.
void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  // ── Pure logic ─────────────────────────────────────────────────────────

  group('model', () {
    test('a venue post reads live: name and city', () {
      expect(_restaurantPost.title, 'Hof van Cleve');
      expect(_restaurantPost.subtitle, 'Kruishoutem');
      expect(_restaurantPost.michelinStars, 3);
    });

    test('a shared visit reads from what the poster shared', () {
      expect(_visitPost.title, 'Zilte');
      expect(_visitPost.subtitle, 'Dined 1 November 2026 · 9 out of 10');
      expect(_visitPost.visitNote, 'The langoustine');
      expect(_visitPost.canOpenVisit, isFalse);
    });

    test('a stay says Stayed, and a half point shows', () {
      final stay = _post('p', 'visit', {
        'entity_type': 'hotel',
        'venue_name': 'August',
        'visited_on': '2026-03-02',
        'rating': 8.5,
      });
      expect(stay.subtitle, 'Stayed 2 March 2026 · 8.5 out of 10');
    });

    test('a wine: producer, name and year; where and when; the verdict', () {
      expect(_winePost.title, 'Domaine Leflaive, Puligny-Montrachet 2019');
      expect(_winePost.subtitle, 'At home · 20 November 2026');
      expect(_winePost.wineVerdict, 'Would drink again');
      expect(_winePost.tastingNote, 'Stony and long');
      expect(wineTitle({'non_vintage': true, 'producer': 'Krug'}), 'Krug NV');
      expect(wineTitle(const {}), 'A wine');
    });

    test('an event: its day and city, and when it was cancelled', () {
      final event = _post('p', 'event', {
        'event_id': 'e1',
        'name': 'Four hands dinner',
        'start_date': '2026-12-12',
        'city': 'Antwerp',
        'cancelled': true,
      });
      expect(event.subtitle, '12 December · Antwerp · Cancelled');
      expect(event.eventId, 'e1');
    });

    test('a venue that is gone says so and opens nothing', () {
      final gone = _post('p', 'restaurant', const {});
      expect(gone.isAvailable, isFalse);
      expect(gone.title, 'No longer available');
      expect(gone.subtitle, isNull);
    });

    test('ages and counts', () {
      final now = DateTime.utc(2026, 11, 29, 12);
      expect(postAge(now, now: now), 'just now');
      expect(
        postAge(now.subtract(const Duration(minutes: 5)), now: now),
        '5 min',
      );
      expect(postAge(now.subtract(const Duration(hours: 3)), now: now), '3 h');
      expect(postAge(now.subtract(const Duration(days: 2)), now: now), '2 d');
      expect(
        postAge(DateTime.utc(2026, 10, 1, 12), now: now),
        '1 October 2026',
      );
      expect(membersLabel(1), '1 member');
      expect(membersLabel(4), '4 members');
    });

    test('who added a place, or a former member', () {
      final e = GroupListEntry.fromJson({
        'id': 'i1',
        'entity_type': 'restaurant',
        'entity_id': 'r1',
        'name': 'Zilte',
        'added_by_name': 'Anna',
        'can_edit_note': true,
      });
      expect(e.addedByLabel, 'Added by Anna');
      expect(e.canEditNote, isTrue);
      final left = GroupListEntry.fromJson({
        'id': 'i2',
        'entity_type': 'restaurant',
        'entity_id': 'r2',
        'name': 'Nuance',
      });
      expect(left.addedByLabel, 'Added by a former member');
    });

    test('a group: members and open invitations apart', () {
      final g = _detail();
      expect(g.members, hasLength(3));
      expect(g.joined.map((m) => m.name), ['Kylan', 'Anna']);
      expect(g.isInvite, isFalse);
      expect(_detail(status: 'invited').isInvite, isTrue);
    });

    test('notifications: the four group types are known to this build', () {
      for (final (wire, type) in [
        ('group_invite_received', AppNotificationType.groupInviteReceived),
        ('group_post_added', AppNotificationType.groupPostAdded),
        ('group_list_added', AppNotificationType.groupListAdded),
        ('group_post_chapeau', AppNotificationType.groupPostChapeau),
      ]) {
        expect(AppNotificationType.fromWire(wire), type);
      }
      final n = AppNotification.fromRow({
        'id': 'n1',
        'type': 'group_invite_received',
        'subject_type': 'group_member',
        'subject_id': 'm1',
        'is_read': false,
        'created_at': '2026-11-29T10:00:00Z',
        'group_id': 'g1',
        'group_name': 'Supper Club',
        'group_member_status': 'invited',
      });
      expect(n.groupId, 'g1');
      expect(n.groupName, 'Supper Club');
      expect(n.groupMemberStatus, 'invited');
    });

    test('what a notification says was shared', () {
      expect(groupShareDescription('restaurant', 'Zilte'), 'Zilte');
      expect(groupShareDescription('visit', 'Zilte'), 'a visit to Zilte');
      expect(groupShareDescription('wine', 'Krug NV'), 'a wine, Krug NV');
      expect(groupShareDescription('event', null), 'an event');
      expect(groupShareDescription(null, null), 'something');
    });

    test('a group invite push opens Notifications, where it is answered', () {
      expect(
        PushService.routeForPush({
          'type': 'group_invite_received',
          'subject_id': 'm1',
        }),
        isNotNull,
      );
    });
  });

  // ── Screens ────────────────────────────────────────────────────────────

  group('GroupsScreen', () {
    testWidgets('invitations first, then your groups', (tester) async {
      final repo = _FakeGroups(
        groups: [
          _summary('g2', 'Wine Friday', status: 'invited', invitedBy: 'Anna'),
          _summary('g1', 'Supper Club', members: 4, muted: true),
        ],
      );
      await tester.pumpWidget(_app(GroupsScreen(repository: repo)));
      await tester.pumpAndSettle();

      expect(find.text('INVITATIONS'), findsOneWidget);
      expect(find.text('Anna invited you'), findsOneWidget);
      expect(find.text('Supper Club'), findsOneWidget);
      expect(find.text('4 members · Muted'), findsOneWidget);

      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['respond g2 false']);
    });

    testWidgets('no groups: the way to start one', (tester) async {
      await tester.pumpWidget(_app(GroupsScreen(repository: _FakeGroups())));
      await tester.pumpAndSettle();
      expect(find.textContaining('No groups yet'), findsOneWidget);
      expect(find.byTooltip('New group'), findsOneWidget);
    });

    // Community's Groups tab (product owner, 2026-11-29): the same list,
    // without its own back button and title, with a New group button.
    testWidgets(
      'inside the Community tab: no back button, a New group button',
      (tester) async {
        final repo = _FakeGroups(
          groups: [_summary('g1', 'Supper Club', members: 4)],
        );
        await tester.pumpWidget(
          _app(Scaffold(body: GroupsScreen(repository: repo, embedded: true))),
        );
        await tester.pumpAndSettle();
        expect(find.text('Supper Club'), findsOneWidget);
        expect(find.text('New group'), findsOneWidget);
        expect(find.byTooltip('New group'), findsNothing);
        expect(find.byType(BackButton), findsNothing);
        expect(find.text('Groups'), findsNothing);
      },
    );
  });

  group('GroupScreen', () {
    testWidgets('a member sees the feed, then the lists and the members', (
      tester,
    ) async {
      final opened = <String>[];
      final repo = _FakeGroups(
        detail: _detail(),
        posts: [_restaurantPost, _visitPost, _winePost],
        groupLists: [
          GroupListSummary.fromRow({
            'id': 'l1',
            'title': 'Lisbon in May',
            'item_count': 4,
            'updated_at': '2026-11-29T10:00:00Z',
            'owner_name': 'Anna',
          }),
        ],
      );
      await tester.pumpWidget(
        _app(
          GroupScreen(
            groupId: 'g1',
            repository: repo,
            chapeaus: _FakeChapeaus(
              const ChapeauSummary(count: 1, recentNames: ['Pieter']),
            ),
            openPost: (_, post) async => opened.add(post.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Supper Club'), findsOneWidget);
      expect(find.text('2 members'), findsOneWidget);
      expect(find.text('Hof van Cleve'), findsOneWidget);
      expect(find.text('We have to go'), findsOneWidget);
      expect(find.text('Chapeau from Pieter'), findsWidgets);

      await tester.tap(find.text('Hof van Cleve'));
      await tester.pumpAndSettle();
      expect(opened, ['p1']);

      await tester.tap(find.text('Lists'));
      await tester.pumpAndSettle();
      expect(find.text('Lisbon in May'), findsOneWidget);
      expect(find.text('New list'), findsOneWidget);

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      expect(find.text('Runs the group'), findsOneWidget);
      expect(find.text('Invited'), findsOneWidget);
      // The creator may remove the others, never themselves.
      expect(find.byTooltip('Remove'), findsOneWidget);
      expect(find.byTooltip('Withdraw invitation'), findsOneWidget);
    });

    testWidgets('Challenges shows what the group reaches together', (
      tester,
    ) async {
      final repo = _FakeGroups(detail: _detail())
        ..groupChallenges = [
          GroupChallengeProgress.fromRow({
            'id': 'c1',
            'slug': 'group-ten-stars-a-month',
            'title': 'Ten stars together',
            'description': 'Ten starred restaurants between you.',
            'cadence': 'month',
            'period_start': '2026-12-01',
            'period_end': '2026-12-31',
            'progress': 9,
            'target': 10,
            'completed_on': null,
          }),
          GroupChallengeProgress.fromRow({
            'id': 'c2',
            'slug': 'group-ten-countries-a-year',
            'title': 'Ten countries together',
            'description': 'Ten countries between you.',
            'cadence': 'year',
            'period_start': '2026-01-01',
            'period_end': '2026-12-31',
            'progress': 10,
            'target': 10,
            'completed_on': '2026-11-20',
          }),
          // Nothing to reach (no target): never shown.
          GroupChallengeProgress.fromRow({
            'id': 'c3',
            'slug': 'group-every-three-star-benelux',
            'title': 'Every three-star, together',
            'description': '',
            'cadence': 'open',
            'period_start': '2026-01-01',
            'period_end': null,
            'progress': 0,
            'target': null,
            'completed_on': null,
          }),
        ];
      await tester.pumpWidget(
        _app(GroupScreen(groupId: 'g1', repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Challenges'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Every visit shared here counts'),
        findsOneWidget,
      );
      expect(find.text('Ten stars together'), findsOneWidget);
      expect(find.text('9/10'), findsOneWidget);
      expect(find.text('Until 31 December'), findsOneWidget);
      expect(find.text('Done together on 20 November'), findsOneWidget);
      expect(find.text('Every three-star, together'), findsNothing);
    });

    testWidgets('nothing shared yet says how to share', (tester) async {
      await tester.pumpWidget(
        _app(
          GroupScreen(
            groupId: 'g1',
            repository: _FakeGroups(detail: _detail()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing shared yet'), findsOneWidget);
    });

    testWidgets('an invitation is answered on the group page', (tester) async {
      final repo = _FakeGroups(
        detail: _detail(status: 'invited', owner: false),
      );
      await tester.pumpWidget(
        _app(GroupScreen(groupId: 'g1', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Anna invited you to'), findsOneWidget);
      expect(find.text('Kylan, Anna'), findsOneWidget);
      // No feed before joining.
      expect(find.text('Shared'), findsNothing);

      await tester.tap(find.text('Join the group'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('respond g1 true'));
    });

    testWidgets('a group no longer there says so', (tester) async {
      await tester.pumpWidget(
        _app(GroupScreen(groupId: 'g1', repository: _FakeGroups())),
      );
      await tester.pumpAndSettle();
      expect(find.text('This group is no longer available.'), findsOneWidget);
    });

    testWidgets('inviting friends: only those not in the group', (
      tester,
    ) async {
      _tall(tester);
      final repo = _FakeGroups(
        detail: _detail(),
        friendsList: const [
          Friendship(
            friendshipId: 'f1',
            friendId: 'u-anna',
            displayName: 'Anna',
          ),
          Friendship(
            friendshipId: 'f2',
            friendId: 'u-sara',
            displayName: 'Sara',
          ),
        ],
      );
      await tester.pumpWidget(
        _app(GroupScreen(groupId: 'g1', repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Invite friends'));
      await tester.pumpAndSettle();

      expect(find.text('Sara'), findsOneWidget);
      expect(find.widgetWithText(CheckboxListTile, 'Anna'), findsNothing);
      await tester.tap(find.text('Sara'));
      await tester.pump();
      await tester.tap(find.text('Invite'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('invite g1 u-sara'));
      expect(find.text('Invitation sent.'), findsOneWidget);
    });
  });

  group('GroupPostCard', () {
    testWidgets(
      'a shared visit shows what was shared, and a wine its verdict',
      (tester) async {
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: ListView(
                children: [
                  GroupPostCard(post: _visitPost, onOpen: () {}),
                  GroupPostCard(post: _winePost, onOpen: () {}),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('AN EVENING'), findsOneWidget);
        expect(find.text('Zilte'), findsOneWidget);
        expect(find.text('The langoustine'), findsOneWidget);
        expect(find.text('A WINE'), findsOneWidget);
        expect(find.text('Would drink again'), findsOneWidget);
        // No remove for someone else's post.
        expect(find.byTooltip('Remove from the group'), findsNothing);
      },
    );
  });

  group('GroupListScreen', () {
    testWidgets('every place says who added it; any member removes', (
      tester,
    ) async {
      final repo = _FakeGroups(
        list: GroupListDetail.fromJson({
          'id': 'l1',
          'group_id': 'g1',
          'title': 'Lisbon in May',
          'description': null,
          'owner_name': 'Anna',
          'can_manage': false,
          'items': [
            {
              'id': 'i1',
              'entity_type': 'restaurant',
              'entity_id': 'r1',
              'name': 'Belcanto',
              'city': 'Lisbon',
              'note': 'Book early',
              'added_by_name': 'Anna',
              'can_edit_note': false,
            },
            {
              'id': 'i2',
              'entity_type': 'hotel',
              'entity_id': 'h1',
              'name': 'Verride',
              'city': 'Lisbon',
              'added_by_name': null,
              'can_edit_note': false,
            },
          ],
        }),
      );
      await tester.pumpWidget(
        _app(GroupListScreen(listId: 'l1', repository: repo)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lisbon in May'), findsOneWidget);
      expect(find.text('2 places, started by Anna'), findsOneWidget);
      expect(find.text('Added by Anna'), findsOneWidget);
      expect(find.text('Added by a former member'), findsOneWidget);
      // Not the starter or the creator: no rename or delete.
      expect(find.byTooltip('Edit or delete'), findsNothing);

      await tester.tap(find.byTooltip('Note or remove').first);
      await tester.pumpAndSettle();
      // Someone else's note is theirs to change.
      expect(find.text('Edit note'), findsNothing);
      await tester.tap(find.text('Remove from list'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['removeEntry i1']);
      expect(find.text('Belcanto'), findsNothing);
    });
  });

  group('ShareToGroupSheet', () {
    Future<void> openSheet(
      WidgetTester tester,
      _FakeGroups repo,
      GroupShareTarget target,
    ) async {
      _tall(tester);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showShareToGroupSheet(
                  context,
                  target: target,
                  repository: repo,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('pick a group, add a note, share', (tester) async {
      final repo = _FakeGroups(
        groups: [
          _summary('g1', 'Supper Club'),
          _summary('g2', 'Wine Friday'),
          _summary('g3', 'Not yet', status: 'invited', invitedBy: 'Anna'),
        ],
      );
      await openSheet(
        tester,
        repo,
        const GroupShareTarget(
          kind: GroupShareKind.restaurant,
          id: 'r1',
          label: 'Hof van Cleve',
        ),
      );
      expect(find.text('Share to a group'), findsOneWidget);
      // An open invitation is not a group to share into.
      expect(find.text('Not yet'), findsNothing);
      expect(find.text('Include my note on the visit'), findsNothing);

      await tester.tap(find.text('Wine Friday'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'For your birthday');
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();

      expect(repo.calls, [
        'share g2 restaurant r1 note=For your birthday photos= visitNote=true',
      ]);
      expect(find.text('Shared with Wine Friday.'), findsOneWidget);
    });

    testWidgets('a visit: leave out the note and a photo', (tester) async {
      final repo = _FakeGroups(
        groups: [_summary('g1', 'Supper Club')],
        photos: const [
          ShareablePhoto(id: 'ph1', storagePath: 'u/1.jpg'),
          ShareablePhoto(id: 'ph2', storagePath: 'u/2.jpg'),
        ],
      );
      await openSheet(
        tester,
        repo,
        const GroupShareTarget(
          kind: GroupShareKind.visit,
          id: 'v1',
          label: 'Zilte',
        ),
      );
      expect(find.text('Include my note on the visit'), findsOneWidget);
      expect(find.text('Photos to include (up to 6)'), findsOneWidget);

      await tester.tap(find.text('Include my note on the visit'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Photo included').first);
      await tester.pump();
      await tester.ensureVisible(find.text('Share'));
      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();

      expect(repo.calls, [
        'share g1 visit v1 note= photos=ph2 visitNote=false',
      ]);
    });

    testWidgets('not in a group yet: says so', (tester) async {
      await openSheet(
        tester,
        _FakeGroups(),
        const GroupShareTarget(
          kind: GroupShareKind.event,
          id: 'e1',
          label: 'Gala',
        ),
      );
      expect(find.textContaining('You are not in a group yet'), findsOneWidget);
      expect(find.text('Go to Groups'), findsOneWidget);
    });
  });
}
