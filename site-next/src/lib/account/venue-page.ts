// A venue's own page, edited on the website (phase 3 of
// docs/Architecture/WEB_VENUE_TOOLS_PLAN.md): the same sections, reads,
// writes and checks as the app's VenueManagementScreen and the screens it
// opens. Nothing here decides who may edit: RLS on the submission tables
// and is_active_venue_manager() inside every RPC do, as for the app.
//
// Two kinds of section, as in the app:
//   reviewed by hand first: about text, Instagram, team, signature dish
//     (an insert into the *_submissions table, always pending);
//   live at once: website and phone, opening hours and closed days, the
//     booking window, what guests can expect (an RPC that writes it).
import { supabase } from './client';
import { requireSession } from './client';
import { managesVenue, rpcError, venuesByIds, type Venue, type VenueType } from './venues';
import { discardUpload, uploadTeamPortrait } from './venue-photos';

export type ReviewStatus = 'pending' | 'approved' | 'rejected';

const db = () => supabase();
async function userId(): Promise<string> {
  const { data } = await db().auth.getUser();
  if (!data.user) throw new Error('Not signed in');
  return data.user.id;
}

// ── Which sections a venue has (VenueManagementScreen._loadSummaries) ──

export type SectionKey = 'profile' | 'contact' | 'hours' | 'booking' | 'team' | 'photos' | 'features' | 'dish' | 'invite';

export function sectionsFor(type: VenueType): SectionKey[] {
  return [
    'profile',
    'contact',
    ...(type === 'restaurant' ? (['hours', 'booking'] as const) : []),
    ...(type === 'restaurant' || type === 'hotel' ? (['team'] as const) : []),
    'photos',
    ...(type !== 'vineyard' ? (['features'] as const) : []),
    ...(type === 'restaurant' || type === 'hotel' ? (['dish'] as const) : []),
    // Estates cannot be followed yet (invite_link_venue_exists), so the
    // app's row would only fail for them; left out here.
    ...(type !== 'vineyard' ? (['invite'] as const) : []),
  ];
}

/** An estate and a private chef have a website and no phone. */
export const hasPhone = (type: VenueType) => type === 'restaurant' || type === 'hotel';

export function sectionTitle(key: SectionKey, type: VenueType): string {
  switch (key) {
    case 'profile': return 'Profile';
    case 'contact': return hasPhone(type) ? 'Website and phone' : 'Website';
    case 'hours': return 'Opening hours';
    case 'booking': return 'Booking window';
    case 'team': return 'Team';
    case 'photos': return 'Photos';
    case 'features': return 'What guests can expect';
    case 'dish': return 'Signature dish';
    case 'invite': return 'Invite guests to follow';
  }
}

export const sectionHref = (key: SectionKey, type: VenueType, id: string) =>
  `/account/venue-${key}?type=${type}&id=${id}`;

// ── About text (venue_about_repository) ──

export const ABOUT_MAX = 900;

export interface AboutState {
  current: string | null;
  latest: { status: ReviewStatus; reviewNote: string | null; text: string } | null;
}

export async function loadAbout(type: VenueType, id: string): Promise<AboutState> {
  const uid = await userId();
  const [cur, mine] = await Promise.all([
    db().from('venue_about_current').select('about_text').eq('venue_type', type).eq('venue_id', id).maybeSingle(),
    db().from('venue_about_submissions').select('about_text, status, review_note').eq('user_id', uid).eq('venue_type', type).eq('venue_id', id)
      .order('submitted_at', { ascending: false }).limit(1).maybeSingle(),
  ]);
  if (cur.error) throw cur.error;
  if (mine.error) throw mine.error;
  return {
    current: (cur.data?.about_text as string | null) ?? null,
    latest: mine.data ? { status: mine.data.status as ReviewStatus, reviewNote: mine.data.review_note as string | null, text: mine.data.about_text as string } : null,
  };
}

export async function submitAbout(type: VenueType, id: string, text: string): Promise<void> {
  const { error } = await db().from('venue_about_submissions').insert({ user_id: await userId(), venue_type: type, venue_id: id, about_text: text });
  if (error) throw new Error('Could not submit. Please try again.');
}

