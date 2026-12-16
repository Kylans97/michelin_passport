// A venue's standing invite link on the website, as the app's
// VenueInviteScreen and InviteLinkRepository (20261101750000): one link per
// venue, the same for every manager, speaking for the venue and never for
// whoever shares it. get_venue_invite_link reads it with the follow count
// (null under 5, never who); create_venue_invite_link makes it the first
// time, or a new one that stops the old. Both check
// is_active_venue_manager() themselves.
import qrcode from 'qrcode-generator';
import { supabase } from './client';
import type { VenueType } from './venues';

export interface VenueLink {
  token: string | null;
  code: string | null;
  createdAt: string | null;
  followedCount: number | null;
  followedSince: string | null;
}

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/** The link's address, as inviteLinkUrl in the app. */
export const linkUrl = (token: string) => `https://mantelier.app/i/${token}`;

/** "ABCD EFGH", as the app shows the eight-character code. */
export const displayCode = (code: string | null) => (code && code.length === 8 ? `${code.slice(0, 4)} ${code.slice(4)}` : code);

/** inviteDate: "16 December 2026", in the viewer's own time. */
export function inviteDate(iso: string): string {
  const d = new Date(iso);
  return `${d.getDate()} ${MONTHS[d.getMonth()]} ${d.getFullYear()}`;
}

/** The hub's one line (VenueInviteLink.summary). */
export function inviteSummary(l: VenueLink): string {
  if (!l.followedSince) return 'Not shared yet';
  if (l.followedCount == null) return 'Fewer than 5 followed so far';
  return `${l.followedCount} followed through your link`;
}

/** What the shared text says (venueShareMessage): the venue, never the sender. */
export const shareMessage = (venueName: string, url: string) => `${venueName} invited you to follow them on Mantelier.\n${url}`;

export async function loadVenueLink(type: VenueType, id: string): Promise<VenueLink> {
  const { data, error } = await supabase().rpc('get_venue_invite_link', { p_venue_type: type, p_venue_id: id });
  if (error) throw error;
  const r = (data as Record<string, unknown>[])[0] ?? {};
  return {
    token: (r.token as string) ?? null,
    code: (r.code as string) ?? null,
    createdAt: (r.created_at as string) ?? null,
    followedCount: r.followed_count == null ? null : Number(r.followed_count),
    followedSince: (r.followed_since as string) ?? null,
  };
}

/** The open link, made the first time; replace stops it and makes a new one. */
export async function createVenueLink(type: VenueType, id: string, replace = false): Promise<void> {
  const { error } = await supabase().rpc('create_venue_invite_link', { p_venue_type: type, p_venue_id: id, p_replace: replace });
  if (error) throw error;
}

// ── The QR code: the app's deep green on its warm white ──

const DEEP_GREEN = '#16302A';
const WARM_WHITE = '#FAF7F0';

function matrix(url: string): boolean[][] {
  // Error correction L and automatic size, as qr_flutter's defaults.
  const qr = qrcode(0, 'L');
  qr.addData(url);
  qr.make();
  const n = qr.getModuleCount();
  return Array.from({ length: n }, (_, r) => Array.from({ length: n }, (_, c) => qr.isDark(r, c)));
}

/** The code on the page, as an SVG with no quiet zone of its own. */
export function qrSvg(url: string): SVGSVGElement {
  const m = matrix(url);
  const n = m.length;
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('viewBox', `0 0 ${n} ${n}`);
  svg.setAttribute('shape-rendering', 'crispEdges');
  svg.setAttribute('role', 'img');
  svg.setAttribute('aria-label', 'QR code for the link');
  let d = '';
  m.forEach((row, r) => row.forEach((dark, c) => { if (dark) d += `M${c} ${r}h1v1h-1z`; }));
  const path = document.createElementNS(ns, 'path');
  path.setAttribute('d', d);
  path.setAttribute('fill', DEEP_GREEN);
  svg.append(path);
  return svg;
}

/** The app's print-ready PNG: 1200 px square on warm white, with a
 *  120 px quiet zone so a scanner finds the edges on a menu or a card. */
export function qrPng(url: string): Promise<Blob> {
  const side = 1200;
  const margin = 120;
  const m = matrix(url);
  const n = m.length;
  const canvas = document.createElement('canvas');
  canvas.width = side;
  canvas.height = side;
  const ctx = canvas.getContext('2d')!;
  ctx.fillStyle = WARM_WHITE;
  ctx.fillRect(0, 0, side, side);
  const cell = (side - 2 * margin) / n;
  ctx.fillStyle = DEEP_GREEN;
  m.forEach((row, r) => row.forEach((dark, c) => {
    // Whole pixels on both edges, so neighbouring modules leave no seams.
    if (!dark) return;
    const x0 = Math.round(margin + c * cell);
    const y0 = Math.round(margin + r * cell);
    ctx.fillRect(x0, y0, Math.round(margin + (c + 1) * cell) - x0, Math.round(margin + (r + 1) * cell) - y0);
  }));
  return new Promise((resolve, reject) => canvas.toBlob((b) => (b ? resolve(b) : reject(new Error('Could not make the QR code. Try again.'))), 'image/png'));
}
