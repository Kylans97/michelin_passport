import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/profile_identity.dart';
import 'member_avatar_repository.dart';

/// Why a member is on the app (20261101920000). The keys are the
/// database's own; the labels live here.
const memberHereForLabels = <String, String>{
  'discover_restaurants': 'Discovering restaurants',
  'events': 'Gastronomy events',
  'meet_diners': 'Meeting fellow diners',
  'keep_record': 'Keeping a record',
  'plan_travel': 'Planning travel',
};

/// A member's interests (20261101920000).
const memberInterestLabels = <String, String>{
  'wine': 'Wine',
  'natural_wine': 'Natural wine',
  'fine_dining': 'Fine dining',
  'events': 'Events',
  'chefs': 'Chefs',
  'travel': 'Travel',
  'hotels': 'Hotels',
  'cocktails': 'Cocktails',
};

const memberBioMaxLength = 160;
const memberOccupationMaxLength = 60;

/// "About you" on a profile: bio, occupation, why they're here, interests.
class MemberAbout {
  final String? bio;
  final String? occupation;
  final List<String> hereFor;
  final List<String> interests;

  const MemberAbout({
    this.bio,
    this.occupation,
    this.hereFor = const [],
    this.interests = const [],
  });

  static const empty = MemberAbout();

  /// Known keys only, in the fixed list's order, so an unknown key from a
  /// newer server never shows as a raw key.
  static List<String> _known(Object? raw, Map<String, String> labels) {
    final set = {for (final k in (raw as List?) ?? const []) k as String};
    return [
      for (final k in labels.keys)
        if (set.contains(k)) k,
    ];
  }

  factory MemberAbout.fromRow(Map<String, dynamic> row) => MemberAbout(
    bio: _blankToNull(row['bio'] as String?),
    occupation: _blankToNull(row['occupation'] as String?),
    hereFor: _known(row['here_for'], memberHereForLabels),
    interests: _known(row['interests'], memberInterestLabels),
  );

  bool get isEmpty =>
      bio == null && occupation == null && hereFor.isEmpty && interests.isEmpty;

  List<String> get hereForLabels => [
    for (final k in hereFor) memberHereForLabels[k]!,
  ];
  List<String> get interestLabels => [
    for (final k in interests) memberInterestLabels[k]!,
  ];
}

const memberFavouriteWineMaxLength = 120;

/// A member's favourites (20261102160000): a restaurant and a hotel from
/// the catalogue, and a wine as a short line of text.
class MemberFavourites {
  final String? restaurantId;
  final String? hotelId;
  final String? wine;

  const MemberFavourites({this.restaurantId, this.hotelId, this.wine});

  static const empty = MemberFavourites();

  factory MemberFavourites.fromRow(Map<String, dynamic> row) =>
      MemberFavourites(
        restaurantId: row['favourite_restaurant_id'] as String?,
        hotelId: row['favourite_hotel_id'] as String?,
        wine: _blankToNull(row['favourite_wine'] as String?),
      );

  bool get isEmpty => restaurantId == null && hotelId == null && wine == null;

  @override
  bool operator ==(Object other) =>
      other is MemberFavourites &&
      other.restaurantId == restaurantId &&
      other.hotelId == hotelId &&
      other.wine == wine;

  @override
  int get hashCode => Object.hash(restaurantId, hotelId, wine);
}

/// A member's YouTube and TikTok handles (20261102160000), lower case,
/// beside the Instagram one (product owner, 2026-11-30: "Dat maakt het
/// voor creators interessanter om een account aan te maken").
class MemberChannels {
  final String? youtube;
  final String? tiktok;

  const MemberChannels({this.youtube, this.tiktok});

  static const empty = MemberChannels();

  factory MemberChannels.fromRow(Map<String, dynamic> row) => MemberChannels(
    youtube: _blankToNull(row['youtube_handle'] as String?),
    tiktok: _blankToNull(row['tiktok_handle'] as String?),
  );

  bool get isEmpty => youtube == null && tiktok == null;

  @override
  bool operator ==(Object other) =>
      other is MemberChannels &&
      other.youtube == youtube &&
      other.tiktok == tiktok;

  @override
  int get hashCode => Object.hash(youtube, tiktok);
}

final _youtubeHandle = RegExp(r'^[a-z0-9._-]{3,30}$');
final _tiktokHandle = RegExp(r'^[a-z0-9._]{2,24}$');

/// The handle in "@name", "name" or a profile link on [host], lower case;
/// null when what's left doesn't match [pattern].
String? _handleFrom(String input, String host, RegExp pattern) {
  var t = input.trim();
  if (t.isEmpty) return null;
  final lower = t.toLowerCase();
  if (lower.contains(host)) {
    final uri = Uri.tryParse(lower.startsWith('http') ? t : 'https://$t');
    if (uri == null || !uri.host.endsWith(host)) return null;
    final first = uri.pathSegments.where((p) => p.isNotEmpty).firstOrNull;
    if (first == null || !first.startsWith('@')) return null;
    t = first;
  } else if (t.contains('/') || t.contains(' ')) {
    return null;
  }
  if (t.startsWith('@')) t = t.substring(1);
  t = t.toLowerCase();
  return pattern.hasMatch(t) ? t : null;
}

/// A YouTube handle from "@name", "name" or a youtube.com/@name link.
String? normalizeYoutubeHandle(String input) =>
    _handleFrom(input, 'youtube.com', _youtubeHandle);

/// A TikTok username from "@name", "name" or a tiktok.com/@name link.
String? normalizeTiktokHandle(String input) =>
    _handleFrom(input, 'tiktok.com', _tiktokHandle);

Uri youtubeChannelUri(String handle) =>
    Uri.https('www.youtube.com', '/@$handle');