export function aboutSummary(s: AboutState): string {
  if (s.latest?.status === 'pending') return 'Awaiting review';
  if (s.latest?.status === 'rejected') return 'Not approved';
  return (s.current ?? '').trim() ? 'Published' : 'Nothing published yet';
}

// ── Instagram (venue_instagram_repository) ──

/** The handle from "@name", "name" or a profile link, or null. */
export function normalizeInstagram(input: string): string | null {
  let value = input.trim();
  if (!value) return null;
  if (value.startsWith('@')) value = value.slice(1);
  if (value.includes('/') || value.includes('instagram.')) {
    let url: URL;
    try { url = new URL(value.startsWith('http') ? value : `https://${value}`); } catch { return null; }
    const host = url.hostname.toLowerCase();
    if (host !== 'instagram.com' && host !== 'www.instagram.com') return null;
    const segments = url.pathname.split('/').filter(Boolean);
    if (segments.length !== 1) return null;
    value = segments[0];
  }
  return /^[A-Za-z0-9._]{1,30}$/.test(value) ? value : null;
}

export interface InstagramState {
  current: string | null;
  latest: { handle: string; status: ReviewStatus; reviewNote: string | null; removed: boolean } | null;
}

export async function loadInstagram(type: VenueType, id: string): Promise<InstagramState> {
  const uid = await userId();
  const [cur, mine] = await Promise.all([
    db().from('venue_instagram_current').select('handle').eq('venue_type', type).eq('venue_id', id).maybeSingle(),
    db().from('venue_instagram_submissions').select('handle, status, review_note, removed_at').eq('user_id', uid).eq('venue_type', type).eq('venue_id', id)
      .order('submitted_at', { ascending: false }).limit(1).maybeSingle(),
  ]);
  if (cur.error) throw cur.error;
  if (mine.error) throw mine.error;
  const m = mine.data;
  return {
    current: (cur.data?.handle as string | null) ?? null,
    latest: m ? { handle: m.handle as string, status: m.status as ReviewStatus, reviewNote: m.review_note as string | null, removed: m.removed_at != null } : null,
  };
}

export async function submitInstagram(type: VenueType, id: string, handle: string): Promise<void> {
  const { error } = await db().from('venue_instagram_submissions').insert({ user_id: await userId(), venue_type: type, venue_id: id, handle });
  if (error) throw new Error('Could not submit. Please try again.');
}

export async function removeInstagram(type: VenueType, id: string): Promise<void> {
  const { error } = await db().rpc('remove_venue_instagram', { p_venue_type: type, p_venue_id: id });
  if (error) throw new Error('Could not remove. Please try again.');
}

// ── Website and phone (venue_contact_repository) ──

export interface Contact { website: string | null; phone: string | null }

export async function loadContact(type: VenueType, id: string): Promise<Contact> {
  const view = type === 'restaurant' ? 'restaurants_full' : type === 'hotel' ? 'hotels_full' : type === 'vineyard' ? 'vineyards_full' : 'private_chefs_full';
  const { data, error } = await db().from(view).select(hasPhone(type) ? 'website_url, phone' : 'website_url').eq('id', id).maybeSingle();
  if (error) throw error;
  const row = (data ?? {}) as { website_url?: string | null; phone?: string | null };
  return { website: row.website_url ?? null, phone: row.phone ?? null };
}

