import 'booking_window.dart' show monthNames;
import 'member_list.dart';
import 'photo_framing.dart';

/// Groups (supabase/migrations/20261102130000_add_groups.sql): small
/// circles of friends who share venues, events, visits and wines on
/// purpose, answer with Chapeau, and keep lists together.

/// One of the member's groups, or an open invitation to one.
class GroupSummary {
  final String id;
  final String name;
  final String? description;

  /// 'member' or 'invited'.
  final String status;
  final bool isOwner;
  final bool muted;
  final int memberCount;
  final DateTime updatedAt;

  /// For an invitation: who sent it.
  final String? invitedById;
  final String? invitedByName;

  const GroupSummary({
    required this.id,
    required this.name,
    required this.status,
    required this.memberCount,
    required this.updatedAt,
    this.description,
    this.isOwner = false,
    this.muted = false,
    this.invitedById,
    this.invitedByName,
  });

  bool get isInvite => status == 'invited';

  factory GroupSummary.fromRow(Map<String, dynamic> row) => GroupSummary(
    id: row['id'] as String,
    name: row['name'] as String,
    description: row['description'] as String?,
    status: row['status'] as String? ?? 'member',
    isOwner: row['is_owner'] as bool? ?? false,
    muted: row['muted'] as bool? ?? false,
    memberCount: (row['member_count'] as num?)?.toInt() ?? 0,
    updatedAt: DateTime.parse(row['updated_at'] as String),
    invitedById: row['invited_by'] as String?,
    invitedByName: row['invited_by_name'] as String?,
  );
}

/// Someone in a group, or invited to it.
class GroupMember {
  final String userId;
  final String name;
  final String? username;

  /// 'member' or 'invited'.
  final String status;
  final bool isOwner;

  const GroupMember({
    required this.userId,
    required this.name,
    this.username,
    this.status = 'member',
    this.isOwner = false,
  });

  bool get isInvited => status == 'invited';

  factory GroupMember.fromJson(Map<String, dynamic> m) => GroupMember(
    userId: m['user_id'] as String,
    name: m['name'] as String? ?? 'Mantelier member',
    username: m['username'] as String?,
    status: m['status'] as String? ?? 'member',
    isOwner: m['is_owner'] as bool? ?? false,
  );
}

/// A whole group as get_group returns it.
class GroupDetail {
  final String id;
  final String name;
  final String? description;

  /// The caller's place in it: 'member' or 'invited'.
  final String status;
  final bool isOwner;
  final bool muted;
  final String? invitedByName;
  final List<GroupMember> members;

  const GroupDetail({
    required this.id,
    required this.name,
    required this.status,
    required this.members,
    this.description,
    this.isOwner = false,
    this.muted = false,
    this.invitedByName,
  });

  bool get isInvite => status == 'invited';

  /// People in the group, open invitations left out.
  List<GroupMember> get joined => [
    for (final m in members)
      if (!m.isInvited) m,
  ];

  GroupDetail copyWith({String? name, String? description, bool? muted}) =>
      GroupDetail(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        status: status,
        isOwner: isOwner,
        muted: muted ?? this.muted,
        invitedByName: invitedByName,
        members: members,
      );

  factory GroupDetail.fromJson(Map<String, dynamic> m) => GroupDetail(
    id: m['id'] as String,
    name: m['name'] as String,
    description: m['description'] as String?,
    status: m['status'] as String? ?? 'member',
    isOwner: m['is_owner'] as bool? ?? false,
    muted: m['muted'] as bool? ?? false,
    invitedByName: m['invited_by_name'] as String?,
    members: [
      for (final e in (m['members'] as List? ?? const []))
        GroupMember.fromJson((e as Map).cast<String, dynamic>()),
    ],
  );
}

/// What a post shares.
enum GroupPostKind {
  restaurant,
  hotel,
  event,
  visit,
  wine;

  static GroupPostKind fromWire(String? value) =>
      GroupPostKind.values.firstWhere(
        (k) => k.name == value,
        orElse: () => GroupPostKind.restaurant,
      );
}

/// What can be shared into a group, as share_to_group names it.
enum GroupShareKind {
  restaurant('restaurant'),
  hotel('hotel'),
  event('event'),
  visit('visit'),
  visitWine('visit_wine'),
  cellarWine('cellar_wine');

  const GroupShareKind(this.wire);
  final String wire;
}

/// The thing a member is about to share: what it is, its id, and the
/// name the share sheet shows.
class GroupShareTarget {
  final GroupShareKind kind;
  final String id;
  final String label;

  const GroupShareTarget({
    required this.kind,
    required this.id,
    required this.label,
  });
}

/// One post in a group's feed.
class GroupPost {
  final String id;
  final String authorId;
  final String authorName;
  final GroupPostKind kind;
  final String subjectId;
  final String? note;
  final DateTime createdAt;

