# Security check, 30 November 2026

Read-only check of the Mantelier app, website and Supabase backend against the
product owner's checklist of 30 November 2026. Nothing was attacked, nothing
was written to production, and no code was changed: this is a report.

**What was read:** `origin/main` at `a3041304` (the shared checkout's local
`main` was 160 commits behind, so groups, member lists and the newest
features were read from `origin/main`): `lib/`, `site-next/`, `site/`,
`studio/`, `supabase/migrations/` (200 files), `supabase/functions/`,
`supabase/config.toml`, and the full git history of all refs (988 commits).

**What was queried in production** (SELECT only, `supabase db query
--linked`): tables without RLS, every `SECURITY DEFINER` function in
`public` with its `anon`/`authenticated` execute privilege and
`search_path`, views and their `security_invoker` setting, storage buckets
and every policy on `storage.objects`, `using (true)` policies, grants and
policies on `profiles`/`admins`, triggers on `profiles`, Vault access, the
`net`/`cron` function privileges, every `admin_*`/review function's
`is_admin()` check, and the column grants behind findings B1 to B4.

Points 4 to 7 of the checklist (prices, carts, payment webhooks, discount
codes) do not apply: Mantelier sells nothing.

**Status, later on 30 November 2026:** every finding below except D1 is
fixed (`security-fixes-2026-11-30`, merged to main as `cddbd81e`).
Migration `20261102140000_security_check_fixes.sql` is applied to
production, `delete-account` is deployed (version 20), and mantelier.app
serves the new headers and the new `safeNext`. The app-side fixes (C1, C2)
ship with build 1.12.0. Not changed: the production Auth settings (D1) and
the `net`/`cron` function grants.

---

## Summary

No high-severity issue was found. No secret key is in git or reaches the
browser or app, every admin path is checked in the database, no member
text reaches a page as HTML, and no query pastes user input into SQL.

| # | Finding | Severity | Point |
|---|---|---|---|
| A1 | Open redirect after website sign-in (`?next=/%09/evil.com`) | **Medium** | 1 |
| A2 | `delete-account` works with a password-only session on an account with two-step sign-in | **Medium** | 9 |
| B1 | A friend request you send yourself unlocks a hidden member's About, Instagram and mutual friends | **Medium** (privacy) | 2 |
| B2 | A recommendation can be moved to a venue the member never visited | Low | 2 |
| B3 | Friends and followers can read a list's `share_token` straight from the table | Low | 2 |
| B4 | Direct table reads show group members and list entries the RPCs hide after a block | Low | 2 |
| A3 | No security headers or CSP on mantelier.app | Low | 11 |
| C1 | Visit, attendance and avatar uploads check only the declared MIME type | Low | 12 |
| C2 | Search text goes unescaped into the PostgREST `or=` filter | Low | 14 |
| B5 | Repeated group invites can push-spam a friend who keeps declining | Low | |
| B6 | Usage and sign-in rows can be forged or inflated by the member (analytics only) | Low | |
| D1 | Auth rate limits, captcha and password length in production are not readable from the repo | Unknown | 9 |

---

## 1. Pages such as /admin without a server-side check

**Safe.**

- The website is fully static (`site-next/astro.config.mjs`: `output:
  'static'`, no adapter, no middleware, no API routes). The `/account/*`
  pages check the session only in the browser (`site-next/src/lib/account/
  client.ts:136-168`), which is acceptable because the pages hold no data:
  every read and write goes to Supabase with the member's own JWT and is
  checked by RLS or by the RPC.
- There is no admin page in `site-next`. Mantelier Studio (`studio/`) is a
  static page whose data comes only from `admin_*` RPCs. In production every
  `admin_*` function and `get_review_queue()` that `authenticated` can call
  contains an `is_admin()` check, and `is_admin()` requires `aal2`. The
  older `approve_*`/`reject_*` functions without that check are not
  executable by `authenticated` at all. `studio/_headers` already sends a
  strict CSP, `X-Frame-Options: DENY` and `noindex`.
- `studio-web-analytics` runs with `verify_jwt = true` and calls
  `admin_studio_website_report`, which checks aal2 and `is_admin()` before
  any Cloudflare query, and returns aggregates only.
