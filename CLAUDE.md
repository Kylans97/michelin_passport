# CLAUDE.md

Project context for Claude Code sessions. Read this before touching anything.

Working title: **Chasing Stars** (not final — a rename is in progress; do not
propagate the name into new identifiers, bundle IDs or table names).

---

## What this is

A Flutter + Supabase mobile app, plus a planned public content website, for
discovering and recording exceptional gastronomy. Benelux-first, global audience.

The loop is: **discover → follow → see what's happening → plan → attend →
keep it in your Passport.**

It is not a restaurant directory and not a booking marketplace. The
differentiator is the connected graph — Restaurant/Hotel/Chef ↔ Events ↔
Friends ↔ Trips ↔ Passport ↔ editorial — not the number of venues.

**Events are the primary pillar.** Curated high-end gastronomy events across
Europe: four-hands dinners, guest-chef collaborations, winemaker dinners,
galas, festivals. Optimise architecture and UI decisions for that.

Design register: private members' club / luxury editorial, not database UI.
Deep forest green + ivory, editorial serif, generous spacing, restrained
controls. Gold is reserved in-product for MICHELIN stars and Keys.

---

## Where the detail lives

| Topic | Path |
|---|---|
| Database schema and every convention | `docs/Architecture/Michelin_Database/DATABASE_ARCHITECTURE.md` |
| Data-collection orientation and settled decisions | `docs/Architecture/Michelin_Database/START_HERE.md` |
| Product vision | `docs/VISION.md`, `docs/Vision/` |
| Design | `docs/Design/` |
| Engineering notes | `docs/Engineering/` |
| Planning | `docs/Plannnig/` (sic — misspelled in the repo) |

Read the relevant doc before proposing changes in its area. Do not restate
its contents here.

---

## Settled decisions — do not reopen

These were decided deliberately. If a task appears to require breaking one,
stop and say so rather than working around it.

### Relationships
- Relationships live **only** in the `hotel_restaurants` join table.
- `restaurant_names`, `restaurant_codes`, `has_michelin_restaurant` were
  removed from hotels; `hotel_id`, `hotel_code`, `hotel_name` were removed
  from restaurants. **Do not put them back.**
- Anything else that looks like a relationship is a view.

### Hotel scope — three rules, mutually exclusive by construction
1. `hotels` holds **only** MICHELIN Key hotels and hotels ranked on The
   World's 50 Best Hotels (1–100), Key or not — the latter widened by
   decision on 2026-10-28, `michelin_keys` NULL when no Key is confirmed.
   A hotel that **held** a Key and loses it stays, exactly like a
   restaurant that loses its stars: `michelin_keys` NULL, a current
   `award_history` row with NULL for the new edition, the earlier Key kept
   as history. Guides show only the current list; search, visits and the
   Passport keep the hotel. *Revised 2026-10-31, decided by the product
   owner (QA-387).* No stub rows for any other property, ever.
2. `hotel_restaurants` holds only verified links to hotels already in
   `hotels`.
3. A restaurant in a hotel that is **not in `hotels`** stores the property
   in `restaurants.property_name` — no hotel row, no link row.

`property_name` is free text and **must never be joined on**.

### Identity
- `id` is a Postgres-generated `uuid`. Never written into CSVs.
- `hotel_code` / `restaurant_code` are the stable human keys. Keep both.
- **Never match on name.** Search, dedupe and linking key on code + country.
  Two brand clusters exist inside Switzerland alone (IGNIV, La Brezza).
- Google Place ID uniqueness is **per table, never across tables**. Shared
  IDs between a hotel row and a restaurant row are deliberate.

### Data source of truth (corrected 24 August 2026)
- **The live Supabase database is authoritative. The master CSVs
  (`restaurants_master.csv`, `hotels_master.csv`, `hotel_restaurant_links
  .csv`) are an export of it, never an import into it.** They were the
  original import source; production has since grown beyond them (588
  restaurants and 88 hotels exist only in the database, plus a `phone`
  column on `restaurants` no CSV ever carried) and they were never
  refreshed. Do not treat their row counts or schema as current.
