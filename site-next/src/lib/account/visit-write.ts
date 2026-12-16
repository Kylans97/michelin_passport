// Writing the Passport from the website, phase 3 of
// docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md (product owner, 2026-12-16:
// "Build phase 3"). The app's VisitedRepository, PhotoRepository,
// VisitWineRepository, VisitMoodRepository, VisitCompanionRepository and
// EventConfirmedAttendanceRepository, step for step. RLS keeps every row
// the member's own; the database computes the overall score, freezes the
// award at the visit and refuses a future date (triggers on visits), and
// whether a visit earns a stamp is its own rule (earns_stamp): nothing
// here decides that.
import { supabase } from './client';

const db = () => supabase();
async function uid(): Promise<string> {
  const { data } = await db().auth.getUser();
  if (!data.user) throw new Error('Please sign in and try again.');
  return data.user.id;
}

export type VenueType = 'restaurant' | 'hotel';

/** RatingMeter rows, in the app's order. */
export const SCORES: Record<VenueType, [string, string][]> = {
  restaurant: [['food_rating', 'Food'], ['service_rating', 'Service'], ['wine_rating', 'Wine'], ['atmosphere_rating', 'Atmosphere'], ['value_rating', 'Value']],
  hotel: [['service_rating', 'Service'], ['room_rating', 'Room'], ['experience_rating', 'Experience'], ['value_rating', 'Value']],
};
export const ALL_SCORES = ['food_rating', 'service_rating', 'wine_rating', 'atmosphere_rating', 'value_rating', 'room_rating', 'experience_rating'];
export const MENU_TYPES: [string, string][] = [['tasting_menu', 'Tasting menu'], ['a_la_carte', 'À la carte'], ['both', 'Both']];
export const MOODS: [string, string][] = [
  ['celebrate', 'Celebrate'], ['date_night', 'Date night'], ['cosy_night', 'Cosy night'], ['with_friends', 'With friends'],
  ['business_lunch', 'Business lunch'], ['long_lunch', 'A long lunch'], ['wine_first', 'Wine first'], ['front_row', 'Chef’s table'],
  ['easy_weeknight', 'Easy weeknight'], ['worth_the_journey', 'Worth the journey'], ['cocktails_dance', 'Cocktails & dance'],
];
export const BOTTLE_SIZES: [string, string][] = [['glass', 'Glass'], ['half', 'Half'], ['bottle', 'Bottle'], ['magnum', 'Magnum'], ['other', 'Other']];
export const VERDICTS: [string, string][] = [['again', 'Would drink again'], ['fine', 'It was fine'], ['not_for_me', 'Not for me']];

/** The overall as the app shows it before saving: the average, 2 decimals. */
export function overall(scores: Record<string, number | null>): number | null {
  const v = Object.values(scores).filter((x): x is number => typeof x === 'number');
  return v.length ? Math.round((v.reduce((a, b) => a + b, 0) / v.length) * 100) / 100 : null;
}

/** Today in the member's own calendar, YYYY-MM-DD. */
export const today = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};

export interface VenueInfo { type: VenueType; id: string; name: string; city: string; country: string; countryCode: string; stars: number | null; keys: number | null }

export async function venueInfo(type: VenueType, id: string): Promise<VenueInfo | null> {
  const table = type === 'hotel' ? 'hotels_full' : 'restaurants_full';
  const cols = type === 'hotel' ? 'id, name, city_name, country_name, country_code, michelin_keys' : 'id, name, city_name, country_name, country_code, michelin_stars';
  const { data } = await db().from(table).select(cols).eq('id', id).maybeSingle();
  const r = data as Record<string, unknown> | null;
  if (!r) return null;
  return {
    type, id, name: r.name as string, city: (r.city_name as string) ?? '', country: (r.country_name as string) ?? '', countryCode: (r.country_code as string) ?? '',
    stars: type === 'restaurant' ? ((r.michelin_stars as number) ?? null) : null, keys: type === 'hotel' ? ((r.michelin_keys as number) ?? null) : null,
  };
}

// ── The visit ──

export interface VisitFields {
  visited_on: string;
  scores: Record<string, number | null>;
  menu_type: string | null;
  notes: string;
  visibility: 'private' | 'friends';
}

export async function hasVisitOnDate(type: VenueType, entityId: string, date: string, exceptId?: string): Promise<boolean> {
  let q = db().from('visits').select('id').eq('user_id', await uid()).eq('entity_type', type).eq('entity_id', entityId).eq('visited_on', date);
  if (exceptId) q = q.neq('id', exceptId);
  const { data } = await q.limit(1);
  return !!data?.length;
}

