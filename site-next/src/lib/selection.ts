// The Mantelier Selection as a magazine (product owner, 2026-12-16: "de
// website veel meer high end magazine stijl maken voor in eerste instantie
// de mantelier selection", then "Build it" on the mockups). Read once per
// build, on top of the catalogue: the kind of evening, the venue's text,
// menu prices, opening hours and the venue's own card photo.
//
// Decisions of 2026-12-16 that shape this file:
//   - the text is the same one the app shows: the venue's own approved
//     about text, else our starting text from its own site, and the page
//     says which (venueAuthored);
//   - a restaurant without a photo of its own gets none: stock photos are
//     never shown next to a real restaurant's name;
//   - only facts the database holds: the street comes from the verified
//     address, never a neighbourhood we would have to guess.
import { selectAll, inList } from './supabase';
import { loadCatalogue, type Restaurant } from './restaurants';
import { slugify } from './news';

export interface Kind { slug: string; name: string }
export interface Menu { kind: 'dinner_menu' | 'lunch_menu' | 'pairing' | 'other'; name: string | null; amount: number; currency: string; courses: number | null }
export interface Hours { weekday: number; opens: string; closes: string }

export interface SelectionEntry {
  r: Restaurant;
  kinds: Kind[];
  text: string | null;
  venueAuthored: boolean;
  menus: Menu[];
  hours: Hours[];
  photo: { url: string; focusX: number; focusY: number } | null;
  selectedOn: string;
  street: string | null;
  citySlug: string;
}

export interface SelectionCity { name: string; slug: string; country: string | null; entries: SelectionEntry[] }

/** "Sint Nicolaasstraat 43, 1012 NJ Amsterdam" → "Sint Nicolaasstraat".
 *  The street only, never a neighbourhood: we don't hold those. */
export function streetOf(address: string | null): string | null {
  if (!address) return null;
  const first = address.split(',')[0].trim();
  const street = first.replace(/\s+\d.*$/, '').trim();
  return street && street !== first ? street : first || null;
}

const money = (amount: number, currency: string) => {
  const symbol = currency === 'EUR' ? '€' : currency === 'GBP' ? '£' : currency === 'USD' ? '$' : `${currency} `;
  const value = Number.isInteger(amount) ? String(amount) : amount.toFixed(2);
  return `${symbol}${value}`;
};

/** The price line for a list: the lowest dinner menu ("€90", "From €68"),
 *  else the lowest lunch ("Lunch from €50"). Wine flights and other
 *  prices stay on the restaurant's own page. Null without either. */
export function priceLine(e: SelectionEntry): string | null {
  const dinners = e.menus.filter((m) => m.kind === 'dinner_menu');
  const lunches = e.menus.filter((m) => m.kind === 'lunch_menu');
  const pool = dinners.length ? dinners : lunches;
  if (!pool.length) return null;
  const low = pool.reduce((x, y) => (y.amount < x.amount ? y : x));
  const text = `${dinners.length ? '' : 'Lunch '}${pool.length > 1 ? 'from ' : ''}${money(low.amount, low.currency)}`;
  return text.charAt(0).toUpperCase() + text.slice(1);
}

/** Every menu as the restaurant names it, for the restaurant page. */
export const menuLine = (m: Menu) => ({ name: m.name ?? (m.kind === 'lunch_menu' ? 'Lunch' : m.kind === 'pairing' ? 'Pairing' : 'Menu'), price: money(m.amount, m.currency) });

/** The lowest price per person for the price filter, else null. */
export function lowestPrice(e: SelectionEntry): number | null {
  const meals = e.menus.filter((m) => m.kind === 'dinner_menu' || m.kind === 'lunch_menu');
  return meals.length ? Math.min(...meals.map((m) => m.amount)) : null;
}

const DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const hhmm = (t: string) => t.slice(0, 5);

/** "Tuesday to Saturday, 18:00 to 22:00", or one line per pattern. Null
 *  when the restaurant has given no hours: never guessed. */