- `START_HERE.md`'s own "Source files" section and its "No phone numbers"
  settled decision predate this correction and describe the pre-build
  planning snapshot, not the present state — both are marked superseded
  in place there, not deleted, per this project's own "log near-misses,
  not just failures" standard.
- Current, dated read-only exports taken directly from production live
  alongside the frozen originals in `supabase/data/` as
  `*_LIVE_20260824.csv`. See `START_HERE.md`'s superseded notice for the
  full file list and what each one covers.

### Awards
- `michelin_stars = 0` is valid — World's 50 Best entries without a star.
  Never render as "no award".
- `michelin_keys` in 1–3, `michelin_stars` in 0–3.
- Historical experiences stay meaningful even when a guide or award changes.

### Events
- **Known calendar date ≠ known clock time.** The model supports date-only,
  known-start/unknown-end, fully timed, and multi-day date-only events.
  **Unknown times are NEVER fabricated.**
- Store `timestamptz` plus the venue's IANA timezone; render in the event's
  own timezone, never the viewer's.
- Link semantics are explicit: **host**, **venue**, **participant**.
- V1 types: Dinner, Lunch, Festival, Gala, Tasting, Brunch, Party.
  V1 tags: Wine, Winemaker, Wild/Game, Guest Chef, Four Hands, Charity.
  Types and tags are separate dimensions — do not merge them.
- Discovery ranking (Step 8A), in order: trip relevance → friend Going →
  followed host → friend Interested → popularity → chronology.
  **New filtering runs before this ranking, never replaces or duplicates it.**
- Passport stamps come only from **confirmed attendance**. Interested/Going
  never creates a stamp.

### Venue permissions
- `venue_managers_restaurants` / `_hotels` / `_private_chefs` are the
  **single source of permission** to edit a venue. A claim is a historical
  request; a permission is current state. **Never read the claims tables
  to decide whether someone may edit** — check `is_active_venue_manager()`.
- `has_approved_venue_claim()` **no longer exists.** It conflated request
  and grant; `is_active_venue_manager()` replaced it, and eight policies
  were migrated onto it.
- Active access is the absence of revocation: **`revoked_at is null`**.
  There is deliberately no `status` column.
