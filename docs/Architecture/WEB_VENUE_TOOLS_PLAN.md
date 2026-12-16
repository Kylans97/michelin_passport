# Venue tools on the website

Written 2026-12-16. Status: phases 1 to 4 built and merged the same day (live on mantelier.app); the invite link built the same day on `claude/web-venue-invite`, not merged yet. No migration needed for any of them. Open questions answered the same day.

## The request

Product owner, 2026-12-16: "Als een venue houder geen iphone heeft kan hij
of zij geen pagina claimen en geen events aanmaken en niks aanpassen. Dat
wil ik eigenlijk ook allemaal mogelijk maken op de website", and on being
asked what to plan first: "Venue tools on web".

So: on mantelier.app someone can make an account, claim a venue, and do
everything a venue manager can do in the app.

## A decision this revises

`site-next/src/lib/account/client.ts` records a decision of 2026-11-16: no
sign-up on the site, accounts are made in the app. A venue without an
iPhone cannot make one, so this plan reverses it for sign-up. The reason
given then for leaving out password reset (a reset link only works on the
device that asked for it) still holds and is unaffected: sign-up here uses
the six digit email code, which has no link.

## What already exists

**The backend needs nothing new.** Every venue action in the app is
already an RLS-protected insert or a `SECURITY DEFINER` RPC that checks
`is_active_venue_manager()` itself. The site uses the same anon key and the
member's own session, so it can call exactly what the app calls and can do
nothing the app cannot. No policy, grant or function changes; no
`service_role` anywhere near the site.

| Area | What the app calls |
|---|---|
| Claim | insert into `claims_restaurants` / `claims_hotels` / `claims_private_chefs` / `claims_vineyards`; the `notify-venue-claim` email fires from the insert trigger |
| My venues | `venue_managers_*` joined to `*_full` |
| Team invites | `accept_venue_invite`, `decline_venue_invite`, `send_venue_invite`, `create_venue_invite_link`, `get_venue_invite_link` |
| Events | `get_venue_events`, `submit_venue_event` (live at once since 20261102480000), `update_venue_event`, `cancel_venue_event`, `event_tags`, `event_tag_assignments`, `countries` for time zones |
| About, Instagram, signature dish, team | insert into `venue_about_submissions`, `venue_instagram_submissions`, `venue_signature_dish_submissions`, `venue_team_submissions` (reviewed in the app) |
| Contact | `set_venue_contact` (website, phone) |
| Hours | `set_restaurant_opening_hours`, `add_restaurant_closure`, `remove_restaurant_closure`, `set_restaurant_booking_window` |
| Features | `set_venue_features` |
| Photos | upload to the private pending bucket plus insert into `venue_photo_submissions`; `reorder_venue_photos`, `set_venue_photo_framing`, `set_venue_card_photo` |

**The site** (`site-next/`, Astro, static output) already has sign-in
(Apple, email code, email and password, two-step) and twelve member pages
under `/account` that render in the browser from the member's session.
The venue tools follow that same pattern: static shells, filled in the
browser, `noindex`.

## What to build, in order

Each phase ships on its own; after phase 2 a venue without an iPhone can
already claim and post events.

### 1. Sign-up on the site (1 to 2 days)

- "Continue with email" may create an account: `shouldCreateUser: true`,
  then the code, then the app's welcome walkthrough and its profile setup
  (username through `username_available`, then the same profile write),
  see decision 3 below.
- The same terms line the app shows on sign-up
  (`AuthTermsAgreement`): "By creating an account you agree to the Terms
  and the Privacy Policy", with links.
- Continue with Apple: an Apple account without a username is today signed
  out again with a pointer to the app; it gets the username step instead.
  The site's Apple sign-in depends on the OAuth secret that expires every
  six months (`scripts/apple-oauth-secret.mjs`).
- Email and password sign-up stays app only (it needs a confirmation link).

### 2. Claim and events (4 to 5 days)

- `/account/venues`: the venues you manage and your open claims with
  their status. *Correction while building (2026-12-16): no team invites.
  `venue_invites` and its RPCs are a venue's invite link for guests
  (whoever opens it follows the venue), not an invitation to co-manage,
  so they don't belong here.*
- Claim: search the live views (`restaurants_full`, `hotels_full`,
  `private_chefs_full`, `search_vineyards`) the way the app does, one
  word per filter; on production a search over all restaurants takes
  19 ms (read only, 2026-12-16). Pick a venue, fill in the same fields
  as the app's claim form. Public claim copy names restaurant, hotel or
  vineyard only; private chefs are onboarded by the owner.
- Events: list, create, edit, cancel. The form keeps every event rule:
  date only, known start with unknown end, fully timed, and multi-day
  date-only; times are never filled in for the venue; the time zone comes
  from the venue's country; types and tags stay two separate fields. Copy
  as in the app: "Publish event", "Your event is live."
- *Built (2026-12-16):* `/account/welcome`, `/account/venues`,
  `/account/claim`, `/account/venue` and `/account/event`, plus a Your
  venues tile on the account page. The event map is Leaflet with
  OpenStreetMap tiles, loaded only when an event is held elsewhere, and
  opens on the venue's own pin.

### 3. The venue page (3 to 4 days)

About text, Instagram, signature dish, team, contact, opening hours and
closures, booking window, features. Each screen mirrors the app's: what
goes to review says so, what goes live at once says so.