export function hoursLines(hours: Hours[]): string[] {
  if (!hours.length) return [];
  const byDay = new Map<number, string>();
  for (let d = 1; d <= 7; d++) {
    const slots = hours.filter((h) => h.weekday === d).map((h) => `${hhmm(h.opens)} to ${hhmm(h.closes)}`);
    if (slots.length) byDay.set(d, slots.join(' and '));
  }
  const runs: { from: number; to: number; text: string }[] = [];
  for (let d = 1; d <= 7; d++) {
    const text = byDay.get(d);
    if (!text) continue;
    const last = runs[runs.length - 1];
    if (last && last.text === text && last.to === d - 1) last.to = d;
    else runs.push({ from: d, to: d, text });
  }
  return runs.map((r) => `${r.from === r.to ? DAYS[r.from - 1] : r.to === r.from + 1 ? `${DAYS[r.from - 1]} and ${DAYS[r.to - 1]}` : `${DAYS[r.from - 1]} to ${DAYS[r.to - 1]}`}, ${r.text}`);
}

/** The days it is closed, when it has given hours at all. */
export function closedDays(hours: Hours[]): string | null {
  if (!hours.length) return null;
  const closed = [1, 2, 3, 4, 5, 6, 7].filter((d) => !hours.some((h) => h.weekday === d)).map((d) => DAYS[d - 1]);
  if (!closed.length) return 'Open every day';
  return `Closed ${closed.length === 1 ? closed[0] : `${closed.slice(0, -1).join(', ')} and ${closed[closed.length - 1]}`}`;
}

/** The first sentence of the text, for a list: never cut mid-word. */
export function firstSentence(text: string | null, max = 170): string | null {
  if (!text) return null;
  const m = text.match(/^.+?[.!?](\s|$)/s);
  const s = (m ? m[0] : text).trim();
  if (s.length <= max) return s;
  const cut = s.slice(0, max);
  return `${cut.slice(0, cut.lastIndexOf(' ')).replace(/[,;:]$/, '')}…`;
}

const WORDS = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen'];
const TENS = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
/** 36 → "Thirty-six", for a headline; digits from 100. */
export function inWords(n: number): string {
  const w = n < 20 ? WORDS[n] : n < 100 ? `${TENS[Math.floor(n / 10)]}${n % 10 ? `-${WORDS[n % 10]}` : ''}` : String(n);
  return w.charAt(0).toUpperCase() + w.slice(1);
}

/** Whether a restaurant is open on a weekday (1 Monday … 7 Sunday), from
 *  its own hours; null when it has given none. */
export const openOn = (e: SelectionEntry, weekday: number): boolean | null =>
  e.hours.length ? e.hours.some((h) => h.weekday === weekday) : null;

export interface Selection { entries: SelectionEntry[]; cities: SelectionCity[]; kinds: Kind[] }

let cache: Promise<Selection> | null = null;

