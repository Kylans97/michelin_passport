// A member's own lists on the website, phase 1 of
// docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md (product owner, 2026-12-16:
// "Build the lists"). The same tables and functions as the app's
// MemberListRepository (20261102100000): who may see what is decided by
// member_list_access in the database, never here.
import { supabase } from './client';

export type Visibility = 'private' | 'friends' | 'link';
export type EntityType = 'restaurant' | 'hotel';

/** MemberListVisibility: label and explanation, word for word. */
export const VISIBILITY: { value: Visibility; label: string; explanation: string }[] = [
  { value: 'private', label: 'Only you', explanation: 'Nobody else sees this list.' },
  { value: 'friends', label: 'Your friends', explanation: 'Your friends see it on your profile and can follow it or save a copy.' },
  { value: 'link', label: 'Anyone with the link', explanation: 'Your friends see it too. Anyone you send the link to can open it, also without the app. They see your first name only.' },
];
export const visibilityLabel = (v: Visibility | null | undefined) => VISIBILITY.find((x) => x.value === v)?.label ?? '';

export const TITLE_MAX = 80;
export const DESCRIPTION_MAX = 500;
export const NOTE_MAX = 280;

export interface ListSummary {
  id: string; title: string; description: string | null; visibility: Visibility | null;
  itemCount: number; followerCount: number | null; ownerName: string | null; updatedAt: string;
}

export interface Entry {
  id: string; entityType: EntityType; entityId: string; note: string | null; position: number;
  name: string; city: string | null; country: string | null; stars: number | null; keys: number | null;
}

export interface ListDetail {
  id: string; title: string; description: string | null; isOwner: boolean; ownerId: string | null; ownerName: string | null;
  visibility: Visibility | null; shareToken: string | null; followerCount: number | null; isFollowing: boolean; items: Entry[];
}

const db = () => supabase();

/** "1 place", "3 places". */
export const places = (n: number) => (n === 1 ? '1 place' : `${n} places`);

/** mantelier.app/l/<token> */
export const listUrl = (token: string) => `https://mantelier.app/l/${token}`;

/** The app's shareMessage: the maker's first name, never more. */
export function shareMessage(list: ListDetail, url: string): string {
  const first = list.ownerName?.trim().split(/\s+/)[0] ?? '';
  return `${first || 'A Mantelier member'} wants to share a list with you on Mantelier: ${list.title} (${places(list.items.length)})\n${url}`;
}

/** A database message a member can read, else the app's general one. */
export function listError(e: unknown, fallback = 'Something went wrong. Please try again.'): string {
  const m = (e as { message?: string } | null)?.message ?? '';
  return m && m.length < 160 && !/JWT|permission|Failed to fetch|violates|duplicate key|syntax/i.test(m) ? m : fallback;
}

export async function myLists(): Promise<ListSummary[]> {
  const { data, error } = await db().rpc('get_my_member_lists');
  if (error) throw error;
  return (data as Record<string, unknown>[]).map((r) => ({
    id: r.id as string, title: r.title as string, description: (r.description as string) ?? null, visibility: r.visibility as Visibility,
    itemCount: Number(r.item_count ?? 0), followerCount: Number(r.follower_count ?? 0), ownerName: null, updatedAt: r.updated_at as string,
  }));
}

export async function followedLists(): Promise<ListSummary[]> {
  const { data, error } = await db().rpc('get_followed_member_lists');
  if (error) throw error;
  return (data as Record<string, unknown>[]).map((r) => ({
    id: r.id as string, title: r.title as string, description: null, visibility: null,
    itemCount: Number(r.item_count ?? 0), followerCount: null, ownerName: (r.owner_name as string) ?? null, updatedAt: r.updated_at as string,
  }));
}

/** By id (owner, friend, follower) or by the link's token. Null when the
 *  member may not see it. */