function dbMessage(e: { message?: string } | null, fallback = 'Could not save. Please try again.'): Error {
  const m = e?.message ?? '';
  if (/cannot be dated in the future/i.test(m)) return new Error('A visit cannot be dated in the future.');
  if (/shared with you/i.test(m)) return new Error('This visit was shared with you, so its date follows the original. Whoever shared it can change it.');
  return new Error(fallback);
}

/** A new visit or stay. The overall, the award at the visit and the
 *  stamp are the database's. Returns the new id. */
export async function createVisit(type: VenueType, entityId: string, f: VisitFields): Promise<string> {
  if (await hasVisitOnDate(type, entityId, f.visited_on)) throw new Error('You already logged a visit here on this date.');
  const row: Record<string, unknown> = { user_id: await uid(), entity_type: type, entity_id: entityId, visited_on: f.visited_on, visibility: f.visibility };
  for (const [k] of SCORES[type]) if (f.scores[k] != null) row[k] = f.scores[k];
  if (type === 'restaurant' && f.menu_type) row.menu_type = f.menu_type;
  if (f.notes.trim()) row.notes = f.notes.trim();
  const { data, error } = await db().from('visits').insert(row).select('id').single();
  if (error) throw dbMessage(error);
  return (data as { id: string }).id;
}

export async function updateVisit(id: string, type: VenueType, entityId: string, f: VisitFields): Promise<void> {
  if (await hasVisitOnDate(type, entityId, f.visited_on, id)) throw new Error('You already logged a visit here on that date.');
  const row: Record<string, unknown> = { visited_on: f.visited_on, visibility: f.visibility, notes: f.notes.trim() || null, menu_type: type === 'restaurant' ? f.menu_type : null };
  for (const k of ALL_SCORES) row[k] = SCORES[type].some(([s]) => s === k) ? (f.scores[k] ?? null) : null;
  const { error } = await db().from('visits').update(row).eq('id', id).eq('user_id', await uid());
  if (error) throw dbMessage(error);
}

export async function setVisitVisibility(id: string, visibility: 'private' | 'friends'): Promise<void> {
  const { error } = await db().from('visits').update({ visibility }).eq('id', id).eq('user_id', await uid());
  if (error) throw new Error('Could not update. Please try again.');
}

export interface VisitRow {
  id: string; entity_type: VenueType; entity_id: string; visited_on: string; menu_type: string | null; notes: string | null;
  visibility: 'private' | 'friends'; shared_from_visit_id: string | null; scores: Record<string, number | null>;
}

export async function loadOwnVisit(id: string): Promise<VisitRow | null> {
  const { data } = await db().from('visits')
    .select(`id, entity_type, entity_id, visited_on, menu_type, notes, visibility, shared_from_visit_id, ${ALL_SCORES.join(', ')}`)
    .eq('id', id).eq('user_id', await uid()).maybeSingle();
  const r = data as Record<string, unknown> | null;
  if (!r) return null;
  return {
    id: r.id as string, entity_type: r.entity_type as VenueType, entity_id: r.entity_id as string, visited_on: r.visited_on as string,
    menu_type: (r.menu_type as string) ?? null, notes: (r.notes as string) ?? null, visibility: r.visibility as 'private' | 'friends',
    shared_from_visit_id: (r.shared_from_visit_id as string) ?? null, scores: Object.fromEntries(ALL_SCORES.map((k) => [k, (r[k] as number) ?? null])),
  };
}

/** Photos' objects, then their rows (photos.visit_id has no cascade),
 *  then the visit, as the app's deleteVisit. */
export async function deleteVisit(id: string): Promise<void> {
  const me = await uid();
  const photos = await visitPhotos(id).catch(() => []);
  if (photos.length) await db().storage.from(PHOTO_BUCKET).remove(photos.map((p) => p.path)).catch(() => {});
  const p = await db().from('photos').delete().eq('visit_id', id).eq('user_id', me);
  if (p.error) throw new Error('Could not delete visit. Please try again.');
  const v = await db().from('visits').delete().eq('id', id).eq('user_id', me);
  if (v.error) throw new Error('Could not delete visit. Please try again.');
}

// ── Photos (visit-photos, private) ──

const PHOTO_BUCKET = 'visit-photos';
const PHOTO_EDGE = 1600;
export const ATTENDANCE_PHOTO_MAX = 6;

export interface Photo { id: string; path: string; url: string | null }

/** The app's picker: at most 1600 px wide or high, JPEG at 85, no
 *  metadata. */
