// The member's own profile and settings on the website, phase 2 of
// docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md (product owner, 2026-12-16:
// "Build phase 2"). The same columns, buckets and calls as the app's
// ProfileRepository, MemberSocialRepository, TwoStepRepository,
// AuthRepository.changePassword and AccountDeletionRepository. RLS keeps
// every write to the member's own row; the database's checks are the
// authority on formats, the messages here only say so first.
import { supabase } from './client';

const db = () => supabase();
async function uid(): Promise<string> {
  const { data } = await db().auth.getUser();
  if (!data.user) throw new Error('Please sign in and try again.');
  return data.user.id;
}

// ── Labels (member_social_repository.dart), keys are the database's ──

export const HERE_FOR: [string, string][] = [
  ['discover_restaurants', 'Discovering restaurants'],
  ['events', 'Gastronomy events'],
  ['meet_diners', 'Meeting fellow diners'],
  ['keep_record', 'Keeping a record'],
  ['plan_travel', 'Planning travel'],
];
export const INTERESTS: [string, string][] = [
  ['fine_dining', 'Fine dining'], ['wine', 'Wine'], ['chefs', 'Chefs'], ['front_of_house', 'Front of house'],
  ['private_dining', 'Private dining'], ['creative', 'Creative'], ['farm_to_table', 'Farm to table'], ['organic_food', 'Organic food'],
  ['food_concepts', 'Food concepts'], ['pastry', 'Pastry & desserts'], ['cocktails', 'Cocktails'], ['coffee_lover', 'Coffee lover'],
  ['events', 'Events'], ['hotels', 'Hotels'], ['travel', 'Travel'], ['community', 'Community'],
];
export const LIMITS = { bio: 160, occupation: 60, livesIn: 60, nationality: 40, wine: 120 };

export interface Profile {
  id: string; displayName: string; username: string; avatarPath: string | null; homeCountry: string | null;
  bio: string; occupation: string; hereFor: string[]; interests: string[]; livesIn: string; nationality: string;
  cuisines: string[]; instagram: string; tiktok: string; youtube: string;
  favouriteRestaurantId: string | null; favouriteHotelId: string | null; favouriteWine: string;
  discoverable: boolean; cellarShared: boolean;
  birthDate: string | null; birthdayGreeting: boolean;
}

export async function loadProfile(): Promise<Profile> {
  const id = await uid();
  const [{ data: p, error }, { data: priv }] = await Promise.all([
    db().from('profiles').select(
      'display_name, username, avatar_path, home_country_code, bio, occupation, here_for, interests, lives_in, nationality, cuisine_families, ' +
      'instagram_handle, tiktok_handle, youtube_handle, favourite_restaurant_id, favourite_hotel_id, favourite_wine, is_discoverable, cellar_shared',
    ).eq('id', id).single(),
    db().from('profile_private').select('birth_date, birthday_greeting').eq('user_id', id).maybeSingle(),
  ]);
  if (error) throw error;
  const r = p as unknown as Record<string, unknown>;
  const s = (k: string) => (r[k] as string | null) ?? '';
  const arr = (k: string) => ((r[k] as string[] | null) ?? []);
  const known = (k: string, list: [string, string][]) => arr(k).filter((x) => list.some(([key]) => key === x));
  return {
    id, displayName: s('display_name'), username: s('username'), avatarPath: (r.avatar_path as string) ?? null,
    homeCountry: (r.home_country_code as string) ?? null, bio: s('bio'), occupation: s('occupation'),
    hereFor: known('here_for', HERE_FOR), interests: known('interests', INTERESTS), livesIn: s('lives_in'), nationality: s('nationality'),
    cuisines: arr('cuisine_families'), instagram: s('instagram_handle'), tiktok: s('tiktok_handle'), youtube: s('youtube_handle'),
    favouriteRestaurantId: (r.favourite_restaurant_id as string) ?? null, favouriteHotelId: (r.favourite_hotel_id as string) ?? null,
    favouriteWine: s('favourite_wine'), discoverable: r.is_discoverable !== false, cellarShared: r.cellar_shared !== false,
    birthDate: (priv as { birth_date: string | null } | null)?.birth_date ?? null,
    birthdayGreeting: (priv as { birthday_greeting: boolean } | null)?.birthday_greeting ?? true,
  };
}

/** "Stamps for restaurants only" (profiles.passport_restaurants_only,
 *  20261102490000). Null before that migration: the setting stays hidden. */
export async function loadRestaurantsOnly(): Promise<boolean | null> {
  const { data, error } = await db().from('profiles').select('passport_restaurants_only').eq('id', await uid()).maybeSingle();
  if (error || !data) return null;
  return (data as { passport_restaurants_only: boolean }).passport_restaurants_only === true;
}

