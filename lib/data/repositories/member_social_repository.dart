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
}
