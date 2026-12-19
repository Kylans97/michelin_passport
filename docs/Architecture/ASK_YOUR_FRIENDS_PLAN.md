# Ask your friends: plan

Written 2026-12-19. Product owner, 2026-12-19: "wat als je in de app ook kan
chatten met vrienden, of je bijvoorbeeld kan vragen om aanbevelingen aan je
vrienden in de app?", then, on the proposal to build a structured question
instead of an open chat: "Ja, schrijf het plan".

Status: phase 1 built on `claude/ask-your-friends-plan` (2026-12-19). Migration
`20261102500000_add_friend_asks.sql` and the `send-push` function applied to
production 2026-12-19; the app part is not in a build yet.

Decided 2026-12-19 when building phase 1 (product owner: "Het hoeft niet
gelinkt te zijn aan een trip. Je kan ook gewoon willen gaan eten en niet weten
wat er leuk zou zijn"): a question needs no trip and no place; "anywhere" is
the default. The five open questions below were taken as proposed. Two
changes in building: thanking with Chapeau moves to phase 2 (a Chapeau on an
answer would reach older builds as a Chapeau notification they cannot name),
and an answer's author is named only to the asker and to the answerer's own
friends; to the other friends asked it is "a friend of" the asker.

## What it is

A member asks friends a question about where to go. Friends answer with
places from the catalogue, each with one line of their own. The answers come
back as cards the member can save to the wishlist, a trip or a list. When the
member later goes to one of those places, the friend who suggested it hears
about it.

It is not a chat. There are no threads, no typing indicators and no read
receipts. Every answer is a real restaurant or hotel, so it joins the graph
of venues, friends, trips and the Passport, which a message in a chat would
not.

Why not a chat: members already message each other on WhatsApp, and a chat in
Mantelier would become a second, mostly empty inbox. A chat also brings
moderation, push volume and the storage of private messages, all for
something that has nothing to do with food. A question with venue answers
covers most of what people would use a chat for here, and it can grow later
(see Phase 3).

## What already exists and is reused

| Exists | Where | How it is used here |
|---|---|---|
| Accepted friends, blocks | `friendships`, `is_friend()`, blocks | Who can be asked and who can answer. Never across a block. |
| Trip tips | `trip_tips`, `suggest_trip_tip`, `20261102270000` | The closest relative: a friend suggests a restaurant or hotel for a trip you show on your profile, unasked. An ask about a trip shows its tips beside the answers, and the For you rule that ranks a trip tip first is extended to answers. |
| Friend recommendations | `venue_recommendations`, `20261101980000` | A friend's standing note on a venue they visited. Offered as the default line when they answer with that venue. |
| Groups | `groups`, `group_members`, `group_notify_members`, `20261102130000` | A group can be the audience of an ask (Phase 2). |
| Chapeau | `chapeaus`, `give_chapeau` | The way to say thank you for an answer: a new subject type. |
| Notifications and push | `notifications`, readers up to `get_notifications_v13`, push trigger | New types, a new reader pair (v14); older readers filter the new types out, as every previous addition did. |
| Wishlist, trips, member lists | `wishlist`, `planned_trips`, `member_lists` | Where a saved answer goes. |
| Reports | `content_reports` | Answers and asks carry free text, so both can be reported. |
| Catalogue search | Explore search | Used by the answerer to pick a place. |

## The flow

### Asking

Entry points, each pre-filling where it can:
- Friends tab: "Ask your friends".
- A trip: "Ask friends for tips", with the trip's cities and dates.
- A city page or an empty search: "Ask your friends about Lisbon".

The compose sheet:
1. **The question**, one line, up to 200 characters. Placeholder: "A special
   dinner for two in Lisbon".
2. **Where**: a catalogue city, a country, or the trip. Optional, but asks with
   a place get better answers and make "From your Passport" possible.
3. **What**: restaurants, hotels, or both.
4. **Who**: all friends, chosen friends, or (Phase 2) a group.

Then Send. The ask stays open for 14 days, or until the trip's last day when
it is about a trip, and the member can close it earlier.

### Answering

The friend gets a notification ("Anna asks: A special dinner for two in
Lisbon") and opens the ask:
- **From your Passport**: their own visits in that city first, with their
  stamp and score, one tap to suggest. This is what makes answering quick,
  and why an ask with a place works better.
- **Search** the catalogue for any other place.
- **One line** of their own, up to 280 characters, prefilled with their
  standing recommendation of that venue if they wrote one.
- Up to 5 places per friend per ask.
- "No idea" closes it for them quietly; the asker is not told.

### Reading the answers

The ask fills with cards. The same place suggested by two friends shows once,
as "Anna and Bram". Each card has save to wishlist, add to the trip, add to a
list, and Chapeau to thank the friend. The ask shows how many friends
answered, never who stayed silent.

### Closing the loop

When the asker logs a visit to a place from their answers within 12 months,
the friend who suggested it gets "Eva went to Fyr on your tip", with Chapeau
open to them as well. Only when that visit is visible to friends: a private
visit never tells anyone.

## Database (Phase 1)

One migration, after the highest number at the time of writing. Sketch, not
final:

- `friend_asks`: `id`, `author_id`, `question` (1 to 200), `city_id` null,
  `country_code` null, `trip_id` null (on delete set null), `wants`
  (`restaurant`, `hotel`, `both`), `closes_at`, `closed_at` null,
  `created_at`.
- `friend_ask_recipients`: `ask_id`, `user_id`, `group_id` null (Phase 2),
  `passed_at` null (for "No idea"), primary key (`ask_id`, `user_id`).
- `friend_ask_answers`: `id`, `ask_id`, `author_id`, `entity_type`
  (`restaurant`, `hotel`), `entity_id`, `note` (null, or 1 to 280),
  `created_at`; unique (`ask_id`, `author_id`, `entity_type`, `entity_id`).
- RLS on all three. An ask and its answers are readable by its author and its
  recipients, and only while they are still friends and not blocked. All
  writes go through `SECURITY DEFINER` functions, each with its own
  `revoke execute ... from public, anon` in the same migration:
  `create_friend_ask`, `answer_friend_ask`, `pass_friend_ask`,
  `remove_friend_ask_answer`, `close_friend_ask`, `delete_friend_ask`,
  `get_friend_asks` (mine and for me), `get_friend_ask`.
- Notification types `friend_ask_received` (pushed, under the friends push
  setting), `friend_ask_answered` (one notification per ask while unread,
  updated as answers arrive, as Chapeau does) and `friend_ask_tip_used`.
  New reader pair `get_notifications_v14` and
  `get_unread_notification_count_v14`; v13 and older filter the three types
  out.
- `chapeaus` gains subject type `friend_ask_answer`; `content_reports` gains
  `friend_ask` and `friend_ask_answer`.
- Limits: 5 open asks per member, 50 recipients per ask, 5 answers per friend
  per ask.
- Usage events for asks created, answered, passed, saved and tips used, by
  name only, as the other features do.

Everything above is additive. Shipped builds never call the new functions and
never see the new notification types.

## Phases

**Phase 1, the core.** Ask all friends or chosen friends; answers with a note;
From your Passport; save to wishlist, trip or list; Chapeau as thanks;
notifications; reports. App only.

**Phase 2, the graph.** Groups as the audience. Answers rank in Explore For
you the way trip tips do. "Went on your tip" notifications. Asks from a trip
show its trip tips beside the answers.

**Phase 3, later and only if Phase 1 is used.** The website, in the account's
Together pages. Events, wine estates and journeys as answers. Short replies
under an answer (still no open chat). When an ask has no answers after 48
hours, an offer to ask the Mantelier concierge instead.

## How we'll know it works

- Share of asks that get at least one answer, and the time to the first one.
- Answers per ask, and the share saved to a wishlist, trip or list.
- Visits within six months to a place that came from an answer.
- Whether members who ask come back more often than those who don't.

## To decide before building

1. **Can friends see each other's answers to the same ask?** Proposed: yes, so
   nobody suggests the same place twice and they can add "me too". The other
   option keeps each answer between the answerer and the asker.
2. **"All friends" at once?** Proposed: yes, but that is one push to every
   friend. The other option allows chosen friends and groups only.
3. **"Went on your tip".** Proposed: only for visits visible to friends, and
   only within 12 months.
4. **How long an ask stays open.** Proposed: 14 days, or the end of the trip.
5. **The name in the app.** Proposed: "Ask your friends", with the question
   itself as the title of the card.
