// Venue tools on the website (docs/Architecture/WEB_VENUE_TOOLS_PLAN.md):
// claiming a venue and managing its events, with the member's own session.
// Every call here is one the app already makes (venue_claim_repository,
// venue_manager_repository, venue_events_repository, missing_listing_
// repository): the database decides who may do what, through RLS on the
// claims tables and is_active_venue_manager() inside each event RPC.
import { supabase } from './client';

export type VenueType = 'restaurant' | 'hotel' | 'private_chef' | 'vineyard';

export const VENUE_TYPES: { type: VenueType; label: string }[] = [
  { type: 'restaurant', label: 'Restaurant' },
  { type: 'hotel', label: 'Hotel' },
  { type: 'private_chef', label: 'Private chef' },
  { type: 'vineyard', label: 'Vineyard' },
];

export const typeLabel = (t: VenueType) => VENUE_TYPES.find((v) => v.type === t)?.label ?? 'Venue';

/** The types that can host events (get_venue_events, 20261018130000). */
export const HOSTS_EVENTS: VenueType[] = ['restaurant', 'hotel', 'private_chef'];

const CLAIM_TABLE: Record<VenueType, string> = {
  restaurant: 'claims_restaurants',
  hotel: 'claims_hotels',
  private_chef: 'claims_private_chefs',
  vineyard: 'claims_vineyards',
};
const ID_COLUMN: Record<VenueType, string> = {
  restaurant: 'restaurant_id',
  hotel: 'hotel_id',
  private_chef: 'private_chef_id',
  vineyard: 'vineyard_id',
};
const MANAGER_TABLE: Record<VenueType, string> = {
  restaurant: 'venue_managers_restaurants',
  hotel: 'venue_managers_hotels',
  private_chef: 'venue_managers_private_chefs',
  vineyard: 'venue_managers_vineyards',
};

export interface Venue {
  type: VenueType;
  id: string;
  name: string;
  city: string | null;
  address: string | null;
  countryCode: string | null;
  /** The verified pin, where the venue has one: where the event map opens. */
  latitude?: number | null;
  longitude?: number | null;
}

/** One word per filter, every word must match one field: the app's
 *  buildIlikeOrFilters, escaped the same way. */
function wordFilters(query: string, fields: string[]): string[] {
  const pattern = (w: string) => `"%${w.replace(/\\/g, '\\\\').replace(/"/g, '\\"')}%"`;
  return query.trim().split(/\s+/).filter(Boolean).map((w) => fields.map((f) => `${f}.ilike.${pattern(w)}`).join(','));
}

/** Names of venues for the claim search, as the app's ClaimVenueScreen. */
export async function searchVenues(type: VenueType, query: string): Promise<Venue[]> {
  const q = query.trim();
  if (q.length < 2) return [];
  const db = supabase();
  if (type === 'vineyard') {
    const { data, error } = await db.rpc('search_vineyards', { p_query: q, p_country: null, p_limit: 20 });
    if (error) throw error;
    return (data as Record<string, unknown>[]).map((r) => ({
      type, id: String(r.id), name: String(r.name ?? ''), city: (r.city as string | null) ?? null, address: null, countryCode: null,
    }));
  }
  if (type === 'private_chef') {
    let b = db.from('private_chefs_full').select('id, display_name, home_city').eq('publication_status', 'published');
    for (const f of wordFilters(q, ['display_name', 'business_name', 'home_city'])) b = b.or(f);
    const { data, error } = await b.order('display_name').limit(30);
    if (error) throw error;
    return (data ?? []).map((r) => ({ type, id: r.id as string, name: r.display_name as string, city: r.home_city as string | null, address: null, countryCode: null }));
  }
  const view = type === 'restaurant' ? 'restaurants_full' : 'hotels_full';
  let b = db.from(view).select('id, name, city_name');
  for (const f of wordFilters(q, ['name', 'city_name', 'country_name'])) b = b.or(f);
  const { data, error } = await b.order('name').limit(30);
  if (error) throw error;
  return (data ?? []).map((r) => ({ type, id: r.id as string, name: r.name as string, city: r.city_name as string | null, address: null, countryCode: null }));
}

export type ClaimRole = 'owner' | 'manager' | 'chef' | 'other';
export const CLAIM_ROLES: { role: ClaimRole; label: string }[] = [
  { role: 'owner', label: 'Owner' },
  { role: 'manager', label: 'Manager' },
  { role: 'chef', label: 'Chef' },
  { role: 'other', label: 'Other' },
];