/** One update of the member's own row. A taken or malformed username
 *  comes back as the app's message. */
export async function saveProfile(fields: Record<string, unknown>): Promise<void> {
  const { error } = await db().from('profiles').update(fields).eq('id', await uid());
  if (error) {
    if (error.code === '23505') throw new Error('That username is already taken.');
    if (error.code === '23514') throw new Error('Something here isn’t in the right form. Please check it.');
    throw new Error('Could not save changes. Please try again.');
  }
}

export async function saveBirthday(birthDate: string | null, greeting: boolean): Promise<void> {
  const { error } = await db().from('profile_private').upsert({ user_id: await uid(), birth_date: birthDate, birthday_greeting: greeting, updated_at: new Date().toISOString() });
  if (error) throw new Error('Could not save changes. Please try again.');
}

export async function cuisineFamilies(): Promise<{ slug: string; name: string }[]> {
  const { data, error } = await db().from('cuisine_families').select('slug, name').order('display_order');
  if (error) throw error;
  return data as { slug: string; name: string }[];
}

export async function countries(): Promise<{ code: string; name: string }[]> {
  const { data, error } = await db().from('countries').select('country_code, name').order('name');
  if (error) throw error;
  return (data as { country_code: string; name: string }[]).map((c) => ({ code: c.country_code, name: c.name }));
}

/** The name of a favourite restaurant or hotel, for the form. */
export async function venueName(table: 'restaurants_full' | 'hotels_full', id: string | null): Promise<string | null> {
  if (!id) return null;
  const { data } = await db().from(table).select('name, city_name').eq('id', id).maybeSingle();
  const r = data as { name: string; city_name: string | null } | null;
  return r ? [r.name, r.city_name].filter(Boolean).join(', ') : null;
}

// ── Handles: what a member pastes becomes the stored form ──

function handleFrom(input: string, hosts: string[]): string {
  let v = input.trim();
  try {
    if (/^https?:\/\//i.test(v) || hosts.some((h) => v.toLowerCase().startsWith(h))) {
      const u = new URL(/^https?:/i.test(v) ? v : `https://${v}`);
      if (hosts.some((h) => u.hostname.toLowerCase() === h || u.hostname.toLowerCase() === `www.${h}`)) {
        v = u.pathname.split('/').filter(Boolean)[0] ?? '';
      }
    }
  } catch { /* not a link */ }
  return v.replace(/^@/, '').toLowerCase();
}

export const CHANNELS = {
  instagram: { label: 'Instagram', hosts: ['instagram.com'], re: /^[a-z0-9._]{1,30}$/, problem: 'Use your Instagram name: up to 30 letters, numbers, dots and underscores.' },
  tiktok: { label: 'TikTok', hosts: ['tiktok.com'], re: /^[a-z0-9._]{2,24}$/, problem: 'Use your TikTok name: 2 to 24 letters, numbers, dots and underscores.' },
  youtube: { label: 'YouTube', hosts: ['youtube.com'], re: /^[a-z0-9._-]{3,30}$/, problem: 'Use your YouTube handle: 3 to 30 letters, numbers, dots, dashes and underscores.' },
} as const;
export type Channel = keyof typeof CHANNELS;

/** The handle to store, null for empty, or an error message. */
export function channelValue(kind: Channel, input: string): { value: string | null } | { problem: string } {
  if (!input.trim()) return { value: null };
  const c = CHANNELS[kind];
  const v = handleFrom(input, [...c.hosts]);
  return c.re.test(v) ? { value: v } : { problem: c.problem };
}

// ── Profile photo (ProfileRepository.replaceAvatar) ──

const AVATAR_BUCKET = 'profile-photos';
const AVATAR_EDGE = 1024;

/** A signed link to the member's own photo, small. */
export async function avatarUrl(path: string | null): Promise<string | null> {
  if (!path) return null;
  const { data } = await db().storage.from(AVATAR_BUCKET).createSignedUrl(path, 3600);
  return data?.signedUrl ?? null;
}

/** Re-encoded in the browser (at most 1024 px, JPEG, no metadata), the
 *  new object first, then the row, then the old object removed. */
