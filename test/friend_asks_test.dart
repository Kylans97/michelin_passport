// Ask your friends (20261102500000): the model, grouping, the Community
// preview, the notification rows and the ask sheet's checks.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/features/friends/asks/ask_friends_sheet.dart';
import 'package:michelin_passport/features/friends/asks/friend_asks_section.dart';
import 'package:michelin_passport/models/app_notification.dart';
import 'package:michelin_passport/models/friend_ask.dart';
import 'package:michelin_passport/models/friendship.dart';

Map<String, dynamic> askRow({
  String id = 'q1',
  bool mine = false,
  bool open = true,
  int answers = 0,
  int myAnswers = 0,
  bool passed = false,
  String? city,
  String? countryName,
}) => {
  'id': id,
  'is_mine': mine,
  'author_id': mine ? 'me' : 'anna',
  'author_username': mine ? 'me' : 'anna',
  'author_display_name': mine ? 'Me Myself' : 'Anna de Vries',
  'author_avatar_url': null,
  'question': 'A special dinner for two',
  'city_id': city == null ? null : 'c1',
  'city_name': city,
  'country_code': countryName == null ? null : 'PT',
  'country_name': countryName,
  'wants': 'restaurant',
  'created_at': '2026-12-19T10:00:00Z',
  'closes_at': '2027-01-02T10:00:00Z',
  'is_open': open,
  'answer_count': answers,
  'my_answer_count': myAnswers,
  'passed': passed,
};

FriendAskAnswer answer(
  String id,
  String venue, {
  String? author,
  bool mine = false,
  String? note,
}) => FriendAskAnswer.fromRow({
  'id': id,
  'is_mine': mine,
  'author_id': author,
  'author_username': author,
  'author_display_name': author == null ? null : '$author Smit',
  'author_avatar_url': null,
  'entity_type': 'restaurant',
  'entity_id': venue,
  'venue_name': 'Venue $venue',
  'venue_city': 'Lisbon',
  'note': note,
  'created_at': '2026-12-19T11:00:00Z',
});

Future<void> tapSend(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Send'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Send'));
  await tester.pumpAndSettle();
}

