// Plans on the website, phase 4 of docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md:
// trips (destinations, dates, who is travelling), the places planned on
// them, a single planned visit outside a trip, and the month on a
// wishlist restaurant. Every call is one the app already makes
// (planned_trips_repository.dart, travel_plans_repository.dart,
// wishlist_repository.dart, plan_venue_sheet.dart), with the member's own
// session: RLS and the SECURITY DEFINER RPCs decide who may do what.
//
// Dates only, never a time: trips, legs and plans are `date` columns, and
// the app compares them as calendar days. So does this file.
import { supabase } from './client';
import { catalogue } from './catalogue';

const db = () => supabase();

export type PlanType = 'restaurant' | 'hotel';

/** Today as the member's own calendar day, YYYY-MM-DD. */
export function todayIso(d = new Date()): string {
  const p = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export function addDays(iso: string, days: number): string {
  const [y, m, d] = iso.split('-').map(Number);
  return todayIso(new Date(y, m - 1, d + days));
}

/** Whole calendar days from a to b. */
export function daysBetween(a: string, b: string): number {
  const t = (s: string) => { const [y, m, d] = s.split('-').map(Number); return Date.UTC(y, m - 1, d); };
  return Math.round((t(b) - t(a)) / 86_400_000);
}

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const SHORT = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
export const SHORT_MONTHS = SHORT;
export const monthName = (m: number) => MONTHS[m];

/** "12 Mar", "12 Mar 2027" when it is not this year. */
export function dayLabel(iso: string, withYear = false): string {
  const [y, m, d] = iso.split('-').map(Number);
  return `${d} ${SHORT[m - 1]}${withYear || y !== new Date().getFullYear() ? ` ${y}` : ''}`;
}

/** "12 – 15 Mar", "30 Mar – 2 Apr", "12 Mar" for one day. */
export function rangeLabel(start: string, end: string | null): string {
  if (!end || end === start) return dayLabel(start);
  const [ys, ms] = start.split('-').map(Number);
  const [ye, me, de] = end.split('-').map(Number);
  const [, , ds] = start.split('-').map(Number);
  const thisYear = new Date().getFullYear();
  const yearTail = ye !== thisYear || ys !== ye ? ` ${ye}` : '';
  if (ys === ye && ms === me) return `${ds} – ${de} ${SHORT[me - 1]}${yearTail}`;
  return `${dayLabel(start, ys !== ye)} – ${de} ${SHORT[me - 1]}${yearTail}`;
}

/** The trip's eyebrow, as trip_schedule.dart. */
export function startsLabel(start: string, end: string, today = todayIso()): string | null {
  if (start <= today && end >= today) return 'Under way';
  const n = daysBetween(today, start);
  if (n === 0) return 'Starts today';
  if (n === 1) return 'Starts tomorrow';
  if (n > 1) return `In ${n} days`;
  return null;
}

// ─── Countries and cities ───────────────────────────────────────────

export interface Country { code: string; name: string }

let countryList: Promise<Country[]> | null = null;
export function countries(): Promise<Country[]> {
  countryList ??= (async () => {
    const { data, error } = await db().from('countries').select('country_code, name').order('name');
    if (error) throw error;
    return (data as { country_code: string; name: string }[]).map((c) => ({ code: c.country_code.trim(), name: c.name }));
  })();
  countryList.catch(() => { countryList = null; });
  return countryList;
}

export async function countryName(code: string): Promise<string> {
  const list = await countries().catch(() => []);
  return list.find((c) => c.code === code)?.name ?? code;
}

export interface City { id: string; name: string }

/** Cities in one country, as the app's city picker: by name. */
export async function searchCities(countryCode: string, query: string): Promise<City[]> {
  let b = db().from('cities').select('id, name').eq('country_code', countryCode);
  const q = query.trim();
  if (q) b = b.ilike('name', `%${q.replace(/[%_\\]/g, (c) => `\\${c}`)}%`);
  const { data, error } = await b.order('name').limit(40);
  if (error) throw error;
  return data as City[];
}

// ─── Trips ──────────────────────────────────────────────────────────

export interface Leg {
  position: number;
  countryCode: string;
  countryName: string;
  cityId: string | null;
  cityName: string | null;
  startDate: string | null;
  endDate: string | null;
}

export interface Trip {
  id: string;
  userId: string;
  title: string;
  startDate: string;
  endDate: string;
  notes: string | null;
  legs: Leg[];
}

export const legName = (l: Pick<Leg, 'cityName' | 'countryName'>) => l.cityName ?? l.countryName;
export const tripPlaces = (t: Trip) => t.legs.map(legName).join(' · ');

interface TripRow { id: string; user_id: string; title: string; start_date: string; end_date: string; notes: string | null; country_code: string; city: string | null }

async function legsFor(trips: TripRow[]): Promise<Map<string, Leg[]>> {
  const out = new Map<string, Leg[]>();
  if (!trips.length) return out;
  const [{ data, error }, list] = await Promise.all([
    db().from('planned_trip_destinations')
      .select('trip_id, position, country_code, city_id, start_date, end_date, cities(name)')
      .in('trip_id', trips.map((t) => t.id))
      .order('position', { ascending: true }),
    countries().catch(() => [] as Country[]),
  ]);
  if (error) throw error;
  const names = new Map(list.map((c) => [c.code, c.name]));
  for (const r of (data ?? []) as Record<string, any>[]) {
    const code = String(r.country_code).trim();
    const legs = out.get(r.trip_id) ?? [];
    legs.push({
      position: r.position,
      countryCode: code,
      countryName: names.get(code) ?? code,
      cityId: r.city_id ?? null,
      cityName: r.cities?.name ?? null,
      startDate: r.start_date ?? null,
      endDate: r.end_date ?? null,
    });
    out.set(r.trip_id, legs);
  }
  // A trip from before destinations existed: its own country and city.
  for (const t of trips) {
    if (!out.has(t.id)) {
      const code = t.country_code.trim();
      out.set(t.id, [{ position: 0, countryCode: code, countryName: names.get(code) ?? code, cityId: null, cityName: t.city, startDate: null, endDate: null }]);
    }
  }
  return out;
}

const toTrip = (r: TripRow, legs: Leg[]): Trip => ({
  id: r.id, userId: r.user_id, title: r.title, startDate: r.start_date, endDate: r.end_date, notes: r.notes, legs,
});

export interface Invitation { memberId: string; trip: Trip; inviter: string }

export interface TripsOverview {
  trips: Trip[];
  invitations: Invitation[];
  /** trip id → [restaurants, hotels] planned on it, by everyone on it. */
  counts: Map<string, [number, number]>;
}

/** The Trips page, as loadTripsOverview: trips you own or accepted, and
 *  open invitations. */
export async function tripsOverview(me: string): Promise<TripsOverview> {
  const [members, trips] = await Promise.all([
    db().from('planned_trip_members').select('id, trip_id, status, invited_by').eq('user_id', me),
    db().from('planned_trips').select('id, user_id, title, start_date, end_date, notes, country_code, city').order('start_date', { ascending: true }),
  ]);
  if (members.error) throw members.error;
  if (trips.error) throw trips.error;
  const rows = trips.data as TripRow[];
  const legs = await legsFor(rows);
  const mine = new Map((members.data as { id: string; trip_id: string; status: string; invited_by: string | null }[]).map((m) => [m.trip_id, m]));
  const out: TripsOverview = { trips: [], invitations: [], counts: new Map() };
  const pending: { member: string; row: TripRow; invitedBy: string | null }[] = [];
  for (const r of rows) {
    const m = mine.get(r.id);
    if (r.user_id === me || m?.status === 'accepted') out.trips.push(toTrip(r, legs.get(r.id) ?? []));
    else if (m?.status === 'pending') pending.push({ member: m.id, row: r, invitedBy: m.invited_by });
  }
  for (const p of pending) {
    const people = await tripMembers(p.row.id).catch(() => [] as TripMember[]);
    const by = people.find((x) => x.userId === p.invitedBy) ?? people.find((x) => x.status === 'owner');
    out.invitations.push({ memberId: p.member, trip: toTrip(p.row, legs.get(p.row.id) ?? []), inviter: by?.name ?? 'A friend' });
  }
  if (out.trips.length) {
    const { data } = await db().from('planned_venues').select('trip_id, entity_type, status').in('trip_id', out.trips.map((t) => t.id));
    for (const p of (data ?? []) as { trip_id: string; entity_type: string; status: string }[]) {
      if (p.status === 'cancelled') continue;
      const c = out.counts.get(p.trip_id) ?? [0, 0];
      if (p.entity_type === 'restaurant') c[0]++;
      else if (p.entity_type === 'hotel') c[1]++;
      out.counts.set(p.trip_id, c);
    }
  }
  return out;
}

export async function loadTrip(id: string): Promise<Trip | null> {
  const { data, error } = await db().from('planned_trips')
    .select('id, user_id, title, start_date, end_date, notes, country_code, city').eq('id', id).maybeSingle();
  if (error) throw error;
  if (!data) return null;
  const legs = await legsFor([data as TripRow]);
  return toTrip(data as TripRow, legs.get(id) ?? []);
}

export interface TripFields { title: string; startDate: string; endDate: string; notes: string }
export interface LegInput { countryCode: string; cityId: string | null; cityName: string | null; startDate: string | null; endDate: string | null }

/** The app's own checks before saving, in its words (create_trip_sheet.dart). */
export function tripProblem(f: TripFields, legs: LegInput[], names: Map<string, string>): string | null {
  if (!f.title.trim()) return 'Give this trip a name.';
  if (!legs.length || legs.some((l) => !l.countryCode)) return legs.length > 1 ? 'Choose a country for every destination.' : 'Choose a country.';
  if (!f.startDate || !f.endDate) return 'Choose the dates.';
  if (f.endDate < f.startDate) return 'End date must be on or after the start date.';
  if (legs.length > 1) {
    if (legs.some((l) => !l.startDate || !l.endDate)) return "Say when you'll be in each destination.";
    for (const l of legs) {
      if (l.endDate! < l.startDate!) return 'End date must be on or after the start date.';
      if (l.startDate! < f.startDate || l.endDate! > f.endDate) {
        const where = l.cityName ?? names.get(l.countryCode) ?? l.countryCode;
        return `${where} (${rangeLabel(l.startDate!, l.endDate!)}) is outside the trip's dates, ${rangeLabel(f.startDate, f.endDate)}. Adjust one of them.`;
      }
    }
  }
  return null;
}

const legsJson = (legs: LegInput[]) => legs.map((l) => ({
  country_code: l.countryCode,
  city_id: l.cityId,
  // One destination carries the trip's own dates, as the app sends it.
  start_date: legs.length > 1 ? l.startDate : null,
  end_date: legs.length > 1 ? l.endDate : null,
}));

async function saveDestinations(id: string, f: TripFields, legs: LegInput[]): Promise<void> {
  const { error } = await db().rpc('save_trip_destinations', {
    p_trip_id: id, p_start_date: f.startDate, p_end_date: f.endDate, p_destinations: legsJson(legs),
  });
  if (error) throw error;
}

export async function createTrip(me: string, f: TripFields, legs: LegInput[]): Promise<string> {
  const { data, error } = await db().from('planned_trips').insert({
    user_id: me,
    title: f.title.trim(),
    start_date: f.startDate,
    end_date: f.endDate,
    country_code: legs[0].countryCode,
    city: legs[0].cityName,
    notes: f.notes.trim() || null,
  }).select('id').single();
  if (error) throw error;
  const id = (data as { id: string }).id;
  await saveDestinations(id, f, legs);
  return id;
}

export async function updateTrip(me: string, id: string, f: TripFields, legs: LegInput[]): Promise<void> {
  await saveDestinations(id, f, legs);
  const { error } = await db().from('planned_trips')
    .update({ title: f.title.trim(), notes: f.notes.trim() || null }).eq('id', id).eq('user_id', me);
  if (error) throw error;
}

/** Deletes the trip and the owner's own plans on it; other people's plans
 *  stay theirs (ON DELETE SET NULL), as in the app. */
export async function deleteTrip(me: string, id: string): Promise<void> {
  const { data: plans } = await db().from('planned_venues').select('id').eq('trip_id', id).eq('user_id', me);
  const { data, error } = await db().from('planned_trips').delete().eq('id', id).eq('user_id', me).select('id');
  if (error) throw error;
  if (!data?.length) throw new Error('not deleted');
  const ids = (plans ?? []).map((p) => (p as { id: string }).id);
  if (ids.length) await db().from('planned_venues').delete().in('id', ids).eq('user_id', me);
}

/** How many of my plans a delete takes with it, for the dialog. */
export async function myPlanCount(me: string, tripId: string): Promise<number> {
  const { count } = await db().from('planned_venues').select('id', { count: 'exact', head: true }).eq('trip_id', tripId).eq('user_id', me);
  return count ?? 0;
}

const rpc = async (fn: string, args: Record<string, unknown>) => {
  const { data, error } = await db().rpc(fn, args);
  if (error) throw error;
  return data;
};

export const leaveTrip = (tripId: string) => rpc('leave_trip', { p_trip_id: tripId });
export const inviteToTrip = (tripId: string, friendId: string) => rpc('invite_to_trip', { p_trip_id: tripId, p_friend_id: friendId });
export const respondToInvite = (memberId: string, accept: boolean) => rpc('respond_to_trip_invite', { p_member_id: memberId, p_accept: accept });
export const removeTripMember = (memberId: string) => rpc('remove_trip_member', { p_member_id: memberId });

export interface TripMember {
  memberId: string | null;
  userId: string;
  status: 'owner' | 'accepted' | 'pending';
  invitedBy: string | null;
  name: string;
  avatarPath: string | null;
}

/** The app's name fallback (trip_member.dart). */
const personName = (display: string | null, username: string | null) =>
  display?.trim() || (username ? `@${username}` : 'Mantelier member');

export async function tripMembers(tripId: string): Promise<TripMember[]> {
  const rows = (await rpc('get_trip_members', { p_trip_id: tripId })) as Record<string, any>[];
  return rows.map((r) => ({
    memberId: r.member_id ?? null,
    userId: r.user_id,
    status: r.status,
    invitedBy: r.invited_by ?? null,
    name: personName(r.display_name, r.username),
    avatarPath: r.avatar_url ?? null,
  }));
}

/** "With Bram", "With Bram and Cleo", "With Bram and 3 others", plus the invited. */
export function companionsLine(people: TripMember[], me: string): string {
  const others = people.filter((p) => p.userId !== me && p.status !== 'pending').map((p) => p.name);
  const invited = people.filter((p) => p.status === 'pending').length;
  const base = others.length === 0 ? 'Just you so far'
    : others.length === 1 ? `With ${others[0]}`
    : others.length === 2 ? `With ${others[0]} and ${others[1]}`
    : `With ${others[0]} and ${others.length - 1} others`;
  return invited ? `${base} · ${invited} invited` : base;
}

// ─── Plans (planned_venues) ─────────────────────────────────────────

export interface Plan {
  id: string;
  userId: string;
  type: PlanType;
  entityId: string;
  tripId: string | null;
  startDate: string;
  endDate: string | null;
  notes: string | null;
  status: 'planned' | 'completed' | 'cancelled';
}

const PLAN_COLUMNS = 'id, user_id, entity_type, entity_id, trip_id, start_date, end_date, notes, status';
const toPlan = (r: Record<string, any>): Plan => ({
  id: r.id, userId: r.user_id, type: r.entity_type, entityId: r.entity_id, tripId: r.trip_id ?? null,
  startDate: r.start_date, endDate: r.end_date ?? null, notes: r.notes ?? null, status: r.status,
});

/** Everyone's plans on a trip (RLS: you must be on it). */
export async function tripPlans(tripId: string): Promise<Plan[]> {
  const { data, error } = await db().from('planned_venues').select(PLAN_COLUMNS).eq('trip_id', tripId)
    .in('entity_type', ['restaurant', 'hotel']).order('start_date', { ascending: true });
  if (error) throw error;
  return (data ?? []).map(toPlan);
}

/** Your plans outside any trip that have not passed (planned_visit_schedule.dart). */
export async function standalonePlans(me: string): Promise<Plan[]> {
  const { data, error } = await db().from('planned_venues').select(PLAN_COLUMNS).eq('user_id', me).is('trip_id', null)
    .in('entity_type', ['restaurant', 'hotel']).order('start_date', { ascending: true });
  if (error) throw error;
  const today = todayIso();
  return (data ?? []).map(toPlan).filter((p) => (p.endDate ?? p.startDate) >= today);
}

export async function loadPlan(id: string): Promise<Plan | null> {
  const { data, error } = await db().from('planned_venues').select(PLAN_COLUMNS).eq('id', id).maybeSingle();
  if (error) throw error;
  return data ? toPlan(data) : null;
}

export interface PlanFields { tripId: string | null; startDate: string; endDate: string | null; notes: string }

export async function addPlan(me: string, type: PlanType, entityId: string, f: PlanFields): Promise<string> {
  const { data, error } = await db().from('planned_venues').insert({
    user_id: me, entity_type: type, entity_id: entityId, trip_id: f.tripId,
    start_date: f.startDate, end_date: type === 'hotel' ? f.endDate : null, notes: f.notes.trim() || null,
  }).select('id').single();
  if (error) throw error;
  return (data as { id: string }).id;
}

export async function updatePlan(me: string, p: Plan, f: PlanFields, status = p.status): Promise<void> {
  const { error } = await db().from('planned_venues').update({
    trip_id: f.tripId, start_date: f.startDate, end_date: p.type === 'hotel' ? f.endDate : null,
    notes: f.notes.trim() || null, status,
  }).eq('id', p.id).eq('user_id', me);
  if (error) throw error;
}

export const cancelPlan = (me: string, p: Plan) =>
  updatePlan(me, p, { tripId: p.tripId, startDate: p.startDate, endDate: p.endDate, notes: p.notes ?? '' }, 'cancelled');

export async function deletePlan(me: string, id: string): Promise<void> {
  const { error } = await db().from('planned_venues').delete().eq('id', id).eq('user_id', me);
  if (error) throw error;
}

/** Trips a plan for a venue in [countryCode] can join: not ended, with a
 *  destination in that country, soonest first, plus the latest ended one
 *  marked as such (trips_for_planning.dart). */
export async function tripsForPlanning(me: string, countryCode: string): Promise<{ trip: Trip; ended: boolean }[]> {
  const { trips } = await tripsOverview(me);
  const today = todayIso();
  const here = trips.filter((t) => t.legs.some((l) => l.countryCode === countryCode));
  const open = here.filter((t) => t.endDate >= today).sort((a, b) => a.startDate.localeCompare(b.startDate));
  const ended = here.filter((t) => t.endDate < today).sort((a, b) => b.endDate.localeCompare(a.endDate))[0];
  return [...open.map((trip) => ({ trip, ended: false })), ...(ended ? [{ trip: ended, ended: true }] : [])];
}

// ─── Venues on plans ────────────────────────────────────────────────

export interface PlaceInfo {
  type: PlanType;
  id: string;
  name: string;
  place: string;
  href: string | null;
  award: string | null;
  countryCode: string;
  cityId?: string | null;
  lat: number | null;
  lng: number | null;
}

const stars = (n: number | null) => (n && n > 0 ? '★'.repeat(n) : null);
const keys = (n: number | null) => (n && n > 0 ? `${n} MICHELIN Key${n > 1 ? 's' : ''}` : null);

/** Names, places and pins for plan rows: the build's catalogue first, the
 *  views for anything newer. */
export async function placeInfo(items: { type: PlanType; id: string }[]): Promise<Map<string, PlaceInfo>> {
  const out = new Map<string, PlaceInfo>();
  if (!items.length) return out;
  const cat = await catalogue(items.map((i) => i.id)).catch(() => ({ r: {}, h: {}, e: {}, v: {}, j: {}, c: {} }) as Awaited<ReturnType<typeof catalogue>>);
  const missing: Record<PlanType, string[]> = { restaurant: [], hotel: [] };
  for (const i of items) {
    // A wishlist also holds events, wine estates and journeys (the app
    // allows them); only restaurants and hotels are places here.
    if (i.type !== 'restaurant' && i.type !== 'hotel') continue;
    if (i.type === 'restaurant' && cat.r[i.id]) {
      const [slug, name, place, s, cc, lat, lng] = cat.r[i.id];
      out.set(i.id, { type: 'restaurant', id: i.id, name, place, href: `/restaurants/${slug}`, award: stars(s), countryCode: cc, lat, lng });
    } else if (i.type === 'hotel' && cat.h[i.id]) {
      const [name, place, k, cc, lat, lng, , slug] = cat.h[i.id];
      out.set(i.id, { type: 'hotel', id: i.id, name, place, href: slug ? `/hotels/${slug}` : null, award: keys(k), countryCode: cc, lat, lng });
    } else {
      missing[i.type].push(i.id);
    }
  }
  for (const type of ['restaurant', 'hotel'] as const) {
    if (!missing[type].length) continue;
    const view = type === 'restaurant' ? 'restaurants_full' : 'hotels_full';
    const award = type === 'restaurant' ? 'michelin_stars' : 'michelin_keys';
    const { data } = await db().from(view).select(`id, name, city_name, country_name, country_code, latitude, longitude, ${award}`).in('id', missing[type]);
    for (const r of (data ?? []) as Record<string, any>[]) {
      out.set(r.id, {
        type, id: r.id, name: r.name, place: [r.city_name, r.country_name].filter(Boolean).join(', '), href: null,
        award: type === 'restaurant' ? stars(r.michelin_stars) : keys(r.michelin_keys),
        countryCode: String(r.country_code ?? '').trim(), lat: r.latitude ?? null, lng: r.longitude ?? null,
      });
    }
  }
  return out;
}

/** Restaurants or hotels in one destination, by name: the app's pickers,
 *  limited to the leg's city, or its country for a whole-country leg. */
export async function searchInLeg(type: PlanType, leg: Pick<Leg, 'countryCode' | 'cityId'>, query: string): Promise<PlaceInfo[]> {
  const view = type === 'restaurant' ? 'restaurants_full' : 'hotels_full';
  const award = type === 'restaurant' ? 'michelin_stars' : 'michelin_keys';
  let b = db().from(view).select(`id, name, city_name, country_name, country_code, latitude, longitude, ${award}`);
  b = leg.cityId ? b.eq('city_id', leg.cityId) : b.eq('country_code', leg.countryCode);
  const q = query.trim();
  if (q) b = b.or(`name.ilike."%${q.replace(/["\\]/g, '')}%",city_name.ilike."%${q.replace(/["\\]/g, '')}%"`);
  const { data, error } = await b.order('name').limit(40);
  if (error) throw error;
  return (data ?? []).map((r: Record<string, any>) => ({
    type, id: r.id, name: r.name, place: [r.city_name, r.country_name].filter(Boolean).join(', '), href: null,
    award: type === 'restaurant' ? stars(r.michelin_stars) : keys(r.michelin_keys),
    countryCode: String(r.country_code ?? '').trim(), lat: r.latitude ?? null, lng: r.longitude ?? null,
  }));
}

/** Every Mantelier place with a pin in one destination, for the trip map
 *  (map_repository loadVenuesInPlaces): paged, closed and expired left out. */
export async function placesOnMap(leg: Pick<Leg, 'countryCode' | 'cityId'>): Promise<PlaceInfo[]> {
  const out: PlaceInfo[] = [];
  for (const type of ['restaurant', 'hotel'] as const) {
    const view = type === 'restaurant' ? 'restaurants_full' : 'hotels_full';
    const award = type === 'restaurant' ? 'michelin_stars' : 'michelin_keys';
    for (let from = 0; from < 5000; from += 1000) {
      let b = db().from(view).select(`id, name, city_name, country_name, country_code, latitude, longitude, status, ${award}${type === 'restaurant' ? ', is_expired' : ''}`)
        .not('latitude', 'is', null);
      b = leg.cityId ? b.eq('city_id', leg.cityId) : b.eq('country_code', leg.countryCode);
      const { data, error } = await b.order('id').range(from, from + 999);
      if (error) throw error;
      for (const r of (data ?? []) as Record<string, any>[]) {
        if (r.status === 'permanently_closed' || r.is_expired) continue;
        out.push({
          type, id: r.id, name: r.name, place: [r.city_name, r.country_name].filter(Boolean).join(', '), href: null,
          award: type === 'restaurant' ? stars(r.michelin_stars) : keys(r.michelin_keys),
          countryCode: String(r.country_code ?? '').trim(), lat: r.latitude, lng: r.longitude,
        });
      }
      if ((data ?? []).length < 1000) break;
    }
  }
  return out;
}

// ─── Show on profile and tips ───────────────────────────────────────

export async function isOnProfile(me: string, tripId: string): Promise<boolean> {
  const { data } = await db().from('planned_trip_profile_shares').select('trip_id').eq('trip_id', tripId).eq('user_id', me).maybeSingle();
  return !!data;
}

export const setOnProfile = (tripId: string, show: boolean) => rpc('set_trip_on_profile', { p_trip_id: tripId, p_show: show });

export async function travelPlansOn(me: string): Promise<boolean> {
  const { data } = await db().from('profiles').select('show_travel_plans').eq('id', me).maybeSingle();
  return (data as { show_travel_plans?: boolean } | null)?.show_travel_plans ?? true;
}

export async function setTravelPlans(me: string, on: boolean): Promise<void> {
  const { error } = await db().from('profiles').update({ show_travel_plans: on }).eq('id', me);
  if (error) throw error;
}

export interface Tip { id: string; type: PlanType; entityId: string; note: string | null; author: string }

export async function tripTips(tripId: string): Promise<Tip[]> {
  const rows = (await rpc('get_trip_tips', { p_trip_id: tripId })) as Record<string, any>[];
  return rows.map((r) => ({
    id: r.id, type: r.entity_type, entityId: r.entity_id, note: r.note ?? null,
    author: r.author_display_name?.trim() || (r.author_username ? `@${r.author_username}` : 'A friend'),
  }));
}

export async function removeTip(id: string): Promise<void> {
  const { error } = await db().from('trip_tips').delete().eq('id', id);
  if (error) throw error;
}

// ─── The month on a wishlist restaurant ─────────────────────────────

export interface MonthPlan {
  restaurantId: string;
  month: string;
  opensOn: string | null;
  opensTime: string | null;
  timezone: string | null;
  status: 'open' | 'opens_today' | 'upcoming' | null;
  reminders: boolean;
}

export async function wishlistMonths(): Promise<Map<string, MonthPlan>> {
  const rows = (await rpc('get_my_wishlist_plans', {})) as Record<string, any>[];
  return new Map(rows.map((r) => [r.restaurant_id, {
    restaurantId: r.restaurant_id, month: r.planned_month, opensOn: r.opens_on ?? null, opensTime: r.opens_time ?? null,
    timezone: r.timezone ?? null, status: r.status ?? null, reminders: !!r.reminders_enabled,
  }]));
}

/** month: YYYY-MM-01, or null to clear. */
export const setWishlistMonth = (restaurantId: string, month: string | null) =>
  rpc('set_wishlist_planned_month', { p_restaurant_id: restaurantId, p_month: month });

const monthYear = (iso: string) => { const [y, m] = iso.split('-').map(Number); return `${MONTHS[m - 1]} ${y}`; };

/** The two lines under a wishlist restaurant (booking_window.dart). */
export function monthLines(p: MonthPlan, city: string | null): string[] {
  const lines = [`Going in ${monthYear(p.month)}`];
  const month = MONTHS[Number(p.month.split('-')[1]) - 1];
  if (p.status === 'open') lines.push(`${month} is open for booking now.`);
  else if (p.status === 'opens_today') lines.push(`Bookings for ${month} open today.`);
  else if (p.status === 'upcoming' && p.opensOn) {
    const [y, m, d] = p.opensOn.split('-').map(Number);
    const day = `${d} ${MONTHS[m - 1]}${y !== new Date().getFullYear() ? ` ${y}` : ''}`;
    const time = p.opensTime ? ` at ${p.opensTime.slice(0, 5)}${city ? ` (${city} time)` : ''}` : '';
    lines.push(`Bookings for ${month} open ${day}${time}.${p.reminders ? ' We’ll remind you the day before.' : ''}`);
  }
  return lines;
}

/** A Postgres or PostgREST error's own message, for the app's
 *  "Could not save trip: …". */
export const errorText = (e: unknown) => (e as { message?: string })?.message ?? '';