  /// A venue or event read live; a visit or wine as the poster shared it.
  /// Empty when the venue or event is no longer there.
  final Map<String, dynamic> subject;

  /// visit-photos storage paths the poster included.
  final List<String> photoPaths;

  /// The poster, or the group's creator.
  final bool canDelete;

  const GroupPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.kind,
    required this.subjectId,
    required this.createdAt,
    this.note,
    this.subject = const {},
    this.photoPaths = const [],
    this.canDelete = false,
  });

  factory GroupPost.fromRow(Map<String, dynamic> row) => GroupPost(
    id: row['id'] as String,
    authorId: row['author_id'] as String,
    authorName: row['author_name'] as String? ?? 'A former member',
    kind: GroupPostKind.fromWire(row['kind'] as String?),
    subjectId: row['subject_id'] as String,
    note: row['note'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
    subject: switch (row['subject']) {
      final Map m => m.cast<String, dynamic>(),
      _ => const {},
    },
    photoPaths: [
      for (final p in (row['photo_paths'] as List? ?? const [])) '$p',
    ],
    canDelete: row['can_delete'] as bool? ?? false,
  );

  bool get isAvailable => subject.isNotEmpty;

  /// 'restaurant' or 'hotel' for a venue, a visit or a visit's wine.
  String? get entityType => subject['entity_type'] as String?;
  String? get entityId => subject['entity_id'] as String?;
  String? get vineyardId => subject['vineyard_id'] as String?;
  String? get eventId => subject['event_id'] as String?;

  bool get canOpenVisit => subject['can_open_visit'] as bool? ?? false;

  int? get michelinStars => (subject['michelin_stars'] as num?)?.toInt();
  int? get michelinKeys => (subject['michelin_keys'] as num?)?.toInt();
  String? get photoUrl =>
      (subject['card_photo_url'] ?? subject['image_url']) as String?;

  PhotoFraming get framing => PhotoFraming(
    focusX: (subject['card_focus_x'] as num?)?.toDouble() ?? 0.5,
    focusY: (subject['card_focus_y'] as num?)?.toDouble() ?? 0.5,
    zoom: (subject['card_zoom'] as num?)?.toDouble() ?? 1,
  );

  /// The card's title: the venue, the event, the visit's venue, the wine.
  String get title {
    if (!isAvailable) return 'No longer available';
    return switch (kind) {
      GroupPostKind.wine => wineTitle(subject),
      GroupPostKind.visit => subject['venue_name'] as String? ?? 'A visit',
      _ => subject['name'] as String? ?? '',
    };
  }

  /// One quiet line under the title.
  String? get subtitle {
    if (!isAvailable) return null;
    switch (kind) {
      case GroupPostKind.restaurant:
      case GroupPostKind.hotel:
        return subject['city'] as String?;
      case GroupPostKind.event:
        final day = _date(subject['start_date']);
        final city = subject['city'] as String?;
        final parts = [
          if (day != null) dayMonth(day),
          if (city != null && city.isNotEmpty) city,
        ];
        if (subject['cancelled'] == true) parts.add('Cancelled');
        return parts.isEmpty ? null : parts.join(' · ');
      case GroupPostKind.visit:
        final day = _date(subject['visited_on']);
        final stay = entityType == 'hotel';
        final rating = (subject['rating'] as num?)?.toDouble();
        final parts = [
          if (day != null) '${stay ? 'Stayed' : 'Dined'} ${dayMonthYear(day)}',
          if (rating != null) '${formatRating(rating)} out of 10',
        ];
        return parts.isEmpty ? null : parts.join(' · ');
      case GroupPostKind.wine:
        return wineSubtitle(subject);
    }
  }

  /// A shared visit's own note, when the poster included it.
  String? get visitNote => kind == GroupPostKind.visit
      ? (subject['visit_note'] as String?)?.trim()
      : null;

  /// A wine's verdict and tasting note, as the poster kept them.
  String? get wineVerdict => kind == GroupPostKind.wine
      ? verdictLabel(subject['verdict'] as String?)
      : null;
  String? get tastingNote => kind == GroupPostKind.wine
      ? (subject['tasting_note'] as String?)?.trim()
      : null;
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

String dayMonth(DateTime d) => '${d.day} ${monthNames[d.month - 1]}';
String dayMonthYear(DateTime d) => '${dayMonth(d)} ${d.year}';

/// 9 → "9", 8.5 → "8.5".
String formatRating(double r) =>
    r == r.roundToDouble() ? r.toInt().toString() : r.toStringAsFixed(1);

/// "Clos Test 2019", "Domaine Test, Clos Test", "A wine".
String wineTitle(Map<String, dynamic> w) {
  final producer = (w['producer'] as String?)?.trim();
  final name = (w['wine_name'] as String?)?.trim();
  final vintage = (w['vintage'] as num?)?.toInt();
  final nv = w['non_vintage'] == true;
  final base = [
    if (producer != null && producer.isNotEmpty) producer,
    if (name != null && name.isNotEmpty) name,
  ].join(', ');
  final year = vintage != null ? '$vintage' : (nv ? 'NV' : null);
  if (base.isEmpty) return year ?? 'A wine';
  return year == null ? base : '$base $year';
}

/// Where and when the wine was drunk.
String? wineSubtitle(Map<String, dynamic> w) {
  final day = _date(w['drunk_on']);
  final venue = w['venue_name'] as String?;
  final place = (w['place'] as String?)?.trim();
  final where =
      venue ??
      ((place != null && place.isNotEmpty)
          ? place
          : switch (w['setting']) {
              'home' => 'At home',
              'estate' => w['vineyard_name'] as String? ?? 'At the estate',
              _ => null,
            });
  final parts = [?where, if (day != null) dayMonthYear(day)];
  return parts.isEmpty ? null : parts.join(' · ');
}

String? verdictLabel(String? verdict) => switch (verdict) {
  'again' => 'Would drink again',
  'fine' => 'It was fine',
  'not_for_me' => 'Not for me',
  _ => null,
};

/// "just now", "5 min", "3 h", "2 d", then the date.
String postAge(DateTime createdAt, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(createdAt);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes} min';
  if (diff.inDays < 1) return '${diff.inHours} h';
  if (diff.inDays < 7) return '${diff.inDays} d';
  final local = createdAt.toLocal();
  return dayMonthYear(local);
}

