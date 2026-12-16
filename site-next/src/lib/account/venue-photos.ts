// A venue's photos on the website (phase 4 of
// docs/Architecture/WEB_VENUE_TOOLS_PLAN.md). The browser does the work
// the app does on the phone, with the same numbers and the same messages:
//
//   lib/data/services/venue_photo_pipeline.dart   checks, compression, pHash
//   lib/data/repositories/venue_photo_submission_repository.dart
//   lib/core/constants/venue_photo_submission_limits.dart
//   lib/models/photo_framing.dart, core/widgets/framed_image.dart
//
// Nothing here decides who may upload or edit: the storage policy and the
// insert policy on venue_photo_submissions check is_active_venue_manager(),
// as do reorder_venue_photos, set_venue_photo_framing and
// set_venue_card_photo. An original never leaves the browser: only the
// re-encoded photo (at most 2560 px on its long edge, no metadata) is sent.
import { supabase } from './client';
import type { VenueType } from './venues';

const db = () => supabase();

// ── Limits (venue_photo_submission_limits.dart) ──

export const MAX_BYTES = 5 * 1024 * 1024;
export const MIN_SHORT_SIDE = 1200;
export const MAX_LONG_EDGE = 2560;
export const MIN_RATIO = 4 / 3;
export const MAX_RATIO = 16 / 9;
export const MAX_PHOTOS = 5;
export const BUCKET = 'venue-photo-submissions';

// ── Framing (photo_framing.dart) ──

export interface Framing { focusX: number; focusY: number; zoom: number }
export const MIN_ZOOM = 1;
export const MAX_ZOOM = 4;
export const CENTER: Framing = { focusX: 0.5, focusY: 0.5, zoom: 1 };
/** A chef's photo untouched sits high, so a face clears the status bar. */
export const CHEF_DEFAULT: Framing = { focusX: 0.5, focusY: 0.1, zoom: 1 };
export const CHEF_CARD_DEFAULT: Framing = { focusX: 0.5, focusY: 0.35, zoom: 1 };

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
export const clamped = (f: Framing): Framing => ({
  focusX: clamp(f.focusX, 0, 1), focusY: clamp(f.focusY, 0, 1), zoom: clamp(f.zoom, MIN_ZOOM, MAX_ZOOM),
});
export const sameFraming = (a: Framing, b: Framing) => a.focusX === b.focusX && a.focusY === b.focusY && a.zoom === b.zoom;
const isCentered = (f: Framing) => sameFraming(f, CENTER);
/** What a chef's header shows (forChef) and what is stored back (storedForChef). */
export const forChef = (f: Framing) => (isCentered(f) ? CHEF_DEFAULT : f);
export const storedForChef = (f: Framing) => (sameFraming(f, CHEF_DEFAULT) ? CENTER : f);
export const forChefCard = (f: Framing) => (isCentered(f) ? CHEF_CARD_DEFAULT : f);
export const storedForChefCard = (f: Framing) => (sameFraming(f, CHEF_CARD_DEFAULT) ? CENTER : f);

function framingFrom(row: Record<string, unknown>, prefix = ''): Framing {
  const n = (k: string, d: number) => (typeof row[`${prefix}${k}`] === 'number' ? (row[`${prefix}${k}`] as number) : d);
  return clamped({ focusX: n('focus_x', 0.5), focusY: n('focus_y', 0.5), zoom: n('zoom', 1) });
}

/** FramedImage: cover-fit, the focus point at the same fraction of the box,
 *  zoomed around that point. The box must clip (overflow hidden). */
export function applyFraming(img: HTMLImageElement, f: Framing): void {
  const pos = `${f.focusX * 100}% ${f.focusY * 100}%`;
  img.style.objectFit = 'cover';
  img.style.objectPosition = pos;
  img.style.transformOrigin = pos;
  img.style.transform = f.zoom === 1 ? '' : `scale(${f.zoom})`;
}

// ── Sized variants (app_network_image.dart storageVariantUrl) ──

