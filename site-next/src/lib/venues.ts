// Hotels, wine estates, private chefs and journeys on the public site,
// read once per build with the anon key and the rules the app uses
// (hotel_repository.dart, vineyard_repository.dart,
// private_chef_repository.dart, journey_repository.dart). Phase 6 of
// docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md. Only what the rows hold:
// descriptive text is the venue's own (venue_about_current), or for chefs
// and journeys the published editorial fields the app shows; nothing is
// filled in here.
import { inList, selectAll } from './supabase';
import { slugify } from './news';

/** An http(s) URL as stored, else null. */
export function httpUrl(raw: string | null | undefined): string | null {
  const v = raw?.trim();
  if (!v) return null;
  try {
    const u = new URL(v);
    return u.protocol === 'https:' || u.protocol === 'http:' ? v : null;
  } catch {
    return null;
  }
}

const countryNames = new Intl.DisplayNames(['en'], { type: 'region' });
export const countryName = (code: string | null | undefined): string | null => {
  if (!code) return null;
  try { return countryNames.of(code) ?? code; } catch { return code; }
};

/** Unique addresses from a base, with the code appended to every clash so
 *  no address depends on build order. */
function assignSlugs<T extends { slug: string; code: string }>(items: T[], base: (t: T) => string): Map<string, T> {
  const counts = new Map<string, number>();
  for (const t of items) counts.set(base(t), (counts.get(base(t)) ?? 0) + 1);
  for (const t of items) {
    const b = base(t);
    t.slug = counts.get(b)! > 1 ? `${b}-${slugify(t.code)}` : b;
  }
  const by = new Map(items.map((t) => [t.slug, t]));
  if (by.size !== items.length) throw new Error('Two venues share one address.');
  return by;
}

async function chunked<T>(table: string, ids: string[], query: (list: string) => string): Promise<T[]> {
  const chunks: string[][] = [];
  for (let i = 0; i < ids.length; i += 150) chunks.push(ids.slice(i, i + 150));
  return (await Promise.all(chunks.map((c) => selectAll<T>(table, query(inList(c)))))).flat();
}

/** The venue's own approved about text, by venue id. */
async function aboutTexts(type: 'hotel' | 'vineyard' | 'private_chef'): Promise<Map<string, string>> {
  const rows = await selectAll<{ venue_id: string; about_text: string | null }>(
    'venue_about_current', `select=venue_id,about_text&venue_type=eq.${type}&order=venue_id`);
  return new Map(rows.filter((r) => r.about_text?.trim()).map((r) => [r.venue_id, r.about_text!.trim()]));
}

// ── Hotels ───────────────────────────────────────────────────────────────

export interface Hotel {
  id: string;
  code: string;
  name: string;
  slug: string;
  city: string | null;
  region: string | null;
  country: string | null;
  countryCode: string | null;
  address: string | null;
  phone: string | null;
  latitude: number | null;
  longitude: number | null;
  websiteUrl: string | null;
  bookingUrl: string | null;
  michelinUrl: string | null;
  w50bUrl: string | null;
  closed: boolean;
  /** Current MICHELIN Keys, 1 to 3; null when the hotel holds none now. */
  keys: number | null;
  keyHistory: { year: number; keys: number | null }[];
  /** Rank on the latest World's 50 Best Hotels list we hold, else null. */
  w50bRank: number | null;
  w50bYear: number | null;
  w50bHistory: { year: number; rank: number | null; list: string }[];
  /** The restaurants inside it, from the verified hotel_restaurants link. */
  restaurantIds: string[];
  about: string | null;
}

interface HotelRow {
  id: string; hotel_code: string; name: string; michelin_keys: number | null; city_name: string | null;
  region: string | null; country_code: string | null; country_name: string | null; address: string | null;
  phone: string | null; latitude: number | null; longitude: number | null; website_url: string | null;
  booking_url: string | null; michelin_url: string | null; worlds_50_best_url: string | null; status: string | null;
  is_expired: boolean | null; worlds_50_best_rank: number | null; worlds_50_best_year: number | null;
}