/** set_venue_contact's own rule, checked first. Empty clears it. */
export function websiteProblem(website: string): string | null {
  const v = website.trim();
  if (!v) return null;
  return v.length <= 500 && /^https?:\/\/[^\s/?#]+\.[^\s/?#]{2,}([/?#]\S*)?$/i.test(v) ? null : 'Enter the full address, like https://www.yourvenue.com';
}

export function phoneProblem(phone: string): string | null {
  const v = phone.trim();
  if (!v) return null;
  const digits = v.replace(/[^0-9]/g, '').length;
  return v.length <= 30 && /^\+?[0-9 ()./-]+$/.test(v) && digits >= 6 ? null : 'Use digits, spaces and + ( ) . / - only, like +31 20 123 4567';
}

export async function saveContact(type: VenueType, id: string, website: string, phone: string): Promise<void> {
  const { error } = await db().rpc('set_venue_contact', {
    p_venue_type: type, p_venue_id: id, p_website: website.trim(), p_phone: hasPhone(type) ? phone.trim() : null,
  });
  if (error) throw rpcError(error, 'Could not save. Please try again.');
}

export function contactSummary(c: Contact, type: VenueType): string {
  const parts = [c.website ? 'Website' : null, hasPhone(type) && c.phone ? 'phone' : null].filter(Boolean);
  if (!parts.length) return 'Not on your page yet';
  const text = `${parts.join(' and ')} on your page`;
  return text[0].toUpperCase() + text.slice(1);
}

// ── Opening hours and closed days (opening_hours_repository) ──

/** "HH:MM". */
export interface Range { opens: string; closes: string }
/** ISO weekday (1 = Monday) → ranges. A day absent or empty is closed. */
export type Week = Record<number, Range[]>;

export const WEEKDAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const minutes = (t: string) => Number(t.slice(0, 2)) * 60 + Number(t.slice(3, 5));
const hhmm = (m: number) => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;

export async function loadHours(restaurantId: string): Promise<Week> {
  const { data, error } = await db().from('restaurant_opening_hours').select('weekday, slot, opens_at, closes_at').eq('restaurant_id', restaurantId);
  if (error) throw error;
  const week: Week = {};
  for (const r of [...(data ?? [])].sort((a, b) => a.weekday - b.weekday || a.slot - b.slot)) {
    (week[r.weekday] ??= []).push({ opens: String(r.opens_at).slice(0, 5), closes: String(r.closes_at).slice(0, 5) });
  }
  return week;
}

export const weekIsEmpty = (w: Week) => Object.values(w).every((r) => !r.length);

/** OpeningHours.validationError: the database's own rules, per day. */
export function weekProblem(w: Week): string | null {
  for (const [day, raw] of Object.entries(w)) {
    const name = WEEKDAYS[Number(day) - 1];
    const ranges = [...raw].sort((a, b) => minutes(a.opens) - minutes(b.opens));
    if (ranges.length > 2) return `${name}: at most two times a day.`;
    for (const r of ranges) if (r.opens === r.closes) return `${name}: opening and closing times must differ.`;
    if (ranges.length === 2) {
      if (minutes(ranges[0].closes) < minutes(ranges[0].opens)) return `${name}: only the last time of the day can run past midnight.`;
      if (minutes(ranges[1].opens) < minutes(ranges[0].closes)) return `${name}: the two times overlap.`;
    }
  }
  return null;
}

/** What "Add a second time" proposes after the first (suggestSecondRange). */
export function suggestSecond(first: Range): Range {
  const opens = minutes(first.closes) + 240;
  if (opens + 60 <= 22 * 60) return { opens: hhmm(opens), closes: '22:00' };
  const start = (minutes(first.closes) + 60) % 1440;
  return { opens: hhmm(start), closes: hhmm((start + 120) % 1440) };
}

export async function saveHours(restaurantId: string, w: Week): Promise<void> {
  const p_hours = Object.entries(w).flatMap(([day, ranges]) =>
    [...ranges].sort((a, b) => minutes(a.opens) - minutes(b.opens)).map((r) => ({ weekday: Number(day), opens: r.opens, closes: r.closes })));
  const { error } = await db().rpc('set_restaurant_opening_hours', { p_restaurant_id: restaurantId, p_hours });
  if (error) throw rpcError(error, 'Could not save. Please try again.');
}

export function hoursSummary(w: Week): string {
  if (weekIsEmpty(w)) return 'Not on your page yet';
  const open = [1, 2, 3, 4, 5, 6, 7].filter((d) => w[d]?.length).length;
  return open === 7 ? 'Open every day' : `Open ${open} days a week`;
}

export interface Closure { id: string; startsOn: string; endsOn: string }

export const localToday = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};

export async function loadClosures(restaurantId: string): Promise<Closure[]> {
  const { data, error } = await db().from('restaurant_closures').select('id, starts_on, ends_on').eq('restaurant_id', restaurantId)
    .gte('ends_on', localToday()).order('starts_on', { ascending: true });
  if (error) throw error;
  return (data ?? []).map((r) => ({ id: String(r.id), startsOn: r.starts_on as string, endsOn: r.ends_on as string }));
}

