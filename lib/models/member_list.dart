import 'photo_framing.dart';

/// Member lists (supabase/migrations/20261102100000_add_member_lists.sql):
/// a member's own lists of favourite restaurants and hotels.

/// Who may see a list (product owner, 2026-11-29). Friends also see a
/// link list; a stranger only through its link.
enum MemberListVisibility {
  private('private'),
  friends('friends'),
  link('link');

  const MemberListVisibility(this.wire);
  final String wire;

  static MemberListVisibility fromWire(String? value) =>
      MemberListVisibility.values.firstWhere(
        (v) => v.wire == value,
        orElse: () => MemberListVisibility.private,
      );

  String get label => switch (this) {
    MemberListVisibility.private => 'Only you',
    MemberListVisibility.friends => 'Your friends',
    MemberListVisibility.link => 'Anyone with the link',
  };

  String get explanation => switch (this) {
    MemberListVisibility.private => 'Nobody else sees this list.',
    MemberListVisibility.friends =>
      'Your friends see it on your profile and can follow it or save a copy.',
    MemberListVisibility.link =>
      'Your friends see it too. Anyone you send the link to can open it, '
          'also without the app. They see your first name only.',
  };
}

/// `mantelier.app/l/<token>`
String memberListUrl(String token) => 'https://mantelier.app/l/$token';

/// The token in a list link, or null.
String? memberListTokenFrom(String? text) {
  if (text == null) return null;
  final match = RegExp(
    // mantelier.app/l/<token>, or mantelier://l/<token> from the list
    // page's Open in the app button (2026-12-01).
    r'(?:mantelier\.app/|mantelier://)l/([A-Za-z0-9_-]{16,64})',
  ).firstMatch(text);
  return match?.group(1);
}

/// The first entry with a photo, for a list's tile.
class MemberListCover {
  final String entityType;
  final String entityId;
  final String? photoUrl;
  final PhotoFraming framing;

  const MemberListCover({
    required this.entityType,
    required this.entityId,
    this.photoUrl,
    this.framing = PhotoFraming.center,
  });

  static MemberListCover? fromJson(Object? json) {
    if (json is! Map) return null;
    final m = json.cast<String, dynamic>();
    return MemberListCover(
      entityType: m['entity_type'] as String,
      entityId: m['entity_id'] as String,
      photoUrl: m['card_photo_url'] as String?,
      framing: _framing(m),
    );
  }
}

PhotoFraming _framing(Map<String, dynamic> m) => PhotoFraming(
  focusX: (m['card_focus_x'] as num?)?.toDouble() ?? 0.5,
  focusY: (m['card_focus_y'] as num?)?.toDouble() ?? 0.5,
  zoom: (m['card_zoom'] as num?)?.toDouble() ?? 1,
);

/// One list in an overview: the member's own, one they follow, or a
/// friend's on their profile.
class MemberListSummary {
  final String id;
  final String title;
  final String? description;
  final int itemCount;
  final DateTime updatedAt;
  final MemberListCover? cover;

  /// The member's own lists only.
  final MemberListVisibility? visibility;
  final String? shareToken;
  final int? followerCount;

  /// Lists by someone else: their name (full for a friend, first name
  /// otherwise) and whether the member follows it.
  final String? ownerName;
  final bool isFollowing;

  const MemberListSummary({
    required this.id,
    required this.title,
    required this.itemCount,
    required this.updatedAt,
    this.description,
    this.cover,
    this.visibility,
    this.shareToken,
    this.followerCount,
    this.ownerName,
    this.isFollowing = false,
  });

  bool get isMine => visibility != null;

  factory MemberListSummary.fromRow(
    Map<String, dynamic> row, {
    bool following = false,
  }) => MemberListSummary(
    id: row['id'] as String,
    title: row['title'] as String,
    description: row['description'] as String?,
    itemCount: (row['item_count'] as num?)?.toInt() ?? 0,
    updatedAt: DateTime.parse(row['updated_at'] as String),
    cover: MemberListCover.fromJson(row['cover']),
    visibility: row.containsKey('visibility')
        ? MemberListVisibility.fromWire(row['visibility'] as String?)
        : null,
    shareToken: row['share_token'] as String?,
    followerCount: (row['follower_count'] as num?)?.toInt(),
    ownerName: row['owner_name'] as String?,
    isFollowing: following || (row['is_following'] as bool? ?? false),
  );
}

/// One restaurant or hotel on a list, with what its card needs.
class MemberListEntry {
  final String id;
  final String entityType;
  final String entityId;
  final String? note;
  final String name;
  final String? city;
  final String? country;
  final int? michelinStars;
  final int? michelinKeys;
  final String? photoUrl;
  final PhotoFraming framing;