- `publish-venue-photo` admin path: verifies the JWT with `getUser`, then
  calls `is_admin()` as the caller; the reviewer id comes from the token,
  not the body.

### A1. Medium: open redirect after sign-in

`site-next/src/lib/account/peek.ts:52-53`, used by
`site-next/src/pages/account/sign-in.astro:113,132,146,158`.

`safeNext` accepts any value that starts with `/` and not `//` or `/\`.
`?next=/%09/evil.example` decodes to `/<TAB>/evil.example`, which passes;
the browser's URL parser drops tabs and newlines, so `location.replace`
goes to `//evil.example`. A real `mantelier.app/account/sign-in?next=...`
link can therefore send a member, right after signing in, to a lookalike
page asking for their password again.

**Fix:**

```ts
export function safeNext(raw: string | null): string {
  try {
    const u = new URL(raw ?? '', location.origin);
    return u.origin === location.origin ? u.pathname + u.search + u.hash : '/account';
  } catch { return '/account'; }
}
```

## 2. Someone else's data by changing an ID

**Mostly safe; one medium privacy gap and three low ones.**

Production: every table in `public` and `storage` has RLS on except
PostGIS's own `spatial_ref_sys` (reference data). Of 252 `SECURITY DEFINER`
functions in `public`, only four project functions are executable by
`anon`, all meant for anonymous use: `get_invite_link_preview(text)`,
`get_invite_link_preview_v2(text)`, `get_public_member_list(text)`,
`username_available(text)`. All project functions set `search_path`. The
`using (true)` policies are all on catalogue and reference tables, plus
`waitlist` insert for `anon`. `profiles_read` is own-row only; other members
are read through RPCs that return username, display name and avatar, never
email. Views that bypass RLS (`restaurant_rankings`, `hotel_rankings`,
`event_rankings`, `venue_community_rankings`) return averages over three or
more members, never per-member rows; the `*_internal`/`*_shareable` stats
views are not readable by any client role.

Groups (`20261102130000`, about 58 functions): every write RPC checks
`auth.uid()` plus membership or ownership; every read RPC is gated
(`get_group` returns null to non-members, posts go through
`group_post_visible`); `share_to_group` takes only the caller's own rows and
photos. Member lists (`20261102100000`): `member_list_access` is the single
gate. Share tokens are 22 base64url characters from two `gen_random_uuid()`
(about 126 random bits), anon has no table access, and the anon RPC returns
only lists set to "link" with title, description, the maker's first name
and entries. Storage: private buckets check the owner folder
(`foldername[1] = auth.uid()`), venue submissions check
`is_active_venue_manager`, friend and group photo reads only match paths
stored in a post or visit the caller may see. The app's deep links
(`/i/`, `/claim`, `/l/`) never act without a tap.

### B1. Medium (privacy): your own friend request unlocks a hidden profile

- `supabase/migrations/20261101920000_add_profile_about.sql:70`
  (`get_member_about`)
- `supabase/migrations/20261101900000_add_profile_instagram.sql:50`
  (`get_member_instagram`)
- `supabase/migrations/20261101910000_add_friend_discovery.sql:129`
  (`get_mutual_friends`)

All three show a non-discoverable member's data when a `pending` friendship
exists **in either direction**, and `send_friend_request(uuid)` does not
check `is_discoverable` (confirmed in production). So anyone who has a
member's id (group member lists and visit companions expose ids) can send
a request and at once read that member's bio, occupation, interests,
Instagram handle and mutual friends, without the member ever accepting.

**Fix:** in these three readers count a pending request only when the
target sent it: `f.status = 'accepted' or (f.status = 'pending' and
f.requester_id = p.id)`. (The same "pending counts" rule in
`search_profiles` and `get_profile_identity` is deliberate; this is a
product decision to confirm.)

### B2. Low: a recommendation can be moved to an unvisited venue