/** The kinds of evening come back in the Selection's own order. */
export function loadSelection(): Promise<Selection> {
  cache ??= (async () => {
    const catalogue = await loadCatalogue();
    const members = catalogue.restaurants.filter((r) => r.inSelection && !r.closed);
    const ids = members.map((r) => r.id);
    const chunks: string[][] = [];
    for (let i = 0; i < ids.length; i += 150) chunks.push(ids.slice(i, i + 150));
    const each = async <T>(table: string, query: (inl: string) => string) =>
      (await Promise.all(chunks.map((c) => selectAll<T>(table, query(inList(c)))))).flat();

    const [kinds, links, current, starting, prices, hours, photos, since] = await Promise.all([
      selectAll<{ slug: string; name: string; display_order: number }>('selection_categories', 'select=slug,name,display_order&order=display_order'),
      each<{ restaurant_id: string; position: number; selection_categories: { slug: string; name: string } }>(
        'restaurant_selection_categories', (l) => `select=restaurant_id,position,selection_categories(slug,name)&restaurant_id=${l}&order=restaurant_id,position`),
      each<{ venue_id: string; about_text: string | null }>(
        'venue_about_current', (l) => `select=venue_id,about_text&venue_type=eq.restaurant&venue_id=${l}&order=venue_id`),
      each<{ venue_id: string; about_text: string | null }>(
        'venue_about_starting_values', (l) => `select=venue_id,about_text&venue_type=eq.restaurant&venue_id=${l}&order=venue_id`),
      each<{ restaurant_id: string; kind: Menu['kind']; menu_name: string | null; amount: number; currency: string; courses: number | null }>(
        'restaurant_prices', (l) => `select=restaurant_id,kind,menu_name,amount,currency,courses&restaurant_id=${l}&order=restaurant_id,amount`),
      each<{ restaurant_id: string; weekday: number; slot: number; opens_at: string; closes_at: string }>(
        'restaurant_opening_hours', (l) => `select=restaurant_id,weekday,slot,opens_at,closes_at&restaurant_id=${l}&order=restaurant_id,weekday,slot`),
      each<{ id: string; card_photo_url: string | null; card_focus_x: number | null; card_focus_y: number | null }>(
        'restaurants_full', (l) => `select=id,card_photo_url,card_focus_x,card_focus_y&id=${l}&order=id`),
      selectAll<{ restaurant_id: string; selected_on: string }>('editorial_selections', 'select=restaurant_id,selected_on&removed_on=is.null&order=restaurant_id'),
    ]);

    const group = <T, K>(rows: T[], key: (t: T) => K) => {
      const m = new Map<K, T[]>();
      for (const row of rows) { const k = key(row); if (!m.has(k)) m.set(k, []); m.get(k)!.push(row); }
      return m;
    };
    const kindsBy = group(links, (l) => l.restaurant_id);
    // venue_about_current is the latest approved text of the venue itself;
    // a venue that has written none shows our starting text, as the app.
    const ownBy = new Map(current.filter((c) => c.about_text?.trim()).map((c) => [c.venue_id, c.about_text!.trim()]));
    const startBy = new Map(starting.filter((c) => c.about_text?.trim()).map((c) => [c.venue_id, c.about_text!.trim()]));
    const pricesBy = group(prices, (p) => p.restaurant_id);
    const hoursBy = group(hours, (h) => h.restaurant_id);
    const photoBy = new Map(photos.filter((p) => p.card_photo_url?.startsWith('http')).map((p) => [p.id, p]));
    const sinceBy = new Map(since.map((s) => [s.restaurant_id, s.selected_on]));

    const entries: SelectionEntry[] = members.map((r) => {
      const own = ownBy.get(r.id);
      const start = startBy.get(r.id);
      const ph = photoBy.get(r.id);
      return {
        r,
        kinds: (kindsBy.get(r.id) ?? []).sort((a, b) => a.position - b.position).map((l) => l.selection_categories),
        // The app's rule: an approved text of the venue's own wins; when it
        // equals the starting text, it is still ours.
        text: own ?? start ?? null,
        venueAuthored: !!own && own !== start,
        menus: (pricesBy.get(r.id) ?? []).map((p) => ({ kind: p.kind, name: p.menu_name, amount: Number(p.amount), currency: p.currency, courses: p.courses })),
        hours: (hoursBy.get(r.id) ?? []).map((h) => ({ weekday: h.weekday, opens: h.opens_at, closes: h.closes_at })),
        photo: ph ? { url: ph.card_photo_url!, focusX: ph.card_focus_x ?? 0.5, focusY: ph.card_focus_y ?? 0.5 } : null,
        selectedOn: sinceBy.get(r.id) ?? '1970-01-01',
        street: streetOf(r.address),
        citySlug: slugify(r.city ?? 'elsewhere'),
      };
    });

    const byCity = group(entries.filter((e) => e.r.city), (e) => e.r.city!);
    const cities: SelectionCity[] = [...byCity.entries()]
      .map(([name, list]) => ({ name, slug: slugify(name), country: list[0].r.country, entries: list.sort((a, b) => a.r.name.localeCompare(b.r.name)) }))
      .sort((a, b) => b.entries.length - a.entries.length || a.name.localeCompare(b.name));
    return { entries, cities, kinds: kinds.map((k) => ({ slug: k.slug, name: k.name })) };
  })();
  return cache;
}

/** The public storage photo at a size for its slot (the app's render
 *  endpoint variant), never the original. */
export function photoAt(url: string, longEdge: number): string {
  const m = /^(https:\/\/[^/]+\/storage\/v1)\/object\/public\/([^?#]+)$/.exec(url);
  return m ? `${m[1]}/render/image/public/${m[2]}?width=${longEdge}&height=${longEdge}&resize=contain` : url;
}
