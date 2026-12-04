import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/concierge/concierge_models.dart';
import '../../models/restaurant.dart';
import 'restaurant_price_repository.dart';
import 'restaurant_repository.dart' show restaurantFullColumns;

/// The concierge's data: suggestions from get_concierge_suggestions
/// (20261102390000), and what a member asked and did with them
/// (concierge_requests and concierge_outcomes, 20261102400000).
///
/// Logging never fails the screen: every write is best effort, the way
/// usage tracking works elsewhere in the app. Before the migrations are
/// applied the suggestions come back empty and the logging is dropped.
class ConciergeRepository {
  ConciergeRepository(SupabaseClient client) : _maybeClient = client;

  /// For tests that override every method; no client, so no timers.
  @visibleForTesting
  ConciergeRepository.forTesting() : _maybeClient = null;

  final SupabaseClient? _maybeClient;
  SupabaseClient get _client => _maybeClient!;

  String? get _userId => _client.auth.currentUser?.id;

  /// Up to [limit] places for [answers], best first, each with its reason
  /// made readable (a friend's name, a place the member loved).
  Future<List<ConciergeSuggestion>> suggest(
    ConciergeAnswers answers, {
    int limit = 5,
  }) async {
    if (_userId == null) return const [];
    final d = answers.date;
    final dayParams = d == null
        ? const <String, dynamic>{}
        : {
            'p_date':
                '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
            'p_slot': answers.slot.wireName,
            'p_party_size': answers.partySize,
          };
    final List rows;
    try {
      rows =
          await _rpcWithFallback(dayParams, {
                'p_mood': answers.mood?.slug,
                'p_cuisine_families': answers.cuisineFamilies.isEmpty
                    ? null
                    : answers.cuisineFamilies.toList(),
                'p_city_id': answers.place.cityId,
                'p_country_code': answers.place.countryCode,
                'p_lat': answers.place.latitude,
                'p_lng': answers.place.longitude,
                'p_radius_km': answers.place.radiusKm,
                'p_vegetarian': answers.vegetarian,
                'p_vegan': answers.vegan,
                'p_limit': limit,
              })
              as List;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return const [];
      rethrow;
    }
    double? num2(Object? v) => (v as num?)?.toDouble();
    final picks = [
      for (final row in rows.cast<Map<String, dynamic>>())
        if (row['venue_type'] == 'restaurant')
          (
            id: row['venue_id'] as String,
            kind: row['reason_kind'] as String?,
            ref: row['reason_ref'] as String?,
            value: (row['reason_value'] as num?)?.toDouble(),
            when: DateTime.tryParse(row['reason_date'] as String? ?? ''),
            open: switch (row['open_state']) {
              'open' => ConciergeOpenState.open,
              'unknown' => ConciergeOpenState.unknown,
              _ => null,
            },
            timesKind: row['times_kind'] as String?,
            timesFrom: row['times_from'] as String?,
            timesUntil: row['times_until'] as String?,
            friendCount: (row['friend_count'] as num?)?.toInt() ?? 0,
            friendAvg: num2(row['friend_avg']),
            memberCount: (row['member_count'] as num?)?.toInt(),
            memberAvg: num2(row['member_avg']),
          ),
    ];
    if (picks.isEmpty) return const [];

    final restaurantRows = await _client
        .from('restaurants_full')
        .select(restaurantFullColumns)
        .inFilter('id', [for (final p in picks) p.id]);
    final byId = {
      for (final row in restaurantRows)
        row['id'] as String: Restaurant.fromJson(row),
    };

    final friendIds = {
      for (final p in picks)
        if (p.kind == 'friend_recommended' || p.kind == 'friends_loved')
          if (p.ref != null) p.ref!,
    };
    final lovedIds = {
      for (final p in picks)
        if (p.kind == 'like_loved' && p.ref != null) p.ref!,
    };
    final names = await _firstNames(friendIds);
    final prices = await _priceHeadlines([for (final p in picks) p.id]);
    final lovedNames = lovedIds.isEmpty
        ? const <String, String>{}
        : {
            for (final row
                in await _client
                    .from('restaurants')
                    .select('id, name')
                    .inFilter('id', lovedIds.toList()))
              row['id'] as String: row['name'] as String,
          };

    return [
      for (final (i, p) in picks.indexed)
        if (byId[p.id] != null)
          ConciergeSuggestion(
            restaurant: byId[p.id]!,
            rank: i + 1,
            reason: conciergeReasonLine(
              kind: p.kind,
              ref: p.ref,
              value: p.value,
              friendName: p.ref == null ? null : names[p.ref],
              lovedName: p.ref == null ? null : lovedNames[p.ref],
              when: p.when,
            ),
            reasonKind: p.kind,
            openState: p.open,
            timesKind: p.timesKind,
            timesFrom: p.timesFrom,
            timesUntil: p.timesUntil,
            friendCount: p.friendCount,
            friendAvg: p.friendAvg,
            memberCount: p.memberCount,
            memberAvg: p.memberAvg,
            priceHeadline: prices[p.id],
          ),
    ];
  }

