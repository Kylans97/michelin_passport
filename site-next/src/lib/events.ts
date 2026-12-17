// Events on the public site, with the app's own rules
// (lib/models/event.dart, lib/features/events/event_date_format.dart,
// lib/data/repositories/events_repository.dart): published only, dates and
// times in the event's own timezone, and a time that isn't known is never
// shown, guessed or labelled as missing.
import { inList, selectAll } from './supabase';
import { loadChefs, loadEstates, loadHotels } from './venues';
import { slugify } from './news';
import { loadCatalogue } from './restaurants';
import { formatDateRange, MONTHS_LONG, TYPE_LABELS } from './event-dates';

export { formatDateRange };

const ADMISSION_LABELS: Record<string, string> = {
  free: 'Free entry', paid: 'Ticketed', mixed: 'Free entry, optional ticket', unknown: 'Admission not confirmed',
};

export type LinkRole = 'host' | 'venue' | 'participant';

export interface EventVenueLink {
  name: string;
  /** The venue's page on this site. */
  href: string | null;
  kind: 'Restaurant' | 'Hotel' | 'Wine estate' | 'Private chef';
  roles: LinkRole[];
  /** A restaurant's current MICHELIN stars, for the gold on its row. */
  stars: number | null;
}

export interface SiteEvent {
  id: string;
  slug: string;
  name: string;
  description: string | null;
  type: string;
  startDate: string; // YYYY-MM-DD, the event's own calendar date
  endDate: string;
  startTime: string | null; // HH:MM, local to the event
  endTime: string | null;
  /** The exact end, when the event's clock time is known. */
  endAt: string | null;
  timezone: string | null;
  city: string | null;
  country: string | null;
  countryCode: string | null;
  venueName: string | null;
  address: string | null;
  officialUrl: string | null;
  ticketUrl: string | null;
  cancelled: boolean;
  admission: string;
  admissionNote: string | null;
  tags: string[];
  venues: EventVenueLink[];
}

interface EventRow {
  id: string; name: string | null; description: string | null; event_type: string | null;
  start_date: string; end_date: string; start_time: string | null; end_time: string | null; end_at: string | null;
  timezone: string | null; city: string | null; country_code: string | null; venue_name: string | null;
  address: string | null; official_url: string | null; ticket_url: string | null;
  cancelled_at: string | null; admission_type: string | null; admission_note: string | null;
}

const countryNames = new Intl.DisplayNames(['en'], { type: 'region' });
const countryName = (code: string | null) => {
  if (!code) return null;
  try { return countryNames.of(code) ?? code; } catch { return code; }
};

function httpUrl(raw: string | null): string | null {
  const v = raw?.trim();
  if (!v) return null;
  try { const u = new URL(v); return u.protocol === 'https:' || u.protocol === 'http:' ? v : null; } catch { return null; }
}

/** Today's calendar date in Amsterdam, as YYYY-MM-DD. */
function todayInAmsterdam(): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Amsterdam' }).format(new Date());
}

let cache: Promise<SiteEvent[]> | null = null;

/** Every published event that hasn't ended at build time, soonest first.
 *  Like the app's browse window, an event ending yesterday still counts,
 *  so no timezone ahead of Amsterdam loses an event too early; the page
 *  itself hides ended events by each event's own date (see EventList). */