Uri tiktokProfileUri(String handle) => Uri.https('www.tiktok.com', '/@$handle');

String? _blankToNull(String? s) {
  final t = s?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

/// A suggested member and how many friends the caller shares with them.
class FriendSuggestion {
  final ProfileIdentity identity;
  final int mutualCount;
  const FriendSuggestion(this.identity, this.mutualCount);
}

/// Friend discovery (20261101910000) and the about fields
/// (20261101920000). Every call degrades to empty on a server without
/// those migrations (PGRST202 / a missing column), so a build can ship
/// ahead of them.
class MemberSocialRepository {
  MemberSocialRepository(this._client);

  final SupabaseClient _client;

  /// Signed photo URLs, best effort (MemberAvatarRepository never throws).
  Future<List<ProfileIdentity>> _withAvatars(List<ProfileIdentity> ids) async {
    if (ids.isEmpty) return ids;
    final urls = await MemberAvatarRepository(
      _client,
    ).urlsFor(ids.map((p) => p.id));
    return [for (final p in ids) p.withAvatar(urls[p.id])];
  }

  Future<List<ProfileIdentity>> _identities(
    String fn,
    Map<String, dynamic> params,
  ) async {
    try {
      final rows = await _client.rpc(fn, params: params);
      return _withAvatars([
        for (final r in (rows as List).cast<Map<String, dynamic>>())
          ProfileIdentity.fromRow(r),
      ]);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return const [];
      rethrow;
    }
  }

  /// A friend's friend list (or your own). Empty for anyone else.
  Future<List<ProfileIdentity>> memberFriends(String userId) =>
      _identities('get_member_friends', {'p_user_id': userId});

  /// Your friends who are also friends of [userId].
  Future<List<ProfileIdentity>> mutualFriends(String userId) =>
      _identities('get_mutual_friends', {'p_user_id': userId});

  /// People you may know, most friends in common first.
  Future<List<FriendSuggestion>> suggestions({int limit = 20}) async {
    try {
      final rows = await _client.rpc(
        'get_friend_suggestions',
        params: {'p_limit': limit},
      );
      final list = (rows as List).cast<Map<String, dynamic>>();
      final ids = await _withAvatars([
        for (final r in list) ProfileIdentity.fromRow(r),
      ]);
      return [
        for (var i = 0; i < list.length; i++)
          FriendSuggestion(
            ids[i],
            (list[i]['mutual_count'] as num?)?.toInt() ?? 0,
          ),
      ];
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return const [];
      rethrow;
    }
  }

  /// A member's about fields, for anyone who may see the profile.
  Future<MemberAbout> about(String userId) async {
    try {
      final rows = await _client.rpc(
        'get_member_about',
        params: {'p_user_id': userId},
      );
      final list = (rows as List).cast<Map<String, dynamic>>();
      return list.isEmpty ? MemberAbout.empty : MemberAbout.fromRow(list.first);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return MemberAbout.empty;
      rethrow;
    }
  }

  /// Your own about fields, read from your own profile row.
  Future<MemberAbout> myAbout(String userId) async {
    try {
      final row = await _client
          .from('profiles')
          .select('bio, occupation, here_for, interests')
          .eq('id', userId)
          .maybeSingle();
      return row == null ? MemberAbout.empty : MemberAbout.fromRow(row);
    } on PostgrestException {
      return MemberAbout.empty;
    }
  }

  Future<void> setMyAbout(String userId, MemberAbout about) => _client
      .from('profiles')
      .update({
        'bio': _blankToNull(about.bio),
        'occupation': _blankToNull(about.occupation),
        'here_for': about.hereFor,
        'interests': about.interests,
      })
      .eq('id', userId);

  /// A member's favourites and channels, for anyone who may see the
  /// profile. Empty on a server without 20261102160000.
  Future<({MemberFavourites favourites, MemberChannels channels})>
  profileExtras(String userId) async {
    try {
      final rows = await _client.rpc(
        'get_member_profile_extras',
        params: {'p_user_id': userId},
      );
      final list = (rows as List).cast<Map<String, dynamic>>();
      if (list.isEmpty) {
        return (
          favourites: MemberFavourites.empty,
          channels: MemberChannels.empty,
        );
      }
      return (
        favourites: MemberFavourites.fromRow(list.first),
        channels: MemberChannels.fromRow(list.first),
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') {
        return (
          favourites: MemberFavourites.empty,
          channels: MemberChannels.empty,
        );
      }
      rethrow;
    }
  }

  /// Your own favourites and channels, read from your own profile row.
  Future<({MemberFavourites favourites, MemberChannels channels})>
  myProfileExtras(String userId) async {
    try {
      final row = await _client
          .from('profiles')
          .select(
            'favourite_restaurant_id, favourite_hotel_id, favourite_wine, '
            'youtube_handle, tiktok_handle',
          )
          .eq('id', userId)
          .maybeSingle();
      if (row != null) {
        return (
          favourites: MemberFavourites.fromRow(row),
          channels: MemberChannels.fromRow(row),
        );
      }
    } on PostgrestException {
      // Before the migration: nothing to show.
    }
    return (favourites: MemberFavourites.empty, channels: MemberChannels.empty);
  }

  Future<void> setMyChannels(String userId, MemberChannels c) => _client
      .from('profiles')
      .update({'youtube_handle': c.youtube, 'tiktok_handle': c.tiktok})
      .eq('id', userId);

  Future<void> setMyFavourites(String userId, MemberFavourites f) => _client
      .from('profiles')
      .update({
        'favourite_restaurant_id': f.restaurantId,
        'favourite_hotel_id': f.hotelId,
        'favourite_wine': _blankToNull(f.wine),
      })
      .eq('id', userId);
}