`supabase/migrations/20261101980000_add_venue_recommendations_and_most_saved.sql:85`
grants table-wide `update` on `venue_recommendations`, and the update
policy checks only `user_id = auth.uid()` (confirmed in production). A
member can recommend a venue they visited, then PATCH `entity_type`/
`entity_id` to any venue, inflating its count and showing their note to
friends there. **Fix:** `revoke update on public.venue_recommendations from
authenticated; grant update (note) on public.venue_recommendations to
authenticated;`.

### B3. Low: list share tokens readable by friends and followers

`supabase/migrations/20261102100000_add_member_lists.sql:277` grants table
`select` on `member_lists`; the select policy lets friends and followers
see the row, including `share_token` (confirmed: column readable by
`authenticated`). `get_member_list` deliberately returns the token to the
owner only. An ex-friend who copied it keeps link access if the owner later
switches the list to "link" without resetting it. **Fix:** column-level
`grant select (...)` on `member_lists` without `share_token`.

### B4. Low: block-hiding in groups can be read around

`20261102130000_add_groups.sql`: the `member_list_items_select` and
`group_members_select` policies return rows of a blocked member (entries
with `added_by`, member rows with `user_id`/`invited_by`) that
`get_group_list` and `get_group` filter out. **Fix:** add the same
`member_list_blocked(...)` condition to both select policies.

## 3. Secret keys in the browser or app bundle

**Safe.**

- The only Supabase key in client code is the anon key (payload
  `"role":"anon"`): `site-next/src/lib/supabase.ts:8`, `studio/config.js:6`,
  `site/*.html`, and the app's `.env`. That is public by design.
- `.env` is bundled into the IPA as a Flutter asset (`pubspec.yaml:147`).
  Today it holds only `SUPABASE_URL`, `SUPABASE_ANON_KEY` and
  `MAPTILER_KEY`, all public. Anything added later ships too. **Fix:** a
  warning comment on that pubspec line and in `.env.example`.
- The Cloudflare Web Analytics token in `site-next` is a public beacon
  token. `CLOUDFLARE_ANALYTICS_TOKEN` (API) is read only from `Deno.env` in
  `studio-web-analytics` and never returned.
- `service_role` appears only as `Deno.env` in Edge Functions. Webhook
  secrets for pg_net calls live in Supabase Vault; `vault.decrypted_secrets`
  is not readable by `anon` or `authenticated` (checked in production).
- Not checkable from here: whether the MapTiler key is restricted to the
  app's bundle id and the site's origins, and whether the Cloudflare API
  token is limited to Analytics Read. Both are dashboard checks.

## 8. Role or admin fields sent at sign-up or profile update

**Safe.** `profiles` has no role or admin column (production columns:
`id, username, display_name, avatar_url, home_country_code, is_public,
created_at, updated_at, is_discoverable, avatar_path, has_seen_welcome,
member_number, cellar_shared, instagram_handle, bio, occupation, here_for,
interests`). Admins live in `public.admins`, which has RLS and no grant to
`anon` or `authenticated`; `is_admin()` is the only reader and requires
aal2. `member_number` cannot change once set (trigger
`profiles_member_number_immutable`), and the profile row is created by the
`auth.users` trigger, so a client insert cannot choose one. Venue edit
rights come only from `venue_managers_*`, granted by admin RPCs. The
`role` field on claims and team entries is a job title, not a permission.

## 9. Sign-in codes and passwords without attempt limits

**Partly unknown; one medium finding.**

- The site and app use password, a six-digit email code
  (`shouldCreateUser: false`, so codes only go to existing accounts),
  Apple, and TOTP two-step. Attempt limits are Supabase Auth's own per-IP
  limits. `supabase/config.toml:203-216` sets them for the **local** stack
  only (`token_verifications = 30` per 5 minutes per IP,
  `sign_in_sign_ups = 30`, `minimum_password_length = 6`, no captcha). The
  production values live in the dashboard and could not be read from SQL.
- **D1, unknown.** Check in the dashboard (Authentication → Rate Limits,
  Attack Protection, Passwords): rate limits for sign-in and verification,
  minimum password length (8 or more recommended), leaked-password
  protection, and whether to enable Turnstile captcha. A six-digit code
  with 30 tries per 5 minutes per IP is safe for one IP, but not against
  many IPs without captcha.
- Invite and list tokens: list tokens carry about 126 random bits, so
  guessing is not practical even without a limit.

