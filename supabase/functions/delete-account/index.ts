// Account Deletion — deletes the CALLING user's own Chasing Stars account.
//
// Security model: identity comes ONLY from the caller's own JWT (verified
// via supabaseAdmin.auth.getUser(jwt)). There is no field anywhere in
// this function — request body, query string, header — that accepts a
// client-supplied target user id. A malicious authenticated user cannot
// request deletion of another account through this endpoint; there is
// structurally no parameter for one. The platform's own JWT-verification
// gateway (default `verify_jwt = true`, unchanged in config.toml) already
// rejects requests with no/invalid Supabase-issued token before this code
// runs at all — this function's own getUser() check is a second,
// independent verification against the service-role client.
//
// Deletion order (see docs/Architecture/ACCOUNT_DELETION.md for the full
// audited dependency map):
//   1. Authenticate the caller from their JWT.
//   2. Purge that user's objects in the `visit-photos` Storage bucket —
//      NOT covered by any Postgres FK cascade. **Hard precondition, not
//      best-effort**: if listing or removing those objects fails for any
//      reason, the function returns failure immediately and NEVER
//      proceeds further — the auth account (and the caller's session) is
//      left fully intact, so the same authenticated user can simply
//      retry. This was deliberately changed from an earlier best-effort
//      design: once `auth.users` is deleted, the user's own JWT is
//      invalidated, so THEY can no longer retry Storage cleanup under
//      their own identity — any leftover personal media would then
//      require manual/admin intervention to remove, which is a
//      materially worse privacy outcome than asking the user to tap
//      "Delete my account" again after a transient Storage failure.
//   3. PROFILE UI REDESIGN V1 (proposed, not yet deployed — see
//      docs/Architecture/PROFILE_AVATAR_V1.md) — purge that user's
//      objects in the `profile-photos` Storage bucket, the second and
//      only other user-owned Storage location once avatar upload ships.
//      Same hard-precondition treatment as step 2, for the identical
//      reason: a failure here must block deletion, never proceed with an
//      orphaned avatar object left behind under an identity nobody can
//      authenticate as anymore. Both bucket purges share one
//      `purgeBucket` helper — the same recursive-listing, hard-
//      precondition logic, parameterized only by bucket name.
//   4. supabase.auth.admin.deleteUser(userId) — only reached after steps
//      2 and 3 both succeed. `profiles.id` is `ON DELETE CASCADE` from
//      `auth.users(id)`, and every one of the 16 user-owned tables this
//      app has (visits, wishlist, planned_trips, planned_venues, photos,
//      event_attendance, event_confirmed_attendance, follows,
//      follows_hotels, follows_private_chefs, follows_restaurants,
//      friendships [requester/addressee CASCADE; blocked_by SET NULL —
//      benign, leaves the other party's row intact with a nulled
//      blocker reference], private_chef_enquiries) cascades from
//      `profiles.id` in turn — this one call is sufficient for all
//      Postgres-side data, confirmed via a live, read-only
//      information_schema/pg_constraint audit against production. No
//      manual per-table DELETE is issued; the cascade is trusted because
//      it was independently verified, not assumed. `profiles.avatar_path`
//      is a plain text column on that same cascading row — no separate
//      handling needed once the Storage OBJECT it points to has already
//      been purged in step 3.
//
// Success is reported ONLY after step 4 itself succeeds — never before,
// so the client never hears "deleted" while the auth account still
// exists. A Storage failure (either bucket) now means the account is NOT
// deleted at all — there is no window where auth deletion succeeds but
// Storage cleanup didn't.

import { appleConfig, revokeRefreshToken } from '../_shared/apple_sign_in.ts';
import { createClient } from 'jsr:@supabase/supabase-js@2';

// A narrow, structural dependency interface — only the operations this
// function actually performs, not the full Supabase SDK surface. The
// real `SupabaseClient` satisfies this structurally (passed through a
// cast in Deno.serve below, only because the from().select().eq() chain
// is too deep for the type checker); tests supply a small hand-rolled
// fake object literal instead
// (no mocking framework — same testing philosophy the Flutter side of
// this feature already uses for DeleteAccountScreen).
export interface DeletionAdminClient {
  auth: {
    getUser(jwt: string): Promise<{
      data: {
        user: { id: string; factors?: Array<{ status: string }> | null } | null;
      };
      error: { message: string } | null;
    }>;
    admin: {
      deleteUser(id: string): Promise<{ error: { message: string } | null }>;
    };
  };
  // Only used to find the caller's venue photo submissions, whose storage
  // paths don't start with their user id (see purgeVenuePhotoSubmissions).
  from(table: string): {
    select(columns: string): {
      eq(
        column: string,
        value: string,
      ): PromiseLike<{
        data: Array<{ storage_path: string | null }> | null;
        error: { message: string } | null;
      }>;
    };
  };
  storage: {
    from(bucket: string): {
      list(
        prefix: string,
        opts: { limit: number },
      ): Promise<{
        data: Array<{ id: string | null; name: string }> | null;
        error: { message: string } | null;
      }>;
      remove(paths: string[]): Promise<{ error: { message: string } | null }>;
    };
  };
}

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