let hotelCache: Promise<{ hotels: Hotel[]; bySlug: Map<string, Hotel>; byId: Map<string, Hotel> }> | null = null;

export function loadHotels() {
  hotelCache ??= (async () => {
    const [rows, keys, w50b, links, about] = await Promise.all([
      selectAll<HotelRow>('hotels_full',
        'select=id,hotel_code,name,michelin_keys,city_name,region,country_code,country_name,address,phone,latitude,longitude,website_url,booking_url,michelin_url,worlds_50_best_url,status,is_expired,worlds_50_best_rank,worlds_50_best_year&order=hotel_code'),
      selectAll<{ entity_id: string; guide_year: number; award_value: number | null }>('award_history',
        'select=entity_id,guide_year,award_value&entity_type=eq.hotel&award_type=eq.michelin_keys&order=id'),
      selectAll<{ hotel_id: string; year: number; rank: number | null; list_type: string }>('worlds_50_best_hotels',
        'select=hotel_id,year,rank,list_type&order=id'),
      selectAll<{ id: string; hotel_id: string }>('restaurants_full', 'select=id,hotel_id&hotel_id=not.is.null&is_expired=eq.false&order=id'),
      aboutTexts('hotel'),
    ]);
    const keyBy = new Map<string, Hotel['keyHistory']>();
    for (const k of keys) (keyBy.get(k.entity_id) ?? keyBy.set(k.entity_id, []).get(k.entity_id)!).push({ year: k.guide_year, keys: k.award_value });
    const w50bBy = new Map<string, Hotel['w50bHistory']>();
    for (const w of w50b) (w50bBy.get(w.hotel_id) ?? w50bBy.set(w.hotel_id, []).get(w.hotel_id)!).push({ year: w.year, rank: w.rank, list: w.list_type });
    const restBy = new Map<string, string[]>();
    for (const l of links) (restBy.get(l.hotel_id) ?? restBy.set(l.hotel_id, []).get(l.hotel_id)!).push(l.id);

    const hotels: Hotel[] = rows.filter((r) => !r.is_expired).map((r) => ({
      id: r.id,
      code: r.hotel_code,
      name: r.name,
      slug: '',
      city: r.city_name,
      region: r.region,
      country: r.country_name,
      countryCode: r.country_code,
      address: r.address,
      phone: r.phone?.trim() || null,
      latitude: r.latitude,
      longitude: r.longitude,
      websiteUrl: httpUrl(r.website_url),
      bookingUrl: httpUrl(r.booking_url),
      michelinUrl: httpUrl(r.michelin_url),
      w50bUrl: httpUrl(r.worlds_50_best_url),
      closed: r.status === 'permanently_closed',
      keys: r.michelin_keys,
      keyHistory: (keyBy.get(r.id) ?? []).sort((a, b) => b.year - a.year),
      w50bRank: r.worlds_50_best_rank,
      w50bYear: r.worlds_50_best_year,
      w50bHistory: (w50bBy.get(r.id) ?? []).sort((a, b) => b.year - a.year),
      restaurantIds: restBy.get(r.id) ?? [],
      about: about.get(r.id) ?? null,
    }));
    const bySlug = assignSlugs(hotels, (h) => slugify([h.name, h.city].filter(Boolean).join(' ')) || h.code.toLowerCase());
    return { hotels, bySlug, byId: new Map(hotels.map((h) => [h.id, h])) };
  })();
  return hotelCache;
}

export const hotelPlace = (h: Pick<Hotel, 'city' | 'country'>) => [h.city, h.country].filter(Boolean).join(', ');
export const keysLabel = (n: number) => `${n} MICHELIN Key${n === 1 ? '' : 's'}`;

// ── Wine estates ─────────────────────────────────────────────────────────

export const RECOGNITION_SCHEMES: Record<string, string> = {
  bordeaux_1855_medoc: 'Bordeaux 1855, Médoc',
  bordeaux_1855_sauternes: 'Bordeaux 1855, Sauternes and Barsac',
  graves_1959: 'Graves 1959',
  saint_emilion: 'Saint-Émilion',
};

