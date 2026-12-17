// Together (WEB_MEMBER_TOOLS_PLAN.md phase 5), with the app's own calls:
// the friend profile's about, friends and travel plans
// (member_social_repository.dart, travel_plans_repository.dart), tips and
// going together, friends' activity (friend_activity_repository.dart),
// groups (group_repository.dart), challenges (challenge_repository.dart)
// and invite links (invite_link_repository.dart). Every rule lives on the
// server: RLS and the SECURITY DEFINER RPCs check auth.uid() themselves.
import { supabase } from './client';
import { SHORT_MONTHS, monthName, placeInfo, todayIso, type PlaceInfo, type PlanType } from './plans';
import { avatarUrls, memberName, type Member } from './social';

const db = () => supabase();

async function rows<T>(name: string, params?: Record<string, unknown>): Promise<T[]> {
  const { data, error } = await db().rpc(name, params);
  if (error) throw error;
  return (data ?? []) as T[];
}
async function call(name: string, params?: Record<string, unknown>): Promise<unknown> {
  const { data, error } = await db().rpc(name, params);
  if (error) throw error;
  return data;
}

export const firstName = (m: Pick<Member, 'displayName' | 'username'>) => memberName(m).replace(/^@/, '').split(/\s+/)[0];

/** The server's own sentence when it wrote one for the screen (it ends in
 *  a full stop, as the app's groupErrorMessage), else [fallback]. */
export function serverText(e: unknown, fallback: string): string {
  const m = (e as { message?: string })?.message ?? '';
  return /\.$/.test(m.trim()) && m.length < 160 ? m.trim() : fallback;
}

// ─── The friend profile ─────────────────────────────────────────────

export interface About {
  bio: string | null;
  occupation: string | null;
  hereFor: string[];
  interests: string[];
  livesIn: string | null;
  nationality: string | null;
  cuisines: string[];
  favouriteRestaurant: string | null;
  favouriteHotel: string | null;
  favouriteWine: string | null;
  youtube: string | null;
  tiktok: string | null;
  instagram: string | null;
}

/** Each part on its own, as the app: one that fails stays empty. */
export async function memberAbout(id: string): Promise<About> {
  const one = async <T>(name: string, params: Record<string, unknown>): Promise<T | null> => {
    try { return (await rows<T>(name, params))[0] ?? null; } catch { return null; }
  };
  const [about, origin, cuisines, extras, insta] = await Promise.all([
    one<{ bio: string | null; occupation: string | null; here_for: string[] | null; interests: string[] | null }>('get_member_about', { p_user_id: id }),
    one<{ lives_in: string | null; nationality: string | null }>('get_member_origin', { p_user_id: id }),
    one<{ cuisine_families: string[] | null }>('get_member_cuisine_families', { p_user_id: id }),
    one<{ favourite_restaurant_id: string | null; favourite_hotel_id: string | null; favourite_wine: string | null; youtube_handle: string | null; tiktok_handle: string | null }>('get_member_profile_extras', { p_user_id: id }),
    one<{ instagram_handle: string | null }>('get_member_instagram', { p_user_ids: [id] }),
  ]);
  const t = (s: string | null | undefined) => (s && s.trim() ? s.trim() : null);
  return {
    bio: t(about?.bio), occupation: t(about?.occupation), hereFor: about?.here_for ?? [], interests: about?.interests ?? [],
    livesIn: t(origin?.lives_in), nationality: t(origin?.nationality), cuisines: cuisines?.cuisine_families ?? [],
    favouriteRestaurant: extras?.favourite_restaurant_id ?? null, favouriteHotel: extras?.favourite_hotel_id ?? null,
    favouriteWine: t(extras?.favourite_wine), youtube: t(extras?.youtube_handle), tiktok: t(extras?.tiktok_handle), instagram: t(insta?.instagram_handle),
  };
}

