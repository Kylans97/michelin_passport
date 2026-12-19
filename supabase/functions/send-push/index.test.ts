// Tests for the send-push Edge Function's testable core (handleRequest)
// and its APNs token signing. Hand-rolled fakes only, no mocking
// framework — same convention as notify-venue-claim/index.test.ts.

import { assert, assertEquals } from 'jsr:@std/assert@1';
import {
  type ApnsMessage,
  type ApnsResult,
  type BookingReminderContent,
  bookingReminderCopy,
  convertLocalTime,
  createApnsJwt,
  type DeviceRow,
  type EventContent,
  followedVenueEventCopy,
  formatEventDate,
  friendRequestCopy,
  handleRequest,
  type HottestPlaceContent,
  hottestPlaceCopy,
  type InviteLinkContent,
  inviteLinkCopy,
  type NotificationRow,
  type PreferenceRow,
  type PushStore,
  timezoneCity,
  type TripTipContent,
  tripTipCopy,
  friendAskCopy,
  type FriendAskContent,
} from './index.ts';

const SECRET = 'test-webhook-secret';
const NOW = new Date('2026-10-30T12:00:00Z');

function req(opts: { method?: string; body?: unknown; rawBody?: string; secret?: string | null } = {}) {
  const method = opts.method ?? 'POST';
  const headers = new Headers({ 'Content-Type': 'application/json' });
  if (opts.secret !== null) headers.set('x-webhook-secret', opts.secret ?? SECRET);
  return new Request('http://localhost/send-push', {
    method,
    headers,
    body: method === 'GET' ? undefined : opts.rawBody ?? JSON.stringify(opts.body ?? { notification_ids: ['n1'] }),
  });
}

class FakeStore implements PushStore {
  notifications: NotificationRow[] = [];
  preferences: PreferenceRow[] = [];
  devices: DeviceRow[] = [];
  requesterName: string | null = 'Anna';
  event: EventContent | null = { eventName: 'Four Hands Dinner', startDate: '2026-11-14', hostName: 'Hof van Cleve' };
  deleted: string[] = [];
  environmentChanges: Array<[string, string]> = [];
  pushed: string[] = [];
  reminder: BookingReminderContent | null = {
    restaurantName: 'Le Pré Catelan',
    plannedMonth: '2027-03-01',
    opensOn: '2027-01-01',
    opensTime: '10:00:00',
    restaurantTimezone: 'Europe/Paris',
    memberTimezone: 'Europe/Amsterdam',
  };
  eventLookups = 0;
  lookups = 0;

  loadNotifications(ids: string[]) {
    this.lookups++;
    return Promise.resolve(this.notifications.filter((n) => ids.includes(n.id)));
  }
  loadPreferences(userIds: string[]) {
    return Promise.resolve(this.preferences.filter((p) => userIds.includes(p.user_id)));
  }
  loadDevices(userIds: string[]) {
    return Promise.resolve(this.devices.filter((d) => userIds.includes(d.user_id)));
  }
  friendRequesterName(_id: string) {
    return Promise.resolve(this.requesterName);
  }
  eventContent(_id: string) {
    this.eventLookups++;
    return Promise.resolve(this.event);
  }
  bookingReminderContent(_id: string) {
    return Promise.resolve(this.reminder);
  }
  inviteLink: InviteLinkContent | null = {
    otherName: 'Julien Martens',
    kind: 'visit',
    venueName: 'Hof van Cleve',
    tripTitle: null,
    visitCopied: true,
  };
  inviteLinkContent(_id: string) {
    return Promise.resolve(this.inviteLink);
  }
  visitTag: { ownerName: string | null; venueName: string | null; hotel: boolean } | null = {
    ownerName: 'Kylan',
    venueName: 'Tacite',
    hotel: false,
  };
  visitTagContent(_id: string) {
    return Promise.resolve(this.visitTag);
  }
  groupInvite: { inviterName: string | null; groupName: string | null } | null = {
    inviterName: 'Kylan',
    groupName: 'Supper Club',
  };
  groupInviteContent(_id: string) {
    return Promise.resolve(this.groupInvite);
  }
  hottest: HottestPlaceContent | null = { restaurantId: 'r-tacite', restaurantName: 'Tacite', city: 'Amsterdam' };
  hottestLookups = 0;
  hottestPlaceContent(_id: string) {
    this.hottestLookups++;
    return Promise.resolve(this.hottest);
  }
  tripTip: TripTipContent | null = { authorName: 'Sam', venueName: 'Tacite', city: 'Amsterdam', tripId: 't1' };
  friendAsk: FriendAskContent | null = { askId: 'q1', question: 'A special dinner for two', personName: 'Anna', venueName: null };
  friendAskContent(_id: string, answered: boolean) {
    return Promise.resolve(this.friendAsk && answered ? { ...this.friendAsk, personName: 'Bram', venueName: 'Fyr' } : this.friendAsk);
  }
  tripTipContent(_id: string) {
    return Promise.resolve(this.tripTip);
  }
  deleteDevice(token: string) {
    this.deleted.push(token);
    return Promise.resolve();
  }
  setDeviceEnvironment(token: string, env: string) {
    this.environmentChanges.push([token, env]);
    return Promise.resolve();
  }
  markPushed(ids: string[]) {
    this.pushed.push(...ids);
    return Promise.resolve();
  }
}