export interface Estate {
  id: string;
  code: string;
  name: string;
  slug: string;
  region: string | null;
  city: string | null;
  country: string | null;
  countryCode: string | null;
  address: string | null;
  latitude: number | null;
  longitude: number | null;
  websiteUrl: string | null;
  closed: boolean;
  w50bRank: number | null;
  w50bYear: number | null;
  w50bUrl: string | null;
  w50bHistory: { year: number; rank: number | null }[];
  recognitions: { scheme: string; label: string; class: string; order: number; edition: number | null }[];
  wineRegionId: string | null;
  wineRegionName: string | null;
  about: string | null;
}

let estateCache: Promise<{ estates: Estate[]; bySlug: Map<string, Estate>; byId: Map<string, Estate> }> | null = null;

export function loadEstates() {
  estateCache ??= (async () => {
    const [rows, recognitions, w50b, about] = await Promise.all([
      selectAll<{
        id: string; vineyard_code: string; name: string; country_code: string | null; country_name: string | null;
        region: string | null; city: string | null; address: string | null; latitude: number | null; longitude: number | null;
        website_url: string | null; status: string | null; worlds_50_best_year: number | null; worlds_50_best_rank: number | null;
        worlds_50_best_source_url: string | null; wine_region_id: string | null; wine_region_name: string | null;
      }>('vineyards_full',
        'select=id,vineyard_code,name,country_code,country_name,region,city,address,latitude,longitude,website_url,status,worlds_50_best_year,worlds_50_best_rank,worlds_50_best_source_url,wine_region_id,wine_region_name&order=vineyard_code'),
      selectAll<{ vineyard_id: string; scheme: string; class: string; class_order: number; edition: number | null }>(
        'vineyard_recognitions', 'select=vineyard_id,scheme,class,class_order,edition&order=id'),
      selectAll<{ vineyard_id: string; year: number; rank: number | null }>('worlds_50_best_vineyards', 'select=vineyard_id,year,rank&order=id'),
      aboutTexts('vineyard'),
    ]);
    const recBy = new Map<string, Estate['recognitions']>();
    for (const r of recognitions) {
      (recBy.get(r.vineyard_id) ?? recBy.set(r.vineyard_id, []).get(r.vineyard_id)!).push({
        scheme: r.scheme, label: RECOGNITION_SCHEMES[r.scheme] ?? r.scheme, class: r.class, order: r.class_order, edition: r.edition,
      });
    }
    const w50bBy = new Map<string, Estate['w50bHistory']>();
    for (const w of w50b) (w50bBy.get(w.vineyard_id) ?? w50bBy.set(w.vineyard_id, []).get(w.vineyard_id)!).push({ year: w.year, rank: w.rank });
    const estates: Estate[] = rows.map((r) => ({
      id: r.id,
      code: r.vineyard_code,
      name: r.name,
      slug: '',
      region: r.region,
      city: r.city,
      country: r.country_name,
      countryCode: r.country_code,
      address: r.address,
      latitude: r.latitude,
      longitude: r.longitude,
      websiteUrl: httpUrl(r.website_url),
      closed: r.status === 'permanently_closed',
      w50bRank: r.worlds_50_best_rank,
      w50bYear: r.worlds_50_best_year,
      w50bUrl: httpUrl(r.worlds_50_best_source_url),
      w50bHistory: (w50bBy.get(r.id) ?? []).sort((a, b) => b.year - a.year),
      recognitions: recBy.get(r.id) ?? [],
      wineRegionId: r.wine_region_id,
      wineRegionName: r.wine_region_name,
      about: about.get(r.id) ?? null,
    }));
    const bySlug = assignSlugs(estates, (e) => slugify(e.name) || e.code.toLowerCase());
    return { estates, bySlug, byId: new Map(estates.map((e) => [e.id, e])) };
  })();
  return estateCache;
}

export const estatePlace = (e: Pick<Estate, 'region' | 'country'>) => [e.region, e.country].filter(Boolean).join(', ');

// ── Private chefs ────────────────────────────────────────────────────────

