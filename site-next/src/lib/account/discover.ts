// Phase 6 of WEB_MEMBER_TOOLS_PLAN.md, the member's side: For you, My
// Rankings, adding places to the globe without a date, and reports. Each
// with the app's own calls and words:
//   For you        get_explore_for_you_restaurants / _hotels (authenticated
//                  only), reasons as personal_ranking.dart
//   My Rankings    the member's own visits, ranked as
//                  rankings_view_model.dart (no write path exists)
//   Add places     undated_visits, as undated_visit_repository.dart
//   Reports        content_reports / missing_listing_reports inserts, as
//                  report_repository.dart / missing_listing_repository.dart
import { supabase } from './client';
import { catalogue, starLabel } from './catalogue';

const db = () => supabase();

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

// ── For you ──────────────────────────────────────────────────────────────

export interface Pick {
  type: 'restaurant' | 'hotel';
  id: string;
  name: string;
  place: string;
  href: string | null;
  award: string | null;
  reason: string | null;
}

/** personalReasonLabel, word for word. [country] is the venue's own. */
export function reasonLabel(reason: string | null, ref: string | null, date: string | null, country: string): string | null {
  const month = date ? ` in ${MONTHS[Number(date.slice(5, 7)) - 1]}` : '';
  switch (reason) {
    case 'trip_tip': return ref ? `Suggested by ${ref} for your trip` : null;
    case 'trip_city': return ref ? `For your trip to ${ref}${month}` : null;
    case 'trip_country': return country ? `For your trip to ${country}${month}` : null;
    case 'loved': return ref ? `You loved ${ref}` : null;
    case 'cuisine': return ref ? `${ref}, as you often choose` : null;
    case 'interest': return ref ? `${ref}, from your interests` : null;
    case 'favourite_cuisine': return ref ? `${ref}, one of your cuisines` : null;
    case 'home': return 'Close to home';
    case 'country': return country ? `In ${country}, where you often travel` : null;
    default: return null;
  }
}

type PickRow = { score: number; reason: string | null; reason_ref: string | null; reason_date: string | null } & Record<string, unknown>;

/** The member's personal picks, restaurants and hotels, best first. */
export async function forYou(limit = 12): Promise<Pick[]> {
  const [r, h] = await Promise.all([
    db().rpc('get_explore_for_you_restaurants', { p_limit: limit }),
    db().rpc('get_explore_for_you_hotels', { p_limit: limit }),
  ]);
  if (r.error) throw r.error;
  if (h.error) throw h.error;
  const rows = [
    ...((r.data ?? []) as PickRow[]).map((x) => ({ ...x, type: 'restaurant' as const, id: x.restaurant_id as string })),
    ...((h.data ?? []) as PickRow[]).map((x) => ({ ...x, type: 'hotel' as const, id: x.hotel_id as string })),
  ].sort((a, b) => b.score - a.score);
  if (!rows.length) return [];
  const cat = await catalogue(rows.map((x) => x.id));
  const missing = rows.filter((x) => (x.type === 'restaurant' ? !cat.r[x.id] : !cat.h[x.id]));
  const live = new Map<string, { name: string; city_name: string | null; country_name: string | null; award: number | null }>();
  for (const type of ['restaurant', 'hotel'] as const) {
    const ids = missing.filter((x) => x.type === type).map((x) => x.id);
    if (!ids.length) continue;
    const award = type === 'restaurant' ? 'michelin_stars' : 'michelin_keys';
    const { data } = await db().from(type === 'restaurant' ? 'restaurants_full' : 'hotels_full').select(`id, name, city_name, country_name, ${award}`).in('id', ids);
    for (const v of (data ?? []) as Record<string, any>[]) live.set(v.id, { name: v.name, city_name: v.city_name, country_name: v.country_name, award: v[award] });
  }
  const out: Pick[] = [];
  for (const x of rows) {
    let name: string, place: string, href: string | null = null, award: string | null = null;
    if (x.type === 'restaurant' && cat.r[x.id]) {
      const [slug, n, p, stars] = cat.r[x.id];
      name = n; place = p; href = `/restaurants/${slug}`; award = starLabel(stars);
    } else if (x.type === 'hotel' && cat.h[x.id]) {
      const [n, p, keys, , , , , slug] = cat.h[x.id];
      name = n; place = p; href = slug ? `/hotels/${slug}` : null; award = keys ? `${keys} MICHELIN Key${keys > 1 ? 's' : ''}` : null;
    } else {
      const v = live.get(x.id);
      if (!v) continue;
      name = v.name; place = [v.city_name, v.country_name].filter(Boolean).join(', ');
      award = x.type === 'restaurant' ? starLabel(v.award) : v.award ? `${v.award} MICHELIN Key${v.award > 1 ? 's' : ''}` : null;
    }
    const country = place.split(', ').slice(-1)[0] ?? '';
    out.push({ type: x.type, id: x.id, name, place, href, award, reason: reasonLabel(x.reason, x.reason_ref, x.reason_date, country) });
  }
  return out;
}

// ── My Rankings ──────────────────────────────────────────────────────────