export async function addClosure(restaurantId: string, startsOn: string, endsOn: string): Promise<void> {
  const { error } = await db().rpc('add_restaurant_closure', { p_restaurant_id: restaurantId, p_starts_on: startsOn, p_ends_on: endsOn });
  if (error) throw rpcError(error, 'Could not add those days. Please try again.');
}

export async function removeClosure(closureId: string): Promise<void> {
  const { error } = await db().rpc('remove_restaurant_closure', { p_closure_id: closureId });
  if (error) throw new Error('Could not remove those days. Please try again.');
}

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const parts = (iso: string) => ({ y: Number(iso.slice(0, 4)), m: Number(iso.slice(5, 7)), d: Number(iso.slice(8, 10)) });
/** "25 Dec 2026", "24 – 26 Dec 2026", "28 Nov – 2 Dec 2026", "31 Dec 2026 – 2 Jan 2027". */
export function closureLabel(c: { startsOn: string; endsOn: string }): string {
  const a = parts(c.startsOn), b = parts(c.endsOn);
  const day = (p: { d: number; m: number }) => `${p.d} ${MONTHS[p.m - 1]}`;
  if (c.startsOn === c.endsOn) return `${day(a)} ${a.y}`;
  if (a.y !== b.y) return `${day(a)} ${a.y} – ${day(b)} ${b.y}`;
  if (a.m === b.m) return `${a.d} – ${day(b)} ${b.y}`;
  return `${day(a)} – ${day(b)} ${b.y}`;
}
export const shortDate = (iso: string) => { const p = parts(iso); return `${p.d} ${MONTHS[p.m - 1]} ${p.y}`; };

// ── Booking window (booking_window_repository, booking_window.dart) ──

export type WindowKind = 'rolling' | 'monthly' | 'seasonal';

export const PLATFORMS: { value: string; label: string }[] = [
  { value: 'own_site', label: 'Own website' },
  { value: 'tock', label: 'Tock' },
  { value: 'resy', label: 'Resy' },
  { value: 'sevenrooms', label: 'SevenRooms' },
  { value: 'thefork', label: 'TheFork' },
  { value: 'opentable', label: 'OpenTable' },
  { value: 'phone', label: 'Phone' },
  { value: 'email', label: 'Email' },
  { value: 'other', label: 'Other' },
];

export interface Release { releaseOn: string; releaseTime: string | null; coversFrom: string; coversTo: string }

export interface BookingWindow {
  kind: WindowKind | 'unknown';
  timezone: string;
  rollingAmount: number | null;
  rollingUnit: 'day' | 'month';
  releaseDay: number;
  monthsAhead: number;
  /** Rolling and monthly. Null: no fixed time, never made up. */
  releaseTime: string | null;
  platform: string | null;
  releases: Release[];
}

export async function loadBookingWindow(restaurantId: string): Promise<BookingWindow | null> {
  const { data: row, error } = await db().from('restaurant_booking_windows')
    .select('kind, timezone, rolling_amount, rolling_unit, release_day, months_ahead, release_time, platform').eq('restaurant_id', restaurantId).maybeSingle();
  if (error) throw error;
  if (!row) return null;
  const rel = await db().from('restaurant_booking_releases').select('release_on, release_time, covers_from, covers_to')
    .eq('restaurant_id', restaurantId).order('release_on', { ascending: true });
  if (rel.error) throw rel.error;
  const kind = (['rolling', 'monthly', 'seasonal'].includes(row.kind) ? row.kind : 'unknown') as BookingWindow['kind'];
  return {
    kind,
    timezone: row.timezone as string,
    rollingAmount: row.rolling_amount as number | null,
    rollingUnit: (row.rolling_unit as 'day' | 'month' | null) ?? 'day',
    releaseDay: (row.release_day as number | null) ?? 1,
    monthsAhead: (row.months_ahead as number | null) ?? 2,
    releaseTime: row.release_time ? String(row.release_time).slice(0, 5) : null,
    platform: (row.platform as string | null) ?? null,
    releases: (rel.data ?? []).map((r) => ({
      releaseOn: r.release_on as string, releaseTime: r.release_time ? String(r.release_time).slice(0, 5) : null,
      coversFrom: r.covers_from as string, coversTo: r.covers_to as string,
    })),
  };
}