// Supabase Storage's list() represents a "folder" (a grouping prefix,
// not a real object) as an entry with `id: null` — recursing into those
// is the standard, documented workaround for the SDK having no native
// recursive delete. `visit-photos` is keyed `{user_id}/{visit_id}/
// {filename}`, so a plain one-level list() only returns visit_id
// "folders," not the files themselves.
//
// A listing failure THROWS rather than silently returning an empty
// list — under the hard-precondition policy below, "I couldn't verify
// whether files exist" must never be treated the same as "no files
// exist."
async function listAllFiles(
  admin: DeletionAdminClient,
  bucket: string,
  prefix: string,
): Promise<string[]> {
  const { data: entries, error } = await admin.storage.from(bucket).list(prefix, {
    limit: 1000,
  });
  if (error) {
    throw new Error(error.message);
  }
  if (!entries) return [];

  const files: string[] = [];
  for (const entry of entries) {
    const path = `${prefix}/${entry.name}`;
    if (entry.id === null) {
      files.push(...(await listAllFiles(admin, bucket, path)));
    } else {
      files.push(path);
    }
  }
  return files;
}

type PurgeResult = { ok: true } | { ok: false; message: string };

// Storage cleanup is a HARD PRECONDITION for account deletion — see this
// file's own top-of-file doc comment for why. Returns `{ ok: false }` on
// ANY listing or removal failure; the caller must not proceed to delete
// the auth user when that happens. Shared by both `visit-photos` and
// (proposed) `profile-photos` — the only two user-owned Storage buckets
// this app has — parameterized only by bucket name, since the recursive-
// listing/hard-precondition logic itself is identical for either one.
async function purgeBucket(
  admin: DeletionAdminClient,
  bucket: string,
  userId: string,
): Promise<PurgeResult> {
  try {
    const paths = await listAllFiles(admin, bucket, userId);
    if (paths.length === 0) return { ok: true };
    const { error } = await admin.storage.from(bucket).remove(paths);
    if (error) {
      console.error('delete-account: storage remove failed', {
        userId,
        bucket,
        message: error.message,
      });
      return { ok: false, message: error.message };
    }
    return { ok: true };
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    console.error('delete-account: storage cleanup failed', { userId, bucket, message });
    return { ok: false, message };
  }
}

// Venue photo submissions live at `{venue_type}/{venue_id}/{user_id}/...`
// in `venue-photo-submissions`, so the `{user_id}/` prefix purge above
// never reaches them (found by the pre-launch privacy audit, 2026-10-31).
// Their paths are read from the caller's own `venue_photo_submissions`
// rows instead — BEFORE deleteUser, whose cascade removes those rows.
// Same hard-precondition contract as purgeBucket. A photo that was
// approved has already been copied into `catalogue-media` by
// publish-venue-photo; that published copy is the venue's and stays.
const VENUE_SUBMISSIONS_BUCKET = 'venue-photo-submissions';

async function purgeVenuePhotoSubmissions(
  admin: DeletionAdminClient,
  userId: string,
): Promise<PurgeResult> {
  try {
    const { data, error } = await admin
      .from('venue_photo_submissions')
      .select('storage_path')
      .eq('user_id', userId);
    if (error) {
      console.error('delete-account: submissions lookup failed', {
        userId,
        message: error.message,
      });
      return { ok: false, message: error.message };
    }
    const paths = (data ?? [])
      .map((row) => row.storage_path)
      .filter((path): path is string => !!path);
    if (paths.length === 0) return { ok: true };
    const { error: removeError } = await admin.storage
      .from(VENUE_SUBMISSIONS_BUCKET)
      .remove(paths);
    if (removeError) {
      console.error('delete-account: storage remove failed', {
        userId,
        bucket: VENUE_SUBMISSIONS_BUCKET,
        message: removeError.message,
      });
      return { ok: false, message: removeError.message };
    }
    return { ok: true };
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    console.error('delete-account: submissions cleanup failed', { userId, message });
    return { ok: false, message };
  }
}

/// The `aal` claim of a token that getUser() has already verified, or null
/// when it can't be read. Only read after verification, never trusted
/// before it.
export function tokenAal(jwt: string): string | null {
  try {
    const part = jwt.split('.')[1];
    if (!part) return null;
    const b64 = part.replace(/-/g, '+').replace(/_/g, '/');
    const padded = b64 + '='.repeat((4 - (b64.length % 4)) % 4);
    const claims = JSON.parse(atob(padded));
    return typeof claims.aal === 'string' ? claims.aal : null;
  } catch {
    return null;
  }
}