*Built (2026-12-16):* `/account/venue` is now the venue's hub, with the
app's section rows and their one-line summaries above the events, and
one page per section: `/account/venue-profile` (about text and
Instagram), `venue-contact`, `venue-hours` (with closed days),
`venue-booking`, `venue-team`, `venue-features` and `venue-dish`. Which
sections a venue has follows the app: hours and booking window for
restaurants, team and signature dish for restaurants and hotels, no
features for an estate. Two things stay in the app for now: a new team
portrait (it needs the photo checks of phase 4; a name or text sent from
the website keeps the current portrait) and the venue's invite link with
its QR code (not in this phase's list).

A "View your page" link opens the live page in the app's style on the
site (restaurants only: hotels, private chefs and estates have no page
on the website yet). The public restaurant pages are static and rebuilt every three hours
(`.github/workflows/site-next.yml`, cron `17 */3 * * *`), so an edit shows
in the app at once and on the website within three hours. The tools say
that plainly.

### 4. Photos (3 to 4 days)

The hardest part, because the app does work on the phone that the site
must do in the browser:

- **Compression**: same longest edge and JPEG quality as
  `lib/data/services/venue_photo_pipeline.dart`, done with a canvas, never
  uploading an original. Photo egress is the main cost risk.
- **Near-duplicate fingerprint**: the app computes a DCT perceptual hash
  (`computeVenuePhotoHash`, 32×32 DCT, 8×8 block) and the server compares
  it against the venue's other photos. The site needs a TypeScript port
  that gives the same hash for the same image. Test it on a fixed set of
  photos hashed by the Dart code; a port that drifts makes duplicates slip
  through or flags good photos. If the two cannot be made to agree, the
  fallback is one shared implementation in an Edge Function, which would
  be a separate decision.
- Reorder, header framing and card photo through the three RPCs, with a
  drag to reorder and the same focus and zoom controls.

*Built (2026-12-16):* `/account/venue-photos` (the published photos with
Cover, Adjust framing and the arrows, the card photo, my photos awaiting
review or not approved), `venue-photo-add` (the rules, choose, check,
frame each one as the header, submit; at five photos, choose the one it
replaces), `venue-photo-framing` and `venue-card-photo`; Photos is a
section on the hub for every kind of venue. The Team page now takes a
portrait as well. Reorder uses the app's arrows, not a drag: same steps as
the app, as decided for every phase.

The fingerprint port agrees with the Dart code bit for bit: nine photos
(JPEG and PNG, 1080 to 4032 px) hashed by `computeVenuePhotoHash` and by
the browser gave 0 differing bits, on the original file and after each
side's own compression; the hash stored for a photo uploaded from the
website equals what the Dart code computes from the uploaded file. The
Edge Function fallback is not needed. Not covered by that set: photos
with an EXIF rotation and wide-gamut (Display P3) iPhone photos, where
the browser's and the app's decoders may differ slightly; the server
flags anything within 10 bits, so a small difference still counts as a
duplicate.

The header frame on the website has the shape of a 393-point iPhone with
a 59-point status bar; the app measures the phone it runs on, so the
shaded strip can sit a few points differently there.

### The invite link (added 2026-12-16)

Product owner: "Bouw de invite link ook op de website". *Built:*
`/account/venue-invite`, as the app's VenueInviteScreen: the venue's one
standing link (made the first time the page opens, through
`create_venue_invite_link`), its code, the QR code, Copy link, the QR
code as the app's print-ready PNG (1200 px, deep green on warm white,
120 px quiet zone), the follow count from `get_venue_invite_link` (under
5 not shown, never who) and Make a new link. A row on the hub with the
app's summary. Two differences, on purpose: estates get no row, since
`invite_link_venue_exists` refuses them and the app's row would only
fail; and Share link appears only where the browser has a share sheet
(phones, Safari), elsewhere Copy link and Download QR code do that work.

## Not in this plan

- Admin review on the website. Review stays in the app (two-step admins).
- Prices: managers cannot edit menu prices in the app either.
- Android. Planned separately.

## Checks before each phase merges

- Run against a local replay of every migration
  (`PUBLIC_AUTH_SUPABASE_URL` / `PUBLIC_AUTH_SUPABASE_ANON_KEY` in
  `site-next/.env`), as a manager and as a non-manager; the non-manager
  must be refused by the database, not only hidden by the page.
- The same action done in the app and on the site leaves the same rows.
- Looked at in the browser on a laptop and on a phone width.
- Nothing reaches production by any route other than the member's own
  session.

## Decisions by the product owner

Answered on 2026-12-16.

1. **Sign-in for venue managers**: one step is enough. Two-step stays
   required only for admins (`is_admin()` and `aal2`, unchanged).
   ("venue managers mogen gewoon met 1 stap inloggen")
2. **Claim form and the other venue screens**: the design may be better on
   the website than in the app, but the amount of text and the number of
   steps stay the same as in the app. ("als het design beter kan op de
   website dan graag mooier of beter maken. Maar hoeveelheid tekst en
   stappen wel gelijk houden.")
3. **Welcome**: a member who signs up on the site gets the same welcome as
   in the app: the walkthrough (`WelcomeFlow`) and then the profile setup
   (`ProfileSetupScreen`), in that order, as `ProfileSetupGate` does.
   Finishing it sets `profiles.has_seen_welcome`, so the app does not show
   it a second time when that member later installs it. ("Ja laten we wel
   dezelfde welkom doen als in de app.")

## Estimate

About two to three weeks in all. Phases 1 and 2, sign-up, claiming and
events, take about one week and solve the problem that started this.