/** BookingWindow.validationError. */
export function windowProblem(w: BookingWindow): string | null {
  switch (w.kind) {
    case 'rolling': {
      const max = w.rollingUnit === 'month' ? 24 : 730;
      if (w.rollingAmount == null || w.rollingAmount < 1 || w.rollingAmount > max) {
        return w.rollingUnit === 'month' ? 'Choose between 1 and 24 months.' : 'Choose between 1 and 730 days.';
      }
      return null;
    }
    case 'monthly':
      if (w.releaseDay < 1 || w.releaseDay > 31) return 'Choose the day of the month bookings open.';
      if (w.monthsAhead < 1 || w.monthsAhead > 24) return 'Choose how many months ahead open.';
      return null;
    case 'seasonal':
      if (!w.releases.length) return 'Add at least one release.';
      for (const r of w.releases) {
        if (r.coversTo < r.coversFrom) return 'A release must end on or after the day it starts.';
        if (r.releaseOn > r.coversFrom) return 'Bookings must open on or before the first date they cover.';
      }
      return null;
    default:
      return 'Choose how your bookings open.';
  }
}

/** set_restaurant_booking_window's p_window (BookingWindow.toRpcJson). */
function windowJson(w: BookingWindow) {
  return {
    kind: w.kind,
    timezone: w.timezone,
    ...(w.kind === 'rolling' ? { rolling_amount: w.rollingAmount, rolling_unit: w.rollingUnit } : {}),
    ...(w.kind === 'monthly' ? { release_day: w.releaseDay, months_ahead: w.monthsAhead } : {}),
    ...(w.kind !== 'seasonal' ? { release_time: w.releaseTime } : {}),
    ...(w.kind === 'seasonal' ? {
      releases: w.releases.map((r) => ({ release_on: r.releaseOn, release_time: r.releaseTime, covers_from: r.coversFrom, covers_to: r.coversTo })),
    } : {}),
    platform: w.platform,
    source_url: null,
  };
}

/** Replaces the window; null takes it off. */
export async function saveBookingWindow(restaurantId: string, w: BookingWindow | null): Promise<void> {
  const { error } = await db().rpc('set_restaurant_booking_window', { p_restaurant_id: restaurantId, p_window: w ? windowJson(w) : null });
  if (error) throw rpcError(error, 'Could not save. Please try again.');
}

export function ordinal(n: number): string {
  if (n % 100 >= 11 && n % 100 <= 13) return `${n}th`;
  return `${n}${['th', 'st', 'nd', 'rd'][n % 10] ?? 'th'}`;
}
const count = (n: number, unit: string) => (n === 1 ? `1 ${unit}` : `${n} ${unit}s`);

export function windowSummary(w: BookingWindow | null): string {
  if (!w) return 'Not set';
  const at = w.releaseTime ? ` at ${w.releaseTime}` : '';
  switch (w.kind) {
    case 'rolling': return `Bookable ${count(w.rollingAmount ?? 0, w.rollingUnit)} ahead, a new day opens daily${at}`;
    case 'monthly': return `On the ${ordinal(w.releaseDay)} of each month${at}, the month ${count(w.monthsAhead, 'month')} ahead opens`;
    case 'seasonal': return w.releases.length === 1 ? '1 release' : `${w.releases.length} releases`;
    default: return 'Not known';
  }
}

// ── Team (venue_team_repository) ──

export type TeamRole = 'chef' | 'manager' | 'sommelier';
/** The page's order: chef, manager, sommelier. */
export const TEAM_ROLES: TeamRole[] = ['chef', 'manager', 'sommelier'];
export const TEAM_NAME_MAX = 80;
export const TEAM_BIO_MAX = 600;

export function roleLabel(role: TeamRole, type: VenueType): string {
  if (role === 'manager') return type === 'hotel' ? 'Hotel manager' : 'Restaurant manager';
  return role === 'chef' ? 'Chef' : 'Sommelier';
}