type MemberRow = { id: string; username: string | null; display_name: string | null; relationship_status: Member['relationship'] };
async function members(name: string, id: string): Promise<Member[]> {
  const list = await rows<MemberRow>(name, { p_user_id: id });
  const urls = await avatarUrls(list.map((r) => r.id));
  return list.map((r) => ({ id: r.id, username: r.username, displayName: r.display_name, avatarUrl: urls.get(r.id) ?? null, relationship: r.relationship_status ?? 'none' }));
}
/** Their friends, without the viewer: only for the member or their friend. */
export const memberFriends = (id: string) => members('get_member_friends', id);
export const mutualFriends = (id: string) => members('get_mutual_friends', id);

/** "12 friends · 3 friends in common", or for someone who isn't a friend,
 *  the friends in common by name (member_profile_extras.dart). */
export function friendsLine(friendCount: number | null, mutual: Member[], isFriend: boolean): string {
  const n = (k: number, one: string, many: string) => (k === 1 ? `1 ${one}` : `${k} ${many}`);
  if (isFriend) {
    return [friendCount !== null ? n(friendCount, 'friend', 'friends') : null, n(mutual.length, 'friend in common', 'friends in common')].filter(Boolean).join(' · ');
  }
  if (!mutual.length) return '';
  const names = mutual.map(memberName);
  const who = names.length === 1 ? names[0] : names.length === 2 ? `${names[0]} and ${names[1]}` : `${names[0]}, ${names[1]} and ${names.length - 2} more`;
  return `${n(mutual.length, 'friend in common', 'friends in common')}: ${who}`;
}

export interface Destination { countryCode: string; countryName: string; cityId: string | null; cityName: string | null }
export interface TravelPlan { tripId: string; startDate: string; endDate: string; destinations: Destination[]; tipsFromMe: number }

/** A friend's trips shown on their profile; ended ones left out here too. */
export async function travelPlans(id: string): Promise<TravelPlan[]> {
  const list = await rows<{ trip_id: string; start_date: string; end_date: string; destinations: { country_code: string; country_name: string; city_id: string | null; city_name: string | null }[] | null; tips_from_me: number | null }>('get_member_travel_plans', { p_user_id: id });
  const today = todayIso();
  return list.filter((r) => r.end_date >= today).map((r) => ({
    tripId: r.trip_id, startDate: r.start_date, endDate: r.end_date, tipsFromMe: r.tips_from_me ?? 0,
    destinations: (r.destinations ?? []).map((d) => ({ countryCode: String(d.country_code ?? '').trim(), countryName: d.country_name, cityId: d.city_id, cityName: d.city_name })),
  }));
}

/** "Lisbon and Porto, Portugal"; places in more than one country each
 *  carry their own (member_travel_plan.dart). */
export function planPlaces(p: TravelPlan): string {
  const byCountry = new Map<string, string[]>();
  for (const d of p.destinations) {
    const list = byCountry.get(d.countryName) ?? [];
    if (d.cityName && !list.includes(d.cityName)) list.push(d.cityName);
    byCountry.set(d.countryName, list);
  }
  const join = (xs: string[]) => (xs.length <= 1 ? xs.join('') : `${xs.slice(0, -1).join(', ')} and ${xs[xs.length - 1]}`);
  return [...byCountry.entries()].map(([country, cities]) => (cities.length ? `${join(cities)}, ${country}` : country)).join(' · ');
}

/** "12–16 Mar", "28 Nov – 2 Dec", "Now, until 16 Mar". */
export function planDates(p: Pick<TravelPlan, 'startDate' | 'endDate'>, today = todayIso()): string {
  const d = (iso: string) => ({ day: Number(iso.slice(8, 10)), month: Number(iso.slice(5, 7)) - 1 });
  const s = d(p.startDate);
  const e = d(p.endDate);
  const end = `${e.day} ${SHORT_MONTHS[e.month]}`;
  if (p.startDate <= today) return `Now, until ${end}`;
  if (p.startDate === p.endDate) return end;
  if (s.month === e.month && p.startDate.slice(0, 4) === p.endDate.slice(0, 4)) return `${s.day}–${end}`;
  return `${s.day} ${SHORT_MONTHS[s.month]} – ${end}`;
}

