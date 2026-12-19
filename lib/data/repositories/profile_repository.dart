import 'dart:math';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/restaurant.dart';
import '../../models/user_profile.dart';
import '../../models/venue_country.dart';
// Prefixed — this class's own getAllCountries() wraps the top-level
// function of the same name, same collision this codebase already avoids
// elsewhere by keeping country_lookup.dart's helpers as free functions
// rather than static methods.
import 'country_lookup.dart' as country_lookup;
import 'photo_repository.dart' show memberPhotoTransformsEnabled;
import 'image_type.dart';

/// Long edge of the avatar copy every avatar slot shows (largest: Profile's
/// ~120 pt circle at 3x). Centre-cropped square, matching MemberAvatar's own
/// BoxFit.cover in a circle.
const avatarDisplayEdge = 384;

// PROFILE UI REDESIGN V1 — the private Storage bucket profile photos are
// uploaded to. NOT YET CREATED in production — see the proposed
// migration `20260825170000_add_profile_avatar.sql` and
// `docs/Architecture/PROFILE_AVATAR_V1.md` for the full pre-apply
// architecture. Every method below that touches this bucket will fail
// against production until that migration is reviewed and applied;
// that's expected, not a bug in this code.
const avatarBucket = 'profile-photos';

final _avatarRandom = Random();

/// What the welcome flow greets a new member with; see
/// [ProfileRepository.getWelcomeGreeting].
class WelcomeGreeting {
  final String? firstName;
  final int? memberNumber;
  const WelcomeGreeting({this.firstName, this.memberNumber});
}

class ProfileRepository {
  ProfileRepository(this._client, {bool? avatarTransforms})
    : _avatarTransforms = avatarTransforms ?? memberPhotoTransformsEnabled;

  final SupabaseClient _client;

  // See memberPhotoTransformsEnabled; a parameter only for tests.
  final bool _avatarTransforms;

  Future<UserProfile> getProfile({
    required String userId,
    required List<Restaurant> visited,
  }) async {
    final profileRows = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .limit(1);

    if ((profileRows as List).isEmpty) {
      throw Exception('Profile not found for user $userId');
    }

    return UserProfile.fromSupabase(
      profileRow: profileRows.first,
      visited: visited,
      email: _client.auth.currentUser?.email ?? '',
    );
  }

  // Sets display name and/or username (whichever is passed). The
  // database's profiles_username_format CHECK and profiles_username_key
  // unique index remain the real authority — a caller should validate
  // with UsernameRules first for UX, then be ready to catch a
  // PostgrestException with code 23505 (taken) or 23514 (invalid format)
  // from this call regardless.
  Future<void> updateProfile({
    required String userId,
    String? displayName,
    String? username,
  }) async {
    final payload = <String, dynamic>{};
    if (displayName != null) payload['display_name'] = displayName;
    if (username != null) payload['username'] = username;
    if (payload.isEmpty) return;
    _forgetGateFlags(userId);
    await _client.from('profiles').update(payload).eq('id', userId);
  }

  /// True when the member's profile has no username yet: an account made
  /// by signing in with Apple or an email code, before ProfileSetupScreen.
  /// Accounts made with the password form always have one.
  Future<bool> needsProfileSetup({required String userId}) async {
    final row = await _gateFlags(userId);
    if (row == null) return false;
    return row['username'] == null;
  }

  // The two gates before the tabs (ProfileSetupGate, then OnboardingGate)
  // each asked the same profiles row a question, one round trip after the
  // other, behind a splash. They now share one read (2026-12-16, the app
  // was slow to load). Kept for a few seconds only, and dropped as soon
  // as either value is written, so a later check never sees a stale one.
  static final Map<String, (DateTime, Future<Map<String, dynamic>?>)>
  _gateFlagsCache = {};
  static const _gateFlagsTtl = Duration(seconds: 20);

  Future<Map<String, dynamic>?> _gateFlags(String userId) {
    final hit = _gateFlagsCache[userId];
    if (hit != null && DateTime.now().difference(hit.$1) < _gateFlagsTtl) {
      return hit.$2;
    }
    final future = _client
        .from('profiles')
        .select('username, has_seen_welcome')
        .eq('id', userId)
        .limit(1)
        .then<Map<String, dynamic>?>(
          (rows) => (rows as List).isEmpty
              ? null
              : rows.first,
        );
    _gateFlagsCache[userId] = (DateTime.now(), future);
    // A failed read is not kept: the next check asks again.
    future.catchError((_) {
      _gateFlagsCache.remove(userId);
      return null;
    });
    return future;
  }

  static void _forgetGateFlags(String userId) =>
      _gateFlagsCache.remove(userId);

  // ── Welcome flow ──────────────────────────────────────────────────────
  //
  // Server-tracked, not local storage — see the has_seen_welcome migration
  // — so OnboardingGate reads/writes it here rather than any device-local
  // flag.

  Future<bool> hasSeenWelcome({required String userId}) async {
    final row = await _gateFlags(userId);
    if (row == null) return false;
    return row['has_seen_welcome'] as bool? ?? false;
  }