export interface TeamMember { role: TeamRole; name: string; bio: string | null; photoUrl: string | null }
export interface TeamSubmission { role: TeamRole; name: string; bio: string | null; status: ReviewStatus; reviewNote: string | null; removed: boolean; photoPath: string | null }
export const isOpen = (s: { status: ReviewStatus; removed: boolean } | null | undefined) => !!s && s.status === 'pending' && !s.removed;

export async function loadTeam(type: VenueType, id: string): Promise<{ current: TeamMember[]; mine: Partial<Record<TeamRole, TeamSubmission>> }> {
  const uid = await userId();
  const [cur, mine] = await Promise.all([
    db().from('venue_team_current').select('role, name, bio, photo_url').eq('venue_type', type).eq('venue_id', id),
    db().from('venue_team_submissions').select('role, name, bio, status, review_note, removed_at, photo_path').eq('user_id', uid).eq('venue_type', type).eq('venue_id', id)
      .order('submitted_at', { ascending: false }),
  ]);
  if (cur.error) throw cur.error;
  if (mine.error) throw mine.error;
  const latest: Partial<Record<TeamRole, TeamSubmission>> = {};
  for (const r of mine.data ?? []) {
    const role = r.role as TeamRole;
    if (!TEAM_ROLES.includes(role) || latest[role]) continue;
    latest[role] = { role, name: r.name as string, bio: r.bio as string | null, status: r.status as ReviewStatus, reviewNote: r.review_note as string | null, removed: r.removed_at != null, photoPath: (r.photo_path as string | null) ?? null };
  }
  return {
    current: (cur.data ?? []).filter((r) => TEAM_ROLES.includes(r.role as TeamRole))
      .map((r) => ({ role: r.role as TeamRole, name: r.name as string, bio: r.bio as string | null, photoUrl: r.photo_url as string | null })),
    mine: latest,
  };
}

/** Name, text and optionally a portrait, for review. Without a new
 *  portrait the role keeps its current one, unless it asks to remove it.
 *  A portrait is checked and re-encoded like a venue photo
 *  (venue-photos.ts) and uploaded before the row; a failed insert tries
 *  to take the upload away again, as the app does. */
export async function submitTeam(
  type: VenueType, id: string, role: TeamRole, name: string, bio: string,
  photo: { bitmap: ImageBitmap; isPng: boolean } | null = null, removePhoto = false,
): Promise<void> {
  const b = bio.trim();
  const photoPath = photo ? await uploadTeamPortrait(type, id, role, photo.bitmap, photo.isPng) : null;
  const row: Record<string, unknown> = {
    user_id: await userId(), venue_type: type, venue_id: id, role, name: name.trim(), bio: b || null,
  };
  if (photoPath) row.photo_path = photoPath;
  else if (removePhoto) row.remove_photo = true;
  const { error } = await db().from('venue_team_submissions').insert(row);
  if (error) {
    if (photoPath) await discardUpload(photoPath);
    throw new Error('Could not submit. Please try again.');
  }
}

export async function removeTeam(type: VenueType, id: string, role: TeamRole): Promise<void> {
  const { error } = await db().rpc('remove_venue_team_member', { p_venue_type: type, p_venue_id: id, p_role: role });
  if (error) throw new Error('Could not remove. Please try again.');
}

export function teamSummary(current: TeamMember[], mine: Partial<Record<TeamRole, TeamSubmission>>): string {
  const waiting = Object.values(mine).filter(isOpen).length;
  const shown = current.length;
  return [shown === 0 ? 'No one shown yet' : shown === 1 ? '1 person shown' : `${shown} people shown`, waiting ? `${waiting} awaiting review` : null]
    .filter(Boolean).join(' · ');
}

// ── What guests can expect (venue_features_repository) ──

export interface Question { feature: string; label: string; choices?: [string, string][] }

