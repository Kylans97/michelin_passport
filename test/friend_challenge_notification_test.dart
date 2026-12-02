// A friend completed a challenge (20261102310000): the row
// get_notifications_v13 returns, and the line the notification shows.
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/models/app_notification.dart';

Map<String, dynamic> _row({int? friends}) => {
  'id': 'n1',
  'type': 'friend_challenge_completed',
  'subject_type': 'challenge_completion',
  'subject_id': 'cc1',
  'is_read': false,
  'created_at': '2026-12-02T10:00:00Z',
  'other_user_id': 'u1',
  'other_username': 'cleo',
  'other_display_name': 'Cleo',
  'challenge_id': 'c1',
  'challenge_title': 'Three stars this month',
  'challenge_friend_count': friends,
};

void main() {
  test('parses the type and the challenge fields', () {
    final n = AppNotification.tryFromRow(_row(friends: 1))!;
    expect(n.type, AppNotificationType.friendChallengeCompleted);
    expect(n.challengeId, 'c1');
    expect(n.challengeTitle, 'Three stars this month');
    expect(n.challengeFriendCount, 1);
  });

  test('one friend reads as their name alone', () {
    expect(AppNotification.fromRow(_row(friends: 1)).challengeHeadline, 'Cleo');
    expect(AppNotification.fromRow(_row()).challengeHeadline, 'Cleo');
  });

  test('more friends in the same period are bundled', () {
    expect(
      AppNotification.fromRow(_row(friends: 2)).challengeHeadline,
      'Cleo and 1 other',
    );
    expect(
      AppNotification.fromRow(_row(friends: 4)).challengeHeadline,
      'Cleo and 3 others',
    );
  });

  test('a group completion parses with its group and challenge', () {
    final n = AppNotification.tryFromRow({
      'id': 'n2',
      'type': 'group_challenge_completed',
      'subject_type': 'group_challenge_completion',
      'subject_id': 'gc1',
      'is_read': false,
      'created_at': '2026-12-02T10:00:00Z',
      'group_id': 'g1',
      'group_name': 'Tafelronde',
      'challenge_id': 'c1',
      'challenge_title': 'Ten stars together',
    })!;
    expect(n.type, AppNotificationType.groupChallengeCompleted);
    expect(n.groupName, 'Tafelronde');
    expect(n.challengeTitle, 'Ten stars together');
  });
}