/** As VenueClaimRepository.submitClaim, with its two conflict messages. */
export async function submitClaim(input: {
  type: VenueType; venueId: string; role: ClaimRole; businessEmail: string; phone: string; notes: string;
}): Promise<void> {
  const db = supabase();
  const { data: auth } = await db.auth.getUser();
  if (!auth.user) throw new Error('Sign in again, then send your request.');
  const { error } = await db.from(CLAIM_TABLE[input.type]).insert({
    user_id: auth.user.id,
    [ID_COLUMN[input.type]]: input.venueId,
    role: input.role,
    business_email: input.businessEmail.trim(),
    phone: input.phone.trim(),
    ...(input.notes.trim() ? { notes: input.notes.trim() } : {}),
  });
  if (!error) return;
  if (error.code === '23505') {
    if (error.message.includes('one_pending_per_venue_uidx')) {
      throw new Error('This venue already has a claim under review. If you believe it’s yours, get in touch and we’ll take a look.');
    }
    if (error.message.includes('_active_uidx')) throw new Error('You already have a claim in progress for this venue.');
  }
  throw new Error('Could not send this request. Please try again.');
}

export interface Claim { id: string; type: VenueType; venueId: string; status: string; requestedAt: string }

/** Every claim the member filed, newest first (loadMyClaims). */
export async function myClaims(userId: string): Promise<Claim[]> {
  const db = supabase();
  const parts = await Promise.all((Object.keys(CLAIM_TABLE) as VenueType[]).map(async (type) => {
    const { data, error } = await db.from(CLAIM_TABLE[type]).select(`id, ${ID_COLUMN[type]}, status, requested_at`).eq('user_id', userId);
    if (error) {
      if (type === 'vineyard') return [];
      throw error;
    }
    return (data as unknown as Record<string, string>[]).map((r) => ({
      id: r.id, type, venueId: r[ID_COLUMN[type]], status: r.status, requestedAt: r.requested_at,
    }));
  }));
  return parts.flat().sort((a, b) => b.requestedAt.localeCompare(a.requestedAt));
}

export const claimStatusLabel = (s: string) =>
  s === 'approved' ? 'Approved' : s === 'pending' ? 'Under review' : 'Not approved';

/** The venues the member may edit: an unrevoked row in venue_managers_*,
 *  the single source of that permission. */
export async function myVenues(userId: string): Promise<Venue[]> {
  const db = supabase();
  const grants = await Promise.all((Object.keys(MANAGER_TABLE) as VenueType[]).map(async (type) => {
    const { data, error } = await db.from(MANAGER_TABLE[type]).select(ID_COLUMN[type]).eq('user_id', userId).is('revoked_at', null);
    if (error) {
      if (type === 'vineyard') return { type, ids: [] as string[] };
      throw error;
    }
    return { type, ids: (data as unknown as Record<string, string>[]).map((r) => r[ID_COLUMN[type]]) };
  }));
  const venues = (await Promise.all(grants.map(({ type, ids }) => venuesByIds(type, ids)))).flat();
  return venues.sort((a, b) => a.name.localeCompare(b.name, undefined, { sensitivity: 'base' }));
}

/** Whether the signed-in member manages this venue now (revoked_at is
 *  null): only to choose what the page shows. Every write is checked again
 *  by the database (is_active_venue_manager). */
export async function managesVenue(type: VenueType, id: string): Promise<boolean> {
  const db = supabase();
  const { data: auth } = await db.auth.getUser();
  if (!auth.user) return false;
  const { data, error } = await db.from(MANAGER_TABLE[type]).select(ID_COLUMN[type]).eq('user_id', auth.user.id).eq(ID_COLUMN[type], id).is('revoked_at', null).limit(1);
  if (error) throw error;
  return (data ?? []).length > 0;
}

/** Names and places of venues by id, for lists and the event form. */
export async function venuesByIds(type: VenueType, ids: string[]): Promise<Venue[]> {
  if (!ids.length) return [];
  const db = supabase();
  if (type === 'private_chef') {
    const { data, error } = await db.from('private_chefs_full').select('id, display_name, home_city, home_country_code').in('id', ids);
    if (error) throw error;
    return (data ?? []).map((r) => ({ type, id: r.id as string, name: r.display_name as string, city: r.home_city as string | null, address: null, countryCode: (r.home_country_code as string | null)?.trim() ?? null }));
  }
  const view = type === 'restaurant' ? 'restaurants_full' : type === 'hotel' ? 'hotels_full' : 'vineyards_full';
  const cityColumn = type === 'vineyard' ? 'city' : 'city_name';
  const { data, error } = await db.from(view).select(`id, name, address, country_code, latitude, longitude, ${cityColumn}`).in('id', ids);
  if (error) throw error;
  return (data as unknown as Record<string, string | number | null>[]).map((r) => ({
    type, id: r.id as string, name: r.name as string, city: r[cityColumn] as string | null, address: r.address as string | null,
    countryCode: (r.country_code as string | null)?.trim() ?? null,
    latitude: r.latitude as number | null, longitude: r.longitude as number | null,
  }));
}