const VARIANT_SIZES = [256, 512, 768, 1024, 1536, 2048];
const PUBLIC_OBJECT = /^(https?:\/\/[^/]+\/storage\/v1)\/object\/public\/([^?#]+)$/;

/** A public Storage photo at a size that fits the slot, never the original
 *  for a thumbnail. Long edge of the slot in CSS pixels; other URLs pass
 *  through unchanged. */
export function variantUrl(url: string, slotLongEdge: number, zoom = 1): string {
  const m = PUBLIC_OBJECT.exec(url);
  if (!m) return url;
  const want = slotLongEdge * Math.min(window.devicePixelRatio || 2, 3) * zoom * (4 / 3);
  const size = VARIANT_SIZES.find((s) => s >= want) ?? VARIANT_SIZES[VARIANT_SIZES.length - 1];
  return `${m[1]}/render/image/public/${m[2]}?width=${size}&height=${size}&resize=contain`;
}

// ── Layer 1: checks (validateVenuePhoto), in the app's order ──

export type Checked = { ok: true; bitmap: ImageBitmap; isPng: boolean } | { ok: false; message: string };

/** The first four bytes say what a file is, as the app's decoder sniffing
 *  does; the name and the browser's type are not trusted. */
async function sniff(file: Blob): Promise<'jpeg' | 'png' | null> {
  const b = new Uint8Array(await file.slice(0, 8).arrayBuffer());
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'jpeg';
  if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return 'png';
  return null;
}

export async function checkPhoto(file: File): Promise<Checked> {
  if (file.size > MAX_BYTES) {
    return { ok: false, message: `This photo is larger than ${(MAX_BYTES / (1024 * 1024)).toFixed(0)} MB. Please choose a smaller file.` };
  }
  const kind = await sniff(file).catch(() => null);
  if (!kind) return { ok: false, message: 'Only JPEG and PNG photos are accepted.' };
  let bitmap: ImageBitmap;
  try {
    // The camera's orientation is turned into the pixels, as the app's
    // decoder does, so a portrait photo is measured as a portrait.
    bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' });
  } catch {
    return { ok: false, message: 'This file could not be read as a photo.' };
  }
  const short = Math.min(bitmap.width, bitmap.height);
  const long = Math.max(bitmap.width, bitmap.height);
  if (short < MIN_SHORT_SIDE) {
    bitmap.close();
    return { ok: false, message: `This photo is too small. The shorter side must be at least ${MIN_SHORT_SIDE} pixels (this one is ${short}).` };
  }
  const ratio = long / short;
  if (ratio < MIN_RATIO || ratio > MAX_RATIO) {
    bitmap.close();
    return { ok: false, message: 'This photo’s proportions don’t fit. Please use something between a 3:4 portrait and a 16:9 landscape shot, not a banner or a screenshot.' };
  }
  return { ok: true, bitmap, isPng: kind === 'png' };
}

// ── Layer 1: re-encode (prepareVenuePhoto) ──

export interface Prepared { blob: Blob; isPng: boolean }

function encode(bitmap: ImageBitmap, longEdge: number, type: 'image/png' | 'image/jpeg', quality: number): Promise<Blob> {
  const long = Math.max(bitmap.width, bitmap.height);
  const scale = Math.min(1, longEdge / long);
  // copyResize's own rounding: the long side exactly, the other rounded.
  const w = bitmap.width >= bitmap.height ? Math.min(bitmap.width, longEdge) : Math.round(bitmap.width * scale);
  const h = bitmap.width >= bitmap.height ? Math.round(bitmap.height * scale) : Math.min(bitmap.height, longEdge);
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d')!;
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(bitmap, 0, 0, w, h);
  return new Promise((resolve, reject) =>
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error('Could not prepare this photo.'))), type, quality));
}

/** Freshly encoded, so no metadata (GPS above all) survives: JPEG stays
 *  JPEG at quality 92, PNG stays PNG, at most 2560 px on the long edge and
 *  at most 5 MB. Too big still: the long edge steps down 15% at a time,
 *  never below a 1200 px short side; a PNG that cannot fit there becomes a
 *  JPEG at 85. */
