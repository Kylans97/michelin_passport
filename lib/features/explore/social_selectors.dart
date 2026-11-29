import '../../models/friendship.dart';
import '../friends/friends_together_data.dart'
    show friendRecommendationMinScore, venueKey;
import '../../models/passport_venue.dart';
import '../../models/venue_entry.dart';
import '../../models/visit.dart';

// Explore's social sections (testers' feedback and product owner
// decisions, 2026-11-29): what friends shared, as sections inside the
// existing feed, each hidden when empty. Members who are not your friends
// appear only as anonymous totals ([PopularVenue]), never by name.
//
// Everything here is pure: the inputs are what RLS already let the viewer
// read (a friend's visits marked `friends`), or the server's anonymous
// totals.

/// One card in "From your friends": a friend's most recent visit to a
/// venue, with the visit's cover photo where it has one.
class FriendVisitItem {
  final Friendship friend;
  final PassportVenue venue;
  final Visit visit;

  /// Signed URL of the visit's own cover photo, filled in after selection
  /// (only the cards on screen are signed). Null shows the venue's card
  /// photo instead.
  final String? photoUrl;

  const FriendVisitItem({
    required this.friend,
    required this.venue,
    required this.visit,
    this.photoUrl,
  });

  FriendVisitItem withPhoto(String? url) => FriendVisitItem(
    friend: friend,
    venue: venue,
    visit: visit,
    photoUrl: url,
  );
}

/// One card in "Your friends' favourites": a venue and the friends who
/// scored it highly, highest score first.
class FriendFavourite {
  final PassportVenue venue;
  final List<Friendship> friends;
  final double topScore;

  /// A friend's own recommendation of this venue (20261101980000), shown
  /// in place of "Loved by …" when there is one; [noteBy] wrote it.
  final String? note;
  final Friendship? noteBy;

  const FriendFavourite({
    required this.venue,
    required this.friends,
    required this.topScore,
    this.note,
    this.noteBy,
  });

  FriendFavourite withNote(String note, Friendship by) => FriendFavourite(
    venue: venue,
    friends: friends,
    topScore: topScore,
    note: note,
    noteBy: by,
  );
}

/// "Anna: “Order the eel”": a friend's note, name first so a long note
/// is what gets cut, never who wrote it.
String friendNoteLabel(String note, Friendship by) => '${by.label}: “$note”';

/// One card in "Popular with members": a venue and how many other members
/// shared a visit there. Anonymous by construction: the server returns
/// only the count (get_popular_with_members, 20261101940000).
class PopularVenue {
  final PassportVenue venue;
  final int memberCount;

  /// Why it stands out, for "Most saved by members": a friend's own note,
  /// else the first sentence of the venue's own about text. Never
  /// written by us.
  final String? why;

  const PopularVenue({
    required this.venue,
    required this.memberCount,
    this.why,
  });
}

/// "8 members saved it". Never a name.
String savedLabel(int memberCount) => '$memberCount members saved it';

/// The first sentence of a venue's own about text, for a one line why:
/// up to the first full stop, question or exclamation mark within
/// [maxLength], else cut at a word with an ellipsis. Null for blank text.
String? firstSentence(String? text, {int maxLength = 140}) {
  final t = text?.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (t == null || t.isEmpty) return null;
  final end = RegExp(r'[.!?](\s|$)').firstMatch(t);
  if (end != null && end.start < maxLength) {
    return t.substring(0, end.start + 1);
  }
  if (t.length <= maxLength) return t;
  final cut = t.lastIndexOf(' ', maxLength);
  return '${t.substring(0, cut > 0 ? cut : maxLength)}…';
}

/// A friend's note on a venue, newest first per venue, for
/// [attachFriendNotes].
typedef FriendNote = ({String venueKey, Friendship by, String note});