export type Dimension = 'overall' | 'food' | 'service' | 'wine' | 'atmosphere' | 'value' | 'room' | 'experience';
export const DIMENSION_LABEL: Record<Dimension, string> = {
  overall: 'Overall', food: 'Food', service: 'Service', wine: 'Wine', atmosphere: 'Atmosphere', value: 'Value', room: 'Room', experience: 'Experience',
};
export const DIMENSIONS: Record<'restaurant' | 'hotel', Dimension[]> = {
  restaurant: ['overall', 'food', 'service', 'wine', 'atmosphere', 'value'],
  hotel: ['overall', 'service', 'room', 'experience', 'value'],
};
const COLUMN: Record<Dimension, string> = {
  overall: 'rating', food: 'food_rating', service: 'service_rating', wine: 'wine_rating',
  atmosphere: 'atmosphere_rating', value: 'value_rating', room: 'room_rating', experience: 'experience_rating',
};

export interface RatedVisit { type: 'restaurant' | 'hotel'; id: string; visitedOn: string; scores: Record<Dimension, number | null> }
export interface RankedVenue { type: 'restaurant' | 'hotel'; id: string; name: string; place: string; href: string | null; award: string | null; average: number; count: number; latest: string }

/** Every visit and stay of the member, with its scores. */
export async function myRatedVisits(userId: string): Promise<RatedVisit[]> {
  const { data, error } = await db().from('visits')
    .select('entity_type, entity_id, visited_on, rating, food_rating, service_rating, wine_rating, atmosphere_rating, value_rating, room_rating, experience_rating')
    .eq('user_id', userId).order('visited_on', { ascending: false });
  if (error) throw error;
  return ((data ?? []) as Record<string, any>[])
    .filter((v) => v.entity_type === 'restaurant' || v.entity_type === 'hotel')
    .map((v) => ({
      type: v.entity_type, id: v.entity_id, visitedOn: v.visited_on,
      scores: Object.fromEntries((Object.keys(COLUMN) as Dimension[]).map((d) => [d, v[COLUMN[d]] === null ? null : Number(v[COLUMN[d]])])) as Record<Dimension, number | null>,
    }));
}

/** buildPersonalRankings: one entry per venue, averaging only the visits
 *  in [year] that rated [dimension] (never a 0 for a missing score), then
 *  ties by more rated visits, the most recent one, and the name. */
export function rank(visits: RatedVisit[], type: 'restaurant' | 'hotel', dimension: Dimension, year: number | null,
  info: Map<string, { name: string; place: string; href: string | null; award: string | null }>): RankedVenue[] {
  const by = new Map<string, number[] & { latest?: string }>();
  for (const v of visits) {
    if (v.type !== type) continue;
    if (year !== null && Number(v.visitedOn.slice(0, 4)) !== year) continue;
    const s = v.scores[dimension];
    if (s === null) continue;
    const list = by.get(v.id) ?? (by.set(v.id, Object.assign([], { latest: v.visitedOn })).get(v.id)!);
    list.push(s);
    if (v.visitedOn > list.latest!) list.latest = v.visitedOn;
  }
  const out: RankedVenue[] = [];
  for (const [id, scores] of by) {
    const i = info.get(id);
    if (!i) continue;
    out.push({ type, id, ...i, average: scores.reduce((a, b) => a + b, 0) / scores.length, count: scores.length, latest: scores.latest! });
  }
  return out.sort((a, b) => b.average - a.average || b.count - a.count || b.latest.localeCompare(a.latest) || a.name.localeCompare(b.name));
}

/** Names, places and links for visited venues: the build's, else live. */
export async function venueInfo(items: { type: 'restaurant' | 'hotel'; id: string }[]) {
  const out = new Map<string, { name: string; place: string; href: string | null; award: string | null }>();
  if (!items.length) return out;
  const cat = await catalogue(items.map((i) => i.id));
  const missing: Record<'restaurant' | 'hotel', string[]> = { restaurant: [], hotel: [] };
  for (const i of items) {
    if (i.type === 'restaurant' && cat.r[i.id]) {
      const [slug, name, place, stars] = cat.r[i.id];
      out.set(i.id, { name, place, href: `/restaurants/${slug}`, award: starLabel(stars) });
    } else if (i.type === 'hotel' && cat.h[i.id]) {
      const [name, place, keys, , , , , slug] = cat.h[i.id];
      out.set(i.id, { name, place, href: slug ? `/hotels/${slug}` : null, award: keys ? `${keys} MICHELIN Key${keys > 1 ? 's' : ''}` : null });
    } else missing[i.type].push(i.id);
  }
  for (const type of ['restaurant', 'hotel'] as const) {
    const ids = [...new Set(missing[type])];
    if (!ids.length) continue;
    const { data } = await db().from(type === 'restaurant' ? 'restaurants_full' : 'hotels_full').select('id, name, city_name, country_name').in('id', ids);
    for (const v of (data ?? []) as Record<string, any>[]) out.set(v.id, { name: v.name, place: [v.city_name, v.country_name].filter(Boolean).join(', '), href: null, award: null });
  }
  return out;
}