  /// Calls the function with the day's parameters; before migration
  /// 20261102430000 the function does not take them (PGRST202), and the
  /// call is made again without, so the answer still comes, without the
  /// day's facts.
  Future<dynamic> _rpcWithFallback(
    Map<String, dynamic> dayParams,
    Map<String, dynamic> params,
  ) async {
    try {
      return await _client.rpc(
        'get_concierge_suggestions',
        params: {...params, ...dayParams},
      );
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202' || dayParams.isEmpty) rethrow;
      return _client.rpc('get_concierge_suggestions', params: params);
    }
  }

  /// "Menus from €85" per restaurant, from confirmed prices. Best effort.
  Future<Map<String, String>> _priceHeadlines(List<String> ids) async {
    final repo = RestaurantPriceRepository(_client);
    final out = <String, String>{};
    await Future.wait([
      for (final id in ids)
        repo
            .loadBand(id)
            .then((band) {
              if (band != null) out[id] = band.headline;
            })
            .catchError((Object _) {}),
    ]);
    return out;
  }

  Future<Map<String, String>> _firstNames(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    try {
      final rows = await _client
          .from('profiles')
          .select('id, display_name')
          .inFilter('id', ids.toList());
      return {
        for (final row in rows)
          if ((row['display_name'] as String?)?.trim().isNotEmpty ?? false)
            row['id'] as String: (row['display_name'] as String)
                .trim()
                .split(RegExp(r'\s+'))
                .first,
      };
    } catch (_) {
      return const {};
    }
  }

