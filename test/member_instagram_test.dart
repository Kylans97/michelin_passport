// A member's own Instagram handle (20261101900000).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/member_instagram_repository.dart';
import 'package:michelin_passport/features/friends/widgets/friend_profile_header.dart';

void main() {
  test('a handle is taken from @name, name or a profile link, lower case', () {
    expect(normalizeMemberInstagram('kylan.eats'), 'kylan.eats');
    expect(normalizeMemberInstagram('@Kylan.Eats'), 'kylan.eats');
    expect(
      normalizeMemberInstagram('https://www.instagram.com/kylan.eats/'),
      'kylan.eats',
    );
    expect(normalizeMemberInstagram('instagram.com/kylan_eats'), 'kylan_eats');
    expect(normalizeMemberInstagram('Kylan Eats!'), isNull);
    expect(normalizeMemberInstagram('https://example.com/kylan'), isNull);
    expect(normalizeMemberInstagram('   '), isNull);
  });

  Widget header({String? instagram}) => MaterialApp(
    home: Scaffold(
      backgroundColor: Colors.black,
      body: SingleChildScrollView(
        child: FriendProfileHeaderTop(
          friendPhoto: null,
          friendLabel: 'Pieter',
          myPhoto: null,
          myLabel: 'You',
          name: 'Pieter',
          username: 'pieter',
          stamps: 3,
          stars: 4,
          onBack: () {},
          onRemoveFriend: () {},
          onBlock: () {},
          onReport: () {},
          instagramHandle: instagram,
        ),
      ),
    ),
  );

  testWidgets("a friend's Instagram shows under their name", (tester) async {
    await tester.pumpWidget(header(instagram: 'pieter.eats'));
    expect(find.text('@pieter.eats'), findsOneWidget);
  });

  testWidgets('no handle, no line', (tester) async {
    await tester.pumpWidget(header());
    expect(find.textContaining('pieter.eats'), findsNothing);
  });
}
