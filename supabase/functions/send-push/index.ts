// Send Push — delivers push-worthy in-app notifications to the
// recipient's iPhones through APNs, directly (no Firebase).
//
// Called ONLY by notify_push_for_notifications(), the statement-level
// insert trigger on public.notifications
// (20261030130000_add_push_notifications.sql), via pg_net. Same shape as
// every notify-* function: no user JWT in that calling context, so
// `verify_jwt = false` in config.toml and the x-webhook-secret header is
// checked against SEND_PUSH_WEBHOOK_SECRET before anything else runs.
//
// The body carries only notification ids. Everything else — the type,
// the recipient, their preferences, their device tokens, the copy — is
// read here with service_role, so the in-app row stays the single record
// and nothing personal sits in pg_net's request table.
//
// Best-effort by construction: the trigger queues the call asynchronously
// and in its own exception block, so nothing here can roll back the
// notification insert. Failures surface as console.error in this
// function's logs (Dashboard -> Edge Functions -> send-push -> Logs).
//
// APNs: HTTP/2 to api.push.apple.com (or the sandbox host), token-based
// auth — an ES256 JWT signed with the .p8 key in APNS_KEY_P8, cached for
// 50 minutes (Apple accepts 20–60). A token APNs reports as gone
// (410 Unregistered) is deleted. A BadDeviceToken is first retried on the
// other environment, since the app's own sandbox/production report can be
// wrong for a build signed differently than expected; if that works the
// row's environment is corrected, otherwise the token is deleted.

import { createClient } from 'jsr:@supabase/supabase-js@2';

export type PushType =
  | 'friend_request_received'
  | 'followed_venue_event'
  | 'birthday'
  | 'booking_window_opening'
  | 'invite_link_accepted'
  | 'invite_link_join_request'
  | 'visit_tag_received'
  | 'group_invite_received'
  | 'hottest_place_added'
  | 'trip_tip_received'
  | 'friend_ask_received'
  | 'friend_ask_answered';
export type ApnsEnvironment = 'sandbox' | 'production';

export interface NotificationRow {
  id: string;
  recipient_id: string;
  type: string;
  subject_id: string;
}

export interface PreferenceRow {
  user_id: string;
  push_friend_requests: boolean;
  push_followed_venue_events: boolean;
  /// Missing on a row read before 20261101400000; treated as on.
  push_booking_reminders?: boolean;
  /// Missing on a row read before 20261102240000; treated as on.
  push_hottest_places?: boolean;
}

export interface DeviceRow {
  user_id: string;
  token: string;
  apns_environment: ApnsEnvironment;
}

export interface EventContent {
  eventName: string;
  startDate: string; // yyyy-mm-dd, the event's own local date
  hostName: string | null;
}

/// A booking reminder (booking_reminders, 20261101400000), as fixed when
/// the reminder job sent it. Dates and times are local to
/// restaurantTimezone; openTime is null when the time is not known.
/// Who used one of the recipient's invite links (20261101670000), and for
/// what.
export interface InviteLinkContent {
  otherName: string | null;
  kind: 'friend' | 'visit' | 'trip';
  venueName: string | null;
  tripTitle: string | null;
  visitCopied: boolean;
}

/// A friend tagged the recipient on a visit (20261101850000).
export interface VisitTagContent {
  ownerName: string | null;
  venueName: string | null;
  hotel: boolean;
}

/// A friend invited the recipient to a group (20261102130000).
export interface GroupInviteContent {
  inviterName: string | null;
  groupName: string | null;
}

/// We marked a new hottest place (20261102240000).
export interface HottestPlaceContent {
  restaurantId: string;
  restaurantName: string;
  city: string | null;
}

/// A friend suggested a place for one of the recipient's trips
/// (20261102270000).
export interface TripTipContent {
  authorName: string | null;
  venueName: string;
  city: string | null;
  tripId: string;
}

/// A question to friends (20261102500000): who asked it, or, for an
/// answer to your own, the friend who answered last and the place.
export interface FriendAskContent {
  askId: string;
  question: string;
  personName: string | null;
  venueName: string | null;
}

export interface BookingReminderContent {
  restaurantName: string;
  plannedMonth: string; // yyyy-mm-01
  opensOn: string; // yyyy-mm-dd
  opensTime: string | null; // HH:MM[:SS]
  restaurantTimezone: string;
  memberTimezone: string;
}