/** Restaurants and hotels in a trip's places, for a tip: its cities, or
 *  the whole country where a destination has no city. */
export async function searchForTrip(p: TravelPlan, query: string): Promise<PlaceInfo[]> {
  const q = query.trim().replace(/["\\%,()]/g, '');
  if (q.length < 2) return [];
  const cities = p.destinations.filter((d) => d.cityId).map((d) => d.cityId!);
  const countries = p.destinations.filter((d) => !d.cityId).map((d) => d.countryCode);
  const one = async (type: PlanType, limit: number) => {
    const view = type === 'restaurant' ? 'restaurants_full' : 'hotels_full';
    const where = [cities.length ? `city_id.in.(${cities.join(',')})` : null, countries.length ? `country_code.in.(${countries.join(',')})` : null].filter(Boolean).join(',');
    const { data, error } = await db().from(view).select('id').or(where).ilike('name', `%${q}%`).order('name').limit(limit);
    if (error) throw error;
    return ((data ?? []) as { id: string }[]).map((r) => ({ type, id: r.id }));
  };
  const found = [...(await one('restaurant', 30)), ...(await one('hotel', 15))];
  const info = await placeInfo(found);
  return found.map((f) => info.get(f.id)).filter((x): x is PlaceInfo => !!x);
}

export function tipProblem(e: unknown): string {
  const code = (e as { code?: string })?.code;
  if (code === '54000') return 'You can suggest up to 10 places for one trip.';
  if (code === 'P0002') return 'This trip is no longer shared.';
  return 'Could not send your suggestion. Please try again.';
}

export async function suggestTip(tripId: string, memberId: string, type: PlanType, entityId: string, note: string): Promise<void> {
  await call('suggest_trip_tip', { p_trip_id: tripId, p_member_id: memberId, p_entity_type: type, p_entity_id: entityId, p_note: note.trim() || null });
}

/** Suggest going together (friend_profile_plan_dinner_sheet.dart). */
export async function sendVenueInvite(toUserId: string, type: PlanType, venueId: string, note: string): Promise<void> {
  await call('send_venue_invite', { p_to_user_id: toUserId, p_venue_type: type, p_venue_id: venueId, p_note: note.trim() || null });
}

/** Restaurants and hotels anywhere, by name, for the go-together picker. */
export async function searchPlaces(query: string): Promise<PlaceInfo[]> {
  const q = query.trim().replace(/["\\%,()]/g, '');
  if (q.length < 2) return [];
  const one = async (type: PlanType) => {
    const { data, error } = await db().from(type === 'restaurant' ? 'restaurants_full' : 'hotels_full').select('id').ilike('name', `%${q}%`).order('name').limit(20);
    if (error) throw error;
    return ((data ?? []) as { id: string }[]).map((r) => ({ type, id: r.id }));
  };
  const found = [...(await one('restaurant')), ...(await one('hotel'))];
  const info = await placeInfo(found);
  return found.map((f) => info.get(f.id)).filter((x): x is PlaceInfo => !!x);
}

// ─── Friends' activity ──────────────────────────────────────────────

export type Activity =
  | { kind: 'visit'; id: string; at: string; userId: string; place: PlaceInfo; rating: number | null; with: string[] }
  | { kind: 'intent'; id: string; at: string; userId: string; eventId: string; status: 'going' | 'interested' }
  | { kind: 'stamp'; id: string; at: string; userId: string; eventId: string; rating: number | null };

export interface ActivityFeed { items: Activity[]; friends: Map<string, Member>; events: Map<string, { name: string; start: string; end: string; slug: string | null; open: boolean }> }

/** What friends shared, newest first: visits they made visible to friends,
 *  events they're going to or interested in, and evenings they collected
 *  a stamp at. Plain reads; RLS returns only what is shared. A dinner a
 *  friend tagged another of your friends at shows once (the app's merge). */
export async function friendsActivity(friends: Member[]): Promise<ActivityFeed> {
  const ids = friends.map((f) => f.id);
  const feed: ActivityFeed = { items: [], friends: new Map(friends.map((f) => [f.id, f])), events: new Map() };
  if (!ids.length) return feed;
  const [visits, intents, stamps] = await Promise.all([
    db().from('visits').select('id, user_id, entity_type, entity_id, visited_on, rating').in('user_id', ids).order('visited_on', { ascending: false }).limit(300),
    db().from('event_attendance').select('event_id, user_id, status, created_at').in('user_id', ids),
    db().from('event_confirmed_attendance').select('id, event_id, user_id, confirmed_at, rating').in('user_id', ids),
  ]);
  for (const r of [visits, intents, stamps]) if (r.error) throw r.error;
  const v = (visits.data ?? []) as { id: string; user_id: string; entity_type: PlanType; entity_id: string; visited_on: string; rating: number | null }[];
  const it = (intents.data ?? []) as { event_id: string; user_id: string; status: 'going' | 'interested'; created_at: string }[];
  const st = (stamps.data ?? []) as { id: string; event_id: string; user_id: string; confirmed_at: string; rating: number | null }[];

  const eventIds = [...new Set([...it.map((x) => x.event_id), ...st.map((x) => x.event_id)])];
  if (eventIds.length) {
    const { data, error } = await db().from('events').select('id, name, start_date, end_date, end_at, cancelled_at').eq('moderation_status', 'published').in('id', eventIds);
    if (error) throw error;
    const { catalogue } = await import('./catalogue');
    const cat = await catalogue(eventIds).catch(() => ({ r: {}, h: {}, e: {}, v: {}, j: {}, c: {} }) as Awaited<ReturnType<typeof catalogue>>);
    const today = todayIso();
    for (const e of (data ?? []) as { id: string; name: string; start_date: string; end_date: string | null; cancelled_at: string | null }[]) {
      // An intent counts only while the event is still ahead and on.
      feed.events.set(e.id, { name: e.name, start: e.start_date, end: e.end_date ?? e.start_date, slug: cat.e[e.id]?.[0] ?? null, open: !e.cancelled_at && (e.end_date ?? e.start_date) >= today });
    }
  }

  // Companions: one dinner, shown once. A friend's copy of a visit they
  // were tagged at (copy_visit_id) gives way to the original, as the app.
  const companions = new Map<string, string[]>();
  const copies = new Set<string>();
  try {
    for (const c of await rows<{ visit_id: string; user_id: string; status: string; copy_visit_id: string | null }>('get_visit_companions', { p_visit_ids: v.map((x) => x.id) })) {
      if (c.status === 'declined') continue;
      companions.set(c.visit_id, [...(companions.get(c.visit_id) ?? []), c.user_id]);
      if (c.copy_visit_id) copies.add(c.copy_visit_id);
    }
  } catch { /* best effort, as the app */ }
  const places = await placeInfo(v.map((x) => ({ type: x.entity_type, id: x.entity_id })));
  for (const x of v) {
    const place = places.get(x.entity_id);
    if (!place || copies.has(x.id)) continue;
    feed.items.push({ kind: 'visit', id: x.id, at: x.visited_on, userId: x.user_id, place, rating: x.rating, with: companions.get(x.id) ?? [] });
  }
  for (const x of it) {
    const e = feed.events.get(x.event_id);
    if (e && e.open) feed.items.push({ kind: 'intent', id: `${x.user_id}:${x.event_id}`, at: x.created_at.slice(0, 10), userId: x.user_id, eventId: x.event_id, status: x.status });
  }
  for (const x of st) if (feed.events.has(x.event_id)) feed.items.push({ kind: 'stamp', id: x.id, at: x.confirmed_at.slice(0, 10), userId: x.user_id, eventId: x.event_id, rating: x.rating });
  feed.items.sort((a, b) => b.at.localeCompare(a.at));
  return feed;
}

/** "12 Mar", with the year only when it isn't this one. */
export function shortDate(iso: string): string {
  const y = iso.slice(0, 4);
  const s = `${Number(iso.slice(8, 10))} ${SHORT_MONTHS[Number(iso.slice(5, 7)) - 1]}`;
  return y === todayIso().slice(0, 4) ? s : `${s} ${y}`;
}

// ─── Groups ─────────────────────────────────────────────────────────

export interface GroupSummary { id: string; name: string; description: string | null; status: 'member' | 'invited'; isOwner: boolean; muted: boolean; memberCount: number; invitedByName: string | null }

export async function myGroups(): Promise<GroupSummary[]> {
  const list = await rows<{ id: string; name: string; description: string | null; status: 'member' | 'invited'; is_owner: boolean; muted: boolean; member_count: number; invited_by_name: string | null }>('get_my_groups');
  return list.map((g) => ({ id: g.id, name: g.name, description: g.description, status: g.status, isOwner: g.is_owner, muted: g.muted, memberCount: g.member_count, invitedByName: g.invited_by_name }));
}

export interface GroupMember { userId: string; name: string | null; username: string | null; status: string; isOwner: boolean }
export interface Group { id: string; name: string; description: string | null; status: string; isOwner: boolean; muted: boolean; invitedByName: string | null; members: GroupMember[] }

export async function loadGroup(id: string): Promise<Group | null> {
  const g = (await call('get_group', { p_group_id: id })) as Record<string, any> | null;
  if (!g) return null;
  return {
    id: g.id, name: g.name, description: g.description ?? null, status: g.status, isOwner: !!g.is_owner, muted: !!g.muted, invitedByName: g.invited_by_name ?? null,
    members: ((g.members ?? []) as Record<string, any>[]).map((m) => ({ userId: m.user_id, name: m.name ?? null, username: m.username ?? null, status: m.status, isOwner: !!m.is_owner })),
  };
}

export const GROUP_NAME_MAX = 60;
export const GROUP_DESCRIPTION_MAX = 200;
export const createGroup = async (name: string, description: string) => (await call('create_group', { p_name: name.trim(), p_description: description.trim() || null })) as string;
export const updateGroup = (id: string, name: string, description: string) => call('update_group', { p_group_id: id, p_name: name.trim(), p_description: description.trim() || null });
export const deleteGroup = (id: string) => call('delete_group', { p_group_id: id });
export const inviteToGroup = async (id: string, userIds: string[]) => Number(await call('invite_to_group', { p_group_id: id, p_user_ids: userIds }));
export const respondToGroup = (id: string, accept: boolean) => call('respond_to_group_invite', { p_group_id: id, p_accept: accept });
export const leaveGroup = (id: string) => call('leave_group', { p_group_id: id });
export const removeGroupMember = (id: string, userId: string) => call('remove_group_member', { p_group_id: id, p_user_id: userId });
export const setGroupMuted = (id: string, muted: boolean) => call('set_group_muted', { p_group_id: id, p_muted: muted });
export const deleteGroupPost = (id: string) => call('delete_group_post', { p_post_id: id });

export interface Post { id: string; authorId: string; authorName: string | null; kind: string; subjectId: string | null; note: string | null; createdAt: string; subject: Record<string, any>; photoPaths: string[]; canDelete: boolean }

export const POSTS_PER_PAGE = 30;
export async function groupFeed(id: string, before: string | null = null): Promise<Post[]> {
  const list = await rows<{ id: string; author_id: string; author_name: string | null; kind: string; subject_id: string | null; note: string | null; created_at: string; subject: Record<string, any> | null; photo_paths: string[] | null; can_delete: boolean }>('get_group_feed', { p_group_id: id, p_before: before, p_limit: POSTS_PER_PAGE });
  return list.map((p) => ({ id: p.id, authorId: p.author_id, authorName: p.author_name, kind: p.kind, subjectId: p.subject_id, note: p.note, createdAt: p.created_at, subject: p.subject ?? {}, photoPaths: p.photo_paths ?? [], canDelete: !!p.can_delete }));
}

/** Signed links for photos shared in a group: members may sign exactly
 *  the paths a visible post holds (visit_photos_read_group). */
export async function postPhotos(paths: string[]): Promise<Map<string, string>> {
  const out = new Map<string, string>();
  if (!paths.length) return out;
  const { data } = await db().storage.from('visit-photos').createSignedUrls(paths, 3600);
  for (const s of data ?? []) if (s.signedUrl && s.path) out.set(s.path, s.signedUrl);
  return out;
}

export type ShareKind = 'restaurant' | 'hotel' | 'event' | 'visit';
export const NOTE_MAX = 280;
export const MAX_SHARED_PHOTOS = 6;
export async function shareToGroup(groupId: string, kind: ShareKind, subjectId: string, note: string, photoIds: string[] | null = null, includeVisitNote = true): Promise<void> {
  await call('share_to_group', { p_group_id: groupId, p_kind: kind, p_subject_id: subjectId, p_note: note.trim() || null, p_photo_ids: photoIds, p_include_visit_note: includeVisitNote });
}

/** "a visit to X", "a wine, X", the event or place name. */
export function shareDescription(kind: string | null, name: string | null): string {
  switch (kind) {
    case 'visit': return name ? `a visit to ${name}` : 'a visit';
    case 'wine': return name ? `a wine, ${name}` : 'a wine';
    case 'event': return name ?? 'an event';
    case 'restaurant': case 'hotel': return name ?? 'a place';
    default: return name ?? 'something';
  }
}

export interface GroupList { id: string; title: string; description: string | null; itemCount: number; ownerName: string | null }
export async function groupLists(id: string): Promise<GroupList[]> {
  const list = await rows<{ id: string; title: string; description: string | null; item_count: number; owner_name: string | null }>('get_group_lists', { p_group_id: id });
  return list.map((l) => ({ id: l.id, title: l.title, description: l.description, itemCount: l.item_count, ownerName: l.owner_name }));
}
export const createGroupList = async (groupId: string, title: string, description: string) => (await call('create_group_list', { p_group_id: groupId, p_title: title.trim(), p_description: description.trim() || null })) as string;

export interface GroupListItem { id: string; type: PlanType; entityId: string; note: string | null; addedByName: string | null; canEditNote: boolean }
export interface GroupListDetail { id: string; groupId: string; title: string; description: string | null; ownerName: string | null; canManage: boolean; items: GroupListItem[] }
export async function loadGroupList(id: string): Promise<GroupListDetail | null> {
  const l = (await call('get_group_list', { p_list_id: id })) as Record<string, any> | null;
  if (!l) return null;
  return {
    id: l.id, groupId: l.group_id, title: l.title, description: l.description ?? null, ownerName: l.owner_name ?? null, canManage: !!l.can_manage,
    items: ((l.items ?? []) as Record<string, any>[]).map((i) => ({ id: i.id, type: i.entity_type, entityId: i.entity_id, note: i.note ?? null, addedByName: i.added_by_name ?? null, canEditNote: !!i.can_edit_note })),
  };
}

// ─── Challenges ─────────────────────────────────────────────────────

export interface Challenge { id: string; title: string; description: string; periodEnd: string | null; target?: number | null; progress?: number; completedOn?: string | null }
export interface Place { userId: string; name: string; realName: string; avatarUrl: string | null; isMe: boolean; value: number; target: number | null; completedOn: string | null; rank: number }

const fullDay = (iso: string) => `${Number(iso.slice(8, 10))} ${monthName(Number(iso.slice(5, 7)) - 1)}`;
export const periodLabel = (c: Pick<Challenge, 'periodEnd'>) => (c.periodEnd ? `Until ${fullDay(c.periodEnd)}` : "Until it's done");
export const progressMeta = (p: Pick<Place, 'value' | 'target' | 'completedOn'>) => (p.completedOn ? `Done on ${fullDay(p.completedOn)}` : `${p.value} of ${p.target ?? p.value}`);
export const doneTogether = (iso: string) => `Done together on ${fullDay(iso)}`;

export async function challenges(): Promise<Challenge[]> {
  const list = await rows<{ id: string; title: string; description: string; period_end: string | null }>('get_challenges');
  return list.map((c) => ({ id: c.id, title: c.title, description: c.description, periodEnd: c.period_end }));
}

type PlaceRow = { user_id: string; username: string | null; display_name: string | null; is_me: boolean; rank: number; progress?: number; total?: number; target?: number | null; completed_on?: string | null };
async function places(name: string, params: Record<string, unknown>): Promise<Place[]> {
  const list = await rows<PlaceRow>(name, params);
  const urls = await avatarUrls(list.map((r) => r.user_id));
  return list.map((r) => ({
    userId: r.user_id, name: r.is_me ? 'You' : r.display_name?.trim() || (r.username ? `@${r.username}` : 'Mantelier member'),
    realName: r.display_name?.trim() || r.username || 'M',
    avatarUrl: urls.get(r.user_id) ?? null, isMe: r.is_me, value: r.progress ?? r.total ?? 0, target: r.target ?? null, completedOn: r.completed_on ?? null, rank: r.rank,
  }));
}
export const challengeRanking = (id: string) => places('get_challenge_ranking', { p_challenge_id: id });
export const STANDINGS = [
  { kind: 'stars', label: 'Stars', one: 'starred restaurant', many: 'starred restaurants' },
  { kind: 'w50b', label: '50 Best', one: "World's 50 Best restaurant", many: "World's 50 Best restaurants" },
  { kind: 'selection', label: 'Selection', one: 'Selection restaurant', many: 'Selection restaurants' },
] as const;
export const standings = (kind: string) => places('get_friend_standings', { p_kind: kind });

export async function groupChallenges(groupId: string): Promise<Challenge[]> {
  const list = await rows<{ id: string; title: string; description: string; period_end: string | null; progress: number; target: number | null; completed_on: string | null }>('get_group_challenges', { p_group_id: groupId });
  return list.filter((c) => c.target !== null).map((c) => ({ id: c.id, title: c.title, description: c.description, periodEnd: c.period_end, progress: c.progress, target: c.target, completedOn: c.completed_on }));
}

/** A progress ring as SVG: the app's ProgressRing. */
export function ring(progress: number, target: number, size = 58): SVGSVGElement {
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('viewBox', '0 0 44 44');
  svg.setAttribute('width', String(size));
  svg.setAttribute('height', String(size));
  svg.setAttribute('class', 'tg-ring');
  const r = 19;
  const c = 2 * Math.PI * r;
  const share = target > 0 ? Math.min(1, progress / target) : 0;
  for (const [cls, dash] of [['tg-ring-track', c], ['tg-ring-fill', c * share]] as const) {
    const circle = document.createElementNS(ns, 'circle');
    circle.setAttribute('cx', '22'); circle.setAttribute('cy', '22'); circle.setAttribute('r', String(r));
    circle.setAttribute('class', cls);
    circle.setAttribute('stroke-dasharray', `${dash} ${c}`);
    svg.append(circle);
  }
  const text = document.createElementNS(ns, 'text');
  text.setAttribute('x', '22'); text.setAttribute('y', '26'); text.setAttribute('text-anchor', 'middle');
  text.textContent = `${Math.min(progress, target)}/${target}`;
  svg.append(text);
  return svg;
}

// ─── Invite links ───────────────────────────────────────────────────

export interface InviteLink { id: string; token: string; code: string; kind: string; maxUses: number; useCount: number; expiresAt: string; revokedAt: string | null; venueName: string | null; visitedOn: string | null; tripTitle: string | null; lastUsedBy: string | null }
export const inviteUrl = (token: string) => `https://mantelier.app/i/${token}`;
export const MAX_GROUP_LINK = 12;

export async function myInviteLinks(): Promise<InviteLink[]> {
  const list = await rows<Record<string, any>>('get_my_invite_links');
  return list.map((l) => ({ id: l.id, token: l.token, code: l.code, kind: l.kind, maxUses: l.max_uses, useCount: l.use_count, expiresAt: l.expires_at, revokedAt: l.revoked_at, venueName: l.venue_name, visitedOn: l.visited_on, tripTitle: l.trip_title, lastUsedBy: l.last_used_by_name }));
}
export const isOpen = (l: InviteLink, now = Date.now()) => !l.revokedAt && Date.parse(l.expiresAt) > now && l.useCount < l.maxUses;

/** The app's title and status line for a link. */
export function linkTitle(l: InviteLink): string {
  if (l.kind === 'visit' && l.venueName && l.visitedOn) return `${l.venueName}, ${Number(l.visitedOn.slice(8, 10))} ${monthName(Number(l.visitedOn.slice(5, 7)) - 1)}`;
  if (l.kind === 'trip' && l.tripTitle) return l.tripTitle;
  return l.maxUses > 1 ? `Group link for ${l.maxUses}` : 'Personal link';
}
export function linkStatus(l: InviteLink, now = Date.now()): string {
  const group = l.maxUses > 1;
  const usedUp = l.useCount >= l.maxUses;
  const usage = [group && l.useCount > 0 ? `${l.useCount} of ${l.maxUses} joined` : null, !group && l.useCount > 0 && l.lastUsedBy ? `Accepted by ${l.lastUsedBy}` : null].filter(Boolean) as string[];
  const days = Math.ceil((Date.parse(l.expiresAt) - now) / 86_400_000);
  const time = l.revokedAt ? 'Cancelled' : Date.parse(l.expiresAt) <= now ? 'Expired' : usedUp ? (usage.length ? null : 'Used') : days <= 1 ? 'Last day' : `${days} days left`;
  return [group && l.kind !== 'friend' ? `Group link for ${l.maxUses}` : null, ...usage, time].filter(Boolean).join(' · ');
}

export async function createFriendLink(maxUses: number): Promise<{ token: string; code: string }> {
  const r = (await rows<{ token: string; code: string }>('create_invite_link', { p_kind: 'friend', p_max_uses: maxUses }))[0];
  if (!r) throw new Error('no link');
  return r;
}
export const revokeLink = (id: string) => call('revoke_invite_link', { p_invite_id: id });
export const decideJoin = (redemptionId: string, approve: boolean) => call('decide_invite_link_join', { p_redemption_id: redemptionId, p_approve: approve });
export const respondToVisitTag = (tagId: string, accept: boolean, addToPassport = false) => call('respond_to_visit_tag', { p_tag_id: tagId, p_accept: accept, p_add_to_passport: addToPassport });

/** The friend message the app shares with a link. */
export const friendLinkMessage = (sender: string, url: string) =>
  `${sender} invited you to Mantelier. Find unique events, experience impeccable hospitality, share memories with friends.\n${url}`;

/** A code typed in: the token behind it, through the rate-limited lookup. */
export async function previewByCode(code: string): Promise<{ state: string; token: string | null } | null> {
  const r = (await rows<{ state: string; token?: string | null }>('get_invite_link_preview_by_code_v2', { p_code: code.replace(/[\s-]/g, '').toUpperCase() }))[0];
  return r ? { state: r.state, token: r.token ?? null } : null;
}

export async function redeemLink(token: string, addVisit = true): Promise<Record<string, any>> {
  return (await call('redeem_invite_link', { p_token: token, p_add_visit: addVisit })) as Record<string, any>;
}