/** The kinds a missing-listing report may name (its check constraint):
 *  no estates, as in the app, where the sheet then opens with none chosen. */
export const REPORTABLE: VenueType[] = ['restaurant', 'hotel', 'private_chef'];

/** A missing listing, as the app's report sheet sends it, without the
 *  optional "I work here" details. */
export async function reportMissing(input: { type: VenueType; name: string; city: string; message: string }): Promise<void> {
  const db = supabase();
  const { data: auth } = await db.auth.getUser();
  if (!auth.user) throw new Error('Sign in again, then send your report.');
  const { error } = await db.from('missing_listing_reports').insert({
    reporter_id: auth.user.id,
    subject_type: input.type,
    name: input.name.trim(),
    city: input.city.trim(),
    message: input.message.trim(),
    works_here: false,
  });
  if (error) throw new Error('Could not send this report. Please try again.');
}

// ---------------------------------------------------------------- events

export const EVENT_TYPES = [
  { value: 'dinner', label: 'Dinner' },
  { value: 'lunch', label: 'Lunch' },
  { value: 'festival', label: 'Festival' },
  { value: 'gala', label: 'Gala' },
  { value: 'tasting', label: 'Tasting' },
  { value: 'brunch', label: 'Brunch' },
  { value: 'party', label: 'Party' },
];

export const ADMISSION_TYPES = [
  { value: 'free', label: 'Free entry' },
  { value: 'paid', label: 'Ticketed' },
  { value: 'mixed', label: 'Free entry, optional ticket' },
  { value: 'unknown', label: 'Admission not confirmed' },
];

export interface VenueEvent {
  id: string;
  name: string;
  description: string | null;
  event_type: string;
  start_date: string;
  end_date: string | null;
  start_time: string | null;
  end_time: string | null;
  timezone: string;
  venue_name: string | null;
  address: string | null;
  city: string | null;
  country_code: string | null;
  latitude: number | null;
  longitude: number | null;
  ticket_url: string | null;
  admission_type: string | null;
  admission_note: string | null;
  moderation_status: string;
  review_note: string | null;
  cancelled_at: string | null;
  tags: string[];
}

export type EventStatus = 'live' | 'notApproved' | 'awaitingReview' | 'cancelled';

export function eventStatus(e: VenueEvent): EventStatus {
  if (e.cancelled_at) return 'cancelled';
  if (e.moderation_status === 'published') return 'live';
  if (e.moderation_status === 'rejected') return 'notApproved';
  return 'awaitingReview';
}

/** Every event the venue hosts, any status, with its tag slugs. */
export async function venueEvents(type: VenueType, venueId: string): Promise<VenueEvent[]> {
  const db = supabase();
  const { data, error } = await db.rpc('get_venue_events', { p_venue_type: type, p_venue_id: venueId });
  if (error) throw error;
  const rows = (data ?? []) as Omit<VenueEvent, 'tags'>[];
  const tags = new Map<string, string[]>();
  if (rows.length) {
    const { data: links } = await db.from('event_tag_assignments').select('event_id, event_tags(slug)').in('event_id', rows.map((r) => r.id));
    for (const l of (links ?? []) as unknown as { event_id: string; event_tags: { slug: string } | null }[]) {
      if (!l.event_tags) continue;
      tags.set(l.event_id, [...(tags.get(l.event_id) ?? []), l.event_tags.slug]);
    }
  }
  return rows.map((r) => ({ ...r, tags: tags.get(r.id) ?? [] }));
}

export async function eventTags(): Promise<{ slug: string; name: string }[]> {
  const { data, error } = await supabase().from('event_tags').select('slug, name').order('name');
  if (error) throw error;
  return data ?? [];
}

export interface Country { code: string; name: string; flag: string; timezones: string[] }

export async function countries(): Promise<Country[]> {
  const { data, error } = await supabase().from('countries').select('country_code, name, flag_emoji, timezones').order('name');
  if (error) throw error;
  return (data ?? []).map((r) => ({
    code: String(r.country_code ?? '').trim(),
    name: String(r.name ?? ''),
    flag: String(r.flag_emoji ?? ''),
    timezones: (r.timezones as string[] | null) ?? [],
  }));
}