/// "Your friends' favourites" with friends' own recommendations
/// (20261101980000): a favourite a friend wrote about carries that note;
/// a place a friend recommended but didn't score highly joins the list
/// (a written recommendation is the stronger signal), unless the viewer
/// has been there. Noted places first, then the rest, at most [limit].
List<FriendFavourite> attachFriendNotes({
  required List<FriendFavourite> favourites,
  required List<FriendNote> notes,
  required Map<String, PassportVenue> venuesByKey,
  required Set<String> viewerVisitedKeys,
  int limit = 8,
}) {
  final firstNote = <String, FriendNote>{};
  for (final n in notes) {
    firstNote.putIfAbsent(n.venueKey, () => n);
  }
  final noted = <FriendFavourite>[];
  final plain = <FriendFavourite>[];
  final listed = <String>{};
  for (final f in favourites) {
    final key = venueKey(f.venue);
    listed.add(key);
    final n = firstNote[key];
    if (n != null) {
      noted.add(f.withNote(n.note, n.by));
    } else {
      plain.add(f);
    }
  }
  for (final n in firstNote.values) {
    if (listed.contains(n.venueKey) || viewerVisitedKeys.contains(n.venueKey)) {
      continue;
    }
    final venue = venuesByKey[n.venueKey];
    if (venue == null) continue;
    noted.add(
      FriendFavourite(
        venue: venue,
        friends: [n.by],
        topScore: 0,
        note: n.note,
        noteBy: n.by,
      ),
    );
  }
  return [...noted, ...plain].take(limit).toList();
}

/// How far back "From your friends" looks.
const friendVisitWindow = Duration(days: 365);

