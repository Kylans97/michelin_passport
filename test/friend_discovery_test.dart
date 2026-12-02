// Friend discovery (20261101910000) and About you (20261101920000).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/member_social_repository.dart';
import 'package:michelin_passport/features/friends/add_friend_screen.dart';
import 'package:michelin_passport/features/friends/member_friends_screen.dart';
import 'package:michelin_passport/features/friends/widgets/member_profile_hero.dart';
import 'package:michelin_passport/features/friends/widgets/member_profile_extras.dart';
import 'package:michelin_passport/models/profile_identity.dart';

ProfileIdentity member(String id, String name, {RelationshipStatus? status}) =>
    ProfileIdentity(
      id: id,
      username: name.toLowerCase(),
      displayName: name,
      relationshipStatus: status ?? RelationshipStatus.none,
    );

void main() {
  group('MemberAbout', () {
    test('keeps known keys in the fixed order, drops unknown and blanks', () {
      final a = MemberAbout.fromRow({
        'bio': '  ',
        'occupation': ' Sommelier ',
        'here_for': ['meet_diners', 'golf', 'events'],
        'interests': ['cocktails', 'wine'],
      });
      expect(a.bio, isNull);
      expect(a.occupation, 'Sommelier');
      expect(a.hereFor, ['events', 'meet_diners']);
      expect(a.interests, ['wine', 'cocktails']);
      expect(a.hereForLabels, ['Gastronomy events', 'Meeting fellow diners']);
      expect(a.isEmpty, isFalse);
    });

    test('an empty row is empty', () {
      expect(
        MemberAbout.fromRow({'here_for': [], 'interests': []}).isEmpty,
        isTrue,
      );
    });
  });

  test('friends in common reads naturally', () {
    expect(MemberCircleLine.inCommonText([]), '');
    expect(MemberCircleLine.inCommonText(['Anna']), '1 friend in common: Anna');
    expect(
      MemberCircleLine.inCommonText(['Anna', 'Sara']),
      '2 friends in common: Anna and Sara',
    );
    expect(
      MemberCircleLine.inCommonText(['Anna', 'Sara', 'Pieter', 'Dan']),
      '4 friends in common: Anna, Sara and 2 more',
    );
  });

  Widget dark(Widget child) => MaterialApp(
    home: Scaffold(backgroundColor: Colors.black, body: child),
  );

  test('sixteen interests in their order; retired and unknown keys are '
      'dropped', () {
    expect(memberInterestLabels.length, 16);
    final about = MemberAbout.fromRow({
      'interests': [
        'community',
        'coffee_lover',
        'pastry',
        'private_dining',
        'front_of_house',
        'wine',
        'wine_fanatic',
        'natural_wine',
        'business_travel',
        'from_a_newer_server',
      ],
    });
    expect(about.interestLabels, [
      'Wine',
      'Front of house',
      'Private dining',
      'Pastry & desserts',
      'Coffee lover',
      'Community',
    ]);
    // Built directly with a retired key, it is skipped rather than failing.
    expect(
      const MemberAbout(interests: ['wine', 'natural_wine']).interestLabels,
      ['Wine'],
    );
  });

  test('the origin line reads either half alone, or nothing', () {
    expect(
      MemberAbout.empty.withOrigin({
        'lives_in': 'Amsterdam',
        'nationality': 'Dutch',
      }).originLine,
      'Lives in Amsterdam · Dutch',
    );
    expect(
      MemberAbout.empty.withOrigin({'lives_in': ' Lisbon '}).originLine,
      'Lives in Lisbon',
    );
    expect(
      MemberAbout.empty.withOrigin({'nationality': 'Brazilian'}).originLine,
      'Brazilian',
    );
    expect(MemberAbout.empty.withOrigin(null).originLine, isNull);
    expect(MemberAbout.empty.withOrigin(null).isEmpty, isTrue);
    expect(
      MemberAbout.empty.withOrigin({'nationality': 'Dutch'}).isEmpty,
      isFalse,
    );
  });

  testWidgets('picked cuisines show by name under Cuisines', (tester) async {
    await tester.pumpWidget(
      dark(
        MemberProfileSections(
          about: const MemberAbout(cuisineFamilies: ['japanese', 'unknown']),
          favourites: MemberFavourites.empty,
          loadCuisineNames: () async => {'japanese': 'Japanese'},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CUISINES'), findsOneWidget);
    expect(find.text('Japanese'), findsOneWidget);
    expect(find.text('unknown'), findsNothing);
  });

  testWidgets('where a member lives shows under About', (tester) async {
    await tester.pumpWidget(
      dark(
        const MemberProfileSections(
          about: MemberAbout(livesIn: 'Amsterdam', nationality: 'Dutch'),
          favourites: MemberFavourites.empty,
        ),
      ),
    );
    expect(find.text('ABOUT'), findsOneWidget);
    // Each its own line with a quiet icon (2026-12-02).
    expect(find.text('Lives in Amsterdam'), findsOneWidget);
    expect(find.text('Dutch'), findsOneWidget);
    expect(find.byIcon(Icons.location_on_outlined), findsOneWidget);
    expect(find.byIcon(Icons.flag_outlined), findsOneWidget);
  });

  testWidgets(
    'the about sections show what was filled in, nothing when empty',
    (tester) async {
      await tester.pumpWidget(
        dark(
          const MemberProfileSections(
            about: MemberAbout(
              bio: 'Chasing dinners across Europe.',
              occupation: 'Sommelier',
              hereFor: ['events'],
              interests: ['wine', 'cocktails'],
            ),
            favourites: MemberFavourites.empty,
          ),
        ),
      );
      expect(find.text('HERE FOR'), findsOneWidget);
      expect(find.text('Gastronomy events'), findsOneWidget);
      expect(find.text('ABOUT'), findsOneWidget);
      expect(find.text('Sommelier'), findsOneWidget);
      expect(find.text('Chasing dinners across Europe.'), findsOneWidget);
      expect(find.text('INTERESTS'), findsOneWidget);
      expect(find.text('Wine  ·  Cocktails'), findsOneWidget);
      expect(find.text('FAVOURITES'), findsNothing);

      await tester.pumpWidget(
        dark(
          const MemberProfileSections(
            about: MemberAbout.empty,
            favourites: MemberFavourites.empty,
            emptyHint: Text('Add a few lines'),
          ),
        ),
      );
      expect(find.text('HERE FOR'), findsNothing);
      expect(find.text('Add a few lines'), findsOneWidget);
    },
  );

  testWidgets('a friend sees the count; a stranger sees who is in common', (
    tester,
  ) async {
    await tester.pumpWidget(
      dark(const MemberCircleLine(friendCount: 12, inCommonNames: ['Anna'])),
    );
    expect(find.text('12 friends'), findsOneWidget);
    expect(find.text('1 friend in common'), findsOneWidget);

    // Beside the count even with none in common.
    await tester.pumpWidget(dark(const MemberCircleLine(friendCount: 18)));
    expect(find.text('18 friends'), findsOneWidget);
    expect(find.text('0 friends in common'), findsOneWidget);

    await tester.pumpWidget(
      dark(const MemberCircleLine(inCommonNames: ['Anna', 'Sara'])),
    );
    expect(find.text('2 friends in common: Anna and Sara'), findsOneWidget);
    expect(find.textContaining('friends ·'), findsNothing);

    await tester.pumpWidget(dark(const MemberCircleLine()));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets("a friend's list can be searched", (tester) async {
    final friends = [
      member('1', 'Sara', status: RelationshipStatus.accepted),
      for (final n in ['Anna', 'Bram', 'Cas', 'Dan', 'Eva', 'Femke'])
        member(n, n),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: MemberFriendsScreen(
          userId: 'pieter',
          ownerName: 'Pieter',
          loadFriends: (_) async => friends,
          sendFriendRequest: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Pieter's friends"), findsOneWidget);
    expect(find.text('7 members'), findsOneWidget);
    expect(find.text('Friends'), findsOneWidget); // Sara, already a friend

    await tester.enterText(find.byType(TextField), 'fem');
    await tester.pumpAndSettle();
    expect(find.text('Femke'), findsOneWidget);
    expect(find.text('Anna'), findsNothing);
  });

  testWidgets("a friend's list puts friends in common first, then the "
      'rest with a way to add them', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: MemberFriendsScreen(
          userId: 'pieter',
          ownerName: 'Pieter',
          loadFriends: (_) async => [
            member('b', 'Bram'),
            member('a', 'Anna', status: RelationshipStatus.accepted),
            member('c', 'Cleo'),
            member('d', 'Daan', status: RelationshipStatus.accepted),
          ],
          sendFriendRequest: (id) async => sent.add(id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.text('In common'), findsOneWidget);
    expect(find.text('Other friends'), findsOneWidget);
    expect(y('In common'), lessThan(y('Anna')));
    expect(y('Daan'), lessThan(y('Other friends')));
    expect(y('Other friends'), lessThan(y('Bram')));
    expect(y('Other friends'), lessThan(y('Cleo')));
    // Shared friends say so; the others can be added.
    expect(find.text('Friends'), findsNWidgets(2));
    expect(find.text('Add'), findsNWidgets(2));
    expect(find.byIcon(Icons.person_add_alt_rounded), findsNWidgets(2));

    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    expect(sent, ['b']);
    expect(find.text('Request sent'), findsOneWidget);
  });

  testWidgets('no headings when nobody, or everybody, is in common', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MemberFriendsScreen(
          userId: 'pieter',
          ownerName: 'Pieter',
          loadFriends: (_) async => [member('b', 'Bram'), member('c', 'Cleo')],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('In common'), findsNothing);
    expect(find.text('Other friends'), findsNothing);
  });

  testWidgets('a short list has no search field', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MemberFriendsScreen(
          userId: 'pieter',
          ownerName: 'Pieter',
          mode: MemberFriendsMode.inCommon,
          loadFriends: (_) async => [member('a', 'Anna')],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Friends in common'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Find friends shows people you may know before a search', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AddFriendScreen(
          searchProfiles: (_) async => const [],
          sendFriendRequest: (_) async {},
          loadSuggestions: () async => [
            FriendSuggestion(member('a', 'Anna'), 2),
            FriendSuggestion(member('b', 'Bram'), 1),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PEOPLE YOU MAY KNOW'), findsOneWidget);
    expect(find.text('2 friends in common'), findsOneWidget);
    expect(find.text('1 friend in common'), findsOneWidget);

    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    expect(find.text('Request sent'), findsOneWidget);
  });

  testWidgets('no suggestions, a clean page', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AddFriendScreen(
          searchProfiles: (_) async => const [],
          loadSuggestions: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PEOPLE YOU MAY KNOW'), findsNothing);
  });
}