/// Every read and write this function makes, behind one narrow interface
/// so tests use a hand-rolled fake (same convention as the notify-*
/// functions' admin-client interfaces) rather than a query-builder mock.
export interface PushStore {
  loadNotifications(ids: string[]): Promise<NotificationRow[]>;
  loadPreferences(userIds: string[]): Promise<PreferenceRow[]>;
  loadDevices(userIds: string[]): Promise<DeviceRow[]>;
  friendRequesterName(friendshipId: string): Promise<string | null>;
  eventContent(eventId: string): Promise<EventContent | null>;
  bookingReminderContent(reminderId: string): Promise<BookingReminderContent | null>;
  inviteLinkContent(redemptionId: string): Promise<InviteLinkContent | null>;
  visitTagContent(tagId: string): Promise<VisitTagContent | null>;
  groupInviteContent(memberRowId: string): Promise<GroupInviteContent | null>;
  hottestPlaceContent(hottestPlaceId: string): Promise<HottestPlaceContent | null>;
  tripTipContent(tipId: string): Promise<TripTipContent | null>;
  friendAskContent(askId: string, answered: boolean): Promise<FriendAskContent | null>;
  deleteDevice(token: string): Promise<void>;
  setDeviceEnvironment(token: string, environment: ApnsEnvironment): Promise<void>;
  /// Records that APNs accepted the push for at least one device
  /// (notifications.push_sent_at, 20261101250000). Best-effort.
  markPushed(notificationIds: string[]): Promise<void>;
}

export interface ApnsMessage {
  token: string;
  environment: ApnsEnvironment;
  payload: Record<string, unknown>;
  collapseId?: string;
}

export interface ApnsResult {
  status: number;
  reason?: string;
}

export type SendApns = (message: ApnsMessage) => Promise<ApnsResult>;

const PUSH_TYPES: ReadonlySet<string> = new Set([
  'friend_request_received',
  'followed_venue_event',
  'birthday',
  'booking_window_opening',
  'invite_link_accepted',
  'invite_link_join_request',
  'visit_tag_received',
  'group_invite_received',
  'hottest_place_added',
  'trip_tip_received',
  'friend_ask_received',
  'friend_ask_answered',
]);

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

function wantsPush(type: PushType, pref: PreferenceRow | undefined): boolean {
  // A birthday notification exists only when the member kept the greeting
  // on (profile_private.birthday_greeting), so it is always pushed.
  if (type === 'birthday') return true;
  // No row means the defaults, which are on.
  if (!pref) return true;
  if (type === 'booking_window_opening') return pref.push_booking_reminders ?? true;
  if (type === 'hottest_place_added') return pref.push_hottest_places ?? true;
  // Someone using an invite link is a new friend: the friends toggle.
  return type === 'friend_request_received' ||
      type === 'invite_link_accepted' ||
      type === 'invite_link_join_request' ||
      type === 'visit_tag_received' ||
      type === 'group_invite_received' ||
      type === 'trip_tip_received' ||
      type === 'friend_ask_received' ||
      type === 'friend_ask_answered'
    ? pref.push_friend_requests
    : pref.push_followed_venue_events;
}

/// "14 November", or "14 November 2027" when the event is not this year.
/// The date is the event's own local date, rendered as is — never shifted
/// into anyone's timezone.
export function formatEventDate(isoDate: string, now: Date = new Date()): string {
  const [y, m, d] = isoDate.split('-').map(Number);
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  const base = `${d} ${months[m - 1]}`;
  return y === now.getUTCFullYear() ? base : `${base} ${y}`;
}

export interface PushCopy {
  title?: string;
  body: string;
}

export function friendRequestCopy(name: string | null): PushCopy {
  return { body: `${name ?? 'Someone'} sent you a friend request.` };
}

export function followedVenueEventCopy(event: EventContent, now: Date = new Date()): PushCopy {
  return {
    title: event.hostName ?? 'A new event',
    body: `${event.eventName} · ${formatEventDate(event.startDate, now)}`,
  };
}