function recordingApns(respond: (m: ApnsMessage) => ApnsResult = () => ({ status: 200 })) {
  const sent: ApnsMessage[] = [];
  return {
    sent,
    send: (m: ApnsMessage) => {
      sent.push(m);
      return Promise.resolve(respond(m));
    },
  };
}

const FRIEND_REQUEST: NotificationRow = {
  id: 'n1',
  recipient_id: 'u1',
  type: 'friend_request_received',
  subject_id: 'f1',
};
const DEVICE: DeviceRow = { user_id: 'u1', token: 'aa'.repeat(32), apns_environment: 'production' };

Deno.test('a non-POST method is rejected', async () => {
  const res = await handleRequest(req({ method: 'GET' }), new FakeStore(), recordingApns().send, SECRET);
  assertEquals(res.status, 405);
});

Deno.test('a missing or wrong secret is rejected before any lookup', async () => {
  const store = new FakeStore();
  for (const secret of [null, 'wrong']) {
    const res = await handleRequest(req({ secret }), store, recordingApns().send, SECRET);
    assertEquals(res.status, 401);
  }
  assertEquals(store.lookups, 0);
});

Deno.test('an unconfigured secret rejects every request, never falls open', async () => {
  const res = await handleRequest(req(), new FakeStore(), recordingApns().send, undefined);
  assertEquals(res.status, 401);
});

Deno.test('invalid JSON and a malformed id list are rejected with 400', async () => {
  const store = new FakeStore();
  const bad = await handleRequest(req({ rawBody: '{' }), store, recordingApns().send, SECRET);
  assertEquals(bad.status, 400);
  const notArray = await handleRequest(req({ body: { notification_ids: 'n1' } }), store, recordingApns().send, SECRET);
  assertEquals(notArray.status, 400);
  const notStrings = await handleRequest(req({ body: { notification_ids: [1] } }), store, recordingApns().send, SECRET);
  assertEquals(notStrings.status, 400);
});

Deno.test('a friend request is pushed with the sender name and a deep-link payload', async () => {
  const store = new FakeStore();
  store.notifications = [FRIEND_REQUEST];
  store.devices = [DEVICE];
  const apns = recordingApns();
  const res = await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals((await res.json()).sent, 1);
  assertEquals(apns.sent.length, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals((payload.aps as { alert: unknown }).alert, { body: 'Anna sent you a friend request.' });
  assertEquals(payload.notification_id, 'n1');
  assertEquals(payload.type, 'friend_request_received');
  assertEquals(payload.subject_id, 'f1');
  assertEquals(apns.sent[0].environment, 'production');
});

Deno.test('a type that is not push-worthy is never sent', async () => {
  const store = new FakeStore();
  store.notifications = [{ ...FRIEND_REQUEST, type: 'venue_claim_approved' }];
  store.devices = [DEVICE];
  const apns = recordingApns();
  await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('no preference row means the default, which is on', async () => {
  const store = new FakeStore();
  store.notifications = [FRIEND_REQUEST];
  store.devices = [DEVICE];
  const apns = recordingApns();
  await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);
});

Deno.test('a toggle turned off stops only its own type', async () => {
  const store = new FakeStore();
  store.notifications = [
    FRIEND_REQUEST,
    { id: 'n2', recipient_id: 'u1', type: 'followed_venue_event', subject_id: 'e1' },
  ];
  store.devices = [DEVICE];
  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: true }];
  const apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['n1', 'n2'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);
  assertEquals((apns.sent[0].payload as { type: string }).type, 'followed_venue_event');
});