export interface EventDraft {
  name: string;
  description: string;
  eventType: string;
  tagSlugs: string[];
  startDate: string; // yyyy-mm-dd
  endDate: string | null;
  startTime: string | null; // HH:MM, null when not given: never filled in
  endTime: string | null;
  timezone: string;
  atVenue: boolean;
  venueName: string;
  address: string;
  city: string;
  countryCode: string | null;
  latitude: number | null;
  longitude: number | null;
  ticketUrl: string;
  admissionType: string;
  admissionNote: string;
}

const blank = (s: string) => (s.trim() ? s.trim() : null);

/** VenueEventDraft.toParams: the named parameters shared by submit and update. */
function params(d: EventDraft) {
  return {
    p_name: d.name.trim(),
    p_description: d.description.trim(),
    p_event_type: d.eventType,
    p_start_date: d.startDate,
    p_timezone: d.timezone,
    p_at_venue: d.atVenue,
    p_end_date: d.endDate,
    p_start_time: d.startTime ? `${d.startTime}:00` : null,
    p_end_time: d.startTime && d.endTime ? `${d.endTime}:00` : null,
    p_tag_slugs: d.tagSlugs,
    p_venue_name: d.atVenue ? null : blank(d.venueName),
    p_address: d.atVenue ? null : blank(d.address),
    p_city: d.atVenue ? null : blank(d.city),
    p_country_code: d.atVenue ? null : d.countryCode,
    p_latitude: d.atVenue ? null : d.latitude,
    p_longitude: d.atVenue ? null : d.longitude,
    p_ticket_url: blank(d.ticketUrl),
    p_admission_type: d.admissionType,
    p_admission_note: blank(d.admissionNote),
  };
}

/** The server's own message where it gave one (its checks are the real
 *  rules), else a plain one. */
export function rpcError(error: { message?: string } | null, fallback: string): Error {
  const m = error?.message ?? '';
  return new Error(m && !/^(JWT|permission denied|Failed to fetch)/i.test(m) && m.length < 200 ? m : fallback);
}

export async function submitEvent(type: VenueType, venueId: string, d: EventDraft): Promise<string> {
  const { data, error } = await supabase().rpc('submit_venue_event', { p_venue_type: type, p_venue_id: venueId, ...params(d) });
  if (error) throw rpcError(error, 'Could not publish this event. Please try again.');
  return String(data);
}

export async function updateEvent(eventId: string, d: EventDraft): Promise<void> {
  const { error } = await supabase().rpc('update_venue_event', { p_event_id: eventId, ...params(d) });
  if (error) throw rpcError(error, 'Could not save this event. Please try again.');
}

export async function cancelEvent(eventId: string): Promise<void> {
  const { error } = await supabase().rpc('cancel_venue_event', { p_event_id: eventId });
  if (error) throw rpcError(error, 'Could not cancel this event. Please try again.');
}

/** Today's date in [timezone], as yyyy-mm-dd. */
export function todayIn(timezone: string): string {
  const parts = new Intl.DateTimeFormat('en-CA', { timeZone: timezone, year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(new Date());
  const get = (t: string) => parts.find((p) => p.type === t)?.value ?? '';
  return `${get('year')}-${get('month')}-${get('day')}`;
}

export const oneYearAhead = (today: string) => `${Number(today.slice(0, 4)) + 1}${today.slice(4)}`;

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/** "Fri 12 Dec 2026", from a yyyy-mm-dd that has no time zone. */
export function formatDay(date: string): string {
  const d = new Date(`${date}T00:00:00Z`);
  return `${DAYS[(d.getUTCDay() + 6) % 7]} ${d.getUTCDate()} ${MONTHS[d.getUTCMonth()]} ${d.getUTCFullYear()}`;
}

/** Date and times as the venue gave them; a missing time stays missing. */
export function formatWhen(e: Pick<VenueEvent, 'start_date' | 'end_date' | 'start_time' | 'end_time'>): string {
  const start = formatDay(e.start_date);
  const time = e.start_time ? e.start_time.slice(0, 5) + (e.end_time ? `–${e.end_time.slice(0, 5)}` : '') : null;
  if (e.end_date && e.end_date !== e.start_date) return `${start} to ${formatDay(e.end_date)}${time ? ` · from ${e.start_time!.slice(0, 5)}` : ''}`;
  return time ? `${start} · ${time}` : start;
}