export async function preparePhoto(bitmap: ImageBitmap, isPng: boolean): Promise<Prepared> {
  const long = Math.max(bitmap.width, bitmap.height);
  const short = Math.min(bitmap.width, bitmap.height);
  const minLongEdge = Math.min(long, Math.ceil((MIN_SHORT_SIDE * long) / short));
  let longEdge = Math.min(long, MAX_LONG_EDGE);
  for (;;) {
    const blob = await encode(bitmap, longEdge, isPng ? 'image/png' : 'image/jpeg', 0.92);
    if (blob.size <= MAX_BYTES) return { blob, isPng };
    if (longEdge === minLongEdge) break;
    longEdge = Math.max(Math.floor(longEdge * 0.85), minLongEdge);
  }
  return { blob: await encode(bitmap, minLongEdge, 'image/jpeg', 0.85), isPng: false };
}

// ── Layer 2: perceptual hash (computeVenuePhotoHash) ──
//
// The same steps and the same integer truncation as the app's `image`
// package (4.9.2): luminance 0.299 R + 0.587 G + 0.114 B truncated to a
// byte, a box-average resize to 32 × 32 truncated to a byte, a 2D DCT-II,
// the top-left 8 × 8 block thresholded against its mean without the DC
// term. 64 characters of 0 and 1, Postgres bit(64) text. The server flags
// a photo within 10 bits of another (enforce_photo_duplicate_check), so a
// small difference between the browser's and the app's JPEG decoder does
// not matter; the algorithm itself must not differ.

const DCT = 32;
const BLOCK = 8;

/** The hash of pixels in RGBA order (ImageData.data). */
export function phashOf(rgba: Uint8ClampedArray, width: number, height: number): string {
  const gray = new Uint8Array(width * height);
  for (let i = 0, p = 0; i < gray.length; i++, p += 4) {
    gray[i] = Math.min(255, Math.max(0, Math.trunc(0.299 * rgba[p] + 0.587 * rgba[p + 1] + 0.114 * rgba[p + 2])));
  }
  const dy = height / DCT;
  const dx = width / DCT;
  const small: number[][] = [];
  for (let y = 0; y < DCT; y++) {
    const ay1 = Math.trunc(y * dy);
    let ay2 = Math.trunc((y + 1) * dy);
    if (ay2 === ay1) ay2++;
    const row: number[] = [];
    for (let x = 0; x < DCT; x++) {
      const ax1 = Math.trunc(x * dx);
      let ax2 = Math.trunc((x + 1) * dx);
      if (ax2 === ax1) ax2++;
      let sum = 0;
      let n = 0;
      for (let sy = ay1; sy < ay2; sy++) {
        for (let sx = ax1; sx < ax2; sx++, n++) sum += gray[sy * width + sx];
      }
      row.push(Math.trunc(sum * (1 / n)));
    }
    small.push(row);
  }
  const cos = Array.from({ length: DCT }, (_, k) => Array.from({ length: DCT }, (_, i) => Math.cos((Math.PI / DCT) * (i + 0.5) * k)));
  const dct1 = (v: number[]) => cos.map((c) => { let s = 0; for (let i = 0; i < DCT; i++) s += v[i] * c[i]; return s; });
  const rows = small.map(dct1);
  const out: number[][] = Array.from({ length: DCT }, () => new Array<number>(DCT).fill(0));
  for (let col = 0; col < DCT; col++) {
    const c = dct1(rows.map((r) => r[col]));
    for (let r = 0; r < DCT; r++) out[r][col] = c[r];
  }
  const block: number[] = [];
  for (let y = 0; y < BLOCK; y++) for (let x = 0; x < BLOCK; x++) block.push(out[y][x]);
  const rest = block.slice(1);
  const mean = rest.reduce((a, b) => a + b, 0) / rest.length;
  return block.map((v) => (v > mean ? '1' : '0')).join('');
}

/** The hash of an encoded photo, read back the way the app hashes the
 *  bytes it is about to upload. Colour profiles are left alone, as the
 *  app's decoder ignores them. */