- **Review happens in the app**, by the small, explicit set of admins
  listed in `public.admins`. `is_admin()` is the **single source of that
  permission**, the way `is_active_venue_manager()` is for venue edits.
  Since 2026-11-02 it is true only for a session that passed two-step
  sign-in (`aal2`): a password alone is never admin. Decided by the
  product owner; `20261101220000_admins_require_two_step.sql`.
  Every review action — approving or rejecting a claim, an about text, a
  photo, and later an event — is a `SECURITY DEFINER` RPC (or, for photo
  publishing, the `publish-venue-photo` Edge Function) that checks
  `is_admin()` and records `auth.uid()` as the reviewer. There is no
  client write to any moderation column, and no client policy or grant on
  `public.admins`: admins are added by hand in the dashboard, the one step
  that stays there on purpose. Approving a claim grants the manager
  permission in the same call. An admin may approve their own
  submissions. The dashboard functions with `service_role` and the
  snippets in `docs/Engineering/VENUE_CLAIM_OPERATIONS.md` remain as the
  **fallback**, not the normal path. *Revised 2026-10-28 (was: "There is
  no in-app admin identity and none is planned — review happens through
  the dashboard with `service_role`"), decided by the product owner;
  introduced by `20261017120000_add_in_app_review.sql`. Plan:
  `docs/Architecture/VENUE_EVENTS_AND_ADMIN_REVIEW_PLAN.md`.*
- **A venue's own event goes live on submission and is checked
  afterwards**, unlike its about text, photos, team and claims, which
  still wait for review. `submit_venue_event` publishes it with
  `reviewed_at` null; the admin email still goes out and the event stays
  in the review queue until an admin marks it checked
  (`admin_approve_event`) or takes it offline with a note
  (`admin_reject_event`). Once taken offline, the venue's edited version
  waits for review again. *Decided by the product owner on 2026-12-16
  (was: a new event waits for approval);
  `20261102480000_publish_venue_events_on_submit.sql`, plan
  `docs/Architecture/VENUE_EVENTS_INSTANT_PUBLISH_PLAN.md`.*

### Venue-supplied content
- **Only factual, verified data originates from us**: MICHELIN stars,
  Keys, World's 50 Best, Gault & Millau, and the verified location
  fields. All descriptive text and all photos come from the venue. Any
  descriptive copy we've filled in ourselves is a **starting value, not
  something we own** — a venue's own submission is never a correction to
  defer to, it's the actual source taking over.
- **Venue logos are not used**, anywhere in the app: we hold no rights
  to them. *Revised 2026-12-01 by the product owner ("die eigen logo's
  voor restaurants voor hottest place wil ik toch niet gebruiken ivm
  rechten die ik niet heb"); was: a logo copied from the venue's own
  website as a starting value (`20261102180000`). A hottest place
  without a photo shows one of five Hottest Places line drawings
  (`HeaderDrawing.hottest`) instead. `hottest_places()` still returns
  `logo_url` and the rows in `venue_logo_starting_values` still exist;
  the app no longer reads either.*
- `venue_about_submissions` holds a venue's own about text, pending
  review; `venue_about_current` is the view resolving the latest
  *approved* one. Verified data is never overwritten by a submission.
- Photo ordering lives on the **published** tables (`restaurant_photos` /
  `hotel_photos` / `private_chef_photos`), never on submissions, and
  changes only through the `reorder_venue_photos` RPC — never a direct
  client-side `display_order` write.
- A manager may change only the **order**, the **framing**, and **which
  approved photo is the card photo** of their venue's published photos —
  never the image itself (`image_url`) or its `alt_text`. Framing is a
  focus point plus a zoom factor, kept twice per photo: the header crop
  (`focus_x`/`focus_y`/`zoom`) and the card crop (`card_focus_x`/
  `card_focus_y`/`card_zoom`); focus 0–1, zoom 1–4. It is presentation of
  the same verified photo, not new content, so it goes live with no
  review. Order changes only through `reorder_venue_photos`, header
  framing only through `set_venue_photo_framing`, the card photo and its
  crop only through `set_venue_card_photo` — never a direct client-side
  write to any of them. A `BEFORE UPDATE` trigger refuses every direct
  manager write to `image_url`, `alt_text` and all the framing and card
  columns, since RLS itself cannot restrict which columns an update
  touches. Header framing set at upload travels on the submission and is
  carried across by `approve_venue_photo`, which also keeps a replaced
  card photo the card photo. *Revised 2026-10-28 twice, both decided by
  the product owner (was: "only `display_order`"): framing without a
  re-review (`20261014120000_add_venue_photo_framing.sql`), then a
  separate card photo (`20261015120000_add_venue_card_photo.sql`).*
- The **cover** is a venue's lowest-`display_order` published photo; it
  leads the detail page (`restaurants_full`/`hotels_full.cover_photo_url`
  plus `cover_focus_x`/`cover_focus_y`/`cover_zoom`). Choosing a cover
  means reordering; there is no separate cover column. The **card
  photo** — what every card shows (Explore, search, Passport, Wishlist,
  Rankings, Guides, the chef card) — is the photo flagged `is_card` (at
  most one per venue), else the cover: `card_photo_url` plus
  `card_focus_x`/`card_focus_y`/`card_zoom` on the same views.
- A manager's "Preview my page" (`VenueManagementScreen._openPreview`)
  renders the **real** `RestaurantDetailScreen`/`HotelDetailScreen`/
  `PrivateChefDetailScreen`, given their pending content via optional
  override params (`aboutTextOverride`, `photoUrlsOverride`/
  `photosOverride`, `isPreview`) — never a separate replica screen, so it
  cannot drift from what a visitor actually sees. `isPreview` only skips
  *personal* state (visits/stays/wishlisted/following); venue-level
  content (award history, hosted events, linked hotel/restaurants, chef
  history/education) always loads live, and mutating controls stay
  visible but inert rather than hidden.
- `VenueDetailHero` (Restaurant/Hotel), `PrivateChefHero`, and
  `EventDetailHero` stay three separate widgets — **settled, do not
  unify**. Each already diverges in chrome, data shape and interaction
  (AppBar presence, gallery vs. single cover, differing action rows), and
  a forced shared hero would trade that clarity for an abstraction with
  no real reuse behind it.

### Out of scope
No Bib Gourmand or unstarred MICHELIN Guide entries. No Green Star in award
history. World's 50 Best is in scope.

**The catalogue is no longer limited to MICHELIN, World's 50 Best and
Gault&Millau restaurants** (product owner, 2026-10-28: "this also means
dropping the rules for only michelin star, 50 best or gault millau
restaurants"). Any restaurant Mantelier chooses can be added, through our
own editorial **Selection**: `inclusion_reason = 'editorial_selection'`,
current membership in `editorial_selections` where `removed_on is null`.
Shown as "Mantelier Selection"; the brand name stays out of identifiers.
It is editorial judgement, not an award — never gold, `michelin_stars`
NULL when unstarred — and every Selection restaurant is chosen
individually and verified like any other catalogue row.

---

## Working standards

**Never guess.** Every data decision must be traceable and verified, not
inferred. When a lookup returns the wrong record, hold it back and log it —
do not import it and do not quietly fix it.

**Log near-misses, not just failures.** The QA log runs to 174 entries
because it records reasoning, not only errors. Two logs, two conventions:
data corrections go in the Michelin_Database changelog
(`docs/Architecture/Michelin_Database/CHANGELOG.md`), with an issue id
from `qa_issues.csv` — that is where an issue id comes from and what it
is for, and traceability there is the whole point of the never-guess rule
above. Engineering changes go in the app's `CHANGELOG.md`
(`docs/Plannnig/CHANGELOG.md`), Keep a Changelog format, with near-misses
under Fixed — an issue id is filing without a function there; what
matters is what broke and why it would recur. Engineering changes
include schema and backend changes even when no build ships alongside
them — a migration applied to production is not nothing just because no
app code changed that day. Each entry belongs to the release it goes out
alongside: applied before a build, it sits in that build's own section;
applied after, it sits under Unreleased until the next one.

**Treat published totals from secondary sources as unverified.** Only
per-guide selections published by MICHELIN itself proved reliable.

**Report honestly.** State what was not testable rather than implying full
coverage. Disclose when a check was skipped and why.

---

## UI principle

The discovery engine can be sophisticated while the interface stays calm.

Do not build a screen full of permanent filter chips, badges, ratings and
database controls. Preferred shape:

> search → one elegant Filters affordance → subtle active-filter summary →
> personalised ranked feed → editorial cards → rich detail

---

## Security and infrastructure

- **RLS is mandatory on every user table.** The `anon` key ships inside the
  published Flutter app and is public. `profiles`, `visits`, `photos`,
  `wishlist`, `follows`, event attendance — all of them.
- **Every new `SECURITY DEFINER` function needs its own explicit
  `revoke execute on function ... from public, anon;`, written in the same
  migration that creates it.** This project's Supabase instance auto-grants
  `anon` (via PUBLIC) execute on every new function in `public`, and —
  confirmed by direct testing (20260925170000, PG 17) — `alter default
  privileges ... revoke execute on functions from public, anon` does **not**
  suppress this for functions the way the equivalent fix works for tables
  (`20260918130000_revoke_anon_defaults_on_private_tables.sql` — tables have
  no such built-in default, so that one genuinely closed the source). This
  exact gap has already been independently rediscovered and patched four
  times on four different functions
  (`20260813130000_social_foundation_step1_revoke_anon_execute.sql`,
  `20260815130000_social_foundation_step2b_revoke_anon_execute.sql`,
  `20260925140000_add_venue_invites.sql`/`20260925160000_...`, and
  `20260925170000_close_anon_execute_default_privilege.sql`'s own backlog
  cleanup) — do not let it become a fifth. `from public` is required, not
  optional: revoking only `from anon` is a no-op if PUBLIC still holds the
  grant. Verify with `has_function_privilege('anon', '<fn>(<args>)',
  'EXECUTE')`, not by inspection alone.
- The `service_role` key never appears in client code.
- Catalogue tables (`hotels`, `restaurants`, `hotel_restaurants`,
  `countries`, `cities`) are world-readable, write-restricted.
- Supabase region is EU and cannot be changed without migration.
- Photo egress is the primary cost risk, not database size. Compress
  client-side before upload; never serve full-resolution images.
- Venue photos are picked with `photo_manager`, not `image_picker` —
  `image_picker`'s iOS picker can silently return a locally-cached iCloud
  proxy under this feature's resolution minimum; `photo_manager` can
  request the true original.
- Two Edge Functions (`notify-venue-claim`, `notify-venue-submission`)
  email `claimedvenues@mantelier.app` on a new claim and on a new
  about/photo submission. Both are best-effort — a pg_net trigger with
  its own exception handler — and can never block the insert that
  triggered them.

---

## Constraints on agent behaviour

- Commit and push finished work to the session's own feature branch
  without asking (decided 2026-10-28). Never push to `main` or any other
  branch, and never merge, without being explicitly asked. Committing a
  migration or prepared SQL file is not applying it — production writes
  still follow the rules below.
- Never create migrations or write to Supabase as a side effect of another
  task. Say what a migration would need to do and stop.
- A session that applies a migration ends by confirming the migration is
  committed and that `supabase migration list --linked` shows local and
  remote in agreement. Not optional, not conditional on being asked.
- A schema diff — production against what the local migrations actually
  produce, not just the migration ledger — runs at each version bump,
  before the push. Do it by hand, the way that worked on 2026-10-28
  (full steps in `docs/Engineering/NEW_MACHINE_SETUP.md` §4): replay
  every migration with `supabase start` on a scratch copy of `supabase/`
  without `.temp/`, then `supabase db dump --linked` against `supabase db
  dump --local` of that stack, and `diff` the two. A bare
  `supabase/postgres` container replayed via `psql` **cannot** stand in
  for the stack: it has no `storage.*` tables and no pg_net, so it fails
  at migration 4. The dump covers only the schemas the CLI doesn't treat
  as platform-managed — it leaves out `storage` and `auth` entirely and
  strips grants on `net`, `extensions` and the rest — so it is **half
  the diff, not all of it**. The other half compares directly: buckets,
  policies on `storage.objects`, triggers on `auth.users`/
  `storage.objects`/`storage.buckets`, and RLS on the storage tables.
  That half is exactly where the one real drift turned out to be (the
  dashboard-made `visit-photos` bucket and policies, closed by
  `20261011120000`). The countries seed that once made `supabase db diff
  --linked` impossible is now in history; whether it works now hasn't
  been retried, and it wouldn't cover storage or auth either.
- `supabase db push --linked` can hang after printing "Applying
  migration..." even though the migration already committed successfully —
  observed directly (20261007120000, CLI 2.111.0). The failure mode this
  invites is retrying the apply on the strength of the CLI not returning,
  which is the one thing not to do. When a push looks stuck, verify the
  real state against production directly (query for the object the
  migration creates) before concluding anything, and never retry on
  output alone.
- **A migration's filename timestamp is a monotonic sequence number, never
  a date you believe it to be.** Name the next migration after the
  highest existing one, full stop — correct replay order matters,
  accurate-looking dates don't, and the two came apart badly enough to
  be worth writing down: six migrations between `20260930120000` and
  `20261008120000` carry filename dates up to six days ahead of the git
  commit date that actually created them (verified per-file via `git log
  --diff-filter=A --format=%ad`, not assumed), because each new filename
  was picked as "the last one plus a day" rather than checked against
  reality even once. This is not cosmetic: filename order is replay
  order. A later-created migration misnamed with an *earlier* timestamp
  than one already in the ledger would, on a from-scratch replay, apply
  *before* it — and if the two touch the same object (a `drop function`/
  `create function` pair, say), the fresh replay ends with whichever one
  sorts last, independent of which one actually ran last in production.
  Production stays correct either way (it only ever applies what's
  pending, in order); a fresh bootstrap — disaster recovery, a preview
  branch, the still-blocked replay proof — would silently diverge from
  it. The real date belongs in the migration's own header comment and
  the changelog entry, where it can actually be checked against git
  history; the filename's only job is sort order.
- **The one exception: an in-between backfill.** When a from-scratch
  replay fails because data was written to production out of band
  between two migrations that are both already applied, the migration
  that writes that data into history may take a timestamp *between*
  those two — because appended after the highest one, it could never
  run before the migration that needs it. This is the only case: the
  backfill must be required by a later already-applied migration, must
  be a no-op against production (verify that it matches zero rows there,
  don't assume), and must say all of this in its own header, including
  the real date it was written. It goes to production with `supabase db
  push --include-all`, since plain `db push` doesn't see an
  earlier-timestamped file as pending. Two exist:
  `20260805141520_seed_countries.sql` (the countries seed
  `20260810160000` needs) and `20260820125000_events_v2_timezone_
  backfill.sql` (the `events.timezone` values `20260820130000`'s NOT
  NULL needs). Anything else — new schema, new features, a fix nothing
  earlier depends on — is named after the highest migration, full stop.
- **An applied migration is not edited — with one narrow exception.**
  Production never re-runs a migration, so an edited file is by
  definition something production didn't run, and a fresh replay of it
  can diverge from production silently. The only allowed edit is a
  correction to a statement that **raises an error** on some input
  production never had (an empty table, typically) and that produces
  **exactly the same result as the original** on every input where the
  original succeeded. Prove both halves by actually running the old and
  new statements, not by reasoning about them, and record the proof. The
  edit keeps the original statement quoted in a comment beside the new
  one, with the real date and why it was needed; it gets a CHANGELOG
  entry; and the file keeps its name. Anything that changes what the
  migration does on production's own data is a new migration, never an
  edit. One exists: `20260925120000_add_profiles_member_number.sql`'s
  `setval`, which failed on an empty `profiles` table (value 0 is below
  the sequence's minimum of 1) and now uses the three-argument form; on
  any non-empty table it is exactly the `setval(seq, max, true)` that
  production ran, so no member number, and nothing printed on a
  passport, changed.
- A column, table or RPC that a shipped build reads cannot be removed
  while that build is in the wild. Destructive changes go in three
  steps — add the new shape, migrate readers and ship, then remove the
  old shape once the old build is gone. During the middle step both
  shapes must stay correct, not merely present, because a stale value an
  old build trusts is worse than a missing one it crashes on.
- Never modify files under `docs/Architecture/Michelin_Database/` without
  being asked — those are the record.
- Do not run destructive commands against production data.
- If a task conflicts with a settled decision above, stop and report the
  conflict rather than choosing an interpretation.

---

## Related workspace

Claude Cowork operates from a separate ops folder outside this repo
(event sourcing, research, content drafts). It has read access to this file
via symlink. Its output lands in a staging inbox and **never enters Supabase
or the master CSVs without human review** — the "never guess" rule applied
between agents. Do not build tooling that bypasses that review step.