export interface Chef {
  id: string;
  code: string;
  slug: string;
  name: string;
  businessName: string | null;
  about: string | null;
  personalNote: string | null;
  homeCity: string | null;
  country: string | null;
  countryCode: string | null;
  serviceArea: string | null;
  travels: boolean;
  minGuests: number | null;
  maxGuests: number | null;
  winePairing: boolean;
  wineNote: string | null;
  priceOnRequest: boolean;
  priceFrom: number | null;
  priceCurrency: string | null;
  priceUnit: string | null;
  languages: string[];
  instagramUrl: string | null;
  websiteUrl: string | null;
  history: { restaurantId: string | null; name: string | null; role: string | null; period: string | null }[];
  education: { institution: string; program: string | null; period: string | null }[];
}

let chefCache: Promise<{ chefs: Chef[]; bySlug: Map<string, Chef>; byId: Map<string, Chef> }> | null = null;

export function loadChefs() {
  chefCache ??= (async () => {
    const [rows, history, education, about] = await Promise.all([
      selectAll<{
        id: string; slug: string | null; display_name: string; business_name: string | null; biography: string | null;
        personalization_note: string | null; home_city: string | null; home_country_code: string | null; service_area_text: string | null;
        travel_available: boolean | null; minimum_guests: number | null; maximum_guests: number | null; wine_pairing_available: boolean | null;
        wine_note: string | null; price_on_request: boolean | null; pricing_from: number | null; pricing_currency: string | null;
        pricing_unit: string | null; instagram_url: string | null; website_url: string | null; languages: string[] | null; is_expired: boolean | null;
      }>('private_chefs_full', 'select=id,slug,display_name,business_name,biography,personalization_note,home_city,home_country_code,service_area_text,travel_available,minimum_guests,maximum_guests,wine_pairing_available,wine_note,price_on_request,pricing_from,pricing_currency,pricing_unit,instagram_url,website_url,languages,is_expired&publication_status=eq.published&order=display_name'),
      selectAll<{ private_chef_id: string; restaurant_id: string | null; restaurant_name_text: string | null; role: string | null; period_text: string | null }>(
        'private_chef_restaurant_history', 'select=private_chef_id,restaurant_id,restaurant_name_text,role,period_text,display_order&order=private_chef_id,display_order'),
      selectAll<{ private_chef_id: string; institution: string; program: string | null; period_text: string | null }>(
        'private_chef_education', 'select=private_chef_id,institution,program,period_text,display_order&order=private_chef_id,display_order'),
      aboutTexts('private_chef'),
    ]);
    const chefs: Chef[] = rows.filter((r) => !r.is_expired).map((r) => ({
      id: r.id,
      code: r.id.slice(0, 8),
      slug: '',
      name: r.display_name,
      businessName: r.business_name,
      // The chef's own approved text takes over from the biography, as the app.
      about: about.get(r.id) ?? (r.biography?.trim() || null),
      personalNote: r.personalization_note?.trim() || null,
      homeCity: r.home_city,
      country: countryName(r.home_country_code),
      countryCode: r.home_country_code,
      serviceArea: r.service_area_text,
      travels: !!r.travel_available,
      minGuests: r.minimum_guests,
      maxGuests: r.maximum_guests,
      winePairing: !!r.wine_pairing_available,
      wineNote: r.wine_note?.trim() || null,
      priceOnRequest: !!r.price_on_request,
      priceFrom: r.pricing_from === null ? null : Number(r.pricing_from),
      priceCurrency: r.pricing_currency,
      priceUnit: r.pricing_unit,
      languages: r.languages ?? [],
      instagramUrl: httpUrl(r.instagram_url),
      websiteUrl: httpUrl(r.website_url),
      history: history.filter((h) => h.private_chef_id === r.id).map((h) => ({ restaurantId: h.restaurant_id, name: h.restaurant_name_text, role: h.role, period: h.period_text })),
      education: education.filter((e) => e.private_chef_id === r.id).map((e) => ({ institution: e.institution, program: e.program, period: e.period_text })),
    }));
    const bySlug = assignSlugs(chefs, (c) => slugify(c.name) || c.code);
    return { chefs, bySlug, byId: new Map(chefs.map((c) => [c.id, c])) };
  })();
  return chefCache;
}

// ── Journeys ─────────────────────────────────────────────────────────────