### A2. Medium: `delete-account` does not require two-step

`supabase/functions/delete-account/index.ts:261-279` verifies the JWT with
`getUser(jwt)` but never checks its `aal`. Someone with a member's password
but not their authenticator gets an aal1 session, which the app and site
stop at the two-step screen but the API accepts, and can permanently delete
the account and its photos. **Fix:** decode the verified JWT's `aal`; if the
user has a verified TOTP factor (`admin.auth.admin.mfa.listFactors`),
require `aal2`. (Worth the same look for every RPC that is destructive for
the member's own data; RLS itself does not distinguish aal1 from aal2 for
non-admins.)

## 10. AI chatbot

**Not applicable.** No LLM or AI API is called anywhere: not in `lib/`,
`site-next/`, `site/`, `studio/` or the Edge Functions. The only trace is
`openai_api_key = env(...)` in `config.toml`, used by the local Supabase
Studio. "Off the beaten track" is a static prototype page, no model behind
it.

## 11. Input that ends up in a page as HTML or script

**Safe**, with one hardening gap.

- Website: every place member or venue text reaches the page uses
  `textContent` or the `el()` helper: `l.astro` (lists), `i.astro`
  (invites), the account pages including the new `visited.astro`, friend,
  wishlist, notifications, passport. Passport stamp SVG strings go through
  `esc()` (`site-next/src/lib/account/stamps.ts:42`). Build-time Astro pages
  escape `{expr}`; the only `set:html` (`PageHeader.astro:12`) gets
  constants. Links from data (`ticket_url`, `website_url`, ...) are limited
  to http/https by `httpUrl` (`events.ts:73`, `restaurants.ts:224-225`).
- Studio writes everything with `textContent`.
- App: Flutter renders text, no WebView, HTML or markdown renderer.
- Notification emails escape every user-supplied field; push bodies are
  plain text.
- Informational: `site-next/src/pages/off-the-beaten-track.astro:280` puts
  a traveller name unescaped into `innerHTML`, but only the visitor's own
  input reaches it (self-XSS). Use the `esc()` from line 453.

### A3. Low: no security headers on mantelier.app