  const MemberListEntry({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.name,
    this.note,
    this.city,
    this.country,
    this.michelinStars,
    this.michelinKeys,
    this.photoUrl,
    this.framing = PhotoFraming.center,
  });

  bool get isHotel => entityType == 'hotel';

  String get place =>
      [city, country].whereType<String>().where((s) => s.isNotEmpty).join(', ');

  MemberListEntry withNote(String? value) => MemberListEntry(
    id: id,
    entityType: entityType,
    entityId: entityId,
    name: name,
    note: (value == null || value.trim().isEmpty) ? null : value.trim(),
    city: city,
    country: country,
    michelinStars: michelinStars,
    michelinKeys: michelinKeys,
    photoUrl: photoUrl,
    framing: framing,
  );

  factory MemberListEntry.fromJson(Map<String, dynamic> m) => MemberListEntry(
    id: m['id'] as String,
    entityType: m['entity_type'] as String,
    entityId: m['entity_id'] as String,
    note: m['note'] as String?,
    name: m['name'] as String? ?? '',
    city: m['city'] as String?,
    country: m['country'] as String?,
    michelinStars: (m['michelin_stars'] as num?)?.toInt(),
    michelinKeys: (m['michelin_keys'] as num?)?.toInt(),
    photoUrl: m['card_photo_url'] as String?,
    framing: _framing(m),
  );
}

/// How the member may see a list: their own, as a friend, through its
/// link, or as someone who followed it through its link.
enum MemberListAccess { owner, friend, link, follower }

/// A whole list as get_member_list returns it.
class MemberListDetail {
  final String id;
  final String title;
  final String? description;
  final DateTime updatedAt;
  final MemberListAccess access;

  /// The maker: full name and id for the owner and friends; first name
  /// only, no id, for anyone else.
  final String? ownerId;
  final String? ownerName;

  /// The owner's only.
  final MemberListVisibility? visibility;
  final String? shareToken;
  final int? followerCount;

  final bool isFollowing;
  final List<MemberListEntry> entries;

  const MemberListDetail({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.access,
    required this.entries,
    this.description,
    this.ownerId,
    this.ownerName,
    this.visibility,
    this.shareToken,
    this.followerCount,
    this.isFollowing = false,
  });

  bool get isOwner => access == MemberListAccess.owner;

  MemberListDetail copyWith({
    String? title,
    String? description,
    bool clearDescription = false,
    MemberListVisibility? visibility,
    String? shareToken,
    bool? isFollowing,
    List<MemberListEntry>? entries,
  }) => MemberListDetail(
    id: id,
    title: title ?? this.title,
    description: clearDescription ? null : (description ?? this.description),
    updatedAt: updatedAt,
    access: access,
    entries: entries ?? this.entries,
    ownerId: ownerId,
    ownerName: ownerName,
    visibility: visibility ?? this.visibility,
    shareToken: shareToken ?? this.shareToken,
    followerCount: followerCount,
    isFollowing: isFollowing ?? this.isFollowing,
  );

  factory MemberListDetail.fromJson(Map<String, dynamic> m) => MemberListDetail(
    id: m['id'] as String,
    title: m['title'] as String,
    description: m['description'] as String?,
    updatedAt: DateTime.parse(m['updated_at'] as String),
    access: MemberListAccess.values.firstWhere(
      (a) => a.name == m['access'],
      orElse: () => MemberListAccess.link,
    ),
    ownerId: m['owner_id'] as String?,
    ownerName: m['owner_name'] as String?,
    visibility: m['visibility'] == null
        ? null
        : MemberListVisibility.fromWire(m['visibility'] as String),
    shareToken: m['share_token'] as String?,
    followerCount: (m['follower_count'] as num?)?.toInt(),
    isFollowing: m['is_following'] as bool? ?? false,
    entries: [
      for (final e in (m['items'] as List? ?? const []))
        MemberListEntry.fromJson((e as Map).cast<String, dynamic>()),
    ],
  );

  /// The text that goes with the link in the share sheet.
  /// The text sent with a list's link (product owner and Joelle,
  /// 2026-12-01: "[naam] wants to share a list with you on Mantelier").
  /// The maker's first name only; without a name, the same sentence
  /// without it.
  String shareMessage(String url) {
    final count = entries.length;
    final places = count == 1 ? '1 place' : '$count places';
    final first = ownerName?.trim().split(RegExp(r'\s+')).first ?? '';
    final who = first.isEmpty ? 'A Mantelier member' : first;
    return '$who wants to share a list with you on Mantelier: '
        '$title ($places)\n$url';
  }
}
