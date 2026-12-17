// What the signed-in pages need to name and link what a member saved,
// written once per build: the member's own rows (wishlist,
// event_attendance) hold only ids. Read from the build's own data so a
// name always links to the page this build made for it; anything newer
// than the build is looked up live (src/lib/account/data.ts).
//
// Split into 16 files by the id's first hex digit, so a member's page
// loads only the parts holding what they saved or visited (all of it would
// be about 300 kB compressed).
import type { APIRoute, GetStaticPaths } from 'astro';
import { loadCatalogue, place } from '../../../lib/restaurants';
import { formatWhen, loadEvents, place as eventPlace } from '../../../lib/events';
import { estatePlace, hotelPlace, loadChefs, loadEstates, loadHotels, loadJourneys } from '../../../lib/venues';

export interface AccountCatalogue {
  /** id → [page slug, name, place, current MICHELIN stars or null, country code, latitude, longitude, city] */
  r: Record<string, [string, string, string, number | null, string, number | null, number | null, string]>;
  /** id → [name, place, MICHELIN Keys or null, country code, latitude, longitude, city, page slug]. The slug came last (phase 6) so older indexes stay. */
  h: Record<string, [string, string, number | null, string, number | null, number | null, string, string]>;
  /** Wine estates: id → [page slug, name, place]. */
  v: Record<string, [string, string, string]>;
  /** Journeys: id → [page slug, name, "Train" or "Ship"]. */
  j: Record<string, [string, string, string]>;
  /** Private chefs: id → [page slug, name, home city]. */
  c: Record<string, [string, string, string]>;
  /** id → [page slug, name, when, place, cancelled] */
  e: Record<string, [string, string, string, string, boolean]>;
}

export const SHARDS = '0123456789abcdef'.split('');

let all: Promise<AccountCatalogue> | null = null;

function loadAll(): Promise<AccountCatalogue> {
  all ??= (async () => {
    const [{ restaurants }, events, { hotels }, { estates }, { journeys }, { chefs }] = await Promise.all([
      loadCatalogue(), loadEvents(), loadHotels(), loadEstates(), loadJourneys(), loadChefs(),
    ]);
    const out: AccountCatalogue = { r: {}, h: {}, e: {}, v: {}, j: {}, c: {} };
    for (const r of restaurants) out.r[r.id] = [r.slug, r.name, place(r), r.stars, r.countryCode ?? '', r.latitude, r.longitude, r.city ?? ''];
    for (const h of hotels) out.h[h.id] = [h.name, hotelPlace(h), h.keys, h.countryCode ?? '', h.latitude, h.longitude, h.city ?? '', h.slug];
    for (const v of estates) out.v[v.id] = [v.slug, v.name, estatePlace(v)];
    for (const j of journeys) out.j[j.id] = [j.slug, j.name, j.kind === 'ship' ? 'Ship' : 'Train'];
    for (const c of chefs) out.c[c.id] = [c.slug, c.name, c.homeCity ?? ''];
    for (const e of events) out.e[e.id] = [e.slug, e.name, formatWhen(e), eventPlace(e), e.cancelled];
    return out;
  })();
  return all;
}

export const getStaticPaths: GetStaticPaths = () => SHARDS.map((shard) => ({ params: { shard } }));

export const GET: APIRoute = async ({ params }) => {
  const full = await loadAll();
  const pick = <T>(map: Record<string, T>) =>
    Object.fromEntries(Object.entries(map).filter(([id]) => id[0] === params.shard));
  const out: AccountCatalogue = { r: pick(full.r), h: pick(full.h), e: pick(full.e), v: pick(full.v), j: pick(full.j), c: pick(full.c) };
  return new Response(JSON.stringify(out), { headers: { 'Content-Type': 'application/json' } });
};