async function compress(file: File): Promise<Blob> {
  let bitmap: ImageBitmap;
  try { bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' }); } catch { throw new Error('This file is not a photo we can use.'); }
  const scale = Math.min(1, PHOTO_EDGE / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  const ctx = canvas.getContext('2d')!;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  return new Promise((res, rej) => canvas.toBlob((b) => (b ? res(b) : rej(new Error('This file is not a photo we can use.'))), 'image/jpeg', 0.85));
}

const unique = () => { const r = new Uint32Array(1); crypto.getRandomValues(r); return `${Date.now() * 1000}_${r[0]}`; };

async function uploadPhoto(folder: string, file: File, row: Record<string, unknown>): Promise<void> {
  const me = await uid();
  const blob = await compress(file);
  const path = `${me}/${folder}/${unique()}.jpg`;
  const up = await db().storage.from(PHOTO_BUCKET).upload(path, blob, { contentType: 'image/jpeg', upsert: false });
  if (up.error) throw new Error('Could not upload photos. Please try again.');
  const { error } = await db().from('photos').insert({ user_id: me, storage_path: path, taken_at: new Date().toISOString(), ...row });
  if (error) {
    await db().storage.from(PHOTO_BUCKET).remove([path]).catch(() => {});
    throw new Error('Could not upload photos. Please try again.');
  }
}

export const addVisitPhoto = (visitId: string, type: VenueType, entityId: string, file: File) =>
  uploadPhoto(visitId, file, { visit_id: visitId, entity_type: type, entity_id: entityId });

async function signed(rows: { id: string; storage_path: string }[]): Promise<Photo[]> {
  if (!rows.length) return [];
  const { data } = await db().storage.from(PHOTO_BUCKET).createSignedUrls(rows.map((r) => r.storage_path), 3600);
  const urls = new Map((data ?? []).map((s) => [s.path, s.signedUrl]));
  return rows.map((r) => ({ id: r.id, path: r.storage_path, url: urls.get(r.storage_path) ?? null }));
}

export async function visitPhotos(visitId: string): Promise<Photo[]> {
  const { data, error } = await db().from('photos').select('id, storage_path').eq('visit_id', visitId).eq('user_id', await uid()).order('taken_at');
  if (error) throw error;
  return signed(data as { id: string; storage_path: string }[]);
}

/** The row first, then the object, as the app. */
export async function deletePhoto(p: Photo): Promise<void> {
  const { error } = await db().from('photos').delete().eq('id', p.id).eq('user_id', await uid());
  if (error) throw new Error('Could not delete photo. Please try again.');
  await db().storage.from(PHOTO_BUCKET).remove([p.path]).catch(() => {});
}

// ── Wines (visit_wines) ──

export interface Wine { id?: string; producer: string | null; wine_name: string | null; vintage: number | null; non_vintage: boolean; bottle_size: string | null; verdict: string | null; tasting_note: string | null }

/** The app's year check: 1800 to next year. */
export function vintageProblem(v: number | null): string | null {
  return v !== null && (v < 1800 || v > new Date().getFullYear() + 1) ? 'That year doesn’t look right.' : null;
}

const wineRow = (w: Wine) => ({
  producer: w.producer?.trim() || null, wine_name: w.wine_name?.trim() || null, vintage: w.non_vintage ? null : w.vintage,
  non_vintage: w.non_vintage, bottle_size: w.bottle_size, verdict: w.verdict, tasting_note: w.tasting_note?.trim() || null,
});
export const wineIsEmpty = (w: Wine) => !w.producer?.trim() && !w.wine_name?.trim() && w.vintage == null && !w.non_vintage && !w.bottle_size;

export async function visitWines(visitId: string): Promise<Wine[]> {
  const { data, error } = await db().from('visit_wines').select('id, producer, wine_name, vintage, non_vintage, bottle_size, verdict, tasting_note').eq('visit_id', visitId).order('display_order');
  if (error) throw error;
  return data as Wine[];
}

export async function addWine(visitId: string, w: Wine, order: number): Promise<void> {
  const { error } = await db().from('visit_wines').insert({ ...wineRow(w), user_id: await uid(), visit_id: visitId, display_order: order });
  if (error) throw new Error('Could not save that. Please try again.');
}
export async function updateWine(id: string, w: Wine): Promise<void> {
  const { error } = await db().from('visit_wines').update(wineRow(w)).eq('id', id);
  if (error) throw new Error('Could not save that. Please try again.');
}
export async function removeWine(id: string): Promise<void> {
  const { error } = await db().from('visit_wines').delete().eq('id', id);
  if (error) throw new Error('Could not save that. Please try again.');
}

// ── Mood (asked once, after a new restaurant visit) ──

export async function setMoods(visitId: string, moods: string[]): Promise<void> {
  if (!moods.length) return;
  await db().from('visit_moods').upsert(moods.map((mood) => ({ visit_id: visitId, mood })), { onConflict: 'visit_id,mood', ignoreDuplicates: true });
}

// ── Companions ──

export interface Companion { userId: string; name: string; status: 'pending' | 'accepted' | 'declined' }

export async function companions(visitId: string): Promise<Companion[]> {
  const { data, error } = await db().rpc('get_visit_companions', { p_visit_ids: [visitId] });
  if (error) throw error;
  return ((data ?? []) as Record<string, unknown>[]).map((r) => ({
    userId: r.user_id as string,
    name: ((r.display_name as string) || (r.username ? `@${r.username}` : '') || 'Mantelier member').trim(),
    status: (r.status as Companion['status']) ?? 'pending',
  }));
}

export async function setCompanions(visitId: string, userIds: string[]): Promise<void> {
  const { error } = await db().rpc('set_visit_companions', { p_visit_id: visitId, p_user_ids: userIds });
  if (error) throw new Error('Could not save who you were with.');
}

/** "A and B", "A, B and C", "A and N others". */
export function joinNames(names: string[]): string {
  if (names.length <= 1) return names[0] ?? '';
  if (names.length === 2) return `${names[0]} and ${names[1]}`;
  if (names.length === 3) return `${names[0]}, ${names[1]} and ${names[2]}`;
  return `${names[0]} and ${names.length - 1} others`;
}

// ── Confirmed attendance of an event (the event's stamp) ──

export interface Attendance { id: string; rating: number | null; comment: string | null; would_recommend: boolean | null; visibility: string }

export async function myAttendance(eventId: string): Promise<Attendance | null> {
  const { data } = await db().from('event_confirmed_attendance').select('id, rating, comment, would_recommend, visibility').eq('event_id', eventId).eq('user_id', await uid()).maybeSingle();
  return (data as Attendance) ?? null;
}

/** Confirms, as the app: an existing row is returned instead of a second
 *  one, and a Going intent is removed (best effort). */
export async function confirmAttendance(eventId: string, source: 'post_event_prompt' | 'manual'): Promise<Attendance> {
  const me = await uid();
  const { data, error } = await db().from('event_confirmed_attendance')
    .insert({ event_id: eventId, user_id: me, source, visibility: 'private' }).select('id, rating, comment, would_recommend, visibility').single();
  let row = data as Attendance | null;
  if (error) {
    if (error.code !== '23505') throw new Error('Could not update. Please try again.');
    row = await myAttendance(eventId);
    if (!row) throw new Error('Could not update. Please try again.');
  }
  await db().from('event_attendance').delete().eq('event_id', eventId).eq('user_id', me).then(() => {}, () => {});
  return row!;
}

export async function updateAttendance(id: string, f: { rating: number | null; comment: string; would_recommend: boolean | null }): Promise<void> {
  const row: Record<string, unknown> = { would_recommend: f.would_recommend };
  if (f.rating != null) row.rating = f.rating;
  if (f.comment.trim()) row.comment = f.comment.trim();
  const { error } = await db().from('event_confirmed_attendance').update(row).eq('id', id).eq('user_id', await uid());
  if (error) throw new Error('Could not update. Please try again.');
}

export async function attendancePhotos(attendanceId: string): Promise<Photo[]> {
  const { data, error } = await db().from('photos').select('id, storage_path').eq('attendance_id', attendanceId).eq('user_id', await uid()).order('taken_at');
  if (error) throw error;
  return signed(data as { id: string; storage_path: string }[]);
}

export const addAttendancePhoto = (attendanceId: string, eventId: string, file: File) =>
  uploadPhoto(attendanceId, file, { attendance_id: attendanceId, entity_type: 'event', entity_id: eventId });

/** Objects first, then the row (its photo rows cascade). */
export async function removeAttendance(id: string): Promise<void> {
  const photos = await attendancePhotos(id).catch(() => []);
  if (photos.length) await db().storage.from(PHOTO_BUCKET).remove(photos.map((p) => p.path)).catch(() => {});
  const { error } = await db().from('event_confirmed_attendance').delete().eq('id', id).eq('user_id', await uid());
  if (error) throw new Error('Could not update. Please try again.');
}