  /// The member's home country, for "Anywhere in the Netherlands".
  Future<String?> homeCountryCode() async {
    final id = _userId;
    if (id == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select('home_country_code')
          .eq('id', id)
          .maybeSingle();
      return row?['home_country_code'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// The member's own dietary preference, or null (none, or not yet
  /// available before 20261102390000).
  Future<String?> dietaryPreference() async {
    final id = _userId;
    if (id == null) return null;
    try {
      final row = await _client
          .from('member_dietary_preferences')
          .select('diet')
          .eq('user_id', id)
          .maybeSingle();
      return row?['diet'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// The cuisine families the member gave as interests on their profile.
  Future<List<String>> cuisineInterests() async {
    final id = _userId;
    if (id == null) return const [];
    try {
      final row = await _client
          .from('profiles')
          .select('cuisine_families')
          .eq('id', id)
          .maybeSingle();
      return [
        for (final f in (row?['cuisine_families'] as List? ?? const []))
          f as String,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// What the member usually asks, from their own last 30 requests (RLS
  /// lets a member read only their own). Best effort: none on any error.
  Future<ConciergeHabits> habits() async {
    final id = _userId;
    if (id == null) return ConciergeHabits.none;
    try {
      final rows =
          (await _client
                      .from('concierge_requests')
                      .select('cuisine_families, city_id, slot, party_size')
                      .eq('user_id', id)
                      .order('asked_at', ascending: false)
                      .limit(30)
                  as List)
              .cast<Map<String, dynamic>>();
      final cityIds = {
        for (final r in rows)
          if (r['city_id'] != null) r['city_id'] as String,
      };
      final names = <String, String>{};
      if (cityIds.isNotEmpty) {
        final cities = await _client
            .from('cities')
            .select('id, name')
            .inFilter('id', cityIds.toList());
        for (final c in (cities as List).cast<Map<String, dynamic>>()) {
          names[c['id'] as String] = c['name'] as String;
        }
      }
      return ConciergeHabits.fromRequests(rows, names);
    } catch (_) {
      // Without slot and party_size (before 20261102440000) the habits
      // still come from the families and the city.
      try {
        final rows =
            (await _client
                        .from('concierge_requests')
                        .select('cuisine_families, city_id')
                        .eq('user_id', id)
                        .order('asked_at', ascending: false)
                        .limit(30)
                    as List)
                .cast<Map<String, dynamic>>();
        return ConciergeHabits.fromRequests(rows, const {});
      } catch (_) {
        return ConciergeHabits.none;
      }
    }
  }

  /// Records what was asked and what came back; returns its id for the
  /// outcomes, or null when it could not be written.
  ///
  /// [followsRequestId] is the request the member turned down with "Not for
  /// me"; this one holds the next places. The day, moment, party and the
  /// link need migration 20261102440000; until it is applied the row is
  /// written without them.
  Future<String?> logRequest(
    ConciergeAnswers answers,
    List<ConciergeSuggestion> results, {
    String? followsRequestId,
  }) async {
    if (_userId == null) return null;
    final d = answers.date;
    final base = {
      'mood': answers.mood?.slug,
      'cuisine_families': answers.cuisineFamilies.toList(),
      'place_kind': answers.place.kind.wireName,
      'city_id': answers.place.cityId,
      'country_code': answers.place.countryCode,
      'vegetarian': answers.vegetarian ?? false,
      'vegan': answers.vegan ?? false,
      'result_ids': [for (final s in results) s.restaurant.id],
    };
    final extra = {
      'follows_request_id': followsRequestId,
      'request_date': d == null
          ? null
          : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      'slot': d == null ? null : answers.slot.wireName,
      'party_size': d == null ? null : answers.partySize,
      if (answers.cuisineText != null) 'cuisine_text': answers.cuisineText,
    };
    Future<String> insert(Map<String, dynamic> row) async =>
        (await _client
                .from('concierge_requests')
                .insert(row)
                .select('id')
                .single())['id']
            as String;
    try {
      return await insert({...base, ...extra});
    } on PostgrestException catch (e) {
      // PGRST204: a column the database does not have yet.
      if (e.code != 'PGRST204') return null;
      try {
        return await insert(base);
      } catch (_) {
        return null;
      }
    } catch (_) {
      return null;
    }
  }

  /// What the member did with one suggestion. Best effort.
  Future<void> logOutcome({
    required String? requestId,
    required ConciergeSuggestion suggestion,
    required ConciergeAction action,
  }) async {
    if (requestId == null || _userId == null) return;
    try {
      await _client.from('concierge_outcomes').insert({
        'request_id': requestId,
        'venue_type': 'restaurant',
        'venue_id': suggestion.restaurant.id,
        'rank': suggestion.rank,
        'action': action.wireName,
      });
    } catch (_) {}
  }

  /// "Shared" applies to the whole answer, so it is logged against the
  /// first suggestion.
  Future<void> logShared(
    String? requestId,
    List<ConciergeSuggestion> results,
  ) async {
    if (results.isEmpty) return;
    await logOutcome(
      requestId: requestId,
      suggestion: results.first,
      action: ConciergeAction.shared,
    );
  }
}