  /// The first name and member number the welcome flow's last page puts
  /// on the member's Passport cover. The first name is the first word of
  /// `display_name`; either value is null when the profile has none.
  Future<WelcomeGreeting> getWelcomeGreeting({required String userId}) async {
    final rows = await _client
        .from('profiles')
        .select('display_name, member_number')
        .eq('id', userId)
        .limit(1);
    if ((rows as List).isEmpty) return const WelcomeGreeting();
    final displayName = (rows.first['display_name'] as String?)?.trim();
    final firstName = displayName == null || displayName.isEmpty
        ? null
        : displayName.split(RegExp(r'\s+')).first;
    return WelcomeGreeting(
      firstName: firstName,
      memberNumber: rows.first['member_number'] as int?,
    );
  }

  Future<void> markWelcomeSeen({required String userId}) async {
    _forgetGateFlags(userId);
    await _client
        .from('profiles')
        .update({'has_seen_welcome': true})
        .eq('id', userId);
  }

  // Best-effort availability hint (debounced typing feedback) — not
  // authoritative; a race between the check and the actual update is
  // still possible and is still safely caught by the real DB constraint.
  Future<bool> isUsernameAvailable(String candidate) async {
    final result = await _client.rpc(
      'username_available',
      params: {'candidate': candidate},
    );
    return result as bool;
  }

  // PROFILE PRIVACY & DISCOVERABILITY V1 — [userId] is always the
  // caller's own id at every real call site (Privacy Settings only ever
  // reads/writes the signed-in user's own row), which is also the only
  // row `profiles_read`/`profiles_update` RLS permits either of these to
  // touch — a user cannot read or write another user's is_discoverable
  // through this repository, enforced server-side, not just by this
  // method's own calling convention. Governs Find Friends discovery
  // ONLY — see the column's own migration comment
  // (`20260825160000_profile_privacy_discoverability_v1.sql`) for why
  // this never affects visits/wishlist/photos/Trips/event visibility.
  Future<bool> getDiscoverable(String userId) async {
    final row = await _client
        .from('profiles')
        .select('is_discoverable')
        .eq('id', userId)
        .limit(1)
        .single();
    return row['is_discoverable'] as bool? ?? true;
  }

  Future<void> setDiscoverable({
    required String userId,
    required bool value,
  }) async {
    await _client
        .from('profiles')
        .update({'is_discoverable': value})
        .eq('id', userId);
  }

  /// Share my Cellar with friends (`profiles.cellar_shared`,
  /// 20261101730000). The caller's own row only, like [getDiscoverable].
  /// Null before that migration is applied, so the setting can stay out
  /// of sight rather than fail.
  Future<bool?> getCellarShared(String userId) async {
    try {
      final row = await _client
          .from('profiles')
          .select('cellar_shared')
          .eq('id', userId)
          .limit(1)
          .single();
      return row['cellar_shared'] as bool? ?? true;
    } on PostgrestException {
      return null;
    }
  }

  Future<void> setCellarShared({
    required String userId,
    required bool value,
  }) async {
    await _client
        .from('profiles')
        .update({'cellar_shared': value})
        .eq('id', userId);
  }

  /// Passport stamps for restaurant visits only
  /// (`profiles.passport_restaurants_only`, 20261102490000). The caller's
  /// own row only. Null before that migration is applied, so the setting
  /// stays out of sight and every visit keeps its stamp.
  Future<bool?> getPassportRestaurantsOnly(String userId) async {
    try {
      final row = await _client
          .from('profiles')
          .select('passport_restaurants_only')
          .eq('id', userId)
          .limit(1)
          .single();
      return row['passport_restaurants_only'] as bool? ?? false;
    } on PostgrestException {
      return null;
    }
  }

  Future<void> setPassportRestaurantsOnly({
    required String userId,
    required bool value,
  }) async {
    await _client
        .from('profiles')
        .update({'passport_restaurants_only': value})
        .eq('id', userId);
  }

  // ── Avatar (PROFILE UI REDESIGN V1 — proposed, not yet applied) ────────
  //
  // Mirrors PhotoRepository's own upload/resolve/remove shape exactly —
  // same {userId}/{uniqueId}.{ext} path convention (never a fixed
  // "avatar.<ext>" path, so a replace can never collide with, or need to
  // overwrite, the object still referenced by the row until the DB
  // update itself succeeds), same signed-URL display strategy, same
  // "storage object first, DB reference second, best-effort cleanup of
  // whatever's superseded" ordering.