export async function phashOfBlob(blob: Blob): Promise<string> {
  const bitmap = await createImageBitmap(blob, { colorSpaceConversion: 'none', imageOrientation: 'from-image' });
  const canvas = document.createElement('canvas');
  canvas.width = bitmap.width;
  canvas.height = bitmap.height;
  const ctx = canvas.getContext('2d', { willReadFrequently: true })!;
  ctx.drawImage(bitmap, 0, 0);
  bitmap.close();
  return phashOf(ctx.getImageData(0, 0, canvas.width, canvas.height).data, canvas.width, canvas.height);
}

// ── Published photos and my submissions ──

const PUBLISHED_TABLE: Record<VenueType, string> = {
  restaurant: 'restaurant_photos', hotel: 'hotel_photos', private_chef: 'private_chef_photos', vineyard: 'vineyard_photos',
};
const VENUE_COLUMN: Record<VenueType, string> = {
  restaurant: 'restaurant_id', hotel: 'hotel_id', private_chef: 'private_chef_id', vineyard: 'vineyard_id',
};

export interface Published { id: string; imageUrl: string; displayOrder: number; framing: Framing; isCard: boolean; cardFraming: Framing }
export interface OpenSubmission { id: string; storagePath: string; status: 'pending' | 'rejected'; reviewNote: string | null }

export async function loadPublished(type: VenueType, id: string): Promise<Published[]> {
  const { data, error } = await db().from(PUBLISHED_TABLE[type])
    .select('id, image_url, display_order, focus_x, focus_y, zoom, is_card, card_focus_x, card_focus_y, card_zoom')
    .eq(VENUE_COLUMN[type], id)
    .order('display_order', { ascending: true });
  if (error) throw error;
  return (data ?? []).map((r: Record<string, unknown>) => ({
    id: r.id as string,
    imageUrl: r.image_url as string,
    displayOrder: (r.display_order as number) ?? 0,
    framing: framingFrom(r),
    isCard: r.is_card === true,
    cardFraming: framingFrom(r, 'card_'),
  }));
}

/** My own pending and rejected photos for this venue, newest first. */
export async function loadMyOpen(type: VenueType, id: string): Promise<OpenSubmission[]> {
  const { data: u } = await db().auth.getUser();
  if (!u.user) return [];
  const { data, error } = await db().from('venue_photo_submissions')
    .select('id, storage_path, status, review_note')
    .eq('user_id', u.user.id).eq('venue_type', type).eq('venue_id', id)
    .in('status', ['pending', 'rejected'])
    .order('submitted_at', { ascending: false });
  if (error) throw error;
  return (data ?? []).map((r: Record<string, unknown>) => ({
    id: r.id as string, storagePath: r.storage_path as string, status: r.status as 'pending' | 'rejected', reviewNote: r.review_note as string | null,
  }));
}

/** Signed links to my own private uploads, valid for an hour. */
export async function signedUrls(paths: string[]): Promise<Record<string, string>> {
  if (!paths.length) return {};
  const { data, error } = await db().storage.from(BUCKET).createSignedUrls(paths, 3600);
  if (error) throw error;
  const out: Record<string, string> = {};
  for (const s of data ?? []) if (s.path && s.signedUrl) out[s.path] = s.signedUrl;
  return out;
}

/** The photo the cards show today: the chosen one, else the cover. */
export const currentCardPhoto = (photos: Published[]) => photos.find((p) => p.isCard) ?? photos[0] ?? null;

export function photosSummary(published: Published[], open: OpenSubmission[]): string {
  const n = published.length;
  const waiting = open.filter((s) => s.status === 'pending').length;
  return [n === 0 ? 'No photos published yet' : n === 1 ? '1 photo' : `${n} photos`, waiting ? `${waiting} awaiting review` : null]
    .filter(Boolean).join(' · ');
}

// ── Writes ──

function uniqueName(): string {
  const r = new Uint32Array(1);
  crypto.getRandomValues(r);
  return `${Date.now() * 1000}_${r[0]}`;
}

async function upload(path: string, p: Prepared): Promise<void> {
  const { error } = await db().storage.from(BUCKET).upload(path, p.blob, { contentType: p.isPng ? 'image/png' : 'image/jpeg', upsert: false });
  if (error) throw new Error('Could not upload. Please try again.');
}

