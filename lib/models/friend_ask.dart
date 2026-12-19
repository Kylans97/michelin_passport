/// A question a member asked friends about where to go, answered with
/// restaurants and hotels from the catalogue (20261102500000). Read through
/// `get_friend_asks()`, which returns the caller's own questions and the
/// ones sent to them that they can still see.
class FriendAsk {
  final String id;

  /// True for a question the caller asked.
  final bool isMine;

  final String authorId;
  final String? authorUsername;
  final String? authorDisplayName;
  final String? authorAvatarUrl;
  final String question;

  /// Where, if the asker chose a place: a catalogue city, or only a
  /// country. Both null means anywhere.
  final String? cityId;
  final String? cityName;
  final String? countryCode;
  final String? countryName;

  /// 'restaurant', 'hotel' or 'both'.
  final String wants;

  final DateTime createdAt;
  final DateTime closesAt;
  final bool isOpen;

  /// Answers the caller can see.
  final int answerCount;

  /// How many places the caller suggested.
  final int myAnswerCount;

  /// The caller chose "No idea".
  final bool passed;

  const FriendAsk({
    required this.id,
    required this.isMine,
    required this.authorId,
    required this.question,
    required this.wants,
    required this.createdAt,
    required this.closesAt,
    required this.isOpen,
    this.authorUsername,
    this.authorDisplayName,
    this.authorAvatarUrl,
    this.cityId,
    this.cityName,
    this.countryCode,
    this.countryName,
    this.answerCount = 0,
    this.myAnswerCount = 0,
    this.passed = false,
  });

  factory FriendAsk.fromRow(Map<String, dynamic> r) => FriendAsk(
    id: r['id'] as String,
    isMine: r['is_mine'] as bool? ?? false,
    authorId: r['author_id'] as String,
    authorUsername: r['author_username'] as String?,
    authorDisplayName: r['author_display_name'] as String?,
    authorAvatarUrl: r['author_avatar_url'] as String?,
    question: r['question'] as String,
    cityId: r['city_id'] as String?,
    cityName: r['city_name'] as String?,
    countryCode: r['country_code'] as String?,
    countryName: r['country_name'] as String?,
    wants: r['wants'] as String? ?? 'restaurant',
    createdAt: DateTime.parse(r['created_at'] as String),
    closesAt: DateTime.parse(r['closes_at'] as String),
    isOpen: r['is_open'] as bool? ?? false,
    answerCount: (r['answer_count'] as num?)?.toInt() ?? 0,
    myAnswerCount: (r['my_answer_count'] as num?)?.toInt() ?? 0,
    passed: r['passed'] as bool? ?? false,
  );

  /// The asker's first name, for "Anna asks".
  String get authorFirstName {
    final name = authorDisplayName?.trim();
    if (name != null && name.isNotEmpty) return name.split(RegExp(r'\s+')).first;
    return authorUsername ?? 'A friend';
  }

  /// "Lisbon", "Portugal" when only a country was chosen, or null for
  /// anywhere.
  String? get placeLabel {
    if (cityName != null && cityName!.isNotEmpty) return cityName;
    return countryName ?? countryCode;
  }

  /// What the question asks for, as a short line.
  String get wantsLabel => switch (wants) {
    'hotel' => 'Hotels',
    'both' => 'Restaurants and hotels',
    _ => 'Restaurants',
  };

  bool get acceptsRestaurants => wants != 'hotel';
  bool get acceptsHotels => wants != 'restaurant';
}

/// One suggested place on a [FriendAsk], from `get_friend_ask_answers`.
class FriendAskAnswer {
  final String id;

  /// True for a place the caller suggested.
  final bool isMine;

  /// Null when the caller may not see who suggested it: an answer from a
  /// friend of the asker who is not the caller's own friend.
  final String? authorId;
  final String? authorUsername;
  final String? authorDisplayName;
  final String? authorAvatarUrl;

  /// 'restaurant' or 'hotel'.
  final String entityType;
  final String entityId;
  final String venueName;
  final String? venueCity;
  final String? note;
  final DateTime createdAt;

  const FriendAskAnswer({
    required this.id,
    required this.isMine,
    required this.entityType,
    required this.entityId,
    required this.venueName,
    required this.createdAt,
    this.authorId,
    this.authorUsername,
    this.authorDisplayName,
    this.authorAvatarUrl,
    this.venueCity,
    this.note,
  });

  factory FriendAskAnswer.fromRow(Map<String, dynamic> r) => FriendAskAnswer(
    id: r['id'] as String,
    isMine: r['is_mine'] as bool? ?? false,
    authorId: r['author_id'] as String?,
    authorUsername: r['author_username'] as String?,
    authorDisplayName: r['author_display_name'] as String?,
    authorAvatarUrl: r['author_avatar_url'] as String?,
    entityType: r['entity_type'] as String,
    entityId: r['entity_id'] as String,
    venueName: r['venue_name'] as String? ?? '',
    venueCity: r['venue_city'] as String?,
    note: r['note'] as String?,
    createdAt: DateTime.parse(r['created_at'] as String),
  );

  bool get isHotel => entityType == 'hotel';

  /// The suggester's name as the caller may see it.
  String get authorLabel {
    if (isMine) return 'You';
    final name = authorDisplayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return authorUsername ?? 'A friend';
  }

  /// The key two answers share when they name the same place.
  String get venueKey => '$entityType:$entityId';
}

/// The same place suggested by several friends, shown once.
class FriendAskSuggestion {
  final FriendAskAnswer first;
  final List<FriendAskAnswer> answers;

  const FriendAskSuggestion(this.first, this.answers);

  /// "Anna", "Anna and Bram", "Anna, Bram and 2 others". Answers whose
  /// author the caller may not see are "a friend of [askerFirstName]".
  String byLine(String askerFirstName) {
    final names = <String>[];
    var hidden = 0;
    for (final a in answers) {
      if (a.isMine || a.authorId != null) {
        names.add(a.isMine ? 'You' : a.authorLabel.split(RegExp(r'\s+')).first);
      } else {
        hidden++;
      }
    }
    if (hidden > 0) {
      names.add(hidden == 1
          ? 'a friend of $askerFirstName'
          : '$hidden friends of $askerFirstName');
    }
    if (names.length <= 2) return names.join(' and ');
    return '${names.take(2).join(', ')} and ${names.length - 2} '
        '${names.length - 2 == 1 ? 'other' : 'others'}';
  }
}

/// Groups answers by place, in the order each place was first suggested.
List<FriendAskSuggestion> groupFriendAskAnswers(List<FriendAskAnswer> answers) {
  final byKey = <String, List<FriendAskAnswer>>{};
  for (final a in answers) {
    byKey.putIfAbsent(a.venueKey, () => []).add(a);
  }
  return [for (final list in byKey.values) FriendAskSuggestion(list.first, list)];
}