  /// Uploads [bytes] to a fresh, uniquely-named object under [userId]'s
  /// own folder and returns the new Storage PATH (never a URL) — the
  /// caller still has to persist it via [updateAvatarPath] afterward;
  /// this method alone does not touch `profiles` at all, so a caller can
  /// safely upload-then-verify before ever changing what the user's
  /// profile currently references (see [replaceAvatar] for the full,
  /// safe orchestration).
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    final uniqueId =
        '${DateTime.now().microsecondsSinceEpoch}_${_avatarRandom.nextInt(1 << 32)}';
    // Type and extension come from the bytes, not the file name.
    final image = requireImage(bytes);
    final storagePath = '$userId/$uniqueId.${image.extension}';
    await _client.storage
        .from(avatarBucket)
        .uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: image.contentType),
        );
    return storagePath;
  }

  /// Persists [avatarPath] (or `null` to clear it) as the user's own
  /// canonical avatar reference. Scoped by `id` alone — `profiles_update`
  /// RLS (`id = auth.uid()`, unchanged by Profile Privacy &
  /// Discoverability V1) is the real boundary preventing a user from
  /// setting anyone else's.
  Future<void> updateAvatarPath({
    required String userId,
    required String? avatarPath,
  }) async {
    await _client
        .from('profiles')
        .update({'avatar_path': avatarPath})
        .eq('id', userId);
  }

  /// Persists [homeCountryCode] (an ISO 3166-1 alpha-2 code) or `null` to
  /// clear it — its own method rather than a parameter on [updateProfile],
  /// since that method's convention treats a null argument as "leave this
  /// field untouched," which can't represent "the user explicitly cleared
  /// their country." Same RLS boundary as [updateAvatarPath].
  Future<void> updateHomeCountryCode({
    required String userId,
    required String? homeCountryCode,
  }) async {
    await _client
        .from('profiles')
        .update({'home_country_code': homeCountryCode})
        .eq('id', userId);
  }

  /// The full country list for the home-country picker — mirrors
  /// RestaurantRepository.getCountries()/HotelRepository.getCountries()'s
  /// own thin-wrapper-over-country_lookup.dart shape, so callers only ever
  /// talk to their one repository, never reach for Supabase.instance
  /// directly for a lookup this class already owns.
  Future<List<VenueCountry>> getAllCountries() =>
      country_lookup.getAllCountries(_client);

  /// The full "pick a new photo" flow's safe ordering (§29 of this
  /// feature's own spec): upload the new object first, only then update
  /// `profiles.avatar_path` to point at it, and only AFTER that DB write
  /// has actually succeeded, best-effort remove whatever the previous
  /// [currentAvatarPath] was. If the DB update itself fails, the newly
  /// uploaded object is cleaned up (mirrors [PhotoRepository.uploadPhoto]
  /// 's own orphan-cleanup-on-failure) and the user's existing avatar is
  /// left completely untouched — never a window where a user has no
  /// avatar because a replace partially failed.
  Future<String> replaceAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExtension,
    required String? currentAvatarPath,
  }) async {
    final newPath = await uploadAvatar(
      userId: userId,
      bytes: bytes,
      fileExtension: fileExtension,
    );
    try {
      await updateAvatarPath(userId: userId, avatarPath: newPath);
    } catch (_) {
      try {
        await _client.storage.from(avatarBucket).remove([newPath]);
      } catch (_) {
        // Best-effort — the original failure is what the caller sees.
      }
      rethrow;
    }
    if (currentAvatarPath != null && currentAvatarPath.isNotEmpty) {
      try {
        await _client.storage.from(avatarBucket).remove([currentAvatarPath]);
      } catch (_) {
        // Best-effort, matching PhotoRepository.deletePhoto's own
        // reasoning: the user-visible outcome (their new avatar is live)
        // already succeeded — a leftover superseded object is invisible
        // and logged, never surfaced as a user-facing failure.
      }
    }
    return newPath;
  }

  /// Clears the user's avatar reference, then best-effort removes the
  /// Storage object — DB reference first, matching [replaceAvatar]'s own
  /// "never point at something that might not exist" ordering.
  Future<void> removeAvatar({
    required String userId,
    required String currentAvatarPath,
  }) async {
    await updateAvatarPath(userId: userId, avatarPath: null);
    try {
      await _client.storage.from(avatarBucket).remove([currentAvatarPath]);
    } catch (_) {
      // Best-effort — the row no longer references it either way.
    }
  }

  /// A signed, time-limited display URL for one avatar path — the only
  /// way to actually display an avatar, since the bucket is private.
  /// Returns null (never throws) when [avatarPath] is null/empty, so
  /// every call site can write `resolveAvatarUrl(profile.avatarPath)`
  /// unconditionally.
  ///
  /// [fullSize] signs the stored file itself (at most 1024 px on its
  /// longest side, avatar_picker.dart) for the photo across the top of a
  /// profile page; every other surface keeps the small square.
  Future<String?> resolveAvatarUrl(
    String? avatarPath, {
    int expiresInSeconds = 3600,
    bool fullSize = false,
  }) async {
    if (avatarPath == null || avatarPath.isEmpty) return null;
    try {
      return await _client.storage
          .from(avatarBucket)
          .createSignedUrl(
            avatarPath,
            expiresInSeconds,
            // Avatars show at most ~120 pt, as a centred circle crop; the
            // stored file is up to 1024 px.
            transform: _avatarTransforms && !fullSize
                ? const TransformOptions(
                    width: avatarDisplayEdge,
                    height: avatarDisplayEdge,
                  )
                : null,
          );
    } catch (_) {
      return null;
    }
  }
}