void main() {
  group('FriendAsk', () {
    test('reads a row and names the asker by first name', () {
      final a = FriendAsk.fromRow(askRow(city: 'Lisbon', answers: 2));
      expect(a.authorFirstName, 'Anna');
      expect(a.placeLabel, 'Lisbon');
      expect(a.wantsLabel, 'Restaurants');
      expect(a.acceptsHotels, isFalse);
      expect(a.answerCount, 2);
    });

    test('a country alone shows its name; no place is anywhere', () {
      expect(FriendAsk.fromRow(askRow(countryName: 'Portugal')).placeLabel, 'Portugal');
      expect(FriendAsk.fromRow(askRow()).placeLabel, isNull);
    });
  });

  group('grouping answers', () {
    test('the same place from several friends is shown once, in order', () {
      final groups = groupFriendAskAnswers([
        answer('1', 'fyr', author: 'bram', note: 'The counter'),
        answer('2', 'tacite', author: 'cas'),
        answer('3', 'fyr', mine: true, author: 'me'),
      ]);
      expect(groups.map((g) => g.first.entityId), ['fyr', 'tacite']);
      expect(groups.first.answers, hasLength(2));
      expect(groups.first.byLine('Anna'), 'bram and You');
    });

    test('friends the viewer may not see are a friend of the asker', () {
      final g = groupFriendAskAnswers([
        answer('1', 'fyr', author: 'bram'),
        answer('2', 'fyr'),
        answer('3', 'fyr'),
      ]).single;
      expect(g.byLine('Anna'), 'bram and 2 friends of Anna');
    });
  });

  test('Community shows open questions for you first, then your own', () {
    final shown = friendAsksToShow([
      FriendAsk.fromRow(askRow(id: 'mine', mine: true)),
      FriendAsk.fromRow(askRow(id: 'answered', myAnswers: 1)),
      FriendAsk.fromRow(askRow(id: 'passed', passed: true)),
      FriendAsk.fromRow(askRow(id: 'closed', open: false)),
      FriendAsk.fromRow(askRow(id: 'new')),
    ]);
    expect(shown.map((a) => a.id), ['new', 'mine']);
  });

  test('notifications read the two new types with the question', () {
    Map<String, dynamic> row(String type) => {
      'id': 'n1',
      'type': type,
      'subject_type': 'friend_ask',
      'subject_id': 'q1',
      'is_read': false,
      'created_at': '2026-12-19T10:00:00Z',
      'other_user_id': 'anna',
      'other_username': 'anna',
      'other_display_name': 'Anna',
      'ask_id': 'q1',
      'ask_question': 'A special dinner for two',
      'ask_answer_count': 3,
    };
    final received = AppNotification.fromRow(row('friend_ask_received'));
    expect(received.type, AppNotificationType.friendAskReceived);
    expect(received.askQuestion, 'A special dinner for two');
    final answered = AppNotification.fromRow(row('friend_ask_answered'));
    expect(answered.type, AppNotificationType.friendAskAnswered);
    expect(answered.askAnswerCount, 3);
  });

  group('the ask sheet', () {
    Future<List<Map<String, Object?>>> pump(
      WidgetTester tester, {
      List<Friendship> friends = const [],
    }) async {
      final sent = <Map<String, Object?>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AskFriendsSheet(
              loadFriends: () async => friends,
              send:
                  ({
                    required question,
                    cityId,
                    countryCode,
                    required wants,
                    required recipientIds,
                    required allFriends,
                  }) async {
                    sent.add({
                      'question': question,
                      'wants': wants,
                      'recipients': recipientIds,
                      'all': allFriends,
                      'city': cityId,
                    });
                    return 'new-id';
                  },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return sent;
    }

    testWidgets('needs a question', (tester) async {
      final sent = await pump(tester);
      await tapSend(tester);
      expect(find.text('Write your question first.'), findsOneWidget);
      expect(sent, isEmpty);
    });

    testWidgets('asks all friends, anywhere, for restaurants by default', (
      tester,
    ) async {
      final sent = await pump(tester);
      expect(find.text('Anywhere'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '  Dinner on Friday ');
      await tapSend(tester);
      expect(sent.single['question'], 'Dinner on Friday');
      expect(sent.single['all'], isTrue);
      expect(sent.single['wants'], 'restaurant');
      expect(sent.single['city'], isNull);
    });

    testWidgets('choosing friends needs at least one', (tester) async {
      final sent = await pump(
        tester,
        friends: const [
          Friendship(
            friendshipId: 'f1',
            friendId: 'bram',
            username: 'bram',
            displayName: 'Bram',
          ),
        ],
      );
      await tester.enterText(find.byType(TextField).first, 'Where to stay?');
      await tester.tap(find.text('Hotels'));
      await tester.tap(find.text('Choose friends'));
      await tester.pumpAndSettle();
      await tapSend(tester);
      expect(find.text('Choose at least one friend.'), findsOneWidget);
      await tester.tap(find.text('Bram'));
      await tester.pumpAndSettle();
      await tapSend(tester);
      expect(sent.single['recipients'], ['bram']);
      expect(sent.single['all'], isFalse);
      expect(sent.single['wants'], 'hotel');
    });
  });

  group('Community section', () {
    Future<void> pump(WidgetTester tester, List<FriendAsk>? asks) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: SingleChildScrollView(
              child: FriendAsksSection(load: () async => asks),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('hidden before the server has the feature', (tester) async {
      await pump(tester, null);
      expect(find.text('Ask your friends'), findsNothing);
    });

    testWidgets('invites to ask and lists a question for you', (tester) async {
      await pump(tester, [FriendAsk.fromRow(askRow(city: 'Lisbon'))]);
      expect(find.text('Ask your friends'), findsOneWidget);
      expect(find.text('Ask a question'), findsOneWidget);
      expect(find.text('ANNA ASKS'), findsOneWidget);
      expect(find.text('A special dinner for two'), findsOneWidget);
    });
  });
}