/// "From your friends": each friend's latest visit per venue, newest
/// first, at most [perFriend] per friend so one busy friend never fills
/// the row, and at most [limit] cards. Only visits within
/// [friendVisitWindow] of [today], none dated after it.
List<FriendVisitItem> selectFromYourFriends({
  required List<Friendship> friends,
  required Map<String, List<VenueEntry>> visitsByFriend,
  required DateTime today,
  int limit = 8,
  int perFriend = 2,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final earliest = day.subtract(friendVisitWindow);
  final candidates = <FriendVisitItem>[];
  for (final friend in friends) {
    for (final entry
        in visitsByFriend[friend.friendId] ?? const <VenueEntry>[]) {
      final latest = _latestVisit(entry.visits);
      if (latest == null) continue;
      final on = latest.visitedOn;
      if (on.isAfter(day) || on.isBefore(earliest)) continue;
      candidates.add(
        FriendVisitItem(friend: friend, venue: entry.venue, visit: latest),
      );
    }
  }
  candidates.sort(_newestFirst);

  final perFriendCount = <String, int>{};
  final out = <FriendVisitItem>[];
  for (final item in candidates) {
    final n = perFriendCount[item.friend.friendId] ?? 0;
    if (n >= perFriend) continue;
    perFriendCount[item.friend.friendId] = n + 1;
    out.add(item);
    if (out.length == limit) break;
  }
  return out;
}

/// "Your friends' favourites": venues a friend scored
/// [friendRecommendationMinScore] or higher on any visit they shared, the
/// same rule as Community's "Loved by your friends", best score first,
/// then the most friends. Leaves out venues the viewer has already been
/// to ([viewerVisitedKeys], `r:`/`h:` keys): this is for finding
/// somewhere new.
List<FriendFavourite> selectFriendsFavourites({
  required List<Friendship> friends,
  required Map<String, List<VenueEntry>> visitsByFriend,
  required Set<String> viewerVisitedKeys,
  int limit = 8,
}) {
  final venues = <String, PassportVenue>{};
  final best = <String, Map<String, (Friendship, double)>>{};
  for (final friend in friends) {
    for (final entry
        in visitsByFriend[friend.friendId] ?? const <VenueEntry>[]) {
      final key = venueKey(entry.venue);
      if (viewerVisitedKeys.contains(key)) continue;
      for (final visit in entry.visits) {
        final score = visit.rating;
        if (score == null || score < friendRecommendationMinScore) continue;
        venues[key] = entry.venue;
        final byFriend = best[key] ??= {};
        final current = byFriend[friend.friendId];
        if (current == null || score > current.$2) {
          byFriend[friend.friendId] = (friend, score);
        }
      }
    }
  }
  final favourites = [
    for (final MapEntry(key: key, value: byFriend) in best.entries)
      () {
        final scores = byFriend.values.toList()
          ..sort((a, b) => b.$2.compareTo(a.$2));
        return FriendFavourite(
          venue: venues[key]!,
          friends: [for (final (friend, _) in scores) friend],
          topScore: scores.first.$2,
        );
      }(),
  ];
  favourites.sort((a, b) {
    final byScore = b.topScore.compareTo(a.topScore);
    if (byScore != 0) return byScore;
    final byCount = b.friends.length.compareTo(a.friends.length);
    if (byCount != 0) return byCount;
    return a.venue.name.compareTo(b.venue.name);
  });
  return favourites.take(limit).toList();
}

/// One row in "Friends with your taste": a friend and how many places
/// you have both been to.
class TasteMatch {
  final Friendship friend;
  final int sharedPlaces;

  const TasteMatch({required this.friend, required this.sharedPlaces});
}

/// Fewest places in common before a friend counts as sharing your taste.
const tasteMatchMinShared = 3;

/// "Friends with your taste": friends whose shared visits overlap most
/// with where the viewer has been ([viewerVisitedKeys], `r:`/`h:` keys),
/// at least [tasteMatchMinShared] places in common, most first, then by
/// name. Friends only (product owner, 2026-11-29): members who are not
/// your friends are never named, and only a friend's visits marked
/// `friends` are ever in [visitsByFriend]. Ranking among friends is
/// allowed by PRODUCT_RULES.
List<TasteMatch> selectFriendsWithYourTaste({
  required List<Friendship> friends,
  required Map<String, List<VenueEntry>> visitsByFriend,
  required Set<String> viewerVisitedKeys,
  int limit = 3,
}) {
  if (viewerVisitedKeys.isEmpty) return const [];
  final matches = <TasteMatch>[];
  for (final friend in friends) {
    final shared = {
      for (final entry
          in visitsByFriend[friend.friendId] ?? const <VenueEntry>[])
        if (viewerVisitedKeys.contains(venueKey(entry.venue)))
          venueKey(entry.venue),
    };
    if (shared.length >= tasteMatchMinShared) {
      matches.add(TasteMatch(friend: friend, sharedPlaces: shared.length));
    }
  }
  matches.sort((a, b) {
    final byShared = b.sharedPlaces.compareTo(a.sharedPlaces);
    if (byShared != 0) return byShared;
    return a.friend.label.compareTo(b.friend.label);
  });
  return matches.take(limit).toList();
}

/// "6 places in common".
String sharedPlacesLabel(int count) => '$count places in common';

/// "Loved by Anna", "Loved by Anna & Bas", "Loved by Anna & 2 friends".
/// Names only, never a score: a friend's verdict is one tap further, on
/// their visit.
String friendsLovedLabel(List<Friendship> friends) => switch (friends.length) {
  0 => '',
  1 => 'Loved by ${friends[0].label}',
  2 => 'Loved by ${friends[0].label} & ${friends[1].label}',
  _ => 'Loved by ${friends[0].label} & ${friends.length - 1} friends',
};

/// "5 members have been". Never a name.
String popularLabel(int memberCount) => '$memberCount members have been';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Anna · Nov 2026": who, and when, for a "From your friends" card.
String friendVisitLabel(FriendVisitItem item) =>
    '${item.friend.label} · ${_months[item.visit.visitedOn.month - 1]} '
    '${item.visit.visitedOn.year}';

Visit? _latestVisit(List<Visit> visits) {
  Visit? latest;
  for (final v in visits) {
    if (latest == null || v.visitedOn.isAfter(latest.visitedOn)) latest = v;
  }
  return latest;
}

int _newestFirst(FriendVisitItem a, FriendVisitItem b) {
  final byDate = b.visit.visitedOn.compareTo(a.visit.visitedOn);
  if (byDate != 0) return byDate;
  return a.venue.name.compareTo(b.venue.name);
}