export async function loadList(by: { id?: string; token?: string }): Promise<ListDetail | null> {
  const { data, error } = await db().rpc('get_member_list', { p_list_id: by.id ?? null, p_token: by.token ?? null });
  if (error) throw error;
  if (!data) return null;
  const r = data as Record<string, unknown>;
  return {
    id: r.id as string, title: r.title as string, description: (r.description as string) ?? null,
    isOwner: r.is_owner === true, ownerId: (r.owner_id as string) ?? null, ownerName: (r.owner_name as string) ?? null,
    visibility: (r.visibility as Visibility) ?? null, shareToken: (r.share_token as string) ?? null,
    followerCount: r.follower_count == null ? null : Number(r.follower_count), isFollowing: r.is_following === true,
    items: ((r.items as Record<string, unknown>[]) ?? []).map((i) => ({
      id: i.id as string, entityType: i.entity_type as EntityType, entityId: i.entity_id as string, note: (i.note as string) ?? null,
      position: Number(i.position ?? 0), name: i.name as string, city: (i.city as string) ?? null, country: (i.country as string) ?? null,
      stars: i.michelin_stars == null ? null : Number(i.michelin_stars), keys: i.michelin_keys == null ? null : Number(i.michelin_keys),
    })),
  };
}

export async function createList(title: string, description: string, visibility: Visibility): Promise<string> {
  const { data, error } = await db().from('member_lists')
    .insert({ title: title.trim(), description: description.trim() || null, visibility })
    .select('id').single();
  if (error) throw new Error(listError(error, 'The list could not be made. Please try again.'));
  return (data as { id: string }).id;
}

export async function updateList(id: string, fields: { title?: string; description?: string | null; visibility?: Visibility }): Promise<void> {
  const row: Record<string, unknown> = {};
  if (fields.title !== undefined) row.title = fields.title.trim();
  if (fields.description !== undefined) row.description = fields.description?.trim() || null;
  if (fields.visibility !== undefined) row.visibility = fields.visibility;
  const { error } = await db().from('member_lists').update(row).eq('id', id);
  if (error) throw new Error(listError(error));
}

export async function deleteList(id: string): Promise<void> {
  const { error } = await db().from('member_lists').delete().eq('id', id);
  if (error) throw new Error(listError(error));
}

/** Adds a place at the end. "Already on this list." when it is there. */
export async function addItem(listId: string, type: EntityType, entityId: string, note?: string): Promise<void> {
  const { error } = await db().from('member_list_items').insert({ list_id: listId, entity_type: type, entity_id: entityId, note: note?.trim() || null });
  if (error) {
    if (error.code === '23505') throw new Error('Already on this list.');
    throw new Error(listError(error));
  }
}

export async function setNote(itemId: string, note: string): Promise<void> {
  const { error } = await db().from('member_list_items').update({ note: note.trim() || null }).eq('id', itemId);
  if (error) throw new Error(listError(error));
}

export async function removeItem(itemId: string): Promise<void> {
  const { error } = await db().from('member_list_items').delete().eq('id', itemId);
  if (error) throw new Error(listError(error));
}

export async function reorder(listId: string, itemIds: string[]): Promise<void> {
  const { error } = await db().rpc('reorder_member_list_items', { p_list_id: listId, p_item_ids: itemIds });
  if (error) throw new Error(listError(error));
}

/** A new link: the old one stops working at once. */
export async function resetLink(listId: string): Promise<string> {
  const { data, error } = await db().rpc('reset_member_list_link', { p_list_id: listId });
  if (error) throw new Error(listError(error));
  return data as string;
}

export async function follow(listId: string, token?: string | null): Promise<void> {
  const { error } = await db().rpc('follow_member_list', { p_list_id: listId, p_token: token ?? null });
  if (error) throw new Error(listError(error));
}

export async function unfollow(listId: string): Promise<void> {
  const { data: u } = await db().auth.getUser();
  const { error } = await db().from('member_list_follows').delete().eq('list_id', listId).eq('user_id', u.user?.id ?? '');
  if (error) throw new Error(listError(error));
}

/** A copy of one's own, private, with the notes. Returns its id. */
export async function copyList(listId: string, token?: string | null): Promise<string> {
  const { data, error } = await db().rpc('copy_member_list', { p_list_id: listId, p_token: token ?? null });
  if (error) throw new Error(listError(error));
  return data as string;
}