export function inviteLinkCopy(type: PushType, c: InviteLinkContent): PushCopy {
  const name = c.otherName ?? 'Someone';
  if (type === 'invite_link_join_request') {
    return { body: `${name} wants to join ${c.tripTitle ?? 'your trip'}.` };
  }
  if (c.kind === 'visit' && c.visitCopied && c.venueName) {
    return { body: `${name} accepted your invitation. ${c.venueName} is in their Passport too.` };
  }
  if (c.kind === 'trip' && c.tripTitle) {
    return { body: `${name} accepted your invitation and is coming on ${c.tripTitle}.` };
  }
  return { body: `${name} accepted your invitation. You are friends now.` };
}

export function visitTagCopy(c: VisitTagContent): PushCopy {
  const name = c.ownerName ?? 'A friend';
  const verb = c.hotel ? 'stayed' : 'dined';
  return {
    body: c.venueName
      ? `${name} says you ${verb} together at ${c.venueName}. Were you there?`
      : `${name} says you were together. Were you there?`,
  };
}

export function groupInviteCopy(c: GroupInviteContent): PushCopy {
  const name = c.inviterName ?? 'A friend';
  return {
    body: c.groupName
      ? `${name} invited you to ${c.groupName}.`
      : `${name} invited you to a group.`,
  };
}

/// "A new hottest place" / "Tacite, Amsterdam, is our latest Editor's pick."
/// No sentence-break dash, and nothing that reads as an award.
export function hottestPlaceCopy(c: HottestPlaceContent): PushCopy {
  const where = c.city ? `${c.restaurantName}, ${c.city},` : c.restaurantName;
  return { title: 'A new hottest place', body: `${where} is our latest Editor's pick.` };
}

/// "Sam suggested Tacite, Amsterdam, for your trip."
export function tripTipCopy(c: TripTipContent): PushCopy {
  const name = c.authorName ?? 'A friend';
  const where = c.city ? `${c.venueName}, ${c.city},` : c.venueName;
  return { body: `${name} suggested ${where} for your trip.` };
}

export function friendAskCopy(c: FriendAskContent, answered: boolean): PushCopy {
  const name = c.personName ?? 'A friend';
  if (!answered) return { body: `${name} asks: ${c.question}` };
  return c.venueName
    ? { body: `${name} suggested ${c.venueName} for your question.` }
    : { body: `${name} answered your question.` };
}

export function birthdayCopy(): PushCopy {
  return { title: 'Mantelier', body: 'Happy birthday from all of us at Mantelier.' };
}

const MONTHS = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "Paris" for Europe/Paris, "New York" for America/New_York.
export function timezoneCity(timezone: string): string {
  return (timezone.split('/').pop() ?? timezone).replace(/_/g, ' ');
}

/// The wall-clock time HH:MM in [timezone] at the moment that is
/// [localDate] [localTime] in [sourceTimezone]. Found by correcting a UTC
/// guess by the source zone's offset, twice so a DST change between the
/// guess and the answer is caught.
export function convertLocalTime(
  localDate: string,
  localTime: string,
  sourceTimezone: string,
  timezone: string,
): string {
  const [y, m, d] = localDate.split('-').map(Number);
  const [hh, mm] = localTime.split(':').map(Number);
  const wanted = Date.UTC(y, m - 1, d, hh, mm);
  const wallClock = (instant: number, tz: string) => {
    const parts = new Intl.DateTimeFormat('en-GB', {
      timeZone: tz, year: 'numeric', month: '2-digit', day: '2-digit',
      hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
    }).formatToParts(new Date(instant));
    const get = (t: string) => Number(parts.find((p) => p.type === t)!.value);
    return {
      utc: Date.UTC(get('year'), get('month') - 1, get('day'), get('hour'), get('minute')),
      hhmm: `${String(get('hour')).padStart(2, '0')}:${String(get('minute')).padStart(2, '0')}`,
    };
  };
  let instant = wanted;
  for (let i = 0; i < 2; i++) {
    instant += wanted - wallClock(instant, sourceTimezone).utc;
  }
  return wallClock(instant, timezone).hhmm;
}