/** VenueFeaturesScreen's groups, word for word. */
export const FEATURE_GROUPS: [string, Question[]][] = [
  ['The room', [
    { feature: 'room_size', label: 'How big is the room?', choices: [['intimate', 'Intimate, about 30 seats or fewer'], ['medium', 'Medium'], ['large', 'Large, over 80 seats']] },
    { feature: 'candlelit', label: 'Candles on the tables in the evening' },
    { feature: 'fireplace', label: 'A fireplace in the dining room' },
    { feature: 'warm_interior', label: 'A warm interior: wood, soft light, a room to stay in' },
    { feature: 'noise', label: 'How does the room sound?', choices: [['quiet', 'Quiet, easy to talk'], ['lively', 'Lively']] },
    { feature: 'terrace', label: 'A terrace' },
  ]],
  ['Seating', [
    { feature: 'bar_seating', label: 'Seats at a bar or counter' },
    { feature: 'chefs_table', label: "A chef's table" },
    { feature: 'private_room', label: 'A private room' },
  ]],
  ['Wine and drinks', [
    { feature: 'sommelier', label: 'A sommelier on the floor' },
    { feature: 'wine_list_size', label: 'How big is the wine list?', choices: [['small', 'Under 100 wines'], ['medium', '100 to 500 wines'], ['large', 'Over 500 wines']] },
    { feature: 'natural_wine_focus', label: 'A focus on natural wine' },
    { feature: 'cocktail_bar', label: 'A bar serving cocktails' },
    { feature: 'bar_after_dinner', label: 'The bar stays open after dinner' },
    { feature: 'dj', label: 'A DJ on some evenings' },
  ]],
  ['Menu and booking', [
    { feature: 'a_la_carte', label: 'An à la carte menu' },
    { feature: 'short_menu', label: 'A menu of four courses or fewer' },
    { feature: 'walk_ins', label: 'Guests can walk in without booking' },
    { feature: 'celebrations_welcome', label: 'Birthdays and anniversaries are welcome' },
  ]],
  ['Vegetarian and vegan', [
    { feature: 'vegetarian_menu', label: 'A full vegetarian menu' },
    { feature: 'vegan_menu', label: 'A full vegan menu' },
    { feature: 'vegetarian_on_request', label: 'The menu can be adapted for vegetarians' },
    { feature: 'fully_vegetarian', label: 'Everything is vegetarian' },
    { feature: 'fully_vegan', label: 'Everything is vegan' },
  ]],
];

export type Features = Record<string, { value: string; source: string }>;

export async function loadFeatures(type: VenueType, id: string): Promise<Features> {
  const { data, error } = await db().from('venue_features').select('feature, value, source').eq('venue_type', type).eq('venue_id', id);
  if (error) throw error;
  return Object.fromEntries((data ?? []).map((r) => [r.feature as string, { value: r.value as string, source: r.source as string }]));
}

/** A null answer is "not sure" and removes the feature. */
export async function saveFeatures(type: VenueType, id: string, answers: Record<string, string | null>): Promise<void> {
  const { error } = await db().rpc('set_venue_features', { p_venue_type: type, p_venue_id: id, p_features: answers });
  if (error) throw new Error('Could not save. Please try again.');
}

export function featuresSummary(f: Features): string {
  const all = Object.values(f);
  if (!all.length) return 'Not answered yet';
  const fromVenue = all.filter((x) => x.source === 'venue').length;
  return fromVenue === 0 ? `${all.length} found on your website, not yet checked by you` : `${fromVenue} answered by you`;
}

// ── Signature dish (venue_signature_dish_repository) ──

export const DISH_NAME_MAX = 80;
export const DISH_STORY_MAX = 400;
export const DISH_HOME_MAX = 1500;

export interface Dish { dishName: string; story: string; homeVersion: string | null }

