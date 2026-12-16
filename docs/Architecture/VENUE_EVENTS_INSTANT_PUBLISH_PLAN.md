# Venue events: live on submission, checked afterwards

Written 2026-12-16. Status: migration `20261102480000_publish_venue_events_on_submit.sql`
written and tested on a local replay; applied to production on 2026-12-16 by the product owner, read back and the ledger in agreement (231). App changes on the
same branch, not in a build.

## The request

Product owner, 2026-12-16: "wanneer een venue geclaimd is het proces voor
het plaatsen van events makkelijker willen maken. Dat het gelijk geplaatst
wordt, dat ik een melding krijg voor een check en als het niet goed is dat
kan laten weten bij de venue."

## What changes

| Step | Before | After |
|---|---|---|
| Venue submits | `submitted`, invisible | `published` at once, `reviewed_at` null |
| Followers of the venue | told on approval | told at once (existing fan-out on the host link) |
| Admin | email, queue item | the same email and queue item, unchanged |
| Admin, all fine | "Approve and publish" | "Mark as checked": `reviewed_at` set, venue not told |
| Admin, not fine | "Reject with a note" | "Take offline with a note": offline, venue gets `event_rejected` with the note |
| Venue edits a rejected event | back to review | back to review (unchanged): after a rejection the next version waits |
| Venue edits a live event | live at once, in `event_edits` | unchanged |

Who may submit is unchanged: only an active manager of the host venue
(`is_active_venue_manager()`), so only a claimed venue. Every rule in
`validate_venue_event` still holds (V1 types and tags, at most a year
ahead in the event's own timezone, no invented times).

## Why no new notification type

A "note, but stay online" message would need a new type, and installed
builds throw on a type they don't know, so it would mean new versions of
every notification reader. Taking an event offline with a note already
reaches every build. A note that keeps the event online can come later, in
the build that adds the next notification reader.

## Compatibility

- The admin on the shipped build sees the event in the queue as before;
  its "Approve and publish" marks it checked, its "Reject" takes it
  offline. Both are correct.
- A venue on the shipped build sees "Submitted for review." after
  submitting, while the event is in fact live. Wrong wording, nothing
  broken. The next build says "Your event is live."
- Apply the migration before shipping the build that says "live": the
  other order would tell a venue its event is live while it still waits.

## Trade-offs to know

- **Followers hear before the check.** An event later taken offline has
  already been announced to the venue's followers. Holding the follower
  notification until the check is possible but means the event is live
  without its announcement for a while.
- **Edits before the check** also land in `event_edits` and show in the
  queue as "changed since approval". Harmless, slightly noisy.
- **The admin email** is still worded by `notify-venue-submission` as a
  submission. Rewording it means redeploying that Edge Function.

## Tested (local replay of all migrations, 2026-12-16)

Manager submits: published, unchecked, the follower got
`followed_venue_event`, the admin email was attempted (no vault secret
locally, logged and skipped). Admin queue shows it; "check" removes it,
the venue gets no notification, a second check is refused. Take offline:
`rejected`, note stored, the manager gets `event_rejected`; the manager's
edit sends it back to `submitted`, it is in the queue, approval publishes
it and sends `event_approved`. A non-manager is refused. `anon` cannot
execute `submit_venue_event`, `admin_approve_event` or `get_review_queue`.
Production on 2026-12-16 had no event submitted by a venue (read-only
check), so applying it changes no existing event.