export function loadEvents(): Promise<SiteEvent[]> {
  cache ??= (async () => {
    const yesterday = new Date(`${todayInAmsterdam()}T00:00:00Z`);
    yesterday.setUTCDate(yesterday.getUTCDate() - 1);
    const from = yesterday.toISOString().slice(0, 10);

    const rows = await selectAll<EventRow>(
      'events',
      'select=id,name,description,event_type,start_date,end_date,start_time,end_time,end_at,timezone,city,country_code,venue_name,address,official_url,ticket_url,cancelled_at,admission_type,admission_note'
        + `&moderation_status=eq.published&end_date=gte.${from}&order=start_date,start_time.asc.nullsfirst,id`,
    );
    const ids = rows.map((r) => r.id);
    if (ids.length === 0) return [];

    // Batched per link table, never one query per event. inList is
    // chunked to keep each URL short.
    const chunks: string[][] = [];
    for (let i = 0; i < ids.length; i += 150) chunks.push(ids.slice(i, i + 150));
    const byChunks = async <T>(table: string, cols: string) =>
      (await Promise.all(chunks.map((c) => selectAll<T>(table, `select=${cols}&event_id=${inList(c)}&order=id`)))).flat();

    const [restaurantLinks, hotelLinks, estateLinks, chefLinks, tagLinks, tags, catalogue] = await Promise.all([
      byChunks<{ event_id: string; restaurant_id: string; is_host: boolean; is_venue: boolean }>('event_restaurants', 'id,event_id,restaurant_id,is_host,is_venue'),
      byChunks<{ event_id: string; hotel_id: string; is_host: boolean; is_venue: boolean }>('event_hotels', 'id,event_id,hotel_id,is_host,is_venue'),
      byChunks<{ event_id: string; vineyard_id: string; is_host: boolean; is_venue: boolean }>('event_vineyards', 'id,event_id,vineyard_id,is_host,is_venue'),
      byChunks<{ event_id: string; chef_id: string; is_host: boolean; is_venue: boolean }>('event_chefs', 'id,event_id,chef_id,is_host,is_venue'),
      byChunks<{ event_id: string; tag_id: string }>('event_tag_assignments', 'id,event_id,tag_id'),
      selectAll<{ id: string; name: string }>('event_tags', 'select=id,name&order=name'),
      loadCatalogue(),
    ]);

    // Hotels have their own pages since phase 6 (venues.ts).
    const [{ byId: hotelById }, { byId: estateById }, { byId: chefById }] = await Promise.all([loadHotels(), loadEstates(), loadChefs()]);
    const restaurantById = new Map(catalogue.restaurants.map((r) => [r.id, r]));
    const tagName = new Map(tags.map((t) => [t.id, t.name]));

    const roles = (l: { is_host: boolean; is_venue: boolean }): LinkRole[] =>
      l.is_host || l.is_venue
        ? [...(l.is_host ? ['host' as const] : []), ...(l.is_venue ? ['venue' as const] : [])]
        : ['participant'];

    const events = rows.map((r): SiteEvent => {
      const venues: EventVenueLink[] = [];
      for (const l of restaurantLinks.filter((x) => x.event_id === r.id)) {
        const rest = restaurantById.get(l.restaurant_id);
        if (rest) venues.push({ name: rest.name, href: `/restaurants/${rest.slug}`, kind: 'Restaurant', roles: roles(l), stars: rest.stars });
      }
      for (const l of hotelLinks.filter((x) => x.event_id === r.id)) {
        const hotel = hotelById.get(l.hotel_id);
        if (hotel) venues.push({ name: hotel.name, href: `/hotels/${hotel.slug}`, kind: 'Hotel', roles: roles(l), stars: null });
      }
      for (const l of estateLinks.filter((x) => x.event_id === r.id)) {
        const estate = estateById.get(l.vineyard_id);
        if (estate) venues.push({ name: estate.name, href: `/estates/${estate.slug}`, kind: 'Wine estate', roles: roles(l), stars: null });
      }
      for (const l of chefLinks.filter((x) => x.event_id === r.id)) {
        const chef = chefById.get(l.chef_id);
        if (chef) venues.push({ name: chef.name, href: `/chefs/${chef.slug}`, kind: 'Private chef', roles: roles(l), stars: null });
      }
      return {
        id: r.id,
        slug: '',
        name: r.name ?? '',
        description: r.description?.trim() || null,
        type: TYPE_LABELS[r.event_type ?? ''] ?? 'Event',
        startDate: r.start_date,
        endDate: r.end_date,
        startTime: r.start_time ? r.start_time.slice(0, 5) : null,
        endTime: r.end_time ? r.end_time.slice(0, 5) : null,
        endAt: r.end_at,
        timezone: r.timezone,
        city: r.city,
        country: countryName(r.country_code),
        countryCode: r.country_code,
        venueName: r.venue_name,
        address: r.address,
        officialUrl: httpUrl(r.official_url),
        ticketUrl: httpUrl(r.ticket_url),
        cancelled: r.cancelled_at !== null,
        admission: ADMISSION_LABELS[r.admission_type ?? 'unknown'] ?? ADMISSION_LABELS.unknown,
        admissionNote: r.admission_note?.trim() || null,
        tags: tagLinks.filter((t) => t.event_id === r.id).map((t) => tagName.get(t.tag_id)).filter((t): t is string => !!t),
        venues,
      };
    });

    // Address: name and start date; a clash adds the id's first block.
    const base = (e: SiteEvent) => `${slugify(e.name) || 'event'}-${e.startDate}`;
    const counts = new Map<string, number>();
    for (const e of events) counts.set(base(e), (counts.get(base(e)) ?? 0) + 1);
    for (const e of events) e.slug = counts.get(base(e))! > 1 ? `${base(e)}-${e.id.slice(0, 8)}` : base(e);
    return events;
  })();
  return cache;
}

/** formatEventDateAndTime: only the precision actually known, never a placeholder. */
export function formatWhen(e: SiteEvent): string {
  const range = formatDateRange(e);
  if (!e.startTime) return range;
  if (!e.endTime) return `${range} · ${e.startTime}`;
  return `${range} · ${e.startTime} to ${e.endTime}`;
}

export const monthKey = (e: SiteEvent) => e.startDate.slice(0, 7);
export const monthLabel = (key: string) => {
  const [y, m] = key.split('-').map(Number);
  return `${MONTHS_LONG[m - 1]} ${y}`;
};

export const place = (e: SiteEvent) => [e.city, e.country].filter(Boolean).join(', ');

/** The calendar days set large, as on the featured card: "22" over
 *  "November 2026", "3 to 13" over "December 2026", or both months
 *  written into the figure when the event crosses one. */
export function dateFigure(e: SiteEvent): { big: string; rest: string } {
  const [sy, sm, sd] = e.startDate.split('-').map(Number);
  const [ey, em, ed] = e.endDate.split('-').map(Number);
  if (e.startDate === e.endDate) return { big: `${sd}`, rest: `${MONTHS_LONG[sm - 1]} ${sy}` };
  if (sy === ey && sm === em) return { big: `${sd} to ${ed}`, rest: `${MONTHS_LONG[sm - 1]} ${sy}` };
  return { big: `${sd} ${MONTHS_LONG[sm - 1].slice(0, 3)} to ${ed} ${MONTHS_LONG[em - 1].slice(0, 3)}`, rest: `${ey}` };
}

/** The Benelux, where Mantelier starts. */
export const BENELUX = new Set(['NL', 'BE', 'LU']);