export async function loadDish(type: VenueType, id: string): Promise<{ current: Dish | null; mine: (Dish & { status: ReviewStatus; reviewNote: string | null }) | null }> {
  const uid = await userId();
  const [cur, mine] = await Promise.all([
    db().from('venue_signature_dish_current').select('dish_name, story, home_version').eq('venue_type', type).eq('venue_id', id).maybeSingle(),
    db().from('venue_signature_dish_submissions').select('dish_name, story, home_version, status, review_note').eq('user_id', uid)
      .eq('venue_type', type).eq('venue_id', id).is('removed_at', null).order('submitted_at', { ascending: false }).limit(1).maybeSingle(),
  ]);
  if (cur.error) throw cur.error;
  if (mine.error) throw mine.error;
  const dish = (r: Record<string, unknown>): Dish => ({ dishName: r.dish_name as string, story: r.story as string, homeVersion: (r.home_version as string | null) ?? null });
  return {
    current: cur.data ? dish(cur.data) : null,
    mine: mine.data ? { ...dish(mine.data), status: mine.data.status as ReviewStatus, reviewNote: mine.data.review_note as string | null } : null,
  };
}

export async function submitDish(type: VenueType, id: string, d: Dish): Promise<void> {
  const home = d.homeVersion?.trim();
  const { error } = await db().from('venue_signature_dish_submissions').insert({
    user_id: await userId(), venue_type: type, venue_id: id, dish_name: d.dishName.trim(), story: d.story.trim(), ...(home ? { home_version: home } : {}),
  });
  if (error) throw new Error('Could not submit. Please try again.');
}

export async function removeDish(type: VenueType, id: string): Promise<void> {
  const { error } = await db().rpc('remove_venue_signature_dish', { p_venue_type: type, p_venue_id: id });
  if (error) throw new Error('Could not take it off. Please try again.');
}

export function dishSummary(current: Dish | null, mine: { status: ReviewStatus } | null): string {
  return [current ? current.dishName : 'No dish shown yet', mine?.status === 'pending' ? 'Awaiting review' : null].filter(Boolean).join(' · ');
}

// ── Shared page setup ──

/** The venue from the address bar, or back to Your venues. */
export function venueFromUrl(allowed: (type: VenueType) => boolean): { type: VenueType; id: string } | null {
  const p = new URLSearchParams(location.search);
  const type = p.get('type') as VenueType | null;
  const id = p.get('id');
  if (!type || !id || !['restaurant', 'hotel', 'private_chef', 'vineyard'].includes(type) || !allowed(type)) {
    location.replace('/account/venues');
    return null;
  }
  return { type, id };
}

/** Every editor's start: signed in, the venue from the address, the back
 *  link named after it, and a refusal for a member who doesn't manage it.
 *  Returns null when the page should show nothing more. */
export async function setupEditor(section: SectionKey, opts: { title?: string; backToSection?: boolean } = {}): Promise<{ type: VenueType; id: string; venue: Venue | null } | null> {
  await requireSession();
  const v = venueFromUrl((t) => sectionsFor(t).includes(section));
  if (!v) return null;
  const back = document.querySelector<HTMLAnchorElement>('[data-ve-back]');
  // A step inside a section (adding a photo, framing one) goes back to
  // that section, as the app's screens pop back to the one that opened them.
  if (back) back.href = opts.backToSection ? sectionHref(section, v.type, v.id) : `/account/venue?type=${v.type}&id=${v.id}`;
  const [venue, manages] = await Promise.all([
    venuesByIds(v.type, [v.id]).then((r) => r[0] ?? null).catch(() => null),
    managesVenue(v.type, v.id).catch(() => true),
  ]);
  if (venue && back) back.textContent = opts.backToSection ? sectionTitle(section, v.type) : venue.name;
  if (venue) document.title = `${opts.title ?? sectionTitle(section, v.type)} · ${venue.name} · Mantelier`;
  if (!manages) {
    const body = document.querySelector<HTMLElement>('[data-ve-body]');
    if (body) {
      const p = document.createElement('p');
      p.className = 'notice error';
      p.innerHTML = 'You don’t manage this venue. If it is yours, <a href="/account/claim">claim it</a>.';
      body.replaceChildren(p);
    }
    return null;
  }
  return { ...v, venue };
}

/** A short message that slides in and fades, like the app's snack bar. */
export function toast(message: string): void {
  let el = document.querySelector<HTMLElement>('.ve-toast');
  if (!el) {
    el = document.createElement('p');
    el.className = 've-toast';
    el.setAttribute('role', 'status');
    document.body.append(el);
  }
  el.textContent = message;
  el.classList.remove('show');
  void el.offsetWidth;
  el.classList.add('show');
}