/// "Bookings for March 2027 open tomorrow at 10:00 (Paris time)." The
/// reminder is sent the day before in the member's own calendar, so
/// "tomorrow" is theirs. When the member's clock shows another time, theirs
/// leads and the restaurant's follows. No time known: none is given.
export function bookingReminderCopy(r: BookingReminderContent): PushCopy {
  const [y, m] = r.plannedMonth.split('-').map(Number);
  const month = `${MONTHS[m - 1]} ${y}`;
  if (!r.opensTime) {
    return { title: r.restaurantName, body: `Bookings for ${month} open tomorrow.` };
  }
  const there = r.opensTime.slice(0, 5);
  const city = timezoneCity(r.restaurantTimezone);
  const here = convertLocalTime(r.opensOn, there, r.restaurantTimezone, r.memberTimezone);
  const when = here === there
    ? `${there} (${city} time)`
    : `${here} your time (${there} in ${city})`;
  return { title: r.restaurantName, body: `Bookings for ${month} open tomorrow at ${when}.` };
}

function buildPayload(
  n: NotificationRow,
  copy: PushCopy,
  extra: Record<string, unknown> = {},
): Record<string, unknown> {
  const alert: Record<string, string> = { body: copy.body };
  if (copy.title) alert.title = copy.title;
  return {
    aps: { alert, sound: 'default', 'thread-id': n.type },
    notification_id: n.id,
    type: n.type,
    subject_id: n.subject_id,
    ...extra,
  };
}

function otherEnvironment(env: ApnsEnvironment): ApnsEnvironment {
  return env === 'production' ? 'sandbox' : 'production';
}

async function deliver(
  store: PushStore,
  sendApns: SendApns,
  device: DeviceRow,
  payload: Record<string, unknown>,
  collapseId: string,
): Promise<boolean> {
  const first = await sendApns({
    token: device.token,
    environment: device.apns_environment,
    payload,
    collapseId,
  });
  if (first.status === 200) return true;

  if (first.status === 410 || first.reason === 'Unregistered') {
    await store.deleteDevice(device.token);
    return false;
  }

  if (first.reason === 'BadDeviceToken') {
    const env = otherEnvironment(device.apns_environment);
    const retry = await sendApns({ token: device.token, environment: env, payload, collapseId });
    if (retry.status === 200) {
      await store.setDeviceEnvironment(device.token, env);
      return true;
    }
    await store.deleteDevice(device.token);
    return false;
  }

  console.error('send-push: APNs rejected a push', {
    status: first.status,
    reason: first.reason,
    environment: device.apns_environment,
  });
  return false;
}