Deno.test('a recipient with no devices is skipped without error', async () => {
  const store = new FakeStore();
  store.notifications = [FRIEND_REQUEST];
  const apns = recordingApns();
  const res = await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a fan-out batch resolves the event once and pushes every device', async () => {
  const store = new FakeStore();
  store.notifications = ['u1', 'u2', 'u3'].map((u, i) => ({
    id: `n${i}`,
    recipient_id: u,
    type: 'followed_venue_event',
    subject_id: 'e1',
  }));
  store.devices = [
    { ...DEVICE, user_id: 'u1' },
    { user_id: 'u2', token: 'bb'.repeat(32), apns_environment: 'sandbox' },
    { user_id: 'u2', token: 'cc'.repeat(32), apns_environment: 'production' },
  ];
  const apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['n0', 'n1', 'n2'] } }), store, apns.send, SECRET, NOW);
  assertEquals(store.eventLookups, 1);
  assertEquals(apns.sent.length, 3);
  // Each notification counts once, however many devices took it; u3 has
  // no device, so n2 was never pushed.
  assertEquals(store.pushed, ['n0', 'n1']);
  assertEquals((apns.sent[0].payload as { aps: { alert: unknown } }).aps.alert, {
    title: 'Hof van Cleve',
    body: 'Four Hands Dinner · 14 November',
  });
});