/// "1 member", "4 members".
String membersLabel(int n) => n == 1 ? '1 member' : '$n members';

/// A list kept in a group.
class GroupListSummary {
  final String id;
  final String title;
  final String? description;
  final int itemCount;
  final DateTime updatedAt;
  final String? ownerName;
  final MemberListCover? cover;

  const GroupListSummary({
    required this.id,
    required this.title,
    required this.itemCount,
    required this.updatedAt,
    this.description,
    this.ownerName,
    this.cover,
  });

  factory GroupListSummary.fromRow(Map<String, dynamic> row) =>
      GroupListSummary(
        id: row['id'] as String,
        title: row['title'] as String,
        description: row['description'] as String?,
        itemCount: (row['item_count'] as num?)?.toInt() ?? 0,
        updatedAt: DateTime.parse(row['updated_at'] as String),
        ownerName: row['owner_name'] as String?,
        cover: MemberListCover.fromJson(row['cover']),
      );

  /// For [MemberListTile], which draws every list the same way.
  MemberListSummary get asMemberList => MemberListSummary(
    id: id,
    title: title,
    description: description,
    itemCount: itemCount,
    updatedAt: updatedAt,
    cover: cover,
    ownerName: ownerName,
  );
}

/// A place on a group list, and who put it there.
class GroupListEntry {
  final MemberListEntry entry;

  /// Null when whoever added it has left the group.
  final String? addedByName;
  final bool canEditNote;

  const GroupListEntry({
    required this.entry,
    this.addedByName,
    this.canEditNote = false,
  });

  String get addedByLabel => addedByName == null
      ? 'Added by a former member'
      : 'Added by $addedByName';

  GroupListEntry withNote(String? note) => GroupListEntry(
    entry: entry.withNote(note),
    addedByName: addedByName,
    canEditNote: canEditNote,
  );

  factory GroupListEntry.fromJson(Map<String, dynamic> m) => GroupListEntry(
    entry: MemberListEntry.fromJson(m),
    addedByName: m['added_by_name'] as String?,
    canEditNote: m['can_edit_note'] as bool? ?? false,
  );
}

/// A whole group list as get_group_list returns it.
class GroupListDetail {
  final String id;
  final String groupId;
  final String title;
  final String? description;
  final String? ownerName;

  /// Whoever started it, or the group's creator.
  final bool canManage;
  final List<GroupListEntry> entries;

  const GroupListDetail({
    required this.id,
    required this.groupId,
    required this.title,
    required this.entries,
    this.description,
    this.ownerName,
    this.canManage = false,
  });

  GroupListDetail copyWith({
    String? title,
    String? description,
    List<GroupListEntry>? entries,
  }) => GroupListDetail(
    id: id,
    groupId: groupId,
    title: title ?? this.title,
    description: description ?? this.description,
    ownerName: ownerName,
    canManage: canManage,
    entries: entries ?? this.entries,
  );

  factory GroupListDetail.fromJson(Map<String, dynamic> m) => GroupListDetail(
    id: m['id'] as String,
    groupId: m['group_id'] as String,
    title: m['title'] as String,
    description: m['description'] as String?,
    ownerName: m['owner_name'] as String?,
    canManage: m['can_manage'] as bool? ?? false,
    entries: [
      for (final e in (m['items'] as List? ?? const []))
        GroupListEntry.fromJson((e as Map).cast<String, dynamic>()),
    ],
  );
}