/// The testable core. `Deno.serve` below wires the real store and the
/// real APNs call.
export async function handleRequest(
  req: Request,
  store: PushStore,
  sendApns: SendApns,
  webhookSecret: string | undefined,
  now: Date = new Date(),
): Promise<Response> {
  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  const providedSecret = req.headers.get('x-webhook-secret');
  if (!webhookSecret || providedSecret !== webhookSecret) {
    return jsonResponse({ error: 'Unauthorized' }, 401);
  }

  let body: { notification_ids?: unknown };
  try {
    body = await req.json();
  } catch (_err) {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }
  const ids = body?.notification_ids;
  if (!Array.isArray(ids) || ids.some((id) => typeof id !== 'string')) {
    return jsonResponse({ error: 'notification_ids must be an array of strings' }, 400);
  }
  if (ids.length === 0) {
    return jsonResponse({ sent: 0 }, 200);
  }

  const notifications = (await store.loadNotifications(ids as string[]))
    .filter((n) => PUSH_TYPES.has(n.type));
  if (notifications.length === 0) {
    return jsonResponse({ sent: 0 }, 200);
  }

  const recipientIds = [...new Set(notifications.map((n) => n.recipient_id))];
  const [prefs, devices] = await Promise.all([
    store.loadPreferences(recipientIds),
    store.loadDevices(recipientIds),
  ]);
  const prefByUser = new Map(prefs.map((p) => [p.user_id, p]));
  const devicesByUser = new Map<string, DeviceRow[]>();
  for (const d of devices) {
    const list = devicesByUser.get(d.user_id) ?? [];
    list.push(d);
    devicesByUser.set(d.user_id, list);
  }

  // A fan-out batch is many notifications about one event: resolve each
  // subject's copy once, not once per recipient.
  const eventCache = new Map<string, EventContent | null>();
  const hottestCache = new Map<string, HottestPlaceContent | null>();

  let sent = 0;
  const pushed: string[] = [];
  for (const n of notifications) {
    const type = n.type as PushType;
    if (!wantsPush(type, prefByUser.get(n.recipient_id))) continue;
    const targets = devicesByUser.get(n.recipient_id);
    if (!targets || targets.length === 0) continue;

    let copy: PushCopy;
    // Extra payload keys a tap needs (the hottest place's restaurant).
    let extra: Record<string, unknown> = {};
    if (type === 'friend_request_received') {
      copy = friendRequestCopy(await store.friendRequesterName(n.subject_id));
    } else if (type === 'birthday') {
      copy = birthdayCopy();
    } else if (type === 'invite_link_accepted' || type === 'invite_link_join_request') {
      const link = await store.inviteLinkContent(n.subject_id);
      if (!link) {
        console.error('send-push: invite link use not found for notification', { notificationId: n.id });
        continue;
      }
      copy = inviteLinkCopy(type, link);
    } else if (type === 'visit_tag_received') {
      const tag = await store.visitTagContent(n.subject_id);
      if (!tag) {
        console.error('send-push: visit tag not found for notification', { notificationId: n.id });
        continue;
      }
      copy = visitTagCopy(tag);
    } else if (type === 'group_invite_received') {
      const invite = await store.groupInviteContent(n.subject_id);
      if (!invite) {
        console.error('send-push: group invite not found for notification', { notificationId: n.id });
        continue;
      }
      copy = groupInviteCopy(invite);
    } else if (type === 'booking_window_opening') {
      const reminder = await store.bookingReminderContent(n.subject_id);
      if (!reminder) {
        console.error('send-push: booking reminder not found for notification', { notificationId: n.id });
        continue;
      }
      copy = bookingReminderCopy(reminder);
    } else if (type === 'hottest_place_added') {
      if (!hottestCache.has(n.subject_id)) {
        hottestCache.set(n.subject_id, await store.hottestPlaceContent(n.subject_id));
      }
      const place = hottestCache.get(n.subject_id);
      if (!place) {
        console.error('send-push: hottest place not found for notification', { notificationId: n.id });
        continue;
      }
      copy = hottestPlaceCopy(place);
      extra = { restaurant_id: place.restaurantId };
    } else if (type === 'friend_ask_received' || type === 'friend_ask_answered') {
      const answered = type === 'friend_ask_answered';
      const ask = await store.friendAskContent(n.subject_id, answered);
      if (!ask) {
        console.error('send-push: question not found for notification', { notificationId: n.id });
        continue;
      }
      copy = friendAskCopy(ask, answered);
      extra = { ask_id: ask.askId };
    } else if (type === 'trip_tip_received') {
      const tip = await store.tripTipContent(n.subject_id);
      if (!tip) {
        console.error('send-push: trip tip not found for notification', { notificationId: n.id });
        continue;
      }
      copy = tripTipCopy(tip);
      extra = { trip_id: tip.tripId };
    } else {
      if (!eventCache.has(n.subject_id)) {
        eventCache.set(n.subject_id, await store.eventContent(n.subject_id));
      }
      const event = eventCache.get(n.subject_id);
      if (!event) {
        console.error('send-push: event not found for notification', { notificationId: n.id });
        continue;
      }
      copy = followedVenueEventCopy(event, now);
    }

    const payload = buildPayload(n, copy, extra);
    let delivered = false;
    for (const device of targets) {
      try {
        if (await deliver(store, sendApns, device, payload, n.id)) {
          sent++;
          delivered = true;
        }
      } catch (err) {
        console.error('send-push: delivery failed', {
          notificationId: n.id,
          message: err instanceof Error ? err.message : String(err),
        });
      }
    }
    if (delivered) pushed.push(n.id);
  }

  if (pushed.length > 0) {
    try {
      await store.markPushed(pushed);
    } catch (err) {
      console.error('send-push: could not record push_sent_at', {
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  return jsonResponse({ sent }, 200);
}

// ── APNs authentication ──────────────────────────────────────────────────

function base64UrlEncode(bytes: Uint8Array): string {
  let binary = '';
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToDer(pem: string): Uint8Array<ArrayBuffer> {
  const b64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\\n/g, '')
    .replace(/\s+/g, '');
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
}

/// The provider token APNs expects: an ES256 JWT with the key id in the
/// header and the team id as issuer. WebCrypto's ECDSA signature is
/// already the raw r||s form JWS uses, so no DER conversion is needed.
export async function createApnsJwt(
  p8: string,
  keyId: string,
  teamId: string,
  issuedAt: number,
): Promise<string> {
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToDer(p8),
    { name: 'ECDSA', namedCurve: 'P-256' },
    false,
    ['sign'],
  );
  const enc = new TextEncoder();
  const header = base64UrlEncode(enc.encode(JSON.stringify({ alg: 'ES256', kid: keyId })));
  const claims = base64UrlEncode(enc.encode(JSON.stringify({ iss: teamId, iat: issuedAt })));
  const signingInput = `${header}.${claims}`;
  const signature = new Uint8Array(
    await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, enc.encode(signingInput)),
  );
  return `${signingInput}.${base64UrlEncode(signature)}`;
}

let cachedJwt: { value: string; issuedAt: number } | null = null;

async function providerToken(p8: string, keyId: string, teamId: string): Promise<string> {
  const nowSeconds = Math.floor(Date.now() / 1000);
  if (!cachedJwt || nowSeconds - cachedJwt.issuedAt > 50 * 60) {
    cachedJwt = { value: await createApnsJwt(p8, keyId, teamId, nowSeconds), issuedAt: nowSeconds };
  }
  return cachedJwt.value;
}

// ── Production wiring ────────────────────────────────────────────────────

function supabaseStore(): PushStore {
  const admin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    { auth: { autoRefreshToken: false, persistSession: false } },
  );

  const fail = (what: string, error: { message: string }) => {
    throw new Error(`${what}: ${error.message}`);
  };

  return {
    async loadNotifications(ids) {
      const { data, error } = await admin.from('notifications')
        .select('id, recipient_id, type, subject_id').in('id', ids);
      if (error) fail('notifications lookup', error);
      return (data ?? []) as NotificationRow[];
    },
    async loadPreferences(userIds) {
      const { data, error } = await admin.from('notification_preferences')
        .select('user_id, push_friend_requests, push_followed_venue_events, push_booking_reminders, push_hottest_places')
        .in('user_id', userIds);
      if (error) fail('preferences lookup', error);
      return (data ?? []) as PreferenceRow[];
    },
    async loadDevices(userIds) {
      const { data, error } = await admin.from('push_devices')
        .select('user_id, token, apns_environment').in('user_id', userIds);
      if (error) fail('devices lookup', error);
      return (data ?? []) as DeviceRow[];
    },
    async friendRequesterName(friendshipId) {
      const { data: f, error } = await admin.from('friendships')
        .select('requester_id').eq('id', friendshipId).maybeSingle();
      if (error || !f) return null;
      const { data: p } = await admin.from('profiles')
        .select('display_name, username').eq('id', f.requester_id).maybeSingle();
      return (p?.display_name as string | undefined) ?? (p?.username as string | undefined) ?? null;
    },
    async eventContent(eventId) {
      const { data: e, error } = await admin.from('events')
        .select('name, start_date').eq('id', eventId).maybeSingle();
      if (error || !e) return null;
      // The host's name, read from the link tables directly rather than
      // through event_host_venue(), whose execute is revoked from
      // everyone but its owner (20261018130000).
      const hosts: Array<[string, string, string]> = [
        ['event_restaurants', 'restaurants', 'name'],
        ['event_hotels', 'hotels', 'name'],
        ['event_chefs', 'private_chefs', 'display_name'],
      ];
      let hostName: string | null = null;
      for (const [linkTable, venueTable, nameColumn] of hosts) {
        const { data } = await admin.from(linkTable)
          .select(`${venueTable}(${nameColumn})`)
          .eq('event_id', eventId).eq('is_host', true).not('approved_at', 'is', null)
          .limit(1).maybeSingle();
        const venue = (data as Record<string, Record<string, string> | null> | null)?.[venueTable];
        if (venue?.[nameColumn]) {
          hostName = venue[nameColumn];
          break;
        }
      }
      return { eventName: e.name as string, startDate: e.start_date as string, hostName };
    },
    async bookingReminderContent(reminderId) {
      const { data: r, error } = await admin.from('booking_reminders')
        .select('planned_month, opens_on, opens_time, restaurant_timezone, member_timezone, restaurants(name)')
        .eq('id', reminderId).maybeSingle();
      if (error || !r) return null;
      const restaurant = (r as Record<string, unknown>).restaurants as { name: string } | null;
      return {
        restaurantName: restaurant?.name ?? 'Mantelier',
        plannedMonth: r.planned_month as string,
        opensOn: r.opens_on as string,
        opensTime: (r.opens_time as string | null) ?? null,
        restaurantTimezone: r.restaurant_timezone as string,
        memberTimezone: r.member_timezone as string,
      };
    },
    async inviteLinkContent(redemptionId) {
      const { data: r, error } = await admin.from('invite_link_redemptions')
        .select('redeemed_by, visit_id, invite_links(kind, visit_id, trip_id)')
        .eq('id', redemptionId).maybeSingle();
      if (error || !r) return null;
      const link = (r as Record<string, unknown>).invite_links as
        { kind: 'friend' | 'visit' | 'trip'; visit_id: string | null; trip_id: string | null } | null;
      if (!link) return null;
      const { data: p } = await admin.from('profiles')
        .select('display_name, username').eq('id', r.redeemed_by).maybeSingle();
      let venueName: string | null = null;
      if (link.visit_id) {
        const { data: v } = await admin.from('visits')
          .select('entity_type, entity_id').eq('id', link.visit_id).maybeSingle();
        if (v) {
          const { data: venue } = await admin.from(v.entity_type === 'hotel' ? 'hotels' : 'restaurants')
            .select('name').eq('id', v.entity_id).maybeSingle();
          venueName = (venue?.name as string | undefined) ?? null;
        }
      }
      let tripTitle: string | null = null;
      if (link.trip_id) {
        const { data: t } = await admin.from('planned_trips')
          .select('title').eq('id', link.trip_id).maybeSingle();
        tripTitle = (t?.title as string | undefined) ?? null;
      }
      return {
        otherName: (p?.display_name as string | undefined) ?? (p?.username as string | undefined) ?? null,
        kind: link.kind,
        venueName,
        tripTitle,
        visitCopied: r.visit_id != null,
      };
    },
    async visitTagContent(tagId) {
      const { data: c, error } = await admin.from('visit_companions')
        .select('tagged_by, visit_id').eq('id', tagId).maybeSingle();
      if (error || !c) return null;
      const { data: p } = await admin.from('profiles')
        .select('display_name, username').eq('id', c.tagged_by).maybeSingle();
      const { data: v } = await admin.from('visits')
        .select('entity_type, entity_id').eq('id', c.visit_id).maybeSingle();
      let venueName: string | null = null;
      if (v) {
        const { data: venue } = await admin.from(v.entity_type === 'hotel' ? 'hotels' : 'restaurants')
          .select('name').eq('id', v.entity_id).maybeSingle();
        venueName = (venue?.name as string | undefined) ?? null;
      }
      return {
        ownerName: (p?.display_name as string | undefined) ?? (p?.username as string | undefined) ?? null,
        venueName,
        hotel: v?.entity_type === 'hotel',
      };
    },
    async hottestPlaceContent(hottestPlaceId) {
      const { data: h, error } = await admin.from('hottest_places')
        .select('restaurant_id, removed_on').eq('id', hottestPlaceId).maybeSingle();
      // Taken off again before the push went out: nothing to say.
      if (error || !h || h.removed_on !== null) return null;
      const { data: r } = await admin.from('restaurants')
        .select('id, name, status, cities(name)').eq('id', h.restaurant_id).maybeSingle();
      if (!r || r.status !== 'open') return null;
      const city = (r as Record<string, unknown>).cities as { name: string } | null;
      return { restaurantId: r.id as string, restaurantName: r.name as string, city: city?.name ?? null };
    },
    async tripTipContent(tipId) {
      const { data: t, error } = await admin.from('trip_tips')
        .select('trip_id, author_id, entity_type, entity_id').eq('id', tipId).maybeSingle();
      // Removed before the push went out: nothing to say.
      if (error || !t) return null;
      const table = t.entity_type === 'hotel' ? 'hotels' : 'restaurants';
      const [{ data: v }, { data: p }] = await Promise.all([
        admin.from(table).select('name, cities(name)').eq('id', t.entity_id).maybeSingle(),
        admin.from('profiles').select('display_name, username').eq('id', t.author_id).maybeSingle(),
      ]);
      if (!v) return null;
      const city = (v as Record<string, unknown>).cities as { name: string } | null;
      return {
        authorName: (p?.display_name as string | undefined) ?? (p?.username as string | undefined) ?? null,
        venueName: v.name as string,
        city: city?.name ?? null,
        tripId: t.trip_id as string,
      };
    },
    async friendAskContent(askId, answered) {
      const { data: a, error } = await admin.from('friend_asks')
        .select('id, question, author_id').eq('id', askId).maybeSingle();
      // Deleted before the push went out: nothing to say.
      if (error || !a) return null;
      let personId = a.author_id as string;
      let venueName: string | null = null;
      if (answered) {
        const { data: x } = await admin.from('friend_ask_answers')
          .select('author_id, entity_type, entity_id').eq('ask_id', askId)
          .order('created_at', { ascending: false }).limit(1).maybeSingle();
        if (!x) return null;
        personId = x.author_id as string;
        const { data: v } = await admin.from(x.entity_type === 'hotel' ? 'hotels' : 'restaurants')
          .select('name').eq('id', x.entity_id).maybeSingle();
        venueName = (v?.name as string | undefined) ?? null;
      }
      const { data: p } = await admin.from('profiles')
        .select('display_name, username').eq('id', personId).maybeSingle();
      return {
        askId: a.id as string,
        question: a.question as string,
        personName: (p?.display_name as string | undefined) ?? (p?.username as string | undefined) ?? null,
        venueName,
      };
    },
    async groupInviteContent(memberRowId) {
      const { data: m, error } = await admin.from('group_members')
        .select('invited_by, status, groups(name)').eq('id', memberRowId).maybeSingle();
      // Answered or withdrawn before the push went out: nothing to say.
      if (error || !m || m.status !== 'invited') return null;
      const { data: p } = await admin.from('profiles')
        .select('display_name, username').eq('id', m.invited_by).maybeSingle();
      const group = (m as Record<string, unknown>).groups as { name: string } | null;
      return {
        inviterName: (p?.display_name as string | undefined) ?? (p?.username as string | undefined) ?? null,
        groupName: group?.name ?? null,
      };
    },
    async deleteDevice(token) {
      const { error } = await admin.from('push_devices').delete().eq('token', token);
      if (error) console.error('send-push: could not delete a dead token', { message: error.message });
    },
    async markPushed(notificationIds) {
      const { error } = await admin.from('notifications')
        .update({ push_sent_at: new Date().toISOString() }).in('id', notificationIds);
      if (error) console.error('send-push: could not record push_sent_at', { message: error.message });
    },
    async setDeviceEnvironment(token, environment) {
      const { error } = await admin.from('push_devices')
        .update({ apns_environment: environment }).eq('token', token);
      if (error) console.error('send-push: could not correct a token environment', { message: error.message });
    },
  };
}

function apnsSender(): SendApns {
  const p8 = Deno.env.get('APNS_KEY_P8');
  const keyId = Deno.env.get('APNS_KEY_ID');
  const teamId = Deno.env.get('APNS_TEAM_ID');
  const topic = Deno.env.get('APNS_BUNDLE_ID');
  return async ({ token, environment, payload, collapseId }) => {
    if (!p8 || !keyId || !teamId || !topic) {
      return { status: 500, reason: 'APNs secrets are not configured' };
    }
    const host = environment === 'production'
      ? 'https://api.push.apple.com'
      : 'https://api.sandbox.push.apple.com';
    const headers: Record<string, string> = {
      authorization: `bearer ${await providerToken(p8, keyId, teamId)}`,
      'apns-topic': topic,
      'apns-push-type': 'alert',
      'apns-priority': '10',
      'content-type': 'application/json',
    };
    if (collapseId) headers['apns-collapse-id'] = collapseId;
    const res = await fetch(`${host}/3/device/${token}`, {
      method: 'POST',
      headers,
      body: JSON.stringify(payload),
    });
    if (res.status === 200) {
      await res.body?.cancel();
      return { status: 200 };
    }
    let reason: string | undefined;
    try {
      reason = (await res.json()).reason;
    } catch (_err) {
      reason = undefined;
    }
    return { status: res.status, reason };
  };
}

Deno.serve((req) =>
  handleRequest(req, supabaseStore(), apnsSender(), Deno.env.get('SEND_PUSH_WEBHOOK_SECRET'))
);