Deno.test('an event that can no longer be found sends nothing', async () => {
  const store = new FakeStore();
  store.event = null;
  store.notifications = [{ id: 'n1', recipient_id: 'u1', type: 'followed_venue_event', subject_id: 'e1' }];
  store.devices = [DEVICE];
  const apns = recordingApns();
  await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('an Unregistered token is deleted', async () => {
  const store = new FakeStore();
  store.notifications = [FRIEND_REQUEST];
  store.devices = [DEVICE];
  const apns = recordingApns(() => ({ status: 410, reason: 'Unregistered' }));
  const res = await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals((await res.json()).sent, 0);
  assertEquals(store.deleted, [DEVICE.token]);
  assertEquals(store.pushed, []);
});

Deno.test('a BadDeviceToken is retried on the other environment and corrected', async () => {
  const store = new FakeStore();
  store.notifications = [FRIEND_REQUEST];
  store.devices = [DEVICE];
  const apns = recordingApns((m) =>
    m.environment === 'production' ? { status: 400, reason: 'BadDeviceToken' } : { status: 200 }
  );
  const res = await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals((await res.json()).sent, 1);
  assertEquals(apns.sent.map((m) => m.environment), ['production', 'sandbox']);
  assertEquals(store.environmentChanges, [[DEVICE.token, 'sandbox']]);
  assertEquals(store.deleted, []);
});

Deno.test('a BadDeviceToken on both environments deletes the token', async () => {
  const store = new FakeStore();
  store.notifications = [FRIEND_REQUEST];
  store.devices = [DEVICE];
  const apns = recordingApns(() => ({ status: 400, reason: 'BadDeviceToken' }));
  await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals(store.deleted, [DEVICE.token]);
});

Deno.test('any other APNs error keeps the token', async () => {
  const store = new FakeStore();
  store.notifications = [FRIEND_REQUEST];
  store.devices = [DEVICE];
  const apns = recordingApns(() => ({ status: 429, reason: 'TooManyRequests' }));
  await handleRequest(req(), store, apns.send, SECRET, NOW);
  assertEquals(store.deleted, []);
});

Deno.test('copy: a missing name and a host-less event still read well', () => {
  assertEquals(friendRequestCopy(null).body, 'Someone sent you a friend request.');
  assertEquals(
    followedVenueEventCopy({ eventName: 'Gala', startDate: '2027-01-09', hostName: null }, NOW),
    { title: 'A new event', body: 'Gala · 9 January 2027' },
  );
});

Deno.test('event dates are the event\'s own local date, never shifted', () => {
  assertEquals(formatEventDate('2026-12-31', NOW), '31 December');
  assertEquals(formatEventDate('2027-01-01', NOW), '1 January 2027');
});

Deno.test('the APNs provider token is a verifiable ES256 JWT', async () => {
  const pair = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const der = new Uint8Array(await crypto.subtle.exportKey('pkcs8', pair.privateKey));
  let binary = '';
  for (const b of der) binary += String.fromCharCode(b);
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(binary)}\n-----END PRIVATE KEY-----`;

  const jwt = await createApnsJwt(pem, 'KEY123', 'TEAM456', 1_800_000_000);
  const [h, c, s] = jwt.split('.');
  const decode = (part: string) =>
    Uint8Array.from(atob(part.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - part.length % 4) % 4)), (ch) => ch.charCodeAt(0));
  assertEquals(JSON.parse(new TextDecoder().decode(decode(h))), { alg: 'ES256', kid: 'KEY123' });
  assertEquals(JSON.parse(new TextDecoder().decode(decode(c))), { iss: 'TEAM456', iat: 1_800_000_000 });
  const ok = await crypto.subtle.verify(
    { name: 'ECDSA', hash: 'SHA-256' },
    pair.publicKey,
    decode(s),
    new TextEncoder().encode(`${h}.${c}`),
  );
  assert(ok);
});

Deno.test('a birthday is pushed with its greeting, whatever the other toggles say', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'n9', recipient_id: 'u1', type: 'birthday', subject_id: 'u1' }];
  store.devices = [DEVICE];
  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: false }];
  const apns = recordingApns();
  const res = await handleRequest(req({ body: { notification_ids: ['n9'] } }), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals(apns.sent.length, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals((payload.aps as { alert: unknown }).alert, {
    title: 'Mantelier',
    body: 'Happy birthday from all of us at Mantelier.',
  });
  assertEquals(payload.type, 'birthday');
});

// ── Booking reminders (20261101400000) ────────────────────────────────

const REMINDER: BookingReminderContent = {
  restaurantName: 'Le Pré Catelan',
  plannedMonth: '2027-03-01',
  opensOn: '2027-01-01',
  opensTime: '10:00:00',
  restaurantTimezone: 'Europe/Paris',
  memberTimezone: 'Europe/Amsterdam',
};

Deno.test('booking reminder: same clock, one time with the city', () => {
  assertEquals(bookingReminderCopy(REMINDER), {
    title: 'Le Pré Catelan',
    body: 'Bookings for March 2027 open tomorrow at 10:00 (Paris time).',
  });
});

Deno.test('booking reminder: another clock, the member\'s time first', () => {
  assertEquals(
    bookingReminderCopy({
      ...REMINDER,
      restaurantName: 'Sézanne',
      opensOn: '2027-03-02',
      opensTime: '00:00:00',
      restaurantTimezone: 'Asia/Tokyo',
    }).body,
    'Bookings for March 2027 open tomorrow at 16:00 your time (00:00 in Tokyo).',
  );
});

Deno.test('booking reminder: no known time, none given', () => {
  assertEquals(
    bookingReminderCopy({ ...REMINDER, opensTime: null }).body,
    'Bookings for March 2027 open tomorrow.',
  );
});

Deno.test('booking reminder: times convert across DST and zones', () => {
  // New York midnight in winter is 06:00 Amsterdam, in summer still 06:00.
  assertEquals(convertLocalTime('2027-01-15', '00:00', 'America/New_York', 'Europe/Amsterdam'), '06:00');
  assertEquals(convertLocalTime('2027-07-15', '00:00', 'America/New_York', 'Europe/Amsterdam'), '06:00');
  // Between the US (14 March) and EU (28 March) changes the gap is 5 hours.
  assertEquals(convertLocalTime('2027-03-20', '00:00', 'America/New_York', 'Europe/Amsterdam'), '05:00');
  // The day summer time starts in Europe.
  assertEquals(convertLocalTime('2027-03-28', '10:00', 'Europe/Paris', 'Asia/Tokyo'), '17:00');
  assertEquals(convertLocalTime('2027-03-27', '10:00', 'Europe/Paris', 'Asia/Tokyo'), '18:00');
  assertEquals(timezoneCity('America/New_York'), 'New York');
});

Deno.test('a booking reminder is pushed unless its own toggle is off', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'b1', recipient_id: 'u1', type: 'booking_window_opening', subject_id: 'r1' }];
  store.devices = [DEVICE];
  // The other toggles off, this one missing (a row from before it existed): on.
  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: false }];
  let apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['b1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals((payload.aps as { alert: unknown }).alert, {
    title: 'Le Pré Catelan',
    body: 'Bookings for March 2027 open tomorrow at 10:00 (Paris time).',
  });
  assertEquals(payload.type, 'booking_window_opening');

  store.preferences = [{
    user_id: 'u1', push_friend_requests: true, push_followed_venue_events: true, push_booking_reminders: false,
  }];
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['b1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a booking reminder whose row is gone is skipped, not sent blank', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'b2', recipient_id: 'u1', type: 'booking_window_opening', subject_id: 'gone' }];
  store.devices = [DEVICE];
  store.reminder = null;
  const apns = recordingApns();
  const res = await handleRequest(req({ body: { notification_ids: ['b2'] } }), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals(apns.sent.length, 0);
});

Deno.test('an accepted invite link is pushed on the friends toggle, with what it brought', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'i1', recipient_id: 'u1', type: 'invite_link_accepted', subject_id: 'r1' }];
  store.devices = [DEVICE];
  let apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['i1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals((payload.aps as { alert: unknown }).alert, {
    body: 'Julien Martens accepted your invitation. Hof van Cleve is in their Passport too.',
  });
  assertEquals(payload.type, 'invite_link_accepted');

  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: true }];
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['i1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('invite link copy: a join request, a trip, a plain friend link', () => {
  const trip: InviteLinkContent = {
    otherName: 'Anna Verbeek', kind: 'trip', venueName: null, tripTitle: 'Piemonte in May', visitCopied: false,
  };
  assertEquals(inviteLinkCopy('invite_link_join_request', trip).body, 'Anna Verbeek wants to join Piemonte in May.');
  assertEquals(
    inviteLinkCopy('invite_link_accepted', trip).body,
    'Anna Verbeek accepted your invitation and is coming on Piemonte in May.',
  );
  assertEquals(
    inviteLinkCopy('invite_link_accepted', { ...trip, kind: 'friend', tripTitle: null }).body,
    'Anna Verbeek accepted your invitation. You are friends now.',
  );
});

Deno.test('an invite link use whose row is gone is skipped, not sent blank', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'i2', recipient_id: 'u1', type: 'invite_link_join_request', subject_id: 'gone' }];
  store.devices = [DEVICE];
  store.inviteLink = null;
  const apns = recordingApns();
  const res = await handleRequest(req({ body: { notification_ids: ['i2'] } }), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a visit tag is pushed on the friends toggle and asks whether you were there', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 't1', recipient_id: 'u1', type: 'visit_tag_received', subject_id: 'c1' }];
  store.devices = [DEVICE];
  let apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['t1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals((payload.aps as { alert: unknown }).alert, {
    body: 'Kylan says you dined together at Tacite. Were you there?',
  });

  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: true }];
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['t1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);

  store.preferences = [];
  store.visitTag = null;
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['t1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a group invite is pushed on the friends toggle and names the group', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'g1', recipient_id: 'u1', type: 'group_invite_received', subject_id: 'm1' }];
  store.devices = [DEVICE];
  let apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['g1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals((payload.aps as { alert: unknown }).alert, {
    body: 'Kylan invited you to Supper Club.',
  });
  assertEquals(payload.type, 'group_invite_received');

  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: true }];
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['g1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);

  // Answered or withdrawn before the push went out.
  store.preferences = [];
  store.groupInvite = null;
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['g1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('group posts, lists and Chapeaus are never pushed', async () => {
  const store = new FakeStore();
  store.notifications = [
    { id: 'p1', recipient_id: 'u1', type: 'group_post_added', subject_id: 's1' },
    { id: 'p2', recipient_id: 'u1', type: 'group_list_added', subject_id: 's2' },
    { id: 'p3', recipient_id: 'u1', type: 'group_post_chapeau', subject_id: 's3' },
  ];
  store.devices = [DEVICE];
  const apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['p1', 'p2', 'p3'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('hottest place copy names the restaurant and its city, without a dash', () => {
  assertEquals(hottestPlaceCopy({ restaurantId: 'r', restaurantName: 'Tacite', city: 'Amsterdam' }), {
    title: 'A new hottest place',
    body: "Tacite, Amsterdam, is our latest Editor's pick.",
  });
  assertEquals(
    hottestPlaceCopy({ restaurantId: 'r', restaurantName: 'Tacite', city: null }).body,
    "Tacite is our latest Editor's pick.",
  );
});

Deno.test('a new hottest place is pushed to every member, looked up once, with the restaurant id', async () => {
  const store = new FakeStore();
  store.notifications = [
    { id: 'h1', recipient_id: 'u1', type: 'hottest_place_added', subject_id: 'hp1' },
    { id: 'h2', recipient_id: 'u2', type: 'hottest_place_added', subject_id: 'hp1' },
  ];
  store.devices = [DEVICE, { user_id: 'u2', token: 'bb'.repeat(32), apns_environment: 'production' }];
  const apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['h1', 'h2'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 2);
  assertEquals(store.hottestLookups, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals(payload.type, 'hottest_place_added');
  assertEquals(payload.restaurant_id, 'r-tacite');
  assertEquals(payload.subject_id, 'hp1');
  assertEquals(store.pushed.sort(), ['h1', 'h2']);
});

Deno.test('the hottest places toggle: off sends nothing, missing means on', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'h1', recipient_id: 'u1', type: 'hottest_place_added', subject_id: 'hp1' }];
  store.devices = [DEVICE];
  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: false }];
  let apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['h1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);

  store.preferences = [{
    user_id: 'u1', push_friend_requests: true, push_followed_venue_events: true, push_hottest_places: false,
  }];
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['h1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a hottest place taken off before the push is skipped, not sent blank', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'h1', recipient_id: 'u1', type: 'hottest_place_added', subject_id: 'hp1' }];
  store.devices = [DEVICE];
  store.hottest = null;
  const apns = recordingApns();
  const res = await handleRequest(req({ body: { notification_ids: ['h1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals(apns.sent.length, 0);
});

Deno.test('trip tip copy names the friend, the place and its city, without a dash', () => {
  assertEquals(
    tripTipCopy({ authorName: 'Sam', venueName: 'Tacite', city: 'Amsterdam', tripId: 't' }).body,
    'Sam suggested Tacite, Amsterdam, for your trip.',
  );
  assertEquals(
    tripTipCopy({ authorName: null, venueName: 'Tacite', city: null, tripId: 't' }).body,
    'A friend suggested Tacite for your trip.',
  );
});

Deno.test('a trip tip is pushed under the friends toggle, with the trip id', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'k1', recipient_id: 'u1', type: 'trip_tip_received', subject_id: 'tip1' }];
  store.devices = [DEVICE];
  let apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['k1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 1);
  const payload = apns.sent[0].payload as Record<string, unknown>;
  assertEquals(payload.type, 'trip_tip_received');
  assertEquals(payload.trip_id, 't1');

  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: true }];
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['k1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a trip tip removed before the push is skipped, not sent blank', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'k1', recipient_id: 'u1', type: 'trip_tip_received', subject_id: 'tip1' }];
  store.devices = [DEVICE];
  store.tripTip = null;
  const apns = recordingApns();
  const res = await handleRequest(req({ body: { notification_ids: ['k1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a question to friends and its answers are worded plainly', () => {
  const c: FriendAskContent = { askId: 'q', question: 'A special dinner for two', personName: 'Anna', venueName: null };
  assertEquals(friendAskCopy(c, false).body, 'Anna asks: A special dinner for two');
  assertEquals(friendAskCopy({ ...c, personName: 'Bram', venueName: 'Fyr' }, true).body, 'Bram suggested Fyr for your question.');
  assertEquals(friendAskCopy({ ...c, personName: null }, true).body, 'A friend answered your question.');
});

Deno.test('questions and answers are pushed under the friends toggle, with the ask id', async () => {
  const store = new FakeStore();
  store.notifications = [
    { id: 'n1', recipient_id: 'u1', type: 'friend_ask_received', subject_id: 'q1' },
    { id: 'n2', recipient_id: 'u1', type: 'friend_ask_answered', subject_id: 'q1' },
  ];
  store.devices = [DEVICE];
  let apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['n1', 'n2'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 2);
  const payloads = apns.sent.map((m) => m.payload as Record<string, unknown>);
  assertEquals(payloads.map((p) => p.type).sort(), ['friend_ask_answered', 'friend_ask_received']);
  assert(payloads.every((p) => p.ask_id === 'q1'));

  store.preferences = [{ user_id: 'u1', push_friend_requests: false, push_followed_venue_events: true }];
  apns = recordingApns();
  await handleRequest(req({ body: { notification_ids: ['n1', 'n2'] } }), store, apns.send, SECRET, NOW);
  assertEquals(apns.sent.length, 0);
});

Deno.test('a question deleted before the push is skipped, not sent blank', async () => {
  const store = new FakeStore();
  store.notifications = [{ id: 'n1', recipient_id: 'u1', type: 'friend_ask_received', subject_id: 'q1' }];
  store.devices = [DEVICE];
  store.friendAsk = null;
  const apns = recordingApns();
  const res = await handleRequest(req({ body: { notification_ids: ['n1'] } }), store, apns.send, SECRET, NOW);
  assertEquals(res.status, 200);
  assertEquals(apns.sent.length, 0);
});
