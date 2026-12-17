// The wine atlas on the public site: the regions, grapes and names on a
// wine list that the app's globe shows in My Map (wine_atlas_repository
// .dart, wine_region_sheet.dart, lib/models/wine_atlas.dart). Published
// rows only, through RLS; every text is the atlas's own.
import { selectAll } from './supabase';
import { slugify } from './news';

export interface RegionGrape {
  grapeId: string;
  order: number;
  /** The region's own words for the grape, as RegionGrape.lead in the app. */
  lead: string | null;
  /** What follows the lead, as RegionGrape.detail. */
  detail: string | null;
}

export interface WineRegion {
  id: string;
  slug: string;
  name: string;
  aliases: string[];
  country: string | null;
  countryCode: string | null;
  summary: string | null;
  red: { body: number; acidity: number | null; tannin: number | null } | null;
  pairing: string | null;
  labelNote: string | null;
  grapes: (RegionGrape & { name: string; slug: string })[];
  appellations: { name: string; colour: string | null; note: string | null }[];
}

export interface Grape {
  id: string;
  slug: string;
  name: string;
  aliases: string[];
  colour: string;
  summary: string | null;
  tastes: string[];
  agedNote: string | null;
  body: number | null;
  acidity: number | null;
  tannin: number | null;
  similarId: string | null;
  similarNote: string | null;
  regions: { id: string; slug: string; name: string; country: string | null; lead: string | null }[];
}

export interface Atlas {
  regions: WineRegion[];
  grapes: Grape[];
  regionById: Map<string, WineRegion>;
  grapeById: Map<string, Grape>;
}

const text = (v: string | null | undefined) => (v?.trim() ? v.trim() : null);

/** RegionGrape.lead and .detail, word for word. */
function leadAndDetail(l: { local_note: string | null; local_name: string | null; role_note: string | null; taste_note: string | null }) {
  const localNote = text(l.local_note), localName = text(l.local_name), role = text(l.role_note), taste = text(l.taste_note);
  if (!localName && !role && !taste) return { lead: localNote, detail: null };
  const lead = taste ?? (localName ? `Called ${localName} here.` : role);
  const parts = [taste && localName ? `Called ${localName} here.` : null, lead !== role ? role : null].filter(Boolean);
  return { lead, detail: parts.length ? parts.join(' ') : null };
}

export const bodyWord = (v: number) => (v <= 2 ? 'light' : v === 3 ? 'medium' : 'full');
export const acidityWord = (v: number) => (v <= 2 ? 'soft' : v === 3 ? 'balanced' : 'fresh');
export const tanninWord = (v: number) => (v <= 2 ? 'soft' : v === 3 ? 'medium' : 'firm');
export const COLOUR_LABEL: Record<string, string> = { red: 'Red', white: 'White', rose: 'Rosé', 'rosé': 'Rosé' };

let cache: Promise<Atlas> | null = null;

export function loadAtlas(): Promise<Atlas> {
  cache ??= (async () => {
    const [regionRows, grapeRows, links, appellations] = await Promise.all([
      selectAll<{
        id: string; region_code: string; name: string; aliases: string[] | null; country_code: string | null; summary: string | null;
        red_body: number | null; red_acidity: number | null; red_tannin: number | null; pairing: string | null; label_note: string | null;
        countries: { name: string } | null;
      }>('wine_regions', 'select=id,region_code,name,aliases,country_code,summary,red_body,red_acidity,red_tannin,pairing,label_note,countries(name)&order=region_code'),
      selectAll<{
        id: string; grape_code: string; name: string; aliases: string[] | null; colour: string; summary: string | null; tastes: string[] | null;
        aged_note: string | null; body: number | null; acidity: number | null; tannin: number | null; similar_grape_id: string | null; similar_note: string | null;
      }>('grapes', 'select=id,grape_code,name,aliases,colour,summary,tastes,aged_note,body,acidity,tannin,similar_grape_id,similar_note&order=grape_code'),
      selectAll<{ region_id: string; grape_id: string; local_note: string | null; local_name: string | null; role_note: string | null; taste_note: string | null; display_order: number | null }>(
        'wine_region_grapes', 'select=region_id,grape_id,local_note,local_name,role_note,taste_note,display_order&order=region_id,display_order,grape_id'),
      selectAll<{ name: string; region_id: string; colour: string | null; note: string | null; display_order: number | null }>(
        'wine_appellations', 'select=name,region_id,colour,note,display_order&order=region_id,display_order,name'),
    ]);

    const grapes: Grape[] = grapeRows.map((g) => ({
      id: g.id, slug: '', name: g.name, aliases: g.aliases ?? [], colour: g.colour, summary: text(g.summary),
      tastes: g.tastes ?? [], agedNote: text(g.aged_note), body: g.body, acidity: g.acidity, tannin: g.tannin,
      similarId: g.similar_grape_id, similarNote: text(g.similar_note), regions: [],
    }));
    const regions: WineRegion[] = regionRows.map((r) => ({
      id: r.id, slug: '', name: r.name, aliases: r.aliases ?? [], country: r.countries?.name ?? null, countryCode: r.country_code,
      summary: text(r.summary),
      red: r.red_body !== null ? { body: r.red_body, acidity: r.red_acidity, tannin: r.red_tannin } : null,
      pairing: text(r.pairing), labelNote: text(r.label_note), grapes: [], appellations: [],
    }));

    // Addresses: the name, with the country added to every clash.
    const slugs = <T extends { slug: string; name: string }>(items: T[], extra: (t: T) => string) => {
      const counts = new Map<string, number>();
      for (const t of items) counts.set(slugify(t.name), (counts.get(slugify(t.name)) ?? 0) + 1);
      for (const t of items) t.slug = counts.get(slugify(t.name))! > 1 ? slugify(`${t.name} ${extra(t)}`) : slugify(t.name);
      if (new Set(items.map((t) => t.slug)).size !== items.length) throw new Error('Two atlas entries share one address.');
    };
    slugs(regions, (r) => r.countryCode ?? r.id.slice(0, 6));
    slugs(grapes, (g) => g.colour);
    // "grapes" is the grape pages' own folder.
    for (const r of regions) if (r.slug === 'grapes') r.slug = 'grapes-region';

    const regionById = new Map(regions.map((r) => [r.id, r]));
    const grapeById = new Map(grapes.map((g) => [g.id, g]));
    for (const l of links) {
      const region = regionById.get(l.region_id), grape = grapeById.get(l.grape_id);
      if (!region || !grape) continue;
      const { lead, detail } = leadAndDetail(l);
      region.grapes.push({ grapeId: grape.id, order: l.display_order ?? 0, lead, detail, name: grape.name, slug: grape.slug });
      grape.regions.push({ id: region.id, slug: region.slug, name: region.name, country: region.country, lead });
    }
    for (const r of regions) r.grapes.sort((a, b) => a.order - b.order);
    for (const g of grapes) g.regions.sort((a, b) => a.name.localeCompare(b.name));
    for (const a of appellations) regionById.get(a.region_id)?.appellations.push({ name: a.name, colour: a.colour, note: text(a.note) });

    return { regions, grapes, regionById, grapeById };
  })();
  return cache;
}