async function removeUpload(path: string): Promise<void> {
  // There is no delete policy on the bucket, as in the app: an object a
  // failed insert leaves behind cannot be removed by its sender. Tried
  // anyway, the same as the app's cleanup, and never allowed to hide the
  // real error.
  try { await db().storage.from(BUCKET).remove([path]); } catch { /* ignore */ }
}

/** The app's one translated conflict; anything else is a plain retry. */
function submissionError(e: { code?: string; message?: string } | null): Error {
  if (e?.code === '23505' && (e.message ?? '').includes('venue_photo_submissions_one_pending_replacement_uidx')) {
    return Object.assign(new Error('A replacement for this photo is already awaiting review. You can submit another once that one’s been decided.'), { permanent: true });
  }
  return new Error('Could not submit this photo.');
}

/** Prepare, hash, upload to the private bucket, then the submission row.
 *  The near-duplicate check runs inside the insert on the server. */
export async function submitPhoto(type: VenueType, id: string, bitmap: ImageBitmap, isPng: boolean, framing: Framing, replacesPhotoId: string | null): Promise<void> {
  const { data: u } = await db().auth.getUser();
  if (!u.user) throw Object.assign(new Error('Please sign in and try again.'), { permanent: true });
  const prepared = await preparePhoto(bitmap, isPng);
  const phash = await phashOfBlob(prepared.blob);
  const path = `${type}/${id}/${u.user.id}/${uniqueName()}.${prepared.isPng ? 'png' : 'jpg'}`;
  await upload(path, prepared);
  const row: Record<string, unknown> = {
    user_id: u.user.id, venue_type: type, venue_id: id, storage_path: path, phash,
    focus_x: framing.focusX, focus_y: framing.focusY, zoom: framing.zoom,
  };
  if (replacesPhotoId) row.replaces_photo_id = replacesPhotoId;
  const { error } = await db().from('venue_photo_submissions').insert(row);
  if (error) {
    await removeUpload(path);
    throw submissionError(error);
  }
}

/** The complete list of the venue's photo ids, in the new order. */
export async function reorder(type: VenueType, id: string, photoIds: string[]): Promise<void> {
  const { error } = await db().rpc('reorder_venue_photos', { p_venue_type: type, p_venue_id: id, p_photo_ids: photoIds });
  if (error) throw new Error('Could not reorder photos. Please try again.');
}

export async function setFraming(type: VenueType, photoId: string, f: Framing): Promise<void> {
  const { error } = await db().rpc('set_venue_photo_framing', {
    p_venue_type: type, p_photo_id: photoId, p_focus_x: f.focusX, p_focus_y: f.focusY, p_zoom: f.zoom,
  });
  if (error) throw new Error('Could not save. Please try again.');
}

/** A photo and its card crop, or null to follow the cover again. */
export async function setCardPhoto(type: VenueType, id: string, photoId: string | null, f: Framing = CENTER): Promise<void> {
  const { error } = await db().rpc('set_venue_card_photo', {
    p_venue_type: type, p_venue_id: id, p_photo_id: photoId,
    p_focus_x: photoId ? f.focusX : null, p_focus_y: photoId ? f.focusY : null, p_zoom: photoId ? f.zoom : null,
  });
  if (error) throw new Error('Could not save. Please try again.');
}

// ── Team portraits (venue_team_repository) ──

/** The same checks and re-encoding as a venue photo, then the private
 *  bucket under team_<role>_; the path travels on the team submission. */
export async function uploadTeamPortrait(type: VenueType, id: string, role: string, bitmap: ImageBitmap, isPng: boolean): Promise<string> {
  const { data: u } = await db().auth.getUser();
  if (!u.user) throw new Error('Please sign in and try again.');
  const prepared = await preparePhoto(bitmap, isPng);
  const path = `${type}/${id}/${u.user.id}/team_${role}_${uniqueName()}.${prepared.isPng ? 'png' : 'jpg'}`;
  await upload(path, prepared);
  return path;
}
export { removeUpload as discardUpload };