// ── Adding places without a date ─────────────────────────────────────────

export interface Choice { type: 'restaurant' | 'hotel'; id: string; name: string; city: string; stars: number | null; keys: number | null }

async function allRows<T>(query: (from: number, to: number) => PromiseLike<{ data: T[] | null; error: unknown }>): Promise<T[]> {
  const out: T[] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await query(from, from + 999);
    if (error) throw error;
    out.push(...(data ?? []));
    if ((data ?? []).length < 1000) return out;
  }
}

/** compareCountryChoices: starred and Keyed first, then by city and name. */
export async function countryChoices(countryCode: string): Promise<Choice[]> {
  const [restaurants, hotels] = await Promise.all([
    allRows<{ id: string; name: string | null; city_name: string | null; michelin_stars: number | null }>((a, b) =>
      db().from('restaurants_full').select('id, name, city_name, michelin_stars').eq('country_code', countryCode).order('id').range(a, b)),
    allRows<{ id: string; name: string | null; city_name: string | null; michelin_keys: number | null }>((a, b) =>
      db().from('hotels_full').select('id, name, city_name, michelin_keys').eq('country_code', countryCode).order('id').range(a, b)),
  ]);
  const choices: Choice[] = [
    ...restaurants.map((r) => ({ type: 'restaurant' as const, id: r.id, name: r.name ?? '', city: r.city_name ?? '', stars: r.michelin_stars, keys: null })),
    ...hotels.map((h) => ({ type: 'hotel' as const, id: h.id, name: h.name ?? '', city: h.city_name ?? '', stars: null, keys: h.michelin_keys })),
  ];
  const award = (c: Choice) => (c.stars ?? 0) > 0 || (c.keys ?? 0) > 0;
  return choices.sort((a, b) => Number(award(b)) - Number(award(a)) || a.city.localeCompare(b.city) || a.name.localeCompare(b.name));
}

export interface Undated { id: string; type: 'restaurant' | 'hotel'; entityId: string; visibility: 'private' | 'friends' }

export async function myUndated(userId: string): Promise<Undated[]> {
  const { data, error } = await db().from('undated_visits').select('id, entity_type, entity_id, visibility').eq('user_id', userId).order('created_at', { ascending: false });
  if (error) throw error;
  return ((data ?? []) as Record<string, any>[]).map((u) => ({ id: u.id, type: u.entity_type, entityId: u.entity_id, visibility: u.visibility }));
}

/** The venues the member already has a dated visit or stay at. */
export async function myVisitedIds(userId: string): Promise<Set<string>> {
  const { data, error } = await db().from('visits').select('entity_id').eq('user_id', userId);
  if (error) throw error;
  return new Set(((data ?? []) as { entity_id: string }[]).map((v) => v.entity_id));
}

export async function addUndated(userId: string, choices: Choice[], visibility: 'private' | 'friends'): Promise<void> {
  if (!choices.length) return;
  const { error } = await db().from('undated_visits').upsert(
    choices.map((c) => ({ user_id: userId, entity_type: c.type, entity_id: c.id, visibility })),
    { onConflict: 'user_id,entity_type,entity_id', ignoreDuplicates: true });
  if (error) throw error;
}

export async function removeUndated(id: string): Promise<void> {
  const { error } = await db().from('undated_visits').delete().eq('id', id);
  if (error) throw error;
}

/** date_undated_visit: the place becomes a dated visit, the stamp. */
export async function dateUndated(id: string, visitedOn: string): Promise<string> {
  const { data, error } = await db().rpc('date_undated_visit', { p_undated_visit_id: id, p_visited_on: visitedOn });
  if (error) throw error;
  return (data as { id: string }).id;
}

// ── Reports ──────────────────────────────────────────────────────────────

export type ReportContent = 'photo' | 'rating' | 'profile' | 'event';
export const REPORT_REASONS: { value: 'inappropriate' | 'spam' | 'misleading' | 'other'; label: string }[] = [
  { value: 'inappropriate', label: 'Inappropriate content' },
  { value: 'spam', label: 'Spam' },
  { value: 'misleading', label: 'Misleading' },
  { value: 'other', label: 'Something else' },
];

export async function reportContent(userId: string, type: ReportContent, contentId: string, reason: string, details: string): Promise<void> {
  const { error } = await db().from('content_reports').insert({
    reporter_id: userId, content_type: type, content_id: contentId, reason, details: details.trim() || null,
  });
  if (error) throw error;
}

export type MissingKind = 'restaurant' | 'hotel' | 'event' | 'private_chef';

export async function reportMissing(userId: string, r: {
  kind: MissingKind; name: string; city: string; message: string; worksHere: boolean; role: string; contact: string;
}): Promise<void> {
  const { error } = await db().from('missing_listing_reports').insert({
    reporter_id: userId, subject_type: r.kind, name: r.name.trim(), city: r.city.trim(), message: r.message.trim(),
    works_here: r.worksHere,
    reporter_role: r.worksHere ? r.role.trim() : null,
    reporter_contact: r.worksHere ? r.contact.trim() : null,
  });
  if (error) throw error;
}