export interface Journey {
  id: string;
  code: string;
  slug: string;
  kind: 'train' | 'ship' | string;
  shipType: string | null;
  name: string;
  status: string | null;
  firstDeparture: string | null;
  summary: string | null;
  cabins: string | null;
  guests: number | null;
  dining: string | null;
  officialUrl: string | null;
  regions: string | null;
  operator: string | null;
  operatorUrl: string | null;
  countryCodes: string[];
  routes: {
    name: string; from: string | null; to: string | null; nights: number | null; duration: string | null;
    season: string | null; departures: string | null; stops: { place: string; country: string | null }[];
  }[];
  restaurantIds: string[];
}

let journeyCache: Promise<{ journeys: Journey[]; bySlug: Map<string, Journey>; byId: Map<string, Journey> }> | null = null;

export function loadJourneys() {
  journeyCache ??= (async () => {
    const rows = await selectAll<{
      id: string; journey_code: string; slug: string | null; kind: string; ship_type: string | null; name: string; status: string | null;
      first_departure_on: string | null; summary: string | null; cabins_text: string | null; guest_capacity: number | null;
      dining_text: string | null; official_url: string | null; regions_text: string | null; operator_name: string | null;
      operator_website_url: string | null; route_country_codes: string[] | null;
    }>('journeys_full', 'select=id,journey_code,slug,kind,ship_type,name,status,first_departure_on,summary,cabins_text,guest_capacity,dining_text,official_url,regions_text,operator_name,operator_website_url,route_country_codes&order=journey_code');
    const ids = rows.map((r) => r.id);
    const [routes, restaurants] = ids.length ? await Promise.all([
      chunked<{ id: string; journey_id: string; name: string; from_place: string | null; to_place: string | null; nights: number | null;
        duration_text: string | null; season_text: string | null; departure_pattern_text: string | null }>(
        'journey_routes', ids, (l) => `select=id,journey_id,name,from_place,to_place,nights,duration_text,season_text,departure_pattern_text,display_order&journey_id=${l}&order=journey_id,display_order`),
      chunked<{ journey_id: string; restaurant_id: string }>('journey_restaurants', ids, (l) => `select=journey_id,restaurant_id&journey_id=${l}&order=journey_id`),
    ]) : [[], []];
    const routeIds = routes.map((r) => r.id);
    const stops = routeIds.length
      ? await chunked<{ route_id: string; stop_order: number; place: string; country_code: string | null }>(
        'journey_route_stops', routeIds, (l) => `select=route_id,stop_order,place,country_code&route_id=${l}&order=route_id,stop_order`)
      : [];
    const journeys: Journey[] = rows.map((r) => ({
      id: r.id,
      code: r.journey_code,
      // The journey's own published slug, as the app's links use.
      slug: r.slug?.trim() || '',
      kind: r.kind,
      shipType: r.ship_type,
      name: r.name,
      status: r.status,
      firstDeparture: r.first_departure_on,
      summary: r.summary?.trim() || null,
      cabins: r.cabins_text?.trim() || null,
      guests: r.guest_capacity,
      dining: r.dining_text?.trim() || null,
      officialUrl: httpUrl(r.official_url),
      regions: r.regions_text,
      operator: r.operator_name,
      operatorUrl: httpUrl(r.operator_website_url),
      countryCodes: r.route_country_codes ?? [],
      routes: routes.filter((x) => x.journey_id === r.id).map((x) => ({
        name: x.name, from: x.from_place, to: x.to_place, nights: x.nights, duration: x.duration_text,
        season: x.season_text, departures: x.departure_pattern_text,
        stops: stops.filter((s) => s.route_id === x.id).map((s) => ({ place: s.place, country: countryName(s.country_code) })),
      })),
      restaurantIds: restaurants.filter((x) => x.journey_id === r.id).map((x) => x.restaurant_id),
    }));
    const bySlug = assignSlugs(journeys, (j) => j.slug || slugify(j.name) || j.code.toLowerCase());
    return { journeys, bySlug, byId: new Map(journeys.map((j) => [j.id, j])) };
  })();
  return journeyCache;
}