`site-next/public/_headers` (and `site/_headers`) only set the content type
of `apple-app-site-association`. There is no CSP, `frame-ancestors`,
`X-Content-Type-Options` or `Referrer-Policy`; HSTS depends on the
Cloudflare zone (not checked). The session lives in localStorage, so a
future XSS bug would have nothing to stop it, and account pages can be
framed. **Fix:** a `/*` block like `studio/_headers` already has: CSP
allowing `connect-src` to the Supabase project and `cloudflareinsights.com`,
`script-src` with `static.cloudflareinsights.com` (and hashes or
`'unsafe-inline'` for Astro's inline scripts at first), `frame-ancestors
'none'`, `X-Content-Type-Options: nosniff`, `Referrer-Policy:
strict-origin-when-cross-origin`.

## 12. Uploads that don't check the file is an image

**Low risk.** Every bucket has a size limit and a MIME allow-list
(production: `visit-photos` and `profile-photos` jpeg/png/webp/heic,
`venue-photo-submissions` jpeg/png, `catalogue-media`/`news-images`
jpeg/png/webp, 5 to 10 MiB). Storage checks the **declared** content type,
not the bytes.

- Venue and team photos are decoded and re-encoded in the app before upload
  (`prepareVenuePhoto`, `venue_photo_submission_repository.dart`), and an
  admin sees each one before `publish-venue-photo` copies it to the public
  bucket.
- **C1.** Visit, attendance and avatar uploads set the type from the file
  extension (`lib/data/repositories/photo_repository.dart:249,432`,
  `profile_repository.dart:239`) with no decode check, so a modified client
  could store non-image bytes labelled `image/jpeg` in its own folder,
  readable by friends or group members. Browsers won't run it as script
  under an image type, so the harm is small. **Fix:** reuse the venue
  photo prepare step; optionally have `publish-venue-photo` check the
  JPEG/PNG magic bytes before copying.

## 13. .env or secrets in Git or history

**Safe.** Across all refs (988 commits): the only env-type file ever
committed is `.env.example` with placeholders; `.gitignore` covers `.env`
and `.env.*`. No `.p8`, `.pem`, `.p12`, keystore, `GoogleService-Info.plist`
or `google-services.json` was ever tracked. Every JWT in history decodes to
`"role":"anon"`. No hits for `sb_secret_`, `sk-`, `sk_live`, Resend keys,
`AKIA` or a filled-in service-role variable. `BEGIN PRIVATE KEY` appears
only in PEM-parsing code and tests that generate throwaway keys.

- Informational: two archived third-party pages under
  `supabase/data/enrichment/michelin_europe9_2026/_source/` contain the
  venues' own public Google Maps browser key (`AIzaSy...`, commit
  `ce5c9255`). Not ours; a secret scanner will flag it.
- Hygiene: `ios/build/` is untracked but not ignored (`.gitignore:40` only
  has `/build/`). Add `ios/build/` so a `git add -A` can never commit build
  output.

## 14. Database queries with user input pasted in

**Safe for SQL.** No `SECURITY DEFINER` function in the reviewed migrations
uses dynamic SQL with user input; all access from the app and site goes
through PostgREST or RPC parameters.

### C2. Low: search text in the PostgREST filter

`lib/data/repositories/search_query.dart:17,45` builds
`'$field.ilike.%$word%'` from raw search words for restaurant, hotel,
event, private chef, Gault&Millau, World's 50 Best and guide search. A
comma, bracket or dot changes the filter (e.g. `x%,id.not.is.null` adds an
OR branch). This only widens results on readable tables (RLS still applies)
or breaks the query, and a search like "Clarence, Paris" fails today.
**Fix:** wrap each value in double quotes and escape `"` and `\`, or strip
`,()` from the words.

---

## Other low findings

- **B5. Group invite push spam.** `invite_to_group`
  (`20261102130000_add_groups.sql:652`) re-invites someone who declined
  (`on conflict ... do update`), and each invite pushes. Limited to
  accepted friends. **Fix:** skip declined rows for a cooldown, or don't
  push re-invites.
- **B6. Analytics can be skewed by members.** `app_usage_events` has a
  table-wide insert grant
  (`20261023200000_add_venue_action_and_app_usage_tracking.sql:180`), so
  `occurred_at` can be chosen; `website_sign_ins_insert`
  (`20261101810000_add_website_sign_ins.sql:43-47`) has no per-member limit,
  so Studio's sign-in count can be inflated. Only Studio numbers are
  affected. **Fix:** column-level insert grants or a trigger forcing
  `now()`; a unique index per member per minute on sign-ins.
- **Webhook secrets compared with `!==`** in the six `verify_jwt = false`
  Edge Functions (e.g. `send-push/index.ts:327`). A timing attack over the
  internet is impractical; hardening only. All six fail closed when the
  secret is missing or unset, so unauthenticated callers cannot trigger
  mails or pushes.
- **`net.http_post` and `cron.schedule` are executable by `anon`** at the
  function level in production. Not reachable today, since PostgREST only
  exposes `public` (and anon has no usage on `cron`), but one exposed
  SECURITY INVOKER wrapper would make it reachable. Defence in depth:
  `revoke execute on all functions in schema net from anon, authenticated`.
  The exposed-schemas setting itself is a dashboard setting and was not
  readable.
- **`waitlist`** accepts anonymous inserts with no limit (spam only; it
  holds `id, email, created_at`).

## Not checked

- Production Auth settings (rate limits, password rules, captcha, leaked
  password protection, OTP expiry, redirect allow-list): dashboard only.
- PostgREST exposed schemas and the HSTS/headers Cloudflare adds at the
  edge: dashboard and live responses, not read.
- MapTiler key restrictions and the Cloudflare API token's scope.
- The `auth` schema's triggers and the storage-side half of the schema
  diff were not compared beyond the policies and buckets listed above.
- Older functions (trips, invite links, venue events) were checked for
  grants and `search_path` in production but not re-read line by line for
  ownership checks.
- Nothing was tested live: no request was sent to the API to prove any
  finding; each is from code plus production catalogue queries.