/// Testable core — accepts an injected admin client so tests can supply a
/// hand-rolled fake (no mocking framework), mirroring the same
/// constructor-injection pattern the Flutter side of this feature already
/// uses (DeleteAccountScreen). `Deno.serve` below wires this to the real
/// service-role client; this function never constructs one itself.
export async function handleRequest(
  req: Request,
  admin: DeletionAdminClient,
  revokeApple: (userId: string) => Promise<void> = async () => {},
): Promise<Response> {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: CORS_HEADERS });
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const authHeader = req.headers.get('Authorization');
  if (!authHeader) {
    return jsonResponse({ error: 'Missing Authorization header' }, 401);
  }

  const jwt = authHeader.replace(/^Bearer\s+/i, '');

  let userId: string;
  try {
    const {
      data: { user },
      error: userError,
    } = await admin.auth.getUser(jwt);
    if (userError || !user) {
      return jsonResponse({ error: 'Invalid or expired session' }, 401);
    }
    userId = user.id;
    // A member who set up two-step sign-in must have passed it in this
    // session. The app and the site stop a password-only session at the
    // code screen, but the API would otherwise accept that session here,
    // so a stolen password alone could delete the account
    // (security check 2026-11-30).
    const hasTwoStep = (user.factors ?? []).some((f) => f.status === 'verified');
    if (hasTwoStep && tokenAal(jwt) !== 'aal2') {
      return jsonResponse({ error: 'mfa_required' }, 403);
    }
  } catch (_err) {
    return jsonResponse({ error: 'Invalid or expired session' }, 401);
  }

  const visitPhotosResult = await purgeBucket(admin, 'visit-photos', userId);
  if (!visitPhotosResult.ok) {
    // Hard precondition: Storage cleanup failed, so the auth account is
    // NEVER touched — the caller's session remains valid and they can
    // simply retry. See this file's own top doc comment for why.
    return jsonResponse({ error: 'Could not delete account. Please try again.' }, 500);
  }

  // PROFILE UI REDESIGN V1 (proposed) — second hard precondition, same
  // reasoning as visit-photos above. Purges even if the user never set an
  // avatar (an empty listing is a normal, successful no-op — see
  // listAllFiles/purgeBucket).
  const profilePhotosResult = await purgeBucket(admin, 'profile-photos', userId);
  if (!profilePhotosResult.ok) {
    return jsonResponse({ error: 'Could not delete account. Please try again.' }, 500);
  }

  const submissionsResult = await purgeVenuePhotoSubmissions(admin, userId);
  if (!submissionsResult.ok) {
    return jsonResponse({ error: 'Could not delete account. Please try again.' }, 500);
  }

  // Sign in with Apple: revoke the account's Apple link first, as App
  // Review requires (guideline 5.1.1(v)). Best-effort by design: a failed
  // revoke is logged, never a reason to keep an account the member asked
  // to delete; they can still remove the app under Settings, Apple
  // Account, Sign in with Apple. Must run before deleteUser, whose cascade
  // removes the stored token.
  try {
    await revokeApple(userId);
  } catch (err) {
    console.error('delete-account: Apple revoke failed', {
      userId,
      message: err instanceof Error ? err.message : String(err),
    });
  }

  try {
    const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
    if (deleteError) {
      console.error('delete-account: auth admin deleteUser failed', {
        userId,
        message: deleteError.message,
      });
      return jsonResponse({ error: 'Could not delete account. Please try again.' }, 500);
    }
  } catch (err) {
    console.error('delete-account: auth admin deleteUser threw', {
      userId,
      message: err instanceof Error ? err.message : String(err),
    });
    return jsonResponse({ error: 'Could not delete account. Please try again.' }, 500);
  }

  return jsonResponse({ success: true }, 200);
}

Deno.serve((req) => {
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  // Service-role client — privileged, lives only in this function's
  // environment, never sent to or reachable from the Flutter client.
  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  // Cast: matching the full SDK client against the narrow interface's
  // from().select().eq() chain is too deep for the type checker (TS2589).
  // The chain used is the SDK's documented one.
  return handleRequest(req, admin as unknown as DeletionAdminClient, async (userId) => {
    const { data } = await admin.from('apple_sign_in_tokens')
      .select('refresh_token').eq('user_id', userId).maybeSingle();
    const token = data?.refresh_token as string | undefined;
    if (!token) return;
    const config = appleConfig((name) => Deno.env.get(name));
    if (!config) {
      console.error('delete-account: Apple key not configured, link not revoked', { userId });
      return;
    }
    await revokeRefreshToken(config, token);
  });
});