export async function replaceAvatar(file: File, currentPath: string | null): Promise<string> {
  const id = await uid();
  let bitmap: ImageBitmap;
  try { bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' }); } catch { throw new Error('This file could not be read as a photo.'); }
  const scale = Math.min(1, AVATAR_EDGE / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  const ctx = canvas.getContext('2d')!;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  const blob = await new Promise<Blob>((res, rej) => canvas.toBlob((b) => (b ? res(b) : rej(new Error('Could not update your photo. Please try again.'))), 'image/jpeg', 0.86));
  const r = new Uint32Array(1);
  crypto.getRandomValues(r);
  const path = `${id}/${Date.now() * 1000}_${r[0]}.jpg`;
  const up = await db().storage.from(AVATAR_BUCKET).upload(path, blob, { contentType: 'image/jpeg', upsert: false });
  if (up.error) throw new Error('Could not update your photo. Please try again.');
  const { error } = await db().from('profiles').update({ avatar_path: path }).eq('id', id);
  if (error) {
    await db().storage.from(AVATAR_BUCKET).remove([path]).catch(() => {});
    throw new Error('Could not update your photo. Please try again.');
  }
  if (currentPath) await db().storage.from(AVATAR_BUCKET).remove([currentPath]).catch(() => {});
  return path;
}

export async function removeAvatar(currentPath: string): Promise<void> {
  const { error } = await db().from('profiles').update({ avatar_path: null }).eq('id', await uid());
  if (error) throw new Error('Could not remove your photo. Please try again.');
  await db().storage.from(AVATAR_BUCKET).remove([currentPath]).catch(() => {});
}

// ── Password (AuthRepository.changePassword) ──

/** The current password is checked first by signing in with it (GoTrue
 *  has no other check), then the new one is set and every other session
 *  is signed out; this one stays. */
export async function changePassword(current: string, next: string): Promise<void> {
  const { data } = await db().auth.getUser();
  const email = data.user?.email;
  if (!email) throw new Error('You need to be signed in to change your password.');
  const check = await db().auth.signInWithPassword({ email, password: current });
  if (check.error) throw new Error('Current password is incorrect.');
  const { error } = await db().auth.updateUser({ password: next });
  if (error) throw new Error(error.message && error.message.length < 160 ? error.message : 'Something went wrong. Please try again.');
  await db().auth.signOut({ scope: 'others' });
}

/** Whether the account has a password at all (Apple and email-code
 *  accounts may not). */
export async function hasPassword(): Promise<boolean> {
  const { data } = await db().auth.getUser();
  return !!data.user?.identities?.some((i) => i.provider === 'email');
}

// ── Two-step sign-in (TwoStepRepository) ──

export interface Factor { id: string; name: string; addedAt: string }
export const digits = (code: string) => code.replace(/\D/g, '');

export async function factors(): Promise<Factor[]> {
  const { data, error } = await db().auth.mfa.listFactors();
  if (error) throw error;
  return (data.totp ?? []).map((f) => ({ id: f.id, name: f.friendly_name ?? 'Authenticator', addedAt: f.created_at }))
    .sort((a, b) => a.addedAt.localeCompare(b.addedAt));
}

/** A new authenticator: unfinished ones are cleared first, and each gets
 *  its own name, as Supabase requires. */
export async function startFactor(): Promise<{ id: string; uri: string; secret: string; qr: string }> {
  const { data: list } = await db().auth.mfa.listFactors();
  for (const f of list?.all ?? []) if (f.status !== 'verified') await db().auth.mfa.unenroll({ factorId: f.id });
  const taken = new Set((list?.all ?? []).map((f) => f.friendly_name));
  let name = 'Authenticator';
  for (let i = 2; taken.has(name); i++) name = `Authenticator ${i}`;
  const { data, error } = await db().auth.mfa.enroll({ factorType: 'totp', issuer: 'Mantelier', friendlyName: name });
  if (error) throw new Error('Something went wrong. Please try again.');
  return { id: data.id, uri: data.totp.uri, secret: data.totp.secret, qr: data.totp.qr_code };
}

export async function confirmFactor(factorId: string, code: string): Promise<void> {
  const { error } = await db().auth.mfa.challengeAndVerify({ factorId, code: digits(code) });
  if (error) throw new Error('That code didn’t match. Try the newest one.');
}

/** A code from any authenticator confirms it is the member, then the
 *  chosen one is removed. */
export async function removeFactor(factorId: string, code: string): Promise<void> {
  const linked = await factors();
  let ok = false;
  for (const f of linked) {
    const { error } = await db().auth.mfa.challengeAndVerify({ factorId: f.id, code: digits(code) });
    if (!error) { ok = true; break; }
  }
  if (!ok) throw new Error('That code didn’t match. Try the newest one.');
  const { error } = await db().auth.mfa.unenroll({ factorId });
  if (error) throw new Error('Could not remove. Please try again.');
}

// ── Delete account (AccountDeletionRepository) ──

export async function deleteAccount(): Promise<void> {
  const { error } = await db().functions.invoke('delete-account');
  if (error) throw new Error('Could not delete your account. Please try again.');
  await db().auth.signOut().catch(() => {});
}
