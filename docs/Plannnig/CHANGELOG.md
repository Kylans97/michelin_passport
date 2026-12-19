# Changelog

All notable changes to Mantelier will be documented in this file.

The format follows Keep a Changelog.

---

## Unreleased

## v1.18.0 (63) — 2026-12-19

Archived for TestFlight from branch claude/release-1.18.0 (main 5121ff3f plus this bump). 1.17.0 is live for everyone, so this is 1.18.0. New in the app: the Selection on a map, Ask your friends, the "Stamps for restaurants only" setting, and the Selection's kinds of place in the guide. Every other entry below went live on the website or the database without a build. Schema diff before the bump (233 migrations, replayed on a scratch stack): the CLI dumps differ only in the known `EXTRACT(day)` quoting of two checks; storage and auth (buckets, policies, triggers on `auth.users`/`storage.objects`/`storage.buckets`, RLS on the storage tables) identical, 34 lines on both sides.

### Added
- **The Selection on a map** (product owner, 2026-12-19: "Dat je op de kaart ziet waar jij bent en waar de Mantelier selection restaurants zitten met als start bijvoorbeeld 2km om je heen. Dit kan je dan wel in en uitzoomen", then "Ja, bouw de kaart"). A Map control beside the filters in the Selection guide opens every Selection restaurant on the map. With the member's location it opens 2 km around them, with a terracotta dot for where they are and a line such as "20 within 2 km"; without one (no permission, or none to be had) it opens on the city with the most Selection places, and a Near me button tries again. Pins, names, clusters and the MapTiler credit are the trip map's own, made public for it (`TripMapClusteredMarkers`, `TripMapSpotSheet`, `TripMapAttribution`; no change to the trip map itself). A pin opens a card with the place's drawing or photo, its kinds of place, the distance and View restaurant; one Filters sheet narrows by kind of place. Never gold, apart from a restaurant's own stars on its card. No migration: coordinates come from `restaurants_full` through `MapRepository`, as the other maps. The location prompts in `Info.plist` now name Selection restaurants beside events. Not tracked as its own screen (that would need the usage check widened). Tested: 5 new tests (distances, the 2 km frame, the busiest-city fallback, the guide's Map control, no tiles) and the full suite (3,479); in the simulator on a local replay with the 39 real Amsterdam Selection places and the location set to the Dam: opening around you, a pin's card (John Dory, Gastronomic · Wine bar · 1.2 km), Filters (Wine bar: 7 within 2 km), and with location refused, opening on Amsterdam.
- **Ask your friends** (product owner, 2026-12-19: "wat als je in de app ook kan chatten met vrienden, of je bijvoorbeeld kan vragen om aanbevelingen aan je vrienden in de app?", then, on the plan, "Het hoeft niet gelinkt te zijn aan een trip. Je kan ook gewoon willen gaan eten en niet weten wat er leuk zou zijn. Dus neem dat mee en bouw fase 1"). Phase 1 of `docs/Architecture/ASK_YOUR_FRIENDS_PLAN.md`: a member asks friends a one line question, with a city or country or anywhere, for restaurants, hotels or both, to all friends or chosen ones; friends answer with places from the catalogue and a line of their own, starting from where they have been. No chat.
  - **App:** an "Ask your friends" block on Community → Friends, under Your circle (open questions sent to you first, then your own, Ask a question, All questions); the ask sheet; a question's page (Suggest a place, No idea, every suggestion as a card, the same place from several friends shown once, Save to the wishlist, remove or report a suggestion, close or delete your question); a Questions list; two notification rows that open the question, and push taps that do the same. Hidden on a server without the migration.
  - **Migration** `20261102500000_add_friend_asks.sql`, **applied to production 2026-12-19** ("Yes, apply"; the dry run listed only it). Read back on production: RLS on all three tables, no new function executable by `anon`, the pair-friendship helper closed to members, v2 and v13 hiding the new types, both in the push list; `supabase migration list --linked` shows local and remote in agreement through `20261102500000`. Before applying: `friend_asks`, `friend_ask_recipients`, `friend_ask_answers` with RLS (reads only; every write a `SECURITY DEFINER` function with `revoke execute ... from public, anon` in the same file); a recipient never sees who else was asked; an answer's name shows to the asker and the answerer's own friends, to anyone else it is "a friend of" the asker; never across a block, and a question disappears for a friend who is no longer one. Limits: 5 open questions, 50 friends, 5 places per friend, open 14 days. Counts are places, not answers. Notification types `friend_ask_received` and `friend_ask_answered` (pushed under the friends setting; one row per question while unread); every older reader (v1 to v13 and the counts) hides them; `get_notifications_v14` and `get_unread_notification_count_v14` are the next build's pair. The 34 existing functions and 5 checks it redefines were read from a replay and compared with production by checksum before writing: identical, so each changes only by the new values.
  - **Push:** `send-push` words both types ("Anna asks: …", "Bram suggested Fyr for your question.") and carries the question's id. Deployed to production 2026-12-19 right after the migration (version 14, `verify_jwt` still off as its trigger needs).
  - **Not in a build yet:** the app part ships with the next build; shipped builds never see the new types.
  - **Tested:** the database test `supabase/tests/friend_asks_test.sql` on a full replay of every migration (asking, a stranger, recipients, limits, the same place twice, wrong kind of place, names by friendship, a block, No idea, every reader v1 to v14 and the counts, closing, unfriending, deleting, privileges for `anon`); the push tests (41, 3 new); 11 new app tests and the full suite (3,474); in the simulator on a local replay with three test members and real catalogue venues: asking anywhere, answering a question with a city and one without, Save, the Community block and the notification rows. Not tested: a real push to a phone, Report, and pull to refresh, which did not trigger in the simulator.

- **Stamps for restaurants only, a setting in the app and on the website.** Product owner, 2026-12-19: "Ik wil de stempels weer voor alles geven maar dat je in je instellingen dit kan aanpassen naar alleen restaurants", then "every visit gets a stamp, doesn't matter if it's a hotel, vineyard, train, ship, restaurant". Off by default. Switched on, only restaurant visits are stamped; hotel stays, events, wine estates and trains and ships stay in the Passport's lists and Visited, without a stamp. Friends see a member's Passport with the member's own setting, so the stamp count on a profile matches (chosen in this session, not asked).
  - **Migration** `20261102490000_passport_stamps_for_every_visit.sql` (written 2026-12-19, **applied to production 2026-12-19** by the product owner with `supabase db push --linked --yes` after a dry run that listed only it): `profiles.passport_restaurants_only boolean not null default false`; `passport_restaurants_only(uuid)`, `SECURITY DEFINER`, returning the setting only to the member and accepted friends and false to anyone else, `revoke execute ... from public, anon` in the same file; `earns_stamp(visits)` redefined (same signature, grants kept, still not `SECURITY DEFINER`): every restaurant visit, and every hotel stay unless its member chose restaurants only.
  - **App**: Settings gains a Passport row opening `PassportSettingsScreen` (one switch, "Stamps for restaurants only", non-optimistic like Privacy; before the migration it says every visit earns a stamp and shows no switch). `buildPassportVolumes(restaurantsOnly:)` leaves out stays, events, journeys and estates when on; hotel stays now also follow the server's `earns_stamp`, so a friend's booklet follows the friend's setting. `loadOwnPassport` reads the setting (false when the column is missing). When a stay, event, estate or journey earns no stamp, the ceremony is skipped and a note says "Saved. Your Passport stamps restaurants only; you can change this in Settings."
  - **Website**: a Passport card in `/account/settings` (hidden until the column exists); `loadPassport` stamps stays by `earns_stamp` and events by the setting; a friend's Stamps count follows `earns_stamp` for stays too; copy on the Passport, Visited and `/app` pages says every visit earns a stamp.
  - **Tested**: `flutter analyze` clean; all 3,463 app tests pass, with a new booklet test for the setting and for a friend's stay without a stamp, and the ceremony test rewritten for the note. Site builds (6,996 pages), no new `astro check` errors. Migration replayed on a local stack with every migration: `anon` cannot execute either function; by default a Selection restaurant visit and a hotel stay both stamp; with the setting on the stay earns no stamp for the member and for a friend; a member who is not a friend reads false and sees no visits; switching back restores the stamp. In the browser on that stack: the Settings card saves the switch (read back from the database), the Passport drops the stay and Visited shows it with 0 of 1 stamps, and the friend's profile shows 1 stamp with the setting on and 2 with it off. Not tested: the app screens in the simulator, and an event, estate or journey stamp with the setting on (covered by the unit tests only).
  - **On production after the apply**: `anon` cannot execute `passport_restaurants_only` or `earns_stamp`, `authenticated` can; the helper is `SECURITY DEFINER`; `earns_stamp`'s body is the new rule; no member has the setting on yet (0 of 71); 17 of 127 restaurant visits that had no stamp under the old rule have one again. `supabase migration list --linked`: 232 rows, local and remote in agreement through `20261102490000`.
  - **Order**: the migration goes to production first, then the website merge, so the website never says every visit stamps before the rule does. Shipped builds (1.17.0 and older) read `earns_stamp` only for restaurant visits and stamp every other kind themselves: once applied they stamp every visit again, but they do not know the setting; it works from the next build and on the website.

- More to discover on the website, phase 6 and the last phase of `docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md` (product owner, 2026-12-17: "Build phase 6"). No migration: public pages read the published rows with the anon key at build time, member pages use the app's own tables and RPCs with the member's session (`get_explore_for_you_restaurants`, `get_explore_for_you_hotels`, `undated_visits`, `date_undated_visit`, `content_reports`, `missing_listing_reports`, `follows_vineyards`).
  - Public pages in the restaurant page's frame (the plan's open question 2, taken as yes): `/hotels` and 2,140 hotel pages (Keys and World's 50 Best Hotels set large, the hotel's own about text, Dining from the verified `hotel_restaurants` link, the awards over the years, what it hosts, Book a stay); `/estates` and 340 wine estate pages (World's 50 Best Vineyards, the Bordeaux classifications, the estate's own text, its wine region); `/chefs` and the private chef page (Request an experience, Background, The experience); `/journeys` and 20 train and ship pages (routes and stops, On board, The table aboard); the wine atlas, `/wine` with 287 region pages and 187 grape pages (the app's region sheet and grape screen, word for word, Body, Acidity and Tannin as its TasteScale). A Beyond restaurants row on Guides. Event pages now link their hotels, wine estates and private chefs; a restaurant inside a Key hotel links to the hotel.
  - The save controls on those pages, as the app per kind: wishlist and follow on hotels and estates, follow on chefs, wishlist on journeys; Add to a list, Plan, Log a stay and Share to a group on hotels. Wishlist and Following show estates and journeys, and hotels everywhere in the account (wishlist, lists, shared lists, plans, friends, For you) now link to their page. The build's member catalogue carries hotel slugs (appended, so older indexes stay), estates, journeys and chefs.
  - `/account/for-you` (the Explore rail's personal picks with the app's reason line), `/account/rankings` (My Rankings: restaurants or hotels, by any score, by year, ranked and tied exactly as `rankings_view_model.dart`), `/account/add-places` (Where have you been?: a country, tick what you remember, friends can see these; below, the places still without a date, with Add the date, which makes the visit and its stamp, and Remove), `/account/missing` (Report a missing listing), and Report on a member's profile and on a friend's rated visit (the app's report sheet). For you and My Rankings tiles on the account page.
  - Tested on a full local replay (every migration replays) with real catalogue rows for The Savoy, Schloss Johannisberg and the Venice Simplon-Orient-Express: rankings per score, year and type, with the app's tie-break; For you returning a pick with "Close to home"; ticking a London venue as private, then dating it into a visit (undated row gone); wishlist, follow and a new list from the hotel page, wishlist and follow on the estate, wishlist on the journey, all read back in the database and shown with links on Wishlist and Following; a profile report, a rating report on the friend's visit and a missing hotel with "I work here" read back. No overflow at 375 px. `npm run build` passes (6,996 pages, from 4,012). Not tested: anything on production, a For you pick for a trip, the chef's Follow (no chef in the local copy), and the hotel, estate and chef photos, of which production has none yet.
  - Left as the app has it: the chef's stored biography and wine note contain dashes as sentence breaks; that text is the chef's own field, shown as stored.

- Together on the website, phase 5 of `docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md` (product owner, 2026-12-17: "Build phase 5"). No migration: the app's own tables and RPCs with the member's session (`get_member_about`, `get_member_origin`, `get_member_cuisine_families`, `get_member_profile_extras`, `get_member_instagram`, `get_member_friends`, `get_mutual_friends`, `get_member_travel_plans`, `suggest_trip_tip`, `send_venue_invite`, the groups RPCs of `20261102130000`, `get_challenges`, `get_challenge_ranking`, `get_friend_standings`, `get_group_challenges`, `create_invite_link`, `get_my_invite_links`, `revoke_invite_link`, `get_invite_link_preview_by_code_v2`, `redeem_invite_link`, `decide_invite_link_join`, `respond_to_visit_tag`, `get_notifications_v13`).
  - Friend profile: Here for, About, Travel plans, Favourites, Interests, Cuisines and Online, as the app's profile sections; "12 friends · 3 friends in common" (for someone not a friend, the friends in common by name) opening `/account/member-friends`; Suggest a place for a friend's trip (the app's tip sheet: that trip's cities or countries only, a note, its errors); Together (events you could go to together, trips together, where you'd both go, only on their list with Add to my wishlist) and Suggest going together (`send_venue_invite`, picker with both wishlists, yours, and search).
  - Friends' activity: the first five on Friends, all of them on `/account/activity`: visits shared with friends, Going and Interested on events still ahead, Passport stamps at events; a dinner a friend was tagged at shows once.
  - Invite links on Friends (Find members): Share a link (one person, or a group of 2 to 12), the open links with Copy link and Cancel link, and Enter a code. `/i/<token>` now lets a member signed in on the website accept there: friends, the visit in their Passport (optional), the trip, or following the venue.
  - Groups: `/account/groups` (invitations with Join / Decline, your groups, New group), `/account/group` (Shared, thirty at a time, with Remove for the author or the owner; Lists; Challenges reached together with progress rings; Members with Withdraw invitation and Remove; Invite friends, Mute, Edit, Leave and Delete with the app's dialogs; someone invited answers first), `/account/group-list` (add places, notes, remove; Edit list and Delete list for whoever started it or the owner), and `/account/share` for Share to a group from a restaurant page, an event page or one of your visits (photos up to six, Include my note on the visit).
  - `/account/challenges`: Personal with progress rings, Friends (top three, then Full ranking), All time (Stars, 50 Best, Selection).
  - Notifications read `get_notifications_v13` (falling back to v12 … v4), so the website now shows group invitations (answered in place), group posts, lists and Chapeaus, completed challenges (a friend's and a group's), trip tips, invite links (accepted, a request to join a trip answered with Let in / Decline), visit tags (That wasn't me / Yes, but not in my Passport / Add to my Passport), Chapeau, booking windows and new hottest places, in the app's words.
  - Account home: Groups and Challenges tiles; Trips, Groups and the Passport take two columns each so the twelve tiles fill five rows.
  - Tested on a full local replay in the browser with four members: Anna's group link made and its code entered by Dana, who accepted on `/i/` (friendship read back, link used 1 of 8, Anna's notification); Bram's profile (about, 2 friends · 1 in common, his Paris trip) with a tip sent and its counter updated, a go-together suggestion and Add to my wishlist, each read back; Bram's friends page; a group made, three friends invited, a visit and a restaurant shared, a list started with two places, a note and "Already on this list."; Bram joining from Notifications, seeing the group's challenges at 1 of 10, then sharing his three-star visit without its note, which completed "Every three-star in the Benelux, together" for both; Cleo answering a visit tag with Add to my Passport (copy read back) and declining the group; Anna's notifications in the app's words, withdrawing Dana's invitation, Mute, Edit, removing Bram's post and deleting the group with its posts and lists; the Challenges page; no page wider than 375 px. `astro check`: no new errors; the build passes.
  - Not on the website: Chapeau, milestones in the activity feed ("First in Portugal"), sharing a wine, a trip or visit invite link (only friend links are made here), and the app's push notifications. Not tested: posts with photos, leaving a group as a member, a trip join request through a group link, the Chapeau, booking and hottest notices (no fixtures for them), and anything on production.

- Plans on the website, phase 4 of `docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md` (product owner, 2026-12-17: "Build phase 4"). No migration: the app's tables and RPCs (`planned_trips`, `planned_venues`, `save_trip_destinations`, `invite_to_trip`, `respond_to_trip_invite`, `leave_trip`, `remove_trip_member`, `get_trip_members`, `set_trip_on_profile`, `get_trip_tips`, `set_wishlist_planned_month`, `get_my_wishlist_plans`) with the member's own session; dates only, never a time, as in the app.
  - `/account/trips`: invitations (Decline / Join trip), upcoming trips (Starts today / tomorrow / In n days, places, how many restaurants and hotels), and planned visits outside a trip with Edit plan, Cancel plan and Delete. The app's empty state and wording.
  - `/account/trip-edit`: Plan a trip / Edit trip with the app's fields and checks ("Give this trip a name.", "Say when you'll be in each destination.", a destination outside the trip's dates), a city per destination from the catalogue ("Where in …?", "The whole country").
  - `/account/trip`: Travelling with (invite a friend, withdraw, remove, leave), stay and dining per destination with the app's pickers (that destination's city or country, already planned places left out), Elsewhere, Tips from friends (removable), notes, Show on my profile, a Leaflet map of each destination's places with Add to trip, Edit trip and Delete trip with the app's dialogs. Everyone on a trip sees everyone's plans and removes only their own, as RLS already decides.
  - `/account/plan`: Plan visit / Plan stay (check-in, check-out), on a trip in that country or standalone; `?plan=` edits. "Plan" on every restaurant page beside Log a visit.
  - Wishlist: "When would you like to go?" on each restaurant, the app's month sheet (year chips, a month grid from this month to three years ahead, Not sure yet / Clear the month), and its lines ("Going in March 2027", booking windows where known).
  - Edit profile: the Travel plans switch (`profiles.show_travel_plans`). Notifications: a trip invitation is answered in place (Decline / Join trip) and opens the trip. Account home: a Trips tile; Trips and the Passport now take two columns each so the ten tiles fill three rows.
  - Tested on a full local replay in the browser with three members: a trip with two destinations created through every check, read back (legs, dates, city, notes); a stay and restaurants added by picker and from the map, with the leg's dates; Show on my profile; Bram invited, joining from Notifications, seeing Anna's plans as "Added by", planning on the trip from the plan page and leaving (his plan stayed his, standalone), then edit, cancel and delete on it; a tip from Cleo sent through `suggest_trip_tip`, shown and removed; the trip edited to one destination and deleted with the owner's plans; Cleo declining an invitation on the Trips page; the wishlist month saved as 2027-03-01 and cleared; the Travel plans switch; no overflow at 375 px.
  - Not on the website: invite with a link, What's on during a trip, hotels or restaurants chosen while creating a trip, suggesting a place for a friend's trip (phase 5). A trip tip notification needs a newer notifications function than the website reads (`get_notifications_v5`), so tips show on the trip, not in the website's notifications. Not tested: production.

- The Selection's kinds of place in the app, step 3 of `docs/Architecture/SELECTION_CATEGORIES_PLAN.md` (product owner, 2026-12-17: "yes show it on the cards and build them in the app"). No migration: it reads `restaurants_full.selection_category_slugs`/`_names` and `selection_categories`, live since 2026-12-16 (`20261102470000`).
  - The Selection guide is set in chapters (Gastronomic, Chef's counter, Bistro, Wine bar, Small plates, in `display_order`), each with its intro once one is written (none are yet). A place with two kinds appears in both chapters; a chapter with nothing left after search, country or cuisine is skipped; the 21 places without a kind yet close the list under "Also in the Selection". The count says how many places, each once. Without categories it is one plain list as before.
  - Cards: "Mantelier Selection · Wine bar · Bistro" (main kind first) on search results and New at Mantelier, where the Selection label already showed (unstarred places); the restaurant page shows the same line in green under the cuisine. Never gold.
  - Filters: a MANTELIER SELECTION group with the five kinds, right under Award, applied before the Step 8A ranking like every filter (`overlaps` on `selection_category_slugs`, which the view fills only for current members). No search signal is sent for it: the signals table accepts a fixed set of dimensions and this is not one of them; adding it would be a migration.
  - `restaurantFullColumns` now selects the two view columns; the migration is already in production, so the deployment-ordering rule is met.
  - Tested: 9 new widget and unit tests (chapter order, a place in two chapters, the rest last, empty chapters skipped, the plain list without categories, the filter sheet's slugs and pill count, the array parsing), the full suite (3,461 passing) and `flutter analyze` (only the three known infos). In the simulator against production: the guide's chapters and their order, Hatsune's page reading "Mantelier Selection · Chef's counter · Gastronomic", and Amsterdam narrowed to 10 wine bars, the same count production gives for that query.

- The Passport written from the website, phase 3 of `docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md` (product owner, 2026-12-16: "Build phase 3"). No migration: the app's tables, triggers and calls; the database still computes the overall score, freezes the award at the visit, refuses a future date and decides whether a visit earns a stamp (`earns_stamp`).
  - `/account/log-visit`: the app's two steps and words ("Where did you go?", restaurant or hotel by search or from your wishlist; then date, the scores for that kind of place on 1 to 10 with the overall shown, menu, Visible to friends, who you were with, notes, What we drank, photos, under the stamp preview), Press the stamp, "You already logged a visit here on this date.", the evening question after a new restaurant visit, and `?edit=` (Edit your visit / stay, Save changes).
  - The visit page gains the app's owner actions: Edit, Make private / Make visible to friends, Delete (the app's dialog; photo objects and rows first, then the visit), photos added and deleted, wines added and removed, and who you were with.
  - `/account/attended`: Did you make it? (Going, within 30 days after the end) or Add to Passport, then your rating, would you recommend, notes and up to 6 photos, and Remove from Passport. The stamp is the confirmed attendance, as in the app; nothing is offered before the event has ended.
  - Log a visit on the Passport and on every restaurant page; Add to Passport (or In your Passport) on an ended event's page; the account and events pages no longer say this happens in the app.
  - Photos are re-encoded in the browser (at most 1600 px, JPEG at 85) before upload to the private `visit-photos` bucket.
  - Tested on a full local replay (231 migrations) in the browser with two friends, a two-star restaurant, a one-Key hotel and an event three days past: a visit with scores, menu, visibility, a friend, a note, a wine (the year check), two photos and two moods, read back from the database (overall 8.33 computed, 2 stars frozen, `earns_stamp` true, the friend pending); visibility, photo delete and wine add and remove on the visit page; an edit (date, a score, the friend removed; overall 8.00); the duplicate message; a hotel stay with the hotel's scores and no menu or wines; a future date refused by the database; the Passport showing both stamps; Did you make it? with rating, recommend, note and 8 photos of which 6 were added with the app's message, the Going intent removed; Remove from Passport (rows and the 6 objects gone); Add to Passport by hand; Delete visit (photo rows, objects and wines gone); no overflow at 375 px.
  - Not on the website: wine estate visits, undated visits, editing a wine (remove and add again), price paid (not in the app's flow either). Not tested: production.

- Profile and settings on the website, phase 2 of `docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md` (product owner, 2026-12-16: "Build phase 2"). No migration: the app's columns, bucket and calls.
  - `/account/profile`: profile photo (re-encoded in the browser to at most 1024 px JPEG before upload to `profile-photos`, the old object removed after the row points at the new one), name and username (the app's username rules), about you (occupation, bio, I'm here for, interests), where you're from (lives in, nationality, country), birthday and the birthday greeting (`profile_private`), cuisines you love, favourite restaurant, hotel and wine, and Instagram, TikTok and YouTube (a pasted link or @name becomes the stored handle; the database's formats are checked first with a plain message).
  - `/account/settings`: Allow members to find me and Share my Cellar with friends; Change password (the current password checked first, other sessions signed out, as the app); two-step sign-in (turn on with a QR code or the key, a backup authenticator, remove with a code, the app's words); Delete your account through the `delete-account` Edge Function.
  - `/account/notifications`: the app's four settings, adding booking reminders and new hottest places.
  - Tested on a full local replay (231 migrations, Edge Functions running) in the browser: every profile card saved and read back from the database, a refused username and TikTok name, a 2400 px photo stored as 1024 px JPEG and removed again (row and object), privacy and all four notification settings, the password's four messages and a real change (the old password then refused, the new one accepted), two-step sign-in turned on with a real authenticator code, a wrong code refused, turned off again, and an account deleted (sign-in and profile gone); no overflow at 375 px.
  - Not on the website: linking Apple to an account ("Ways to sign in"). Not tested: production.

- Your own lists on the website, phase 1 of `docs/Architecture/WEB_MEMBER_TOOLS_PLAN.md` (product owner, 2026-12-16: "ik wil dat je op de website ook eigen lijsten kan maken met restaurants", then "Build the lists"). No migration: the app's tables and functions (20261102100000), with who may see a list decided by `member_list_access` in the database.
  - `/account/lists`: your lists (places, who sees it, how many follow) with New list, and the lists you follow. A Lists tile on the account home.
  - `/account/list`: the maker edits name, description and who sees it (Only you, Your friends, Anyone with the link, with the app's explanations), adds restaurants and hotels by search ("Already on this list."), writes a note per place (280), reorders, removes, shares (a list that is not yet "Anyone with the link" asks first, in the app's words; the browser's share sheet where there is one, else Copy link), makes a new link and deletes the list. Anyone else who may see it reads "A list by" and the maker's first name, and can Follow and Save a copy ("Saved as your own list. Only you see it.").
  - Add to a list beside Save and Follow on every restaurant page: your lists, or a new one made there (private).
  - `/l/<token>`: a member signed in on the website is offered Follow or save a copy instead of the App Store.
  - Tested on a full local replay (231 migrations) with two members in the browser: make a list, add two restaurants and a hotel, a note, reorder, remove (read back from the database: positions and note), share with the confirmation, a new link (the old token then gives nothing), the second member through the link (first name only, no editing), Follow, Save a copy, unfollow, edit, Add to a list on a restaurant page (existing list, the duplicate message, a new list), delete; no overflow at 375 px. Fixed while testing: the note and remove links and the section labels missed their styles on rows built by script. Not tested: the `/l/<token>` hand-off in a browser (the dev server has no `/l/*` rewrite; the page and its check built), production.

- The website as a magazine of the Mantelier Selection (product owner, 2026-12-16: "de website veel meer high end magazine stijl maken voor in eerste instantie de mantelier selection", then "Build it" on the mockups). Decided the same day: the magazine becomes the home (the app's pitch stays at /app and as a quiet line on the home); a restaurant without a photo of its own shows none (stock photos never beside a restaurant's name); the Selection pages use the app's texts, which reverses the site's earlier "no descriptive text of our own" for Selection restaurants.
  - Home: "The Amsterdam issue", every number counted from the Selection at build time ("Thirty-six tables worth crossing the canals for."), the kinds of evening with their counts, New in the Selection (by `selected_on`), Where to sit at the counter, the next events, the other cities, an account invitation and the app line. One stock photo for atmosphere on the cover (Madeline Liu, Unsplash licence, a dish with no restaurant named), credited.
  - `/selection` (every city) and `/selection/<city>`: a magazine list with the kind of evening, the street (from the verified address; we hold no neighbourhoods), the first sentence of the text, the price from the lowest dinner menu (else lunch) and the closed days; filters for kind, open on a day, lunch and a price per person, run in the browser. A place without hours or prices is left out while a day or price filter is on, and the page says so. On a phone the filters fold away.
  - Restaurant pages of Selection restaurants: the text with its source ("Our starting text, until the restaurant writes its own", or the venue's own), menus with prices, opening hours and closed days, the breadcrumb through the Selection, and Close by in the Selection (nearest three by verified location).
  - The Selection leads the header navigation.
  - Checked in the browser at 1440 px and 375 px against the live public data (read-only): home, Amsterdam with every filter (36 → Sunday 12 → up to €70 4, lunch 12, empty state), the Selection index and Kaagman & Kortekaas; no horizontal overflow. Fixed while checking: the cover text sat at the bottom of a tall photo; Hatsune showed its €50 business lunch as "From €50" instead of its dinner from €85, and a wine flight showed as a menu price (lists now take the lowest dinner menu, else lunch, and leave other prices to the restaurant page).
  - Not done: Save and Follow on list rows (they stay on the restaurant page), a map view, texts on restaurant pages outside the Selection. `astro check` (now TypeScript 6.0.3) reports implicit-any notes across old and new pages because it loses the types of imported data modules; the build is clean and the two older real errors are unchanged.

- The venue's invite link on the website, `/account/venue-invite` (product owner, 2026-12-16: "Bouw de invite link ook op de website"). No migration: `get_venue_invite_link` and `create_venue_invite_link` (20261101750000), both checking `is_active_venue_manager()`.
  - As the app's Invite guests to follow: the link (made the first time the page opens), "Or the code ABCD EFGH, entered in the app under Friends.", the QR code, Copy link, the QR code as a 1200 px PNG with the app's colours and quiet zone, the count ("Fewer than 5 followed so far", "6 followed through your link", "Counted from ... You see how many, never who.") and Make a new link with its confirmation. A hub row with the app's summary ("Not shared yet"). The "managed in the app for now" line on the hub is gone: nothing a manager does is app-only any more.
  - New dependency: `qrcode-generator` 2.0.4 (MIT, no dependencies), error correction L like the app's qr_flutter.
  - Differences, on purpose: estates get no row (`invite_link_venue_exists` refuses them, so the app's row only fails); Share link shows only where the browser has a share sheet, and the QR button reads Download QR code where files cannot be shared; Copy link falls back to the older copy command where the clipboard API is refused.
  - Tested in the browser against a full local replay (231 migrations) as the manager of a test restaurant and a private chef: the link made on first open and read back from `invite_links`, the same link after a reload, Make a new link revoking the old row and showing the new one, both the on-page QR code and the PNG decoding to `https://mantelier.app/i/<token>`, Copy link putting the link on the system clipboard, the count with six follows, an estate address sent back to Your venues, a revoked manager refused by the page and by both functions, no overflow at 375 px. Not tested: production, and Share link (the test browser has no share sheet).

- Venue photos on the website, phase 4 of `docs/Architecture/WEB_VENUE_TOOLS_PLAN.md` (product owner, 2026-12-16: "Bouw fase 4, de foto's"). No migration: the same bucket, table and RPCs as the app (`venue-photo-submissions`, `venue_photo_submissions`, `reorder_venue_photos`, `set_venue_photo_framing`, `set_venue_card_photo`, the team portrait columns of `venue_team_submissions`).
  - `/account/venue-photos`: the published photos in order with Cover, Adjust framing and arrows to reorder, the card photo with Change, and my own photos awaiting review or not approved (shown through signed links). A Photos row on the venue hub for every kind of venue, with the app's summary ("3 photos · 1 awaiting review").
  - `/account/venue-photo-add`: the app's rules, then choose photos, each checked in the browser with the app's messages (over 5 MB, not JPEG or PNG, unreadable, shorter side under 1200 px, outside 3:4 to 16:9), frame each as the header, submit. At five photos one photo may be chosen and must name the photo it replaces.
  - `/account/venue-photo-framing` and `/account/venue-card-photo`: drag, pinch (a trackpad pinch too), the slider or the arrow keys, inside the real frame; a private chef's untouched photo sits high, as in the app, and is stored as untouched.
  - Team: a portrait per role (Add a photo, Change photo, Undo new photo, Remove photo, "Sent with your next submission."), with the same checks and re-encoding as a venue photo.
  - The browser re-encodes every photo before upload as the app does (at most 2560 px on the long edge, JPEG 92 or PNG, at most 5 MB, stepping down 15% at a time, never below a 1200 px short side); the original never leaves the browser and no metadata survives. Thumbnails use the storage render endpoint at slot size, as the app's `AppNetworkImage` does.
  - The perceptual hash is a TypeScript port of `computeVenuePhotoHash` with the `image` package's own luminance and truncation. Checked against the Dart code on nine photos: 0 differing bits on every one, on the original and after each side's compression; a photo uploaded from the website carries the same hash the Dart code computes from the uploaded file, and the server's near-duplicate check refused a second upload of a refused photo.
  - Tested in the browser against a full local replay (231 migrations, image transformation switched on in the scratch copy only) as the manager of a test restaurant and private chef: reorder, two photos submitted with their framing, a 4032 px photo arriving at 2560 px, every refusal message, the five-photo replacement and its conflict message ("A replacement for this photo is already awaiting review..."), Adjust framing, the card photo and Follow my cover, team portrait submit and remove, and a revoked manager refused by the page, the storage policy and `reorder_venue_photos`. No horizontal overflow at 375 px. Not tested: production, a vineyard, a hotel's photos (same code path as a restaurant), photos with an EXIF rotation or a wide-gamut profile.
  - Differences from the app, on purpose: the app's messages that use a dash as a sentence break use a full stop or comma here; a browser cannot stop a picker at the number of photos that still fit, so extra ones are left out and named ("Only 2 more photos fit, so the rest were left out."); the header frame is that of a 393-point iPhone, where the app measures the phone it runs on.
  - Known, as in the app: when the server refuses a photo after its upload (a near-duplicate, a pending replacement) the uploaded object stays in the private bucket, since the bucket has no delete policy; the app's cleanup fails the same way.

- Venue page tools on the website, phase 3 of `docs/Architecture/WEB_VENUE_TOOLS_PLAN.md` (product owner, 2026-12-16: "Bouw fase 3, de venue-pagina"). No migration: the same tables, views and RPCs as the app's VenueManagementScreen, under the same RLS.
  - `/account/venue` is now the hub: the app's section rows with their one-line summaries ("Nothing published yet", "Open 2 days a week", "2 found on your website, not yet checked by you"), then the events, and "View your page" for a restaurant with a page on the site, with the line that changes show in the app at once and on the website within three hours.
  - One page per section, with the app's words, checks and order: Profile (about text and Instagram, reviewed first), Website and phone, Opening hours with closed days, Booking window (a set time ahead, once a month or by season; a release time is never filled in), Team (name and text, reviewed first), What guests can expect, Signature dish (reviewed first). Removing an Instagram, a team member or the dish needs no review, as in the app.
  - Each page asks the database whether the member manages the venue now (`revoked_at is null`) and otherwise says so; every write is checked again by RLS or `is_active_venue_manager()`.
  - Still only in the app: a new team portrait (it needs the photo checks of phase 4) and the venue's invite link with its QR code.
  - Two small differences, both on purpose: after a refused about text the field holds the manager's own refused version, so the line "The text below is your last submitted version" is true (the app fills in the published text); and the app's dash in "you'll see the outcome here — either way" became a comma.
  - Tested in the browser against a full local replay (231 migrations) as the manager of a test restaurant and hotel: every section saved and read back from the database, every check message shown (empty text, a bad Instagram link, a bad website and phone, overlapping hours, a closure in the past refused by the server, an empty booking window, no release), a refusal with the reviewer's note, approve then remove for the team, site-found features confirmed as the venue's own on save, and the page and the database both turning away a revoked manager. Seen at phone width. `npm run build` passes; `astro check` reports no errors in the new files (its two errors are in `guides/[guide].astro` and `l.astro`, older and untouched). Not tested: a private chef or an estate (their section lists follow the app's rules in code), and anything on production.

- Venue tools on the website, phases 1 and 2 of `docs/Architecture/WEB_VENUE_TOOLS_PLAN.md` (product owner, 2026-12-16: "Venue tools on web", then "Yes, build it"; managers sign in with one step, the design may be better than the app's as long as the text and the number of steps stay the same, and the same welcome as in the app). A venue without an iPhone can now make an account, claim its venue and post events. No migration: every write goes through the tables and RPCs the app already uses, under the same RLS.
  - Sign-up: Continue with email and Continue with Apple now make an account when there is none (`shouldCreateUser: true`), with the terms line under the buttons. Email and password still only sign in. A new account goes to `/account/welcome`: the app's three slides word for word, then name, username (`username_available`, up to three free alternatives) and home country, then "Your Passport is ready" with the member number. Finishing or skipping the slides sets `has_seen_welcome`. Any account page sends a member without a username there first.
  - `/account/venues` (your venues and open claims), `/account/claim` (kind, search, role and business details, "Request sent", plus Report it as missing for restaurants, hotels and private chefs), `/account/venue` (the venue's events grouped as in the app) and `/account/event` (create, edit, cancel). The event form has the app's checks: the event's own timezone, at most a year ahead, an end time only with a start time, a one-day event's end time after its start, and an https ticket link. A time left out is stored as null. Events held elsewhere get a map pin from Leaflet with OpenStreetMap tiles (new dependency `leaflet` 1.9.4, loaded only when needed).
  - A Your venues tile on the account page.
  - Tested on a full local replay against the local stack in the browser: email code sign-up (code from Mailpit), the welcome and profile setup, a claim (row read back as pending), a manager grant by hand, then an event published (19:00 Amsterdam stored as 18:00 UTC, Four Hands tag), edited to date only (times null), cancelled, and a two-day date-only event elsewhere with a pin. A member who does not manage a venue gets the server's refusal. `npm run build` passes (3,965 pages). Not tested: Apple sign-in for a new account, and anything on production. TypeScript is not installed in `site-next`, so no type check ran.
  - Found while testing, fixed before commit: buttons and lists created by script did not get the page's scoped styles (Astro scopes styles to markup written in the page, so those rules need `:global`); two pages reused `data-name` and `data-save`, which the site header already uses, so the venue's name ended up in the header; and a one-day event, stored with `end_date` equal to `start_date`, could not be saved again until that end date is read as the same day.

### Changed
- **`app_release.latest_version` raised from 1.6.0 to 1.17.0 on production**, 2026-12-19, after the product owner said 1.17 is live for everyone ("Yes, set it"). It had not been raised since 1.6.0, so no member was asked to update. Builds from 1.9.0 to 1.16.0 now show the quiet Update / Later sheet once; `minimum_version` stays 1.0.0, so nobody is locked out. Guarded on the old value and read back.

- **Every visit earns a Passport stamp again.** Replaces the rule of 2026-11-29 (`20261101930000`): a restaurant visit no longer needs a MICHELIN star or a World's 50 Best place at the visit to be stamped, so Selection, Gault&Millau and regional 50 Best visits stamp too, including past ones. Part of `20261102490000` above, applied 2026-12-19: 17 of the 127 restaurant visits on production got their stamp back. The Visited list stays.

### Fixed
- **Near miss, caught before any build: a question's page and the Community block did not refresh after a change.** The reloads were written `setState(() => _future = _load())`, whose callback returns the Future; Flutter refuses that callback in debug and the screen kept its old content, so a sent suggestion only showed after leaving and reopening. No widget test exercised a reload; found in the simulator, where the gateway log showed the fresh data arriving. Fixed with a block body.
- **The globe on the website was cut off and hard to use on a laptop** (product owner, 2026-12-19: "Die wereldbol op de website is deels afgeknipt aan de onderkant en het zoomen en ermee bewegen werkt niet echt lekker op de laptop"). Its box was 86% of the window high but started below the page title, so on a laptop the bottom of the globe fell off the screen; it is now the window height minus the title (between 420 and 860 px), and the whole globe shows at 1280 × 720. Every scroll over the globe zoomed it and trapped the page; a plain scroll now moves the page and shows a short hint, while a trackpad pinch or Cmd/Ctrl and scroll zooms, in capped steps so a mouse wheel notch no longer jumps. Double click zooms in, and drags and zooms draw at most once a frame. Phones are unchanged. Checked in the browser on a local copy of the database at 1280 × 720 (whole globe in view, plain scroll not caught, pinch zoom, drag) and at 375 px.

- The outline button on the green header of the website account page ("Every place you visited") and of the venue manager page ("View your page") showed as an empty green pill: its text took the green colour of the shared `a.pill` rule in `account.css`, and the page's own `.pill.line` rule set only a border. Reported by the product owner from the live account page on 2026-12-18. Both rules now set the ivory text colour; checked in the browser (ivory on green).
- A friend's profile on the website showed "Could not load this profile." when either member had a wine estate or a journey on their wishlist: the Together section passed every wishlist row to `placeInfo`, which only knows restaurants and hotels and crashed on the rest. Live since phase 5 for anyone who saved an estate or a journey in the app; found while testing phase 6, when the test member saved one from the new pages. `placeInfo` now skips other kinds, Together compares restaurants and hotels only, and a friend's saved estates and journeys are listed with their pages.

- Near-miss, the second time: the new Groups page and the existing Add to Passport page (`/account/attended`) both marked an element `data-name`, which the site header already uses for the member's name. On Add to Passport the event's name went into the header's account button and the page kept "Your evening" as its title (live since that page shipped); on Groups the new group's name was typed into the header, so the form never submitted. Both renamed (`data-event-name`, `data-group-name`). The same clash was caught once before (the "Found while testing" note under the Passport entry below); a page script's `document.querySelector` finds the header first, so any page marker must not reuse `data-name`, `data-account` or `data-initial`.

- Near-miss: the first simulator run showed the chapters in reverse (Small plates first). supabase-dart's `order()` sorts descending unless `ascending: true` is passed; the widget tests use a fake loader and could not see it. Fixed in `loadCategories`.

- Found while testing the invite link, fixed before commit: Copy link failed where the browser refuses the clipboard API (the test browser did); it now falls back to selecting a hidden field and the copy command, and only shows "Could not copy the link" when both fail.

## v1.17.0 (62) — 2026-12-16

Archived for TestFlight from branch claude/release-1.17.0 (main 59270181 plus this bump). Versioned 1.17.0 so it uploads whether or not 1.16.0 was approved. The 1.15.0 (60) and 1.16.0 (61) sections below come from their release branches, whose bumps were never merged to main. Schema diff before the bump: clean apart from the known EXTRACT(day) quoting, storage and auth identical (231 migrations).

### Added

- Germany and France data for the concierge, applied 2026-12-05 (QA-627, QA-628, `docs/Architecture/Michelin_Database/CHANGELOG.md`): Germany 1,832 features, hours for 109 restaurants, arrival times for 48, 1,363 prices, 288 booking links, 34 opening dates, 12 bios; France 2,478 features, hours for 186, arrival times for 55, 2,575 prices, 543 booking links, 68 opening dates, 592 bios. `restaurant_moods` now 2,432 rows. Not seen in the app yet.
- The concierge on the website, for everyone (product owner, 2026-12-09: the concierge on the website first, then "Publieke variant" for visitors who are not signed in; plan in `docs/Architecture/CONCIERGE_WEBSITE_AVAILABILITY_PLAN.md`). Migration `20261102460000_add_public_concierge_suggestions.sql`, applied 2026-12-09 by the product owner's yes (`supabase db push`; verified: `migration list --linked` 229 entries, local and remote in agreement; read back: one `get_concierge_suggestions`, which now calls `_concierge_candidates`; anon can execute only `get_concierge_suggestions_public`, authenticated also the member's one, nobody `_concierge_candidates`; a call with the public anon key for Amsterdam, Friday dinner for two, returns five places in under a second, and the member's function refuses it). The page went live on mantelier.app/concierge the same day, reached from a block on the home page under Coming up, "Where shall we go?" with "Ask the concierge" (product owner: "Zet hem als blok op de homepage"); indexed, not in the navigation. The migration: the concierge's filters move word for word into `_concierge_candidates` (granted to nobody), `get_concierge_suggestions` calls it (production's definition read back with `pg_get_functiondef` on 2026-12-09, identical to `20261102430000`, only the candidate step replaced), and the new `get_concierge_suggestions_public` asks the same questions without a caller: no friends, no fit, no stored diet; guides 0.40, members 0.30, ready to go 0.20, fresh 0.10; members' ratings (visits shared with friends) rank but are never returned; radius at most 100 km, a day within the coming year, at most 10 rows; SECURITY DEFINER, revoked from public and anon, then granted to anon and authenticated on purpose. Tested on a full local replay (229 migrations): anon can execute only the public function, not the member's one or `_concierge_candidates`; the old and new member function give identical rows in identical order for 641 random combinations of mood, cuisine, place, diet, day, moment and party (861 rows over 173 combinations with results); the radius and date limits refuse. On production, read only: the old candidate query and the new helper's body return the same restaurants (same hash) for eight combinations, and the public ranking query takes 311 ms over the whole catalogue and 18 ms for the Netherlands. The page, `site-next/src/pages/concierge.astro` (`/concierge`): occasion (the app's fourteen moods), cuisine, diet, a city or Near me, day, lunch or dinner, people; five places with that day's service and the menu price, as the app's cards (no reason line), and "Book on their site". Signed-in members get the full function. Seen in the browser against the local replay, wide and narrow; the signed-in path on the website was not tried.
- Mantelier Selection categories (product owner, 2026-12-16: the Selection should hold more kinds of places, "meerdere categorieen"; categories may combine, "combineer de tags maar"; "Chef's counter is goed, maak de migratie klaar"). Plan in `docs/Architecture/SELECTION_CATEGORIES_PLAN.md`. Migration `20261102470000_add_selection_categories.sql` adds `selection_categories` (Gastronomic, Chef's counter, Bistro, Wine bar, Small plates), `restaurant_selection_categories` (one or two per restaurant, position 1 the main one) and `selection_category_slugs`/`selection_category_names` at the end of `restaurants_full`, filled only while a restaurant is a current Selection member. Applied 2026-12-16 by the product owner with `supabase db push --linked --yes`; read back (five categories, RLS on, anon can read and not write, both view columns present); `supabase migration list --linked`: local and remote agree, 230 migrations. Tested first on a local replay of every migration, then the addition and the backfill in order; both data files refuse a second run. Backfill applied the same day: 60 category rows on 47 Selection restaurants (QA-629, `docs/Architecture/Michelin_Database/CHANGELOG.md`). The 21 proposals marked check wait for the product owner. Not in the app or on the website yet: the guide in chapters, the Filters option and the card label are still to build.

### Changed

- A venue's new event goes live on submission and is checked afterwards (product owner, 2026-12-16: "Dat het gelijk geplaatst wordt, dat ik een melding krijg voor een check en als het niet goed is dat kan laten weten bij de venue"). Migration `20261102480000_publish_venue_events_on_submit.sql`, written and tested on a full local replay, applied 2026-12-16 by the product owner (`supabase db push`; read back: `submit_venue_event` publishes, the queue and `admin_approve_event` carry the new check, `anon` cannot execute either; `migration list` shows 231 local and remote, no mismatch): `submit_venue_event` publishes with `reviewed_at` null, `get_review_queue` keeps such an event until it is checked, and `admin_approve_event` marks it checked without telling the venue. Taking it offline with a note is the existing `admin_reject_event`. App: the event form says "Publish event" and "New events go live straight away", the venue's list says "Your event is live.", and the admin's review screen offers "Mark as checked" and "Take offline with a note" for a live event. Apply the migration before this build ships. Plan: `docs/Architecture/VENUE_EVENTS_INSTANT_PUBLISH_PLAN.md`. Tests: all 3,452 pass; not yet seen in the simulator.
- The concierge is off Discover and reached only from Settings, as "Concierge preview" (product owner, 2026-12-16: "in de volgende build de concierge alleen terugvinden bij settings. Deze werkt nog niet goed genoeg."). The Discover card is gone; the concierge itself, the question after a visit and the website's concierge are unchanged. `ConciergeEntryCard` stays in the code, unused, for when it returns.
- Faster start (product owner, 2026-12-16: "de app is best wel langzaam, hij laadt vrij lang"). Four changes: the tabs other than Discover are built the first time they are opened instead of all at launch, so their 30 or so requests no longer compete with Discover's (a tab, once opened, stays alive as before); the two gates before the tabs share one `profiles` read instead of two in a row (kept 20 seconds, dropped on any write of the username or the welcome flag); restaurants and hotels by id are fetched at the same time instead of one after the other (five Discover rows use it); and Worth the Journey and Stay a Little Longer rank on three columns first and fetch full rows by id afterwards. Sorting the whole `restaurants_full` view took about 1 s on production; the three-column sort takes about 25 ms (EXPLAIN ANALYZE, read-only, 2026-12-16). Tests updated for the extra key lookup; all 3,452 pass. Not yet checked in the simulator or on a device. Still slow and not changed: Discover shows one spinner until its slowest chain (friends' visits, about eight requests in a row) is done, and Passport reloads in full whenever a screen closes over the tabs.

### Fixed

- Near-miss: the French import builder never skipped a restaurant that already had a value, because it read the state file's `True` as false; the opening-dates file's own guard refused on production (Chez Hugo had a date) and nothing was overwritten. Fixed and rebuilt. Would recur in any builder copied from it, so the check now accepts any case. The same round caught, on the local replay, an hours row with no weekday passing the check (`'' in '1234567'` is true in Python); now a full match on 1 to 7.

## v1.16.0 (61) — 2026-12-04

TestFlight build for the product owner: the Mantelier Concierge (what's the occasion with photographs, something in particular, drawn cuisines with an open field, when and for how many, the day's hours and prices on editorial cards, Not for me, and a memory of what a member usually asks), the post-visit mood question, arrival times, Explore renamed Discover, three features before a new account is asked anything, the candlelit login, and everything in 1.15.0 (60). Versioned 1.16.0 because 1.15.0 is already live in the App Store (product owner, 2026-12-04: "1.15 is al live"). Schema diff against production before the bump: the dump differs only in how Postgres versions print `EXTRACT(day ...)` in two checks; buckets, storage and auth policies, triggers and RLS identical; 228 migrations, local and remote in agreement.

### Added
- The concierge, in the app (product owner, 2026-12-04: "No let's start with your four points on how to make it work + set the measurements in place", and earlier "it has to be super easy to work and intuitive"). Discover opens with one card, "Where shall we go?", into a full-screen concierge: three tappable questions (what the evening is for, from eight moods or Surprise me; what to eat, or Anything; where: near me, a trip within 60 days, a city, the home country, anywhere), the member's own vegetarian or vegan preference shown and easy to set aside, then three to five places, each with one plain reason ("Recommended by Sophie", "Like Tacite, which you loved"), Book (the venue's own booking link, opened outside the app) and Save. The answers stay as chips that jump back to that question; results can be shared as text. With too few places it says "We don't know enough places for this yet" and offers one way to widen. Ships with the next build; it needs migration 20261102400000 for the log, and is empty before the suggestion function exists. 18 widget and unit tests.
- From Thursday to Saturday the Discover card is the weekend note: "Plans for the weekend?", then on Saturday "Where shall we go tonight?". No notification and no badge.
- After a new restaurant visit, once the stamp ceremony is done, one optional question: "What was the evening like?", with the mood words as chips (all but Something new, which is a fact about an opening date) and Skip. The answers go to `visit_moods`, best effort; hotel stays and edits are not asked.
- "What guests can expect" in a venue's management: the features the concierge reads (room, seating, wine and drinks, menu and booking, vegetarian and vegan) as Yes, No or Not sure. Answers we found on the venue's site are filled in and marked "From your website. Please check." Saving sends only what changed and goes live at once, like opening hours, through `set_venue_features`; every change is logged. Not for vineyards.
- Migration `20261102400000_add_concierge_measurement_and_venue_features.sql`, applied 2026-12-04 by the product owner with `supabase db push --linked` (`supabase migration list --linked`: local and remote agree at 224; read back: RLS on all five new tables, anon cannot execute `set_venue_features`, `admin_get_concierge_metrics`, `get_concierge_suggestions` or `prune_usage_records`, authenticated can execute the first three): `set_venue_features` (a manager's own answers, checked with `is_active_venue_manager()`, refusing Worth the journey, which stays editorial; SECURITY DEFINER, revoked from public and anon in the same migration), `venue_feature_changes` (admin read), `visit_moods`, `concierge_requests` and `concierge_outcomes` (the member's own rows only; nothing typed is stored), two new sections in `prune_usage_records` (24 months, production's body read back with `pg_get_functiondef`), and `admin_get_concierge_metrics(days)` for admins with two-step sign-in: requests, answered and empty rates, moods asked, open, save, booking and share rates, visits within 30 days of a suggestion, first-week activation, weekly active members and week-over-week return. Totals only. Tested on a local replay: a manager may set, a stranger may not; bad values and Worth the journey are refused; RLS on moods and outcomes; the metrics for an `aal2` admin and "Not an admin" without two-step; anon has no privilege on any of the new functions; the prune runs.
- Arrival times (product owner, 2026-12-04: "can we do something with the arrival times only? That shouldn't have to be an issue right?", then "Yes, build it"). Many restaurants publish when guests arrive ("aankomst tussen 18:30 en 20:00") or only a start ("diner vanaf 18:00"), never a closing time; research found this for about 120 of the 271 Benelux restaurants. Migration `20261102410000_add_restaurant_arrival_times.sql`, applied 2026-12-04 in the same push (read back: anon reads but cannot write; the view and the function both read the new table): `restaurant_arrival_times` (per weekday and service, a first time, a last arrival when given, `arrival` or `start` as the venue words it, its quote, source and date), a separate table on purpose: shipped builds read `restaurant_opening_hours` directly and expect a closing time on every row, so they never see these. `restaurant_moods` counts a Monday to Thursday dinner from 17:00 as a weeknight evening, and the concierge's ready-to-go bonus counts arrival times; both from production's own definitions read back on 2026-12-04, with only those expressions changed (diffed after the replay). A last time equal to the first is one fixed arrival time ("vast aankomstuur 19u"). A restaurant page without opening hours shows "Today, arrival 18:30–20:00" and the week as "Arrival 18:30–20:00", "Arrival at 19:00", "Arrival from 19:00" or "From 18:00"; a venue's own hours always win. Tested on a full local replay: the checks refuse a last time on a start, equal times and a non-web source; anon reads but cannot write; Easy weeknight holds on arrival times alone and drops with one evening; the concierge function runs as a member. Ships with the next build.
- Benelux data for the concierge, applied 2026-12-04 (QA-625, `docs/Architecture/Michelin_Database/CHANGELOG.md`): 1,380 features, hours for 59 more restaurants, arrival times for 47, 851 prices, 246 booking links, 37 opening dates and 14 bios; `restaurant_moods` 270 → 378. Not seen in the app yet: arrival times show only in a build with this branch.

- Eight more concierge moods (product owner, 2026-12-04: "looking at it we might need more moods ... We need to use any detail we can to feed the algorithm and become the best there is", then "yes, go ahead with all of it"): Business lunch, With friends, A long lunch, Front row, A view, Historic setting, Dinner and a room and Late table, sixteen in all. Migration `20261102420000_add_more_concierge_moods.sql`, applied 2026-12-04 by the product owner with `supabase db push --linked` (`supabase migration list --linked`: local and remote agree at 225; read back: 16 moods, 43 feature kinds, the source check with `register`, the view still security invoker and readable by anon): the eight rows in `concierge_moods`, fifteen new feature kinds (sharing plates, wine by the glass, dress code, children, dogs, wheelchair access, garden, view, rooftop, open kitchen, live music, rooms, own produce, dinner length, historic building), `register` as a feature source (official monument registers), and `restaurant_moods` with the eight new rules on top of production's definition read back the same day. Tested on a full local replay: each rule fires on its fixture, the negative cases stay out, and the eight existing moods are identical to production's view. The new view body, run read only on production, takes 0.5 s and already finds Dinner and a room at 518 restaurants, Late table 64, A long lunch 63, With friends 46, Front row 31 and Business lunch 22 from existing data alone. In the app the concierge shows sixteen tiles with Surprise me above them, and the post-visit question offers only the moods a night can have.
- Atmosphere and deep research for the concierge, prepared, not applied. An atmosphere pass over the 324 Selection and Benelux restaurants with a website looked at each venue's own photos and words (candles, fireplace, warm interior, quiet or lively; no image stored) and gave 171 suggestions; a deeper read gave 367 facts the venues state in words or the registers show (`prepared_deep_features_20261204.sql`, tested on a replay seeded with the 335 real codes and production's existing features: applies cleanly, refuses a second run), applied 2026-12-04 (QA-626; read back 319 site and 48 register facts on 188 restaurants, `restaurant_moods` 378 → 1,266 rows), and 70 more that rest on a photo or a doubted reading. Judgements and doubted facts go to an editor's review page (https://claude.ai/artifact/BFhVkTjXd1LXCcTdyf8Vta, private to the product owner; Accept or Reject per suggestion), and only accepted ones are written, with source `editorial`. Historic buildings come from the Rijksmonumentenregister through BAG, and from the Flemish, Walloon and Brussels registers, matched on address and location, never on name: 48 protected. Catalogue problems found on the way (Boury closed until summer 2027, twelve addresses that disagree with the official address registers) are in `supabase/data/enrichment/atmosphere/CATALOGUE_FINDINGS.md`, not changed.

- The concierge's questions with photographs, drawn cuisines and a memory (product owner, 2026-12-04). The six occasions each show a photograph that fits them, the name over a soft fade: six free Unsplash photographs, checked as free (not Unsplash+), cropped to 720 × 480 and given the login backdrop's grade, about 330 KB together (`assets/concierge/`, credited in its `CREDITS.md`). "What would you like to eat?" shows each cuisine as a small drawing of our own with its name (`cuisine_glyph.dart`: 25 drawings, ivory lines and one colour from the cuisine's world, never gold, no emoji or flags): first the member's interests from their profile and what they chose before; without those, six others, a different six from last time (kept on the device); the rest behind "All cuisines". An open field, "Something else", takes free text: a word that names a family (sushi, tapas, Italiaans, vis) selects it, and the text itself is logged. The concierge remembers what a member usually asks from their own last 30 requests: the city asked about at least twice comes first under Where, and the usual moment and party are where When starts. Migration `20261102450000_concierge_requests_cuisine_text.sql`, applied 2026-12-04 by the product owner (`supabase db push`; verified: `migration list --linked` 228 entries, local and remote in agreement; `cuisine_text` present, nullable, with its 1 to 80 check): one nullable `cuisine_text` (1 to 80 characters) on `concierge_requests` the app still writes the row without it if the column is missing (PGRST204). Tested on a full local replay (text kept, empty text refused) and in 29 concierge tests (choices, matching, habits, the typed text and the usual city through the flow); full suite passing; seen in the simulator against production. **Fixed before committing:** the cuisine step built its future inside `build`, so every tap would have loaded the step again; it is now made once per visit and started when the concierge opens.
- The concierge in two steps, with "Not for me" (product owner, 2026-12-04, in the simulator). The entry card on Discover says only "Mantelier Concierge". The first question shows six occasions as plain tiles (Celebrate, Date night, With friends, Business lunch, A long lunch, Easy weeknight); the other eight sit behind one row, "Something in particular", as a list. The mood colours tried earlier the same day are gone ("helemaal niet mooi"). Each suggestion is now an editorial block on the green ground (DESIGN.md): the venue's photo, or its drawing lit warm like every other card, with the name and stars over a soft fade, then only the day's facts and the price, then Book and a bookmark. Why the concierge chose a place (the occasion, friends, members) is no longer printed on the card: it ranks in the background ("dat is juist voor ons op de achtergrond"). "Not for me" at the foot shows the next five of the ten the concierge ranked and logs them as a new request that follows the one turned down; after ten it offers to change the occasion instead of weaker places. Migration `20261102440000_concierge_requests_follow_up_and_day.sql`, applied 2026-12-04 by the product owner (`supabase db push`; verified: `migration list --linked` 227 entries, local and remote in agreement; the four columns present, the insert policy names the new row's column with the table, anon has no insert): `concierge_requests` gains `follows_request_id` (own earlier request only, checked in the insert policy), `request_date`, `slot` and `party_size`, so the day asked about is logged too. The app still writes the old row if the columns are missing (PGRST204). **Fixed before applying:** the first policy wrote the new row's column bare inside its subquery, where it resolved to the subquery's own row and refused every follow up; a full local replay caught it, and the column is now named with the table. Tested on that replay (own follow up accepted, another member's refused, an unknown moment refused) and in 25 concierge tests; full suite 3,445 passing; seen in the simulator against production.
- The concierge's first question reads "What's the occasion?" (was "What is the evening for?") and its tiles drop the line of words under each mood for two colours that carry its feeling (product owner, 2026-12-04, after seeing it in the simulator): claret into rose for Celebrate, midnight into plum for Date night, umber into terracotta for Cosy night and so on, muted, the deeper colour behind the ivory label, never gold or yellow (`concierge_mood_palette.dart`). Front row is now Chef's table (slug `front_row` kept, it is the key in `restaurant_moods`). Dinner and a room and A view are gone from the moods: a room and a view are things a restaurant has, not what an evening is for. The two columns stay in `restaurant_moods` unused; no migration. Fourteen moods. Seen in the simulator against production: Celebrate, Amsterdam, tonight, dinner for two gives five places with the day's hours or arrival times, the menu price and friends' ratings. Concierge and visit mood tests updated; full suite 3,442 passing.
- The concierge answers for a day, a moment and a party, and says why with facts (product owner, 2026-12-04: "Bouw punt 1 tot 5", the first five recommendations of `reports/Concierge trends in de VS.md`). A fourth question, When?, follows the place: Lunch or Dinner, how many people (1, 2, 3 to 4, 5 to 8, more; dinner for two is preselected), then Tonight, Tomorrow, Saturday, a date, or Any day. With a day, a place whose own hours or arrival times are known and show no service then, or whose largest stated table is too small, is left out; one that publishes neither stays and says "Hours for Friday not published", never guessed open. Each card now has, under its one reason, the friends' rating apart from the members' ("2 friends · 8.7    Members 9.0 (14)"; members only with three or more non-friend ratings), and the day's service as the venue states it ("Open Friday 18:00–22:00", "Friday, arrival 18:30–20:00") with its menu price. A friend's reason says when ("Anna loved it in May"). Published events on that day (or the next two weeks without one) in that place come first, at most two. Migration `20261102430000_concierge_day_party_and_signals.sql`, applied 2026-12-04 by the product owner (`supabase db push`; verified: `migration list --linked` 226 entries, local and remote in agreement; one `get_concierge_suggestions` left, the 13-argument one, security definer, anon cannot execute, authenticated can): `get_concierge_suggestions` gains `p_date`, `p_slot`, `p_party_size` and nine output columns, from production's definition read back the same day; dropped and created again since the return type changes (no released build calls it); execute revoked from public and anon, granted to authenticated. The app still falls back to the old call if the new one is missing (PGRST202). Tested on a full local replay (known-closed day or moment and a too-small table leave a place out, unknown hours never do, arrival times count, private ratings stay hidden, anon cannot execute) and in 26 concierge and widget tests; full suite 3,442 passing. Not seen in the simulator. Events match a city by the event's own city field, since events carry no city id; the request log does not record the day, moment or party yet.

### Fixed
- Near-miss: arrival windows were about to go in as opening hours. Several research batches wrote "12:00 to 13:00" or "19:00 to 20:30" as a service's hours when the site meant the time to arrive; on the page that reads as closing at 13:00. The Benelux import builder now holds back any hours row whose note says arrival, kitchen, last order or a conflict, and the re-read records those as arrival times in the venue's own words instead. Would recur with any new hours research, so the rule is in the builder, not only in a brief. The same builder holds back a restaurant whose arrival times cover only part of its week (lunch left out because the site prints a closing time or no time), since the missing service would read as closed; 12 such, listed in `REVIEW.md`.

### Added
- The concierge's foundation in the database, applied to production 2026-12-04 (`20261102390000_add_concierge_foundation.sql`; product owner: "I want to do all the prep work for the concierge service", "use reviews of people in the app, what their friends recommended, and more", "it should also use where the user already dined and what interest they have in cuisines and the dietary restrictions they have", then "Yes, apply"). Plan: `docs/Architecture/CONCIERGE_PLAN.md`.
  - `concierge_moods` (the eight moods), `venue_feature_kinds` and `venue_features` (checkable features with source, URL, date and who set them; a trigger checks each value against its kind), `venue_mood_overrides` (an editor adds or removes a mood with a reason). World readable, written only with service_role.
  - `restaurant_moods`, a view applying the mood rules of `MOOD_SEARCH_PLAN.md`; unknown features never match. On production right after the push, before any feature is imported: 259 restaurants, from existing facts alone (worth the journey 232, celebrate 21, something new 6).
  - `member_dietary_preferences`: vegetarian or vegan, readable and writable only by the member (RLS on their own row), not on the profile friends can read.
  - `get_concierge_suggestions(...)`: filters by mood, cuisine families, place, closures today and diet (the member's own preference unless asked otherwise), then ranks by friends 0.30, members 0.20, fit 0.20 (usual level, cuisines of places they loved, cuisine families, interests), guides 0.15, ready to go 0.10 and new 0.05, with one reason each. Private visits are never read; a non-friend count is never below 3. SECURITY DEFINER with execute revoked from public and anon in the same migration, granted to authenticated.
  - Selection facts imported the same day (QA-624, `docs/Architecture/Michelin_Database/CHANGELOG.md`): 342 features, hours for 17 more restaurants, prices for 8 more, 57 booking links, 3 opening dates; `restaurant_moods` 270.
  - Verified: tested on a local replay of every migration (moods per rule, ranking, privacy, 37 to 75 ms at 4,000 restaurants); in production read back the tables, the view, RLS on all five tables, `has_function_privilege` false for anon and true for authenticated, no client write on features, and `supabase migration list --linked` in agreement at 222. Not verified on production data: the CLI's read-only role may not execute the function, so the first call on real data will come from the app. No app code reads any of this yet.

### Changed
- Explore is now Discover (product owner, 2026-12-04: "We should also change the explore into discover. We want to be a digital concierge service for the best venues and experiences"). The tab, the screen title, the card photo explanations in the venue tools, the invite link message and the empty Events wishlist link ("Discover events →") say Discover. The website's feature list follows: its guides block, which was already called Discover, is now Guides, and the personal block is Discover. Internal names stay as they were (`explore_screen.dart`, `ExploreSignal`, the analytics value `explore` for the screen, impressions and open source), so usage before and after lines up; Explore is a verb still in "Connect, follow and explore together." Not seen in the simulator: the simulator account was signed out; the tab label and the header are covered by the navigation and tab header tests.

### Changed
- A new account is shown three features before it is asked anything about itself (product owner, 2026-12-04: "after people make an account for the first time I don't want to immediately ask for all their information to fill the passport. I first want to show them 3 key features, the Passport, the Mantelier Selection and the events section ... I think the passport makes us unique. So redo the walkthrough and after that have people fill in their profile"). The walkthrough is now three pages instead of six: the Passport first, with a real page of stamps cropped from the lookbook (`15_stamps.jpg`); our own Selection, as three restaurant photograph cards with the Selection label, never gold; and the events, two evenings dissolving into each other with a four hands card. The Selection and event photographs are the free Unsplash ones the lookbook already uses for its invented venues, shown without names, graded like the login photographs; sources in `assets/welcome/CREDITS.md`. The order for a new account is now: walkthrough, then name, username and home with the Passport issued ("Show me around" became "Continue"), then the profile step (photo, where you live, interests, cuisines), then the app. `ProfileSetupGate` shows the walkthrough when the account has not seen it and did not come for a venue claim, marks it seen as it ends, and `WelcomeSession` tells `OnboardingGate` to go straight to the profile step rather than show the pages twice. An existing member who never saw the walkthrough still gets it in `OnboardingGate`, ending in Begin. The arrival globe, Know where to go, Plan the journey and the last-page Passport cover are gone from the walkthrough. Seen in the simulator through a temporary preview entry point, removed afterwards (`FLUTTER_TARGET` checked back on `lib/main.dart`); the full sign-up was not run end to end, since that needs a new production account.

### Changed
- The login screen comes alive: three candlelit photographs of an evening over wine and food, without faces (a pour into a row of glasses, hands reaching across a table with wine and cheese, a table set and waiting), drift slowly closer and dissolve into each other behind a deep green veil (product owner, 2026-12-04: "a feeling on that login page where users know that the app is about connecting with friends over wine and food ... it has to come alive", then "recurate the foto's but with free foto's for now"). Free Unsplash photographs under the Unsplash License, 1080 px, given one shared grade (a little darker, less saturated, warmer) so they read as one evening; 0.4 MB together, sources and the grade in `assets/login/CREDITS.md`. A first round of five, faces and a bright dining room included, was replaced the same day as too much like stock. `LoginBackdrop` holds each for seven seconds with a 1.8 second dissolve; with Reduce Motion on, the first photograph stands still. Status bar icons are light over the photographs.
- The entrance lockup is stacked: the emblem, "Mantelier" under it, and "For the experiences worth remembering" as a second title, with the rule between emblem and name gone (product owner, same day). The emblem and the name are cut from the official lockup's own drawing (`emblem-ivory.svg`, `name-ivory.svg`), so the lettering is the brand's. The onboarding welcome still uses the full lockup with "Some evenings only happen once".

### Fixed
- Tests: `LoginBackdrop.motion` is off in `flutter_test_config.dart`, because a backdrop that loops forever would keep every `pumpAndSettle` in the auth tests from settling; its own test turns it on and checks the dissolve, the loop and Reduce Motion.

## v1.15.0 (60) — 2026-12-02

TestFlight build for the product owner while 1.14.0 (59) is in App Review: For you within reach, calmer Explore without reason lines, Instagram on event pages and starting handles, the Mantelier Selection line in search, and hours and price at a glance.

### Changed
- A restaurant's hours and price moved from the foot of its page to just under Been here, Plan, Add to list and Share (product owner, 2026-12-02: "nu komen de opening hours en prijs helemaal onderaan te staan, maar is dat logisch? Dat wil je juist wat sneller zien", and "we zouden ook die 2 euro tekens klikbaar kunnen maken en dat je dan de uitleg krijgt + die menu prijs van 85 euro"). `VenueGlance` shows one quiet line each, "Today 18:00–20:30" (or "Closed today", a closure covering today included) and "€€ · Menus from €85". Tapping the first opens the whole week with upcoming closures; tapping the second opens every confirmed menu the restaurant publishes (dinner first, then lunch and pairings, cheapest first; new `RestaurantPriceRepository.loadMenus`), what each band means with this one marked, and on what basis the band is set. Never gold. Location & contact keeps the map, address, Directions, Website, Instagram and Call; the hours and price no longer repeat there, and `VenuePriceSection` is gone. "Today" is the device's day. Seen in the simulator on Album, both sheets opened.

### Changed
- Explore's search results say "Mantelier Selection" under a restaurant in our Selection that has no stars, as New at Mantelier's cards already did (product owner, 2026-12-02: "willen we bij explore ook bij Album in dit geval Mantelier selection eronder zetten?"). Membership comes from the Selection list Explore already loads (`editorial_selections`, `removed_on` null), so no extra call; a starred Selection restaurant shows its stars only. In the metadata colour, never gold. Seen in the simulator: searching "Antwerp" shows it under Album and Bar Bordell, not under 't Fornuis (one star).

### Added
- Instagram for restaurants, hotels and events from our own research, not only from a claimed venue (product owner, 2026-12-02: "Kan je die instagram handle optie bouwen voor hotels, restaurants en events?"). Migration `20261102380000_add_instagram_starting_values.sql`, applied 2026-12-02 by the product owner with `supabase db push --linked` (`supabase migration list --linked`: local and remote agree at 221; read back: the table, the view's `source` column, the new removal body, anon cannot execute it, authenticated cannot insert): `venue_instagram_starting_values` (restaurant, hotel or event; handle, source_url, read_on), on the pattern of the about-text starting values. `venue_instagram_current` gains a fifth column, `source`, and shows ours only while the venue has never had a handle approved, so a venue's own choice always stands, including taking it off. `remove_venue_instagram` now also deletes our starting value, so "remove" in the manager's Instagram editor removes what the page shows. Same permission check, revoked from public and anon again. Restaurant and hotel pages already read the view, so shipped builds show the handles with no app change. The event page gains a quiet Instagram action beside Share to a group, with the venue pages' Instagram glyph (`VenueSecondaryAction.leading`); that part ships with the next build. Data: `prepared_instagram_starting_values_20261202.sql`, 57 restaurant handles, each read from the venue's own site and matched to production by code, Place ID, phone or site, never by name. No hotel or event handles collected yet. Tested on a full local replay with the 57 restaurants as fixtures: the import lands 57 and refuses a second run; an approved venue handle wins; a pending one does not hide ours; a manager's removal clears ours for that venue only; a stranger's removal is refused; anon can read but not execute or write; an event row resolves. The 57 handles were imported the same day and read back (57 rows, all `starting_value`). Seen in the simulator on Album: the Instagram action beside Directions, Website and Call, in the current build.

### Added
- First Belgian restaurant prices (2026-12-02, applied, data only): Album and Veranda in Antwerp, 12 prices, read with the Firecrawl connector from each venue's own site, plus Album's opening hours. Album lands in €€ (dinner from 85), Veranda in € (69). Bare amounts on a Belgian menu are read as euros, decision 7 of `PRICE_CATEGORIES_PLAN.md` extended by the product owner. Tested on a local replay first; details and what was left out in the Michelin_Database changelog (QA-610). Also prepared, not imported: 57 venue Instagram handles (`supabase/data/enrichment/instagram/`), each from the venue's own site and matched to production by code, Place ID, phone or site, never by name. They wait for an Instagram field on restaurants, which does not exist yet.

### Changed
- No more reason lines under cards in Explore (product owner, 2026-12-02: four times "You loved Tacite" under New at Mantelier, a row that is there because places are new; then "ik wil niet de hele tijd dezelfde reden zien" and "For you betekent eigenlijk al dat er een link is"). The ranking still decides the order: personal picks go first in For you, and New at Mantelier is still put in the member's order. Only the line is gone. The reordered rail itself now also keeps only trip reasons (`isTripReason`), so a later return of reason lines cannot put "You loved" under a new place again. Ships with the next build; shipped builds keep showing their lines until then.

### Fixed
- For you could fall back to the editorial pick for a signed-in member, because `get_explore_for_you_restaurants` took 3.2 to 3.5 s as a language sql function. Seen in the simulator on the product owner's account: Kadeau and DiverXO instead of their own picks, and Explore loading slowly. A sql function is planned without the values of its parameters; the same body as a plain query took 0.9 s. Migration `20261102370000_for_you_planned_per_call.sql`, applied 2026-12-02 by the product owner with `supabase db push --linked`; `supabase migration list --linked` shows local and remote in agreement at 220: the identical query in plpgsql with `RETURN QUERY EXECUTE ... USING`, planned on every call. Tested on production as a temporary `pg_temp` function in a transaction that was never committed, as the product owner: 0.54 to 0.67 s, and the same rows as the live function in both modes (EXCEPT both ways, 0 differences). It replays cleanly on a full local stack, where anon still cannot execute it. The hotel function takes 0.4 s and is unchanged. Read back after the apply: plpgsql, anon cannot execute, 0.54 s warm (1.5 s on the first, cold call), the same eight restaurants. In the simulator on the product owner's account, the first launch after the apply still showed the editorial pick, with no error caught when the app was run attached; the next load showed their own picks ('t Nonnetje, Aan de Poel) without reason lines. Why that first load fell back is not established.

### Fixed
- Explore's For you recommended far-away 3-star restaurants for a liked unstarred one nearby (product owner, 2026-12-02: Caprice in Hong Kong "omdat ik Tacite loved", and Evvai in São Paulo). The cause: every taste signal matched restaurants worldwide by cuisine family, and stars were added on top, so among thousands of equal matches the 3-stars anywhere won; level and distance were never compared. Migration `20261102360000_for_you_within_reach.sql`, applied 2026-12-02 by the product owner with `supabase db push --linked` (auto mode had refused it to the agent); `supabase migration list --linked` shows local and remote in agreement at 219 (plan: `docs/Architecture/FOR_YOU_RANKING_PLAN.md`): taste now counts only within reach. Reach is measured in kilometres from the member's own places: saved and followed places anywhere, visits at home and in countries they return to, since a one-off visit abroad is a past trip. Trip cities and countries keep their own reach. "You loved X" needs the same cuisine at most one level apart. The member's usual level scales the cuisine signals. Stars, Keys and World's 50 Best are a capped tie-break, and a little variety keeps one cuisine family from filling the rail. Hotels get the same reach. Same signatures, columns and reason kinds, so shipped builds need no change. Checked read-only against production for the product owner's own account, old body beside new: before, 12 out of 12 were 3-stars abroad (Caprice, Evvai, Odette…); after, 12 Dutch restaurants, among them Bar Bet for Tacite. Reordering a rail puts Caprice, Evvai and Odette last, with no reason line. The query runs in 0.6 s instead of 1.6 s. Applied cleanly on a full local replay; anon cannot execute either function, authenticated can. Read back from production afterwards: both functions carry the new body, anon cannot execute them, and the live function called as the product owner returns the same eight Dutch restaurants.

### Changed
- More drawings for places and events without a photo, so the same one sits beside itself less often (product owner, 2026-12-02: "Dat het nog minder vaak voorkomt dat dezelfde tekeningen naast elkaar staan"). 29 new scenes in the same quiet line style, generated by `tool/venue_drawings/build.py` into `lib/core/widgets/venue_drawing_scenes.dart`. Restaurants go from 8 to 16 (a cheese trolley, a garden pergola, a bistro window, a decanter on the table, a lifted cloche, a kitchen garden, a country inn, a long table in a private room). Hotels go from 7 to 15 (a lobby lounge, a suite, a seaside villa, a château, a cloister courtyard, a freestanding bath, a lakeside hotel, a city tower). Every event type now has at least three: dinners 8, lunches 5, tastings 4, brunch, festivals, galas and parties 3 each (among them a candelabra, lunch under a tree, a festival of marquees, a ballroom, a champagne tower, barrels in a cellar, a flight of glasses, a mirror ball, a cocktail bar). No names, no gold, nothing a viewer could read as a fact about the place. Which drawing a venue gets is still fixed by its id, so most venues and events now show a different drawing than before. Tests check each subject's set and at least three drawings per event type. Seen in the simulator: the new festival marquees on a wine event in Explore and the new hotel drawings in the MICHELIN Keys guide. Ships with the next build.

### Changed
- Trains & Ships drawings are based on the real trains and ships (product owner, 2026-12-02: "Hoef niet 100% te lijken maar is wel mooi denk ik"). Each of the 20 journeys gets its own line drawing after its own vessel or train, in the existing quiet style: the Venice Simplon-Orient-Express's 1920s carriages, the Andean Explorer's observation deck under the Andes, the Mizukaze's rounded observation cars, Amandira's phinisi with gaff sails, the Corinthian's wing sails, Evrima's stepped stern terraces, Le Commandant Charcot's icebreaker bow, and so on. The scenes are generated by `tool/journey_drawings/build.py` into `lib/core/widgets/journey_drawing_scenes.dart` and chosen by the journey's code; any journey without its own drawing keeps the generic train or ship. Every card, the journey detail hero, the wishlist card and the passport venue picker pass the code. A test checks that all 20 codes resolve to 20 distinct scenes and that an unknown code falls back. Seen in the simulator on Trains & Ships, trains and ships both. Ships with the next build.

### Added
- Fresh find: restaurants that opened in the last twelve months get a quiet terracotta line on their page, "Fresh find · Opened November 2026", under the city and cuisine (plan: `docs/Architecture/NEW_OPENINGS_PLAN.md`, product owner 2026-12-02). Migration `20261102350000_add_restaurant_opened_on.sql`, applied 2026-12-02 (`supabase migration list --linked` shows local and remote in agreement at 218), adds `opened_on` with its precision (day, month, year), source and check date to `restaurants`, constrained so a month or year is stored as its first day, and the view `restaurants_new_openings`, which lists open restaurants with a day or month date in the last 12 months, so nothing is maintained by hand. No function. Data: 30 Selection restaurants' opening dates (research of 2026-12-02, plus four the product owner confirmed), 6 of them Fresh finds today: Dame aan de Kade, Tacite, Sushi Oodo, Parea, Élan and Enoteca Capri. Tested on a full local replay, applied 2026-12-02 and read back (30 dates, the six above in the view), and seen in the simulator on Parea: "Fresh find · Opened November 2026" under the city.

### Changed
- Explore's search filters are one Filters pill instead of rows of controls (product owner, 2026-12-02: "het zijn er vooral heel veel, kan dat anders en mooier?"). Search mode now shows the type chips, then Country and "Filters" on one row; the pill reads "Filters · 2" in terracotta when something narrows the search. The sheet holds Award, Price and Cuisine for restaurants and Keys for hotels, the way the Events screen does it: a draft, "Show results" commits, a dismiss changes nothing. Stars and Keys are words in the sheet ("2 stars", "1 Key"), never gold glyphs or emoji. The award and Keys chip rows and the separate cuisine and price controls are gone; the Guides keep their own cuisine control. Checked in the simulator: restaurants and hotels, both pills the same height, the hotel sheet aligned after a first build showed it centred.

### Added
- Price categories for restaurants (plan: `docs/Architecture/PRICE_CATEGORIES_PLAN.md`, decided 2026-12-02). Migration `20261102340000_add_restaurant_prices.sql`, applied 2026-12-02 (`supabase migration list --linked` shows local and remote in agreement at 217): the prices a restaurant publishes, a per-currency scale (EUR: under 75, 75 to 124, 125 to 199, 200 and above), the band derived in `restaurant_price_bands` from the lowest confirmed dinner menu without drinks checked in the last year, read as per person unless the venue says otherwise (product owner 2026-12-02, after a recheck found the wording on 1 Dutch page in 71; 83 Dutch restaurants get a band), and `set_restaurant_prices` for a restaurant's own managers, live at once, revoked from public and anon. Verified on a full local replay: a manager replaces their own prices, a stranger and a direct insert are refused, anon reads prices but not their source. Import of 570 Dutch prices for 109 restaurants (`supabase/data/enrichment/prices/`), tested the same way, applied 2026-12-02 and read back: 83 bands (13 / 38 / 27 / 5). App: a PRICE line under the opening hours ("Menus from €105 · €€") and a Price control in Explore's restaurant search, narrowing before the ranking. Later the same day (product owner: "Yes, count as euros"), a Dutch venue's own menu that prints amounts without a currency sign is read as euros: 159 more prices for 32 restaurants, among them Jus & Pepper and Bar Bet, imported by `prepared_nl_restaurant_prices_bare_eur.sql`, tested on a local replay after the first import (a second run refused) and read back from production: 731 prices, 101 restaurants with a band (21 / 46 / 29 / 5). Checked in the simulator against production: Amsterdam narrows from 58 to 7 restaurants on €€, and De Kas shows "Menus from €86 · €€", its lowest dinner menu on its own site (its cheaper lunch menus rightly don't count). The filter's euro icon read doubled beside "€€" and is now a neutral one. The app part ships with the next build.

### Changed
- Privacy policy (mantelier.app/privacy), dated 2 December 2026: it now covers what the app gained since 29 November, and challenges, which it had missed since they arrived on 27 November. That means YouTube and TikTok handles, favourites, where you live, nationality and favourite cuisines with who sees them; travel plans shown to friends and their tips; invite links and what their public page shows; challenge standings among friends, completion notices for friends and groups, and group challenges counting only visits shared in the group; Hottest Place and trip-tip pushes; Explore's For you reading cuisines, trip tips and the private home country; and Request an experience opening the chef's own website. Account deletion and Your choices list the new data and the travel plan switches. Website only; no app change.
- Terms (mantelier.app/terms), dated 2 December 2026. What you post now names wines, lists, tips, travel plans and group posts. Venue information names every award source the app shows (the regional 50 Best lists, Guía Repsol and the wine classifications were missing), says the Mantelier Selection and Editor's notes are our own opinion and not awards, says a short description based on the venue's own website stands in until the venue writes its own, and that private chefs and estates are booked directly with them, Request an experience opening their own site. Guía Repsol joins the independence note. A new short section says challenges and standings carry no prize. Website only; no app change.

### Added
- 116 restaurants from the regional 50 Best lists that the catalogue was missing, on the product owner's decision of 2026-12-02 that a regional ranking is reason enough. North America's 50 Best is now complete; Asia shows 84 of 100, Latin America 94 of 100. Migration `20261102330000_add_regional_50_best_inclusion_reason.sql` adds the inclusion reason `regional_50_best` (provenance only, nothing reads it for recognition), six countries and 25 cities; no function, so nothing to revoke. Applied 2026-12-02; `supabase migration list --linked` shows local and remote in agreement at 216. Data import read back identical to its CSV. Nothing in the app branches on the reason, so no build is needed. Not decided: visits to these restaurants earn no Passport stamp under the 2026-11-29 rule.

### Fixed
- Asia's 50 Best No. 33 Myoujyaku was missing although it was in the catalogue as Myojaku: the November match keyed on the name and the spellings differ. Found this time by comparing websites. It would recur on any transliterated name, so website comparison is now part of the duplicate check.
- Latin America's 50 Best showed the 2025 list with a note promising the 2026 list on 1 December 2026, a day after it came out. The 2026 list is now in production (28 restaurants in the catalogue, D.O.M. held back), and the 2025 note no longer looks ahead. Data only, applied 2026-12-02; the app and site read the latest edition on their own, so no build is needed. It would recur with every new edition of a regional list: the coverage note carries a date nobody revisits.

## v1.14.0 (59) — 2026-12-02

Same version as (58), which stayed on TestFlight (product owner, 2026-12-02: "die 14 staat alleen op testflight, dus je kan 14 nog gebruiken").
Archived 2026-12-02 from the mp_wine_regions worktree on `claude/events-calm` (main 9b148eea plus this bump). Schema diff clean on 215 migrations: the dump differs only in the known quoting of `"day"` and blank lines. Buckets and storage policies match exactly; the only differences are Supabase's own storage internals (lifecycle tables and triggers in a newer platform version), as at (58). IPA export succeeded; upload by the product owner.

### Added
- Group challenges: a group reaches a challenge together, in a new Challenges tab in the group beside Shared, Lists and Members. Decided by the product owner on 2026-12-02: only visits shared in the group count (by their own date), and when the group completes one every member who has not muted the group gets an in-app notification, never pushed. Three to start, set by Mantelier like the others: Ten stars together (a month), Ten countries together (a year), Every three-star in the Benelux, together. Migration `20261102320000_add_group_challenges.sql` adds `challenges.scope`, so `get_challenges`, which shipped builds read, keeps listing member challenges only. It also adds `group_challenge_completions`, `get_group_challenges` for members only, a best-effort AFTER INSERT trigger on `group_posts`, and the type `group_challenge_completed`, hidden from every reader up to v12 and its count. `get_notifications_v13` keeps its shape and now carries the group's completion. Verified on a full local replay with 20261102310000 included. Checked: 9 does not complete and the tenth does; muted and invited members hear nothing; strangers and invitees see no group challenges; the completion stays when posts leave; the friend flow is unchanged; no anon execute. The group tab was not checked in the simulator, since the simulator was signed out. Applied to production on 2026-12-02 and read back: 3 group and 3 member challenges; `get_challenges` filters on scope; the trigger exists; anon executes nothing new; `authenticated` runs only `get_group_challenges` and cannot read `group_challenge_completions`. `supabase migration list --linked` shows local and remote in agreement. The silent backfill recorded 0 completions.
- Friends hear when a member completes a challenge: a new in-app notification, never pushed, one per challenge and period. When more friends complete the same one, it moves to the newest, comes back unread and reads "Cleo and 2 others". Tapping it opens Challenges. Migration `20261102310000_add_friend_challenge_notifications.sql` records each first completion in `challenge_completions` from an AFTER trigger on visits (best effort, it can never fail a visit) and records this period's earlier completions silently. Only dated visits shared with friends count, as in the rankings. Older notification readers hide the new type; `get_notifications_v13` and `get_unread_notification_count_v13` are this build's pair, with v12 kept as the fallback. Verified on a full local replay (completion, bundling, private visits ignored, pending friends told nothing, every older reader and count hiding it, no anon execute). Applied to production on 2026-12-02 and read back: the table and trigger exist, anon executes none of the new functions, `authenticated` reads v13 but not its base, and `supabase migration list --linked` shows local and remote in agreement. The silent backfill recorded 0 completions, since nobody had completed a challenge in the current period.

### Changed
- A friend's friends list puts the friends you share first, under "In common", then "Other friends", so you can see who you both know and add the rest. A list with only one kind has no headings. "Add" now carries a person-plus icon wherever members are listed (a friend's list, Find friends, People you may know). No server change: each row already knew its relationship to you.
- About on a profile, yours and friends': occupation, where someone lives and their nationality are now each a line in reading type with a quiet icon (work, place, flag), with a little more room before the quote. Before, they sat as small grey metadata above the quote and fell away.
- Your profile: places, countries and friends now sit right under your name as one line of figures ("19 places · 7 countries · 12 friends"), with "Member since" under it. Before, they hung loose at the foot of the page after a divider, with a separate Friends row. Friends is the part that opens the Friends screen, and open requests show beside it in terracotta. The line wraps whole figures on a narrow phone or at large text. The two counts load independently, so one failing never hides the other.
- Challenges is a tab of its own in Community, next to Groups, instead of a block on Friends. It has two sections: Personal (your own ring on each running challenge) and Friends (each challenge ranked among you and your friends, then the all-time standings). The Community tabs are now sentence case, like Passport's, so that four fit. A third section with totals across all members is planned in `docs/Architecture/CHALLENGES_MANTELIER_TOTALS_PLAN.md`; it needs a server function first, so nothing was built or applied for it.
- Restaurant and hotel pages are calmer and read in the order a member uses them. Under the introduction sits one row of personal actions (Been here, Plan, Add to list, Share). The editor's note follows, then About folded at six lines with Read more, then team, signature dish and your visits. The address (without a separate phone line, since Call already dials it), Directions, Website, Call, opening hours moved to a "Location & contact" section at the foot, led by a small map of the venue (MapTiler, tap for directions; hidden without coordinates or a map key). The MICHELIN, World's 50 Best and Gault&Millau links now sit on one line with Award history under the location. New shared widgets: `FoldedText`, `VenueIconActions`, `VenueLocationMap`.

### Fixed
- Standings said "1 starred restaurants". One now reads singular.

## v1.14.0 (58) — 2026-12-02

### Changed

- **The guide lists, calmer at the top.** Product owner, 2026-12-02: "kan je de selection pagina's verbeteren zoals bij Mantelier selection?". Every guide list (Mantelier Selection, MICHELIN Guide restaurants and hotels, The World's 50 Best restaurants and hotels and the regional lists, Gault&Millau, Guía Repsol) now opens on the guide's own name as the page title, in its own case, with one quiet line under it ("Restaurants · Chosen by our own editors.") instead of an uppercase name, "Restaurants" in the serif and a third line. The count reads "62 places" in plain metadata instead of a letter-spaced label. On the Selection's own list, each row shows the restaurant's cuisine instead of repeating "Mantelier Selection" on every row; starred places still carry their stars. The lists, filters and search are unchanged. Tests updated in `guide_catalogue_layout_test.dart` and `mantelier_selection_test.dart`; checked in the simulator.
- **Trains & Ships, on the green.** Product owner, 2026-12-02: "kan je nu train & ships doen?". The list is on the green all the way down instead of an ivory panel under the header, and each journey is the editorial image card of Explore and the Events list: its line drawing filling the card, warm, with the name, "Train · Belmond" and where it runs over a soft fade, two to a screen instead of one tall bordered ivory card with a smaller drawing inside and the summary under it. The summary now waits for the journey's own page. On that page the section headings are sentence case in the serif (Where it runs or sails, Routes, On board, The table aboard, Your passport, Operator) instead of uppercase labels, and "From the kitchen of" is a quiet line. Test updated in `journeys_test.dart`; checked in the simulator.
- **Guides, one kind of place at a time.** Product owner, 2026-12-02: "ik wil dat je de guides pagina verbeterd", and mid-way: "Misschien moet er wel een keuze komen voor hotels, wijn, restaurants maar dat laat ik aan jou". The page opens on a choice of Restaurants, Hotels and Wine (Restaurants first). Each lists the guides themselves by name as rows on the green with hairlines between them: for restaurants the Mantelier Selection, MICHELIN Guide, The World's 50 Best, Gault&Millau and Guía Repsol, then the regional 50 Best lists under their own heading; for hotels the MICHELIN Guide and The World's 50 Best; for wine The World's 50 Best Vineyards and, once loaded, the Bordeaux classifications. Before, every guide was an ivory box with an uppercase title and "Restaurants" and "Hotels" rows inside, seven boxes down one long page. The title reads "Guides" instead of "GUIDES". The lists behind each row are unchanged. Tests updated in `guides_screen_test.dart` (rewritten for the choice), `guides_widgets_test.dart`, `guides_screen_scaffold_test.dart` and `vineyard_collection_test.dart`; checked in the simulator.
- **Request an experience on a private chef's page.** Product owner, 2026-12-02: "Contact button first". The page had no way to get in touch with the chef; it now opens on one filled button, "Request an experience", right under the hero, as Tickets is on an event. Until the in-app request form exists (Step 3, `private_chef_enquiries`) it opens the chef's own website, else their Instagram, and is left out when there is neither. A website open is recorded as a `booking` link open (`venue_link_clicks`), so requests can be told apart from the plain Website icon; an Instagram open is not recorded, as everywhere else. The filled button is now the shared `PrimaryLinkButton`, the same one as Tickets. Checked in the simulator on Lucas de Jager; tests unchanged and passing.
- **The private chef page, calmer.** Product owner, 2026-12-02: "kan je nu de private chef pagina bekijken voor verbeteringen?", then "Design pass first". Headings are sentence case in the serif (About, Background, The experience, In the news) instead of five uppercase labels. The experience reads as quiet fact lines (Travels, Guests, Wine, Price, Languages) with the chef's own words as paragraphs under them; the app no longer puts "Wine pairing available —" in front of the wine note, a dash as a sentence break. Background rows carry the restaurant's photo or line drawing, stars beside the name and role, period and city on one line, with a chevron only for restaurants in the catalogue; schooling is a plain row under the same hairline. Website and Instagram are the same icon row as on a venue page (`VenueUtilityActions` now takes a null `onOpenMaps` to leave Directions out), without a CONNECT label. In the news is a row with the article's photo, which also changes it on restaurant and hotel pages, as they share `NewsMentionsSection`; the rows are the new shared `LightListRow`, also used by an article's mentions. The report-photo flag in the hero, on chef and venue pages alike, is a small faint icon instead of a dark disc, with the same 44 point tap area. Not done: a button to contact the chef ("Request an experience" is still to come). Tests updated in the `private_chef_*` tests and `news_layout_test.dart`; checked in the simulator on Lucas de Jager.
- **News, as an editorial page.** Product owner, 2026-12-02: "kan je doorgaan met de news pagina?", then "Yes, build all". The tab opens on the newest interview or story as a full-width image card (its kind in a small terracotta label, the title in the serif, the date); the rest follow as rows under "Earlier", and the founder's "Why I built Mantelier" closes the tab as a quiet row with its photo, instead of a bordered box on top of everything new. The half-width interview card and the uppercase INTERVIEWS and STORIES labels are gone. On an article, the kind and date read the same for every piece ("From the founder · 19 September 2026"; the founder's piece showed a date alone), the places and chefs it mentions are rows with their photo or line drawing, name in the serif and what they are ("Private chef · Breda"), and "More from News" at the foot offers the next pieces to read, replacing the current article rather than stacking them. Also fixed: the tab loaded its articles twice on opening (`_load()` was called twice in `initState`). Tests updated in `news_layout_test.dart` and `news_screen_test.dart`; checked in the simulator.
- **The booklet's back page is an index.** Product owner, 2026-12-02: "Booklet next". The last page inside the Passport booklet lists "All your visits" and then Restaurants, Hotels, Events, Journeys and Wine estates as serif lines with hairlines between them, like a booklet's contents page, instead of an underlined link over a cluster of outlined pills under BROWSE BY TYPE; it scales down on a small booklet rather than overflow. The cover and stamps are unchanged. Proposed alongside, and not changed: the closed cover on opening the tab, since the booklet already reopens where it was for the rest of the session and only starts closed after the app restarts. New test `passport_back_cover_page_test.dart`; checked in the simulator.
- **Passport's tabs, one calm style.** Product owner, 2026-12-02: "kan je doorgaan met de passport pagina?", then "Tabs consistent first". The five tab labels are sentence case (Passport, Cellar, Wishlists, Ranking, Trips) instead of uppercase filling the row, and the map globe is a plain icon without its bordered box. Cellar's three boxed tiles are one line ("2 wines · 1 estate · 1 region", the numbers in the serif), and its regions are serif headings with the count beside them. Wishlists drop the big green card per place: the place is a heading and each save a row with its photo or line drawing (restaurant, hotel, event, wine estate, train or ship) and hairlines between. Ranking is the same numbered row on the green as the Community ranking (rank, photo or drawing, stars or Keys before the city, score on the right), which also changes a friend's verdicts on their profile, as they share `RankingEditorialCard`; the Restaurants and Hotels switch is in the sans like the controls beside it. Trips' heading reads "Your trips". The link above the booklet said "VISITED · 3 PLACES" while the booklet's ENTRIES and the profile's places, which also count events, journeys and wine estates, said 5; it now says what it opens, "Restaurants and hotels · 3". Not done yet: the booklet itself, and a drawing on the trip card. Tests updated in `passport_unified_shell_test.dart`, `ranking_editorial_card_test.dart` (rewritten for the row), `ranking_cards_test.dart`, `friend_verdict_row_test.dart` and `trips_root_states_test.dart`; checked in the simulator.
- **Restaurant and hotel pages, calmer.** Product owner, 2026-12-02: "Venue pages first", on the review of the detail pages, and, on the editor's note (only Tacite has one so far): "kan je ook meenemen hoe het eruit komt te zien als een venue die editor's note heeft en waar dat moet komen?" The name shows once: on the hero, and in the top bar only after the hero has scrolled away (`CollapsedAppBarTitle`, also on Event Detail). The hero's Gault&Millau, World's 50 Best and hotel lines are plain text with their small icon instead of pills. The editor's note now opens the page, straight after city, cuisine and friends who have been, since it is why a member would go; a long note folds to five lines with Read more, so the address and Directions stay near the top. Address and phone sit right above Directions, Website and Call, with Plan visit (or stay), Add to list and Share as one quiet row under them; the PLAN YOUR VISIT label and the PRACTICAL INFORMATION and LOCATION blocks at the foot of the page are gone (`RestaurantInfoCard` and `HotelInfoCard` deleted). Your own score moved from its own SCORES block near the top into Your visits (or Your stays), with your photos under it without a label of their own. Visits are plain rows with hairlines instead of bordered boxes, and empty or loading states are a line of text. Headings are sentence case in the serif (About, Your visits, At this hotel, Dining); the editor's note keeps the page's one small terracotta label. Tests updated in `venue_detail_redesign_test.dart` and `editor_notes_test.dart`; restaurant pages checked in the simulator (De Librije, Tacite), the hotel page only through tests.
- **Event Detail, reworked.** Product owner, 2026-12-02: "Eventpagina eerst", on the review of the detail pages. The hero now takes the event's own ground, as its card in the list does (claret for Wine or Winemaker events, umber for festivals, galas and parties; the card entry below had left detail heroes green), and carries the name under the type label, so the name is no longer repeated on ivory below. Interested and Going come straight after the date, place and admission, with the friends who are going. Tickets, or the official website when there is no ticket link, is the page's one filled button, deep green with ivory text, with Official website and Share to a group as one quiet row under it. Section headings are sentence case in the serif (About, At this event, Hotels, Wine estates, Location) instead of a stack of uppercase labels. The parts of a festival are not shown: nothing in the data links an event to the festival it belongs to, so that needs a migration and its own decision first. Tests updated in `event_actions_row_test.dart` (the old "never a filled CTA" test now asserts the one filled button) and `event_detail_redesign_test.dart`; checked in the simulator on Weinberg Arlberg.
- **Event cards in three deep grounds.** Product owner, 2026-12-02: "willen we meer andere kleuren in die kaarten? Wat denk jij?", then "Yes, try it" on the proposal of a ground per kind of event rather than random colour. An event card without its own photo now draws on claret when the event is a tasting or carries the Wine or Winemaker tag, on a deep umber from the terracotta family for festivals, galas and parties, and on the house green otherwise; the card's text fade runs into the same ground. Lines stay ivory, the light stays warm, gold stays for stars and Keys. Wine wins over festival, so a wine festival is claret. Tags are not on the event rows the cards get, so the Wine and Winemaker event ids come from the existing two-query `loadEventIdsForTagSlugs` on Explore and on the Events list; if that fails the cards stay green. Read on production the same day: 15 of the 19 upcoming dinners carry a wine tag, which is why the type alone (one tasting) would have shown almost no claret. Detail heroes and small thumbnails keep the green. Test in `cs_header_drawing_test.dart`; checked in the simulator.
- **The Events list, calmer.** Product owner, 2026-12-02: "als je naar what's on gaat bij events, kan je die pagina verbeteren?" Search, Location, Date and Filters sit on the page's own green under the title instead of an ivory band: the search field light, as on Explore, the three controls quiet outlined pills that turn terracotta when they narrow the list. Each event is the same image card as What's on in Explore, lower (16:10), so more than one shows at a time, with its states above the name and the ranking's reason ("2 friends going") as one line under the date. The order is untouched: the Step 8A ranking still decides it, which is also why the list is not grouped by month. On every warm-lit card, the warm pool of light now spans the whole card, so a drawing fitted above the text no longer shows a lighter box around it. Checked in the simulator; tests unchanged and passing.
- **Community, calmer.** Product owner, 2026-12-02: "kan je doorgaan met community". The Community ranking preview left its bright ivory card, the loudest block on the tab, for a short numbered list on the green (rank in Spectral, the restaurant's photo or drawing, stars and city, the rating on the right), the same shape as Explore's Popular with members. Upcoming events are rows with hairlines between them instead of three boxed cards. On Friends, the venue thumbnails in Friends' activity, Coming up with friends and Loved by your friends show the place's line drawing when it has no photo, instead of a green monogram that disappeared on the green page. Headings in sentence case ("Community ranking", "Upcoming events", "Your circle", "Friends' activity"); Hottest Places keeps its name. Groups is unchanged. Checked in the simulator on a real account; the tests that asserted the old headings and the one ivory card now assert none.
- **The full Community ranking, in the same style.** Product owner, 2026-12-02: "kan je eerst nog het volledige community ranking scherm aanpakken?" Each row shows the place's photo or its line drawing (restaurant, hotel or event) instead of a framed "M", stars or Keys come before the flag and city as on every other list, the rank number is quieter, and the title reads "Community ranking". Under the list, one quiet line says how a place gets in: members' own scores, each member's latest, and a place appears once three members have scored it, the rule the `restaurant_rankings`, `hotel_rankings` and `event_rankings` views apply (`having count(*) >= 3` over one latest score per member). Test in `community_rankings_tab_test.dart`; checked in the simulator.
- **Your own profile is about you, settings sit behind a gear.** Product owner, 2026-12-02, on the design review: "laten we hierna doorgaan met je feedback op de profiel pagina". Every row that sat under the profile (Edit profile, Ways to sign in, Change password, Notifications, Privacy, Claim your venue, and for managers and admins My venues, Review, Insights, Studio, then Sign out, Delete account, the legal links and the version) moved, in the same order, to a Settings screen behind a gear beside Edit; the gear carries a small terracotta dot while notifications wait. Notifications and Notification settings are one row now: the inbox, whose top bar opens its settings. Without a photo the profile hero is compact (a round monogram beside the name) instead of half a screen of green with a large initial, on friends' profiles too; with a photo, or one still loading, it is the tall photo hero as before. Your journey is one line of figures ("5 places · 4 countries", member since under it) instead of a boxed card with a passport stamp cut off at its edge, the empty-profile invitation is a line of text with its link, and Friends no longer has a Social label over it.
- **Explore in five rows instead of ten.** Product owner, 2026-12-02: "the explore feels like a very long list of the same items", then "Yes, cut to five". Up to ten rows each showed the same venue card, often the same venue more than once. Now What's on, For you (Worth the journey and Stay a little longer as one ranked row, the member's own picks first, then two restaurants to each hotel), From your friends (recent visits, then favourites, with "Your taste matches Anna and Bas" as one line under it instead of a row of its own), Popular with members (visits and saves merged per venue, as a numbered list of five) and New at Mantelier (the newest in our Selection, then Fresh finds, in smaller cards ending with Missing a venue). `composeExploreFeed` in `explore_feed.dart` builds the rows in one pure step: a venue appears in one row only (a friend's visit wins, then something new, then other members, then For you), and a row with fewer than three cards is left out. The rows load together behind one quiet loading mark. Taps are recorded as before, except that Most saved and Popular are now one row and both record `explore_popular_opened`. The old row widgets (`explore_social_sections.dart`, the four discovery sections, the restaurant and hotel discovery cards) are removed with their tests; `explore_feed_test.dart` covers the composition and every row at 1.0x, 1.6x and 2.0x text, which caught Missing a venue's link running past the smaller card at 1.6x (now `Flexible`). Server side unchanged.
- **Ten new drawings, warm-lit, for restaurants and hotels.** Product owner, 2026-12-02: "And maybe we should have more drawings available for the cards too, different hotel drawings actually linked to hotels, and restaurants more linked to restaurants?", then "Drawings first". Restaurants gain a chef's counter, a wall of wine, an open fire, a chandelier room and a table for two by a window (eight in all); hotels gain an imperial staircase, a pool with loungers and a parasol, a balcony view, a mountain chalet and a reception desk with its key rack (seven in all). Every light in them (pendants, candles, the fire, lit windows, wine in the glass) is a light fill, so it glows candle-warm on cards and stays ivory on the detail heroes. The garden allée is removed: at card size it read as a jetty, not a hotel. A drawing is still chosen by venue id, never by guessing a venue's setting; the new scenes also reach detail heroes, so some venues show a different drawing there than before. Each scene checked in the simulator through a temporary preview (removed; `FLUTTER_TARGET` back to `lib/main.dart`); the drawing test now lists the new scenes per subject.
- **Warm light on card drawings.** Same day: "should we do something with more colour on the cards? Make them come alive?" On Explore's cards and the Hottest Places card, a drawing's lamps, flames, lit windows and moon glow candle-warm (#E8A878, from the terracotta family, never the stars' gold) over a soft warm pool; detail heroes are unchanged (`CsHeaderDrawing.warm`). A first step: the existing drawings were not drawn for it, so a warm-lit set is proposed next.
- **Explore reads as one calm feed.** Product owner, 2026-12-02, on the design review of every screen: "Start with Explore". Every rail (From your friends, Your friends' favourites, Popular with members, Most saved, Mantelier's latest, Fresh finds, Worth the journey, Stay a little longer) now uses one card, `ExploreImageCard`: the venue's photo or line drawing filling the card, the name in Spectral over a soft fade, one line of stars or Keys and the city, then at most one note and one reason. That replaces three card shapes (image over an ivory panel, the hotels' image-left card, Fresh finds with an uppercase type eyebrow) and with them the empty band under the text and most of the cut-off lines. "Mantelier Selection" and a World's 50 Best rank take their own line, so the city is never cut short; a Fresh find's kind leads the metadata line. What's on's featured event is the same card at full width, its states (cancelled, sold out, expected, free entry) as small labels above the name. The section headings are sentence case ("Worth the journey"), the personal reason reads "You loved Tacite" instead of "Like Tacite, which you loved", and the Missing a venue card matches the cards beside it. Drawings are fitted above the text, as on the detail heroes. Checked in the simulator on a real account; 3,420 tests pass, with the tests that asserted the old headings, card text and colours updated.
- **Hottest Places: drawings instead of logos, and a lighter card.** Product owner, 2026-12-01: "die eigen logo's voor restaurants voor hottest place wil ik toch niet gebruiken ivm rechten die ik niet heb, Maar wellicht kan je een paar hottest place tekeningen maken ... En ik vind dat grote blok van hottest places vooral vrij lomp", then "make 5 new drawings that can be used for hottest places only in case the venue has no hero picture". The app no longer reads `logo_url` or shows `HottestPlaceLogo` (removed); The three rows in `venue_logo_starting_values` (Tacite, Petit Péché, Bar Berta) were then deleted on production the same day (product owner: "Delete them") with `supabase/data/enrichment/venue_logos/delete_20261201.sql`, which deletes by venue id and stops unless exactly those three go; afterwards the table is empty and the one current pick, Tacite, has no `logo_url`. Builds that still read it (1.13.0 (57)) get null and show their placeholder. The table and the view's `logo_url` column stay, since a shipped build selects it; the four image files under `catalogue-media/logos/restaurant/` (Petit Péché, Bar Berta, and Tacite's original and closer crop) were removed through the Storage API the same day (product owner: "Remove the files"); afterwards `logos/` lists nothing and each public link answers 400 instead of the image. Five new line drawings, used only for a hottest place without a photo: an evening room, a bar counter, the pass at service, terrace lights and a street front at night (`HeaderDrawing.hottest`, picked by restaurant id). The card is now a full-width 4:3 image, photo or drawing, with no border and no eyebrow, the name in Spectral over a soft fade and one line under it: stars, city, "Editor's pick" (or "Highest rated by the community" with the rating). Several picks swipe sideways with small dots under them. CLAUDE.md's logo rule is revised to match.
- **The member profile is quieter.** Same day: "ik zit sws te denken hoe we die profiel pagina chiquer kunnen maken". Section labels are secondary ivory instead of terracotta (with one on every section the accent had stopped being one), sections are separated by space and a hairline, the bio reads as an italic Spectral quote, and interests and cuisines are a line of text rather than chips, since nothing is being chosen there. Everything shown is unchanged.
- **DESIGN.md**, new at the repository root: the app's colours, type, layout and component rules written down (gold only for stars and Keys, terracotta rare, flat, chips only for choosing, no venue logos), as the reference both changes above were made against.

Both checked in the simulator through a temporary preview entry point (removed; `FLUTTER_TARGET` back to `lib/main.dart`), each of the five drawings looked at in the card. Full suite: 3,420 tests pass; the Hottest Places, drawing and profile tests are updated for the new shapes.

### Fixed

- **A chef mentioned in an article showed a line drawing instead of their photo.** Product owner, 2026-12-02, on Lucas de Jager under "In this interview": "die tekening van Lucas is gek". The row read `private_chefs.profile_image_url`, which is empty for Lucas (read on production the same day: no profile image, one row in `private_chef_photos`); a chef's face lives in `private_chef_photos`, as on the Private Chefs list and the chef's own page. `NewsRepository.loadLinkedVenues` now also loads each mentioned chef's card photo (else cover) with the same `getCoverPhotos` lookup, and the row shows it with its framing; a failed lookup leaves the drawing. Test in `news_layout_test.dart`; checked in the simulator.
- **Your journey counted fewer places and countries than your Passport.** Found in the same review: the Reviewer account showed 4 places in 3 countries on its profile and 5 entries in 4 countries in its Passport. The profile counted restaurants, hotels and events; the Passport also stamps wine estates and trains and ships. `computeJourneyMetrics` now counts each estate and each journey once, with their countries, so the profile shows 5 places in 4 countries for that account; checked in the simulator. Test in `journey_metrics_test.dart`.
- **Favourite restaurant and hotel without a photo disappeared on the profile.** Product owner, 2026-12-01: the green placeholder with the ivory M "valt best wel weg" on the green profile. Favourites without a photo now get an ivory square with the green Mantelier mark (`FavouriteVenueMark`), beside the wine's claret square; a venue's own photo still wins. `VenuePickerRow` takes the placeholder as an option, so every other picker is unchanged. Checked through a temporary preview (removed; `FLUTTER_TARGET` back to `lib/main.dart`); test in `profile_favourites_test.dart`.
- **Explore showed events that had ended.** Product owner, 2026-12-01: "bij event in explore zie ik ook verlopen events ... Ook als ik naar events zoek moeten verlopen events niet bovenkomen." Explore's search (Events and All) loaded events with no date bound, so all 55 ended published events came along with the 41 current ones; What's On had a date bound with a day's slack. Both now pass `from: now` and filter with the new `eventsNotEnded`, which uses each event's own end in its own timezone (`eventHasEnded`), the check hosted events already used. Checked in the simulator: Events with no text shows 41, matching production's count of published events not yet ended. Test in `hosted_events_domain_test.dart`.
- **The Hottest place switch shows for admins only.** Product owner, 2026-12-01, asking how to mark a hottest place ("Ik wil namelijk niet dat dat automatisch gebeurt als ik een editor's note plaats"): saving or publishing a note never marks one (checked on production: `save_editor_note` and `delete_editor_note` don't touch `hottest_places`; the only mark, Tacite, came from the switch). But the switch at the top of the editor's note screen also showed for an editor (20261102260000), whom `set_hottest_place()` refuses, so tapping it only gave an error. It now shows only when `is_admin()` is true. A test in `editor_notes_test.dart` covers an editor: no switch, and publishing a note marks nothing.
- **Member search finds first and last name together.** Tester feedback, passed on by the product owner 2026-12-01: "Zoeken op voor- en achternaam levert geen persoon op ... Ik wil ook op voor en achternaam van de gebruiker kunnen zoeken." `search_profiles` matched the display name one word at a time against the whole query, so "Veranique" found her and "Veranique Scheepstra" did not. Migration `20261102280000_search_members_by_full_name.sql` (applied to production 2026-12-01, product owner: "Apply and merge"; the dry run listed only it and production's definition was rechecked as the one it was built from; afterwards the ledger agrees through 20261102280000, anon still cannot execute it, and as a real member in a read-only transaction "Veranique Scheepstra" and "scheepstra veranique" each find her and "@@" finds no one): a member matches when the username starts with the query (a leading @ ignored), the display name starts with it, or every typed word starts some word of the name ("scheepstra veranique", "ver sch"); everything else as production had it, including the two-character floor (now also after the @), the block and discoverability rule and the limit of 20. Server side only, so every shipped build gets it. Replayed locally with test members: full name, reversed order, partial words and a three-word name match; "Veranique Jansen", "@@" and one letter match no one; anon still cannot execute it.
- **Wine estates showed nothing until something was typed.** Same feedback: "Ik zat even te kijken tussen Wine Estates, maar deze geeft 0 resultaten, tot je zelf iets invoert." With Wine estates chosen and no text, Explore asked the name search for an empty string, which returns nothing below two characters. Now every estate is listed (loaded once, 340 today), narrowed by the country filter, as restaurants and hotels already were; the All search with only a country now includes that country's estates too. The search hint names Wine estates. Checked in the simulator: Wine estates with no text shows 340 results.

## v1.13.0 (57) — 2026-11-30

The build after 1.12.0 (56), the same day (product owner: "Make a new build"): a notification for every new hottest place and the ask for notifications right after sign-up; travel plans on member profiles with friends' restaurant tips, and trips feeding For you; seven more interests, "Lives in" and nationality on profiles, with interests and the private home country feeding For you; Hottest Places as "Editor's pick" with the restaurant's logo; Community and News swapped in the tab bar and the News title aligned; Hottest Places, Challenges and four profile events now recorded. Versioned 1.13.0 rather than 1.12.0 (57) so it uploads whether or not 1.12.0 has been approved. Migrations applied to production before this build: `20261102170000`, `20261102180000`, `20261102190000`, `20261102210000`, `20261102240000`, `20261102260000`, `20261102270000`. Schema diff before the bump (fresh replay of all 210 migrations on a scratch stack against `supabase db dump --linked`, plus storage and auth compared directly): only the known noise (EXTRACT quoting, blank pg_net lines, the three platform triggers on `storage.buckets`). Data since 1.12.0 (56), already live and shown by earlier builds too: MICHELIN Brazil completed (Oro and 19 more, 20 bios, Lasai's move), Bottleshop, KID and Cafe Binnenvisser in the Selection with bios and cuisines, Place IDs for all 23, 35 Benelux hotel bios and 64 event descriptions as starting values, and Veranique Scheepstra as editor.

### Added
- **A profile step after sign-up, and favourite cuisines.** Product owner, 2026-12-01: "Hoe kunnen we gebruikers stimuleren om de rest van hun profiel inclusief foto in te vullen vanaf het moment van account aanmaken?", then, on the proposal: "Ja top, laten we dat doen. En laten we mensen ook nog keukens kiezen op hun profiel ... Want dan kunnen we ook dat weer linken aan wat we ze laten zien in de app." Read on production that day: of 64 members, 44 had the country asked at sign-up, 6 a photo, 2 a bio, 2 interests.
  - After the welcome pages (Begin or Skip) a new member sees "Make it yours": a photo (the existing photo sheet), Lives in, interests and cuisines, each with what it does ("So friends recognise you when you send a request", "We'll suggest places that fit them in For you", "Places in these cuisines come first in For you"). All optional; Skip for now, or Continue with nothing chosen, goes straight on. The welcome flow is marked seen as the pages end, so leaving on this step doesn't repeat them; the notification ask still follows, over the app. Checked in the simulator through a temporary preview entry point (removed; `FLUTTER_TARGET` back to `lib/main.dart`).
  - Edit profile has "Cuisines you love" (the 25 cuisine families Explore and the guides use); a profile shows them under Cuisines.
  - Migration `20261102290000_add_profile_cuisine_families.sql` (applied to production 2026-12-01, product owner: "Apply and merge"; production's For you was read again just before and was unchanged; the dry run listed only it; afterwards the ledger agrees through 20261102290000, anon can execute neither new function, members can update the column, and For you runs in 0.5 s as a made-up member): `profiles.cuisine_families` (family slugs, at most 25, checked by a trigger), `get_member_cuisine_families` with the About visibility rule, and For you, from production's definition as `20261102270000` left it, giving a restaurant in one of your cuisines +16 with the line "Japanese, one of your cuisines" (reason `favourite_cuisine`; shipped builds show no line for it). Replayed locally: a new test member with no visits went from no For you picks to a Japanese restaurant first; an unknown cuisine is refused; anon cannot execute the new function.
- **Event descriptions as a starting value.** Product owner, 2026-11-30: "Kan je ook tekst toevoegen aan de events, zelfde principe als bij restaurants bio". 64 of the 68 production events that had no description now have one, written in English from the organiser's or host venue's own page (two to four sentences, no awards, prices, clock times or sentence-break dashes), with sources, an evidence file and the review in `supabase/data/enrichment/event_descriptions/`. No migration and no app change: the app and the website already read `events.description`, all 68 were catalogue events (`submitted_at` null), and a host venue's manager replaces our text through `update_venue_event`, which `event_edits` records, so the host's own text wins by construction. The record of which text is ours lives in the CSV, not in the database. Four stay blank because their own pages are gone or refuse automated reads (Sapiens x Kol, KRUG at the Dolder Grand, Galaxy Stars of Gastronomy, Cuchara x Alma Carraovejas). The load matches on `events.id` only and refuses, in one transaction, any event that already has text or was venue-submitted, any text with a dash, award word, price or time, and any count other than 64; tested on a stub (64 written, rerun refused, host text and venue-submitted refused). Applied to production 2026-11-30 on the product owner's go ("Yes, load them"): read back, all 64 match the file exactly and 4 events remain empty out of 98. Data findings from the pages (unlinked participants, links the pages don't support, two start times that differ from the host's page, award words in titles, em dashes in the 30 older descriptions) are listed in that folder's README and were not acted on.
- **Travel plans on member profiles, and restaurant tips for them.** Product owner, 2026-11-30: "En evt travelplans - vakanties die geboekt zijn zodat je ziet waar iemand heen gaat en iemand bv tips kan geven qua restaurants". Chosen the same day: friends only (not every member who may see the profile: future dates say when someone is away from home); opt in per trip; upcoming and ongoing trips; a friend can suggest a place, which notifies the member. Applied, deployed and merged on 2026-11-30 (product owner: "Apply, deploy, merge"). The app side ships with the next build after 1.12.0 (56); no build made yet.
  - Migration `20261102270000_add_profile_travel_plans.sql` (applied to production 2026-11-30: before the apply the 21 functions it rewrites were compared with production by `md5(prosrc)` and all matched the definitions it was built from; dry run listed only it; ledger local and remote in agreement through `20261102270000`; checked after: RLS on both new tables, `anon` can execute none of the new or rewritten functions nor read the new tables or column, the type check carries `trip_tip_received`, and as a made-up member inside a rolled-back transaction `get_notifications_v12`, its count, `get_member_travel_plans`, `my_upcoming_trip_tips` and both For you functions run. First written as `20261102230000`, then `20261102250000`, renamed before any apply as other branches took numbers, now after `20261102260000`; it requires `20261102240000`, applied to production the same day). `profiles.show_travel_plans` (the on/off in Edit profile, default on, since every trip starts off), `planned_trip_profile_shares` (one row per traveller and trip they show: the owner or an accepted member each decide for their own profile; `planned_trips` and `planned_trip_members` unchanged, so 1.12.0 reads and writes them as before), `set_trip_on_profile`, `get_member_travel_plans` (the member themselves and accepted friends, never across a block; only dates and destinations with country and city names, never the title, notes, plans or companions; trips ending on or after yesterday by server date, the app drops what ended in the viewer's calendar), `trip_tips` with `suggest_trip_tip` (a friend, for a trip that RPC shows them, an existing restaurant or hotel, an optional note up to 280 characters, the same venue twice returns the first tip, at most 10 per friend per trip) and `get_trip_tips` (the member's own, without blocked members). Removing a tip removes its notification. Notification type `trip_tip_received` (subject `trip_tip`), pushed under the friends toggle; every older list and count up to `_v11` hides it, each 20261102240000's definition with the type added; `get_notifications_v12` and `get_unread_notification_count_v12` add the venue, its city and the trip. Every new SECURITY DEFINER function revokes execute from public and anon in the same file. Replayed from scratch with every migration on a local stack and tested: a friend sees the shown upcoming trip; a stranger (discoverable target), a blocked member, a past trip, an unshared trip and Edit profile off show nothing; a fellow traveller shows the trip only once they switch it on; a non-member cannot switch it on; a stranger cannot suggest; direct inserts are refused; v12 carries the tip with its friend, venue and city, v1 to v11 and their counts do not; `anon` can execute none of the new functions or read the new tables.
  - **Explore "For you": a friend's tip ranks first.** Product owner, same day: "En dat we op basis daarvan ook weer betere tips geven van venues? Dat ons algoritme dat op kan pakken?" For you already put the member's own upcoming trip destinations first. Chosen: a place a friend suggested for one of your upcoming trips goes above everything else (+200), with the line "Suggested by Sam for your trip"; friends' favourites in the destination were offered and not chosen. The same migration redefines `get_explore_for_you_restaurants` (from `20261102210000`'s definition) and `get_explore_for_you_hotels` (from `20261101950000`'s): the tips CTE, its join, the score and the reason added, the rest unchanged (checked by diff: only the score and date lines changed). Both stay SECURITY INVOKER; the friend's name comes from `my_upcoming_trip_tips()`, a SECURITY DEFINER helper returning only the caller's own tips for upcoming trips they are on, never a blocked member's. Tested on the replay: before a tip both Portuguese places show "For your trip to Portugal"; after one the tipped place comes first with the friend's name; once the friend is blocked it drops back; another member reads nothing through the helper; `anon` cannot execute any of the three. Builds up to 1.12.0 show no line for the new reason, as with `interest`.
  - `send-push`: the new type, copy "Sam suggested Tacite, Amsterdam, for your trip.", the trip id in the payload, skipped when the tip was removed first. Deployed 2026-11-30, after the migration. 38 Deno tests pass.
  - App: a Travel plans section on a friend's profile ("Cascais and Porto, Portugal", "12–18 Mar 2027", "Now, until 2 Dec" while under way) with Suggest a place: the places you've been there first, then a search of the catalogue limited to the trip's destinations, then an optional note. Your own profile shows the section as friends see it. A trip page has "Show on my profile" and lists Tips from friends, each opening the venue and removable. Edit profile has a Travel plans switch. The notification row opens the trip. Every new read falls back to nothing on a server without the migration, and both switches stay hidden there, so this build works against production as it is. No usage events added: that would redefine the analytics name check, which another branch is changing.
  - Checked in the simulator against a local stack with the migration (two test members): a friend's profile shows Travel plans ("Cascais and Porto, Portugal", "12–18 Mar 2027"; the trip not switched on stays hidden), Suggest a place searches only the destinations, the note and Send work, and the row then says "You suggested 1 place". Not seen in the simulator: the traveller's side (trip page switch, Tips from friends, the notification row, Edit profile switch) and a real push; the server side of each was tested on the replay.
  - Tests: `test/member_travel_plans_test.dart`; 3,416 Flutter tests pass.
- **Editors: Editor's Notes without admin rights.** Product owner, 2026-11-30: "Kan je Veranique Scheepstra het recht geven om een Editor's Note te schrijven? Verder krijgt ze geen andere rechten voor nu." Two-step sign-in not required for editors ("No, password is enough"). Migration `20261102260000_add_editor_note_writers.sql`, applied to production 2026-11-30: `public.editors` (no client access, added by hand, active while `revoked_at is null`), `is_editor()`, and `can_write_editor_notes()` = `is_admin() or is_editor()`, the single check every editor's note write and the app's "Write an editor's note" link already use, so the shipped build needs no change. Veranique (@veraniquescheepstra) added, on id and username. Checked on production as her, read only: can write notes, not an admin; anon cannot execute `is_editor()` or `can_write_editor_notes()`; `migration list --linked` agrees through 20261102260000. The replay skips her row where her profile doesn't exist.
- **A notification for every new hottest place, and the ask right after sign-up.** Product owner, 2026-11-30: "Can we also automatically notify when we added a new hottest place? users can turn this off in notification settings. And when someone downloads the app can we automatically turn on the notifications? or right away ask to turn them on?" Chosen the same day: every member, on by default; ask after sign-up.
  - Migration `20261102240000_add_hottest_place_notifications.sql`, applied to production 2026-11-30 (product owner: "Apply and deploy"; the dry run listed only it; every replaced function's production definition was rechecked by md5 just before and matched; afterwards anon could execute none of the new functions and `supabase migration list --linked` showed local and remote in agreement). First numbered 20261102210000, renumbered because the profile interests migration took that number; 230000 is claimed by the travel plans: `notification_preferences.push_hottest_places` (default on), notification type `hottest_place_added`, and an AFTER INSERT trigger on `hottest_places` that writes one notification per member the first time an open restaurant becomes a hottest place (a re-mark says nothing again; a unique index keeps it to one per member). The push trigger sends it. Older builds never see the type: it is added to the exclusion list of every older list and unread count, each regenerated from production's own definition with only that change; `get_notifications_v11` and `get_unread_notification_count_v11` add the restaurant's id, name and city. Replayed on a fresh local stack: two members got one notice each, a re-mark and a closed restaurant none; v11 showed it, v1 to v10 and every older count did not; anon cannot execute any new function.
  - `send-push`: the new type with its own toggle (missing means on), copy "A new hottest place" / "Tacite, Amsterdam, is our latest Editor's pick.", one lookup per batch, and the restaurant id in the payload. Deployed 2026-11-30 after the migration (it reads the new column), version 12; a call without the webhook secret is refused (401). 35 Deno tests pass.
  - App: the row in Notifications opens the restaurant; a tapped push opens the restaurant (Notifications if it can't load); a "New hottest places" switch in Notification settings. Preferences are read with every column, so this build also works before the migration, but saving writes the new column: apply the migration before this build ships.
  - The ask: when a new member finishes the welcome flow, our own sheet ("Stay in the loop": new hottest places, friends, events from venues you follow), and iOS's prompt only on Turn on, which also switches those three on. iOS never lets an app turn notifications on without asking. It shows nothing if iOS was already asked or the sheet already answered, so existing members are not asked again.
  - Checked in the simulator against production: the new switch shows and the list still loads through the v10 fallback. Not checked on a device: the welcome sheet (needs a new account), and the new row and push, which first appear when the next hottest place is marked.

### Fixed
- **News title sat to the right of the other tabs' titles.** Product owner, 2026-11-30: "Bij News lijkt News en die onderzin best ver naar rechts te staan als ik het vergelijk met Passport en Explore". News's outer column lacked `crossAxisAlignment: stretch`, which Passport's has, so the header shrank to its text and was centred on the screen; the wider the subtitle, the smaller the gap, which is why it looked almost right. Now stretched, so the title and subtitle start at the page margin like Explore and Passport. A test in `news_layout_test.dart` pins both to `CsSpacing.pageHorizontal`; it fails without the fix.
- **Four profile events were never recorded.** `profile_favourites_saved`, `member_favourite_opened`, `profile_channels_saved` and `member_channel_opened` were allowed by `20261102160000` and called by the app, but `SupabaseAnalyticsService.track` lists the name-only events it writes by hand, and these four were not on it, so every call fell through to `default: return`. Nothing failed; the data was simply missing (found 2026-11-30 while adding Studio's channel numbers). The list is now one constant, `SupabaseAnalyticsService.nameOnlyUsageEvents`, and `test/analytics_new_features_test.dart` checks it both ways against the latest migration's allowed names, so an event the database allows but the app never writes now fails a test. Builds up to 1.12.0 (56) keep not recording them; Studio's "channels saved" count will undercount until the next build is out.

### Added
- **More interests, "Lives in" and nationality on profiles, and For you using them.** Product owner, 2026-11-30: "can we expand the choice people have for interest on their profile: creative, business travel, farm to table, organic food, wines, foodconcepts, coffee lover, wine fanatics" (wine: "Add Wine fanatic", beside the existing Wine), then "En ook origine erbij zetten - waar woont diegene- nationaliteit" and "En dat we op basis daarvan ook weer betere tips geven van venues?"
  - Seven interests: Creative, Business travel, Farm to table, Organic food, Food concepts, Coffee lover, Wine fanatic.
  - Edit profile has "Lives in" and "Nationality" (free text, 60 and 40 characters) under About you; a profile shows "Lives in Amsterdam · Dutch" under About, to every member who may see the profile.
  - Explore For you: Creative, Farm to table and Organic food lift restaurants of those cuisine families, with the line "Modern & creative, from your interests"; and the private Country from Edit profile stands in for home while a member has fewer than three visits, so a new member gets places close to home. Nationality is shown only, never used for ranking.
  - Migration `20261102210000_add_profile_interests_and_origin.sql` (new columns, wider interests check, `get_member_origin`, For you body), applied to production 2026-11-30 (product owner: "Apply and merge"; dry run listed only it). After the apply: `supabase migration list --linked` agrees through 20261102210000; anon cannot execute `get_member_origin`, authenticated can; the new interests check and the For you body are live. Replayed on the local stack: a test member with no visits went from no For you picks to a creative restaurant at home first, then home, then creative abroad; anon cannot execute `get_member_origin`.
  - An older build shows only the interests it knows and saves only those, so editing About there drops the new ones.
- **Studio: friends, groups, lists, Chapeau, profile channels, suggested venues and links.** Product owner, 2026-11-30: "kunnen we dan meer datapunten toevoegen, zoals hoeveel users er naar hottest places kijkt en vanuit daar doorklikt naar een venue, hoeveel chapeaus er worden gegeven, hoeveel er wordt geklikt op challenges, hoeveel lijsten er worden aangemaakt, hoeveel groepen er zijn en worden aangemaakt, Hoe vaak mensen vrienden toevoegen, hoe vaak er insta, youtube en tiktok zijn gelinkt, Hoeveel restaurants er worden aangedragen en door hoeveel users dit gebeurt, hoevaak mensen links maken om te delen buiten de app. Hoeveel users er via links naar de app komen." On branch `claude/studio-more-data`; Studio deployed from it on 2026-11-30 at `12bc3bae` (product owner: "Apply, deploy, merge"), after the migration; the live sign-in page loads it with no console errors, the signed-in Studio was not seen live (admin two-step). The app change ships with the next build after 1.12.0 (56); no build made yet.
  - Migration `20261102190000_add_studio_social_report.sql`, applied to production 2026-11-30 (product owner: "Apply, deploy, merge"; dry run listed only it; ledger local and remote in agreement through `20261102190000`, 206 rows; checked after: executable by `authenticated` and not by `anon`, the three new event names allowed, and as an admin with aal2 inside a rolled-back transaction the 30 and 365 day reports run on production's data): `admin_studio_social_report(p_days)`, each count for the period and the period before (like `admin_studio_compare`) plus totals: Chapeaus and the members giving them; lists made, by setting, entries, follows through a list's link; groups made, invites, joins, posts; friend requests, requesters, friendships accepted; members with Instagram, YouTube or TikTok on their profile (today: a handle has no date); "Missing a venue" reports by kind and their senders; invite links made by kind and their makers, lists shared (the app's `member_list_shared` event); invite links accepted, the people accepting, how many became friends, and how many were new, defined as an account made at most 24 hours before accepting, stated beside the number in Studio because the app records no install source. Same guard as the other Studio reports, revoked from public and anon in the same file. Replayed from scratch with every migration on a local stack: `anon` cannot execute it, a password-only session gets `mfa_required`, a member gets `not_admin`, and with test rows in both periods every count, the kinds and the new-member rule come out as placed.
  - Studio: three new Overview sections, Friends, groups and lists (green band), Sharing and links (claret band) and Profiles and suggestions. Studio works without the migration: these sections then say they could not load.
  - **Hottest Places and Challenges, in the app.** Product owner, same day: "oke laten we die aanpassing maken in de app met de nieuwe build". Until now a venue opened from Community was recorded only as `community`, every block together, and the Challenges screen not at all. Three name-only usage events, for the next build after 1.12.0: `hottest_places_seen` (once per visit to Community, the first time Hottest Places has a place to show; it sits at the top, so shown is taken as seen), `hottest_place_opened` (a place in it tapped, the Editor's picks or the community's number one in their place), and `challenges_opened` (the Challenges screen, from either entry). The same migration `20261102190000` allows the three names in `app_usage_events_event_name_check`, the list otherwise exactly production's (checked against production: 32 names, identical to `20261102160000`), and the report counts them with their members. Studio shows a Hottest Places panel (members who saw it, who tapped a place and that share, places tapped) and a Challenges panel. Builds without the change never send these names; before the new build is out they show nothing, as Studio says.
  - Checked against the local mock (`.claude/mock/`), with data, with everything empty and with the report missing; no console errors.

### Changed
- **Interests: less wine, four new.** Product owner, 2026-12-01: "bij interest ... is het wine, natural wine en wine fanatic, dat is wel heel veel wijn", then the list to keep and add, and "misschien nog food concepts en coffee lover". The app offers sixteen: Fine dining, Wine, Chefs, Front of house, Private dining, Creative, Farm to table, Organic food, Food concepts, Pastry & desserts, Cocktails, Coffee lover, Events, Hotels, Travel, Community. Natural wine, Wine fanatic and Business travel are no longer offered. Migration `20261102300000_tidy_profile_interests.sql` (applied to production 2026-12-01, product owner: "Apply and merge"; the dry run listed only it and one member was due to change; afterwards the ledger agrees through 20261102300000, no member has wine_fanatic or natural_wine, and the check allows the new keys) allows the four new keys, keeps the retired ones valid so shipped builds can still save About, and turns the one member's Wine fanatic into Wine (read on production that day: 2 members with interests). A profile built with a retired key now skips it instead of failing. Replayed locally: Wine fanatic becomes Wine without a duplicate, the new keys save.
- **Share texts made plainer.** Product owner, 2026-12-01, after seeing every message the app sends with a link: "het moet niet marketing achtig overkomen". Chosen per message: the friend invitation stays as it was; a visit now reads "Kylan invited you to Mantelier, for your dinner together at Tacite on 14 November. Accept it to keep it in your Passport." (stay for a hotel); a trip "Kylan invited you on a trip on Mantelier: Piemonte in May, May 2027."; the list keeps Joelle's wording; a venue's "Tacite invited you to follow them on Mantelier." Visit and trip use the first name, like the list. The link stays on its own line. Tests updated.
- **Wishlists, list sharing and the list link.** Product owner and Joelle Lemans, 2026-12-01, on a shared list: the message read "Amsterdam, 1 place on Mantelier", lists were "verstopt achter wishlist", and the link opened the website first. Product owner on where lists go: "voor wishlist, als je daar wishlists van maakt en dan daar weer duidelijker je wishlist en dat er nog een optie is om je eigen lijstjes te maken" (not a sixth Passport tab).
  - Passport's Wishlist tab is now **Wishlists**, opening on two choices, Wishlist and Your lists. Your lists shows the lists page in place (intro, New list, your lists and the ones you follow), replacing the icon at the top of the wishlist. Checked in the simulator.
  - The share message is "Kylan wants to share a list with you on Mantelier: Amsterdam (1 place)" with the link on its own line; the maker's first name only.
  - The list page on the website (`/l/<token>`) gets Apple's Smart App Banner (Open for someone with the app, with the list's address as its argument) and an "Open in the app" button using the app's own `mantelier://l/<token>`, since a mantelier.app link tapped on mantelier.app stays in Safari. The app now reads that form too (`memberListTokenFrom`); the button opens a list from this build on, an older build just opens the app. Its title and link preview read "A list shared with you". Universal links for `/l/*` were already in place, so with the app installed a tapped link opens the app directly; this covers the cases where iOS still shows the page.
- **Community and News swapped places in the tab bar.** Product owner, 2026-11-30: "And let's switch the news and Community tab around". The bar now reads Explore, Community, Passport, News, Profile; the screen, icon and analytics lists in `app.dart` moved together, so screen_opened still names the tab that was opened.
- **Studio easier to read.** Product owner, 2026-11-30, after the redesign went live: "It looks good but the readability is not great. Can you make it easier to read?" Body text 16px (was 15), every secondary line at least 13 to 14px (many were 10 to 12), and the grey for secondary text darker (`#5C554C`, was `#726A60`). Numbers (headline figures, panel totals, list values, tooltips) in IBM Plex Sans with even-width digits instead of the thin serif and the typewriter font; labels on the headline numbers and table headers in plain sentence case instead of small spaced capitals. Panel and section titles in the serif at weight 600, bars 6px (was 4), table rows a little taller with a visible rule. Charts are now drawn at the width they show at, so their axis text stays 13px instead of shrinking with the panel, and they label fewer dates on a narrow screen. No plugins needed. Checked in the browser against the local mock at desktop and phone width, all four tabs, no console errors.
- **Studio in the website's colours.** Product owner, same day: "Ik denk dat we wat meer kleur moeten gebruiken zoals op de normale mantelier website. Nu is er weinig contrast en dan heb je het blok members en dan daaronder die losse cijfers en dan weer blokken. Dat ziet er wat slordig uit." Studio now uses the palette and fonts of mantelier.app (`site-next/src/styles/global.css`): ivory page, white cards with a visible rule, forest green text, Spectral for titles and Hanken Grotesk for everything else. The headline numbers sit in a deep green band like the website's, with the totals that used to float loose underneath now inside the same band under a fine rule; Wine's band is claret. The Website tab and a venue's Basic numbers use the green band too. Table headers have a light tint, and the section index underlines the current section in terracotta. On a phone the headline numbers show two to a row. Gold still only on stars. Checked against the local mock on every tab at desktop and phone width, no console errors. Both changes deployed to studio.mantelier.app on 2026-11-30 (product owner: "Deploy and merge"), commit `ae1ac811`; the live sign-in page loads the new styles and both fonts with no console errors. The signed-in Studio was not seen live (admin two-step).

### Changed
- **Hottest Places says "Editor's pick".** Product owner, 2026-11-30: "hottest places should say Editor's pick instead of highest rated by the community". A restaurant chosen as a hottest place now carries "Editor's pick" (was "Chosen by our editors"). "Highest rated by the community" stays only for the fallback, the community's number one shown while no hottest place is chosen; with Tacite chosen in production, members on this build see "Editor's pick". 1.11.0 (in the App Store) predates the editors' picks and still shows the community's number one. Not in the 1.12.0 (56) archive.
- **Mantelier Studio presents its data more professionally.** Product owner, 2026-11-30: "Kunnen we Mantelier studio met daar hoe we de data laten zien professionaliseren?" A mockup came first (sample numbers), then the choice to compare with the period before through a new report rather than in the browser ("Yes, with RPC change"). On branch `claude/studio-polish`, not merged; deployed to studio.mantelier.app from that branch on 2026-11-30 (product owner: "Apply and deploy"), commit `fea96ce3`, after the migration below. The live sign-in page loads the new scripts with no console errors; the signed-in Studio itself was not seen live (admin two-step).
  - One head for every tab: the tab's title, the period as one row of buttons (7 days, 30 days, 90 days, 12 months, shared by Overview and Website, hidden on Basic and Pro), and "compared with the 30 days before · updated 30 Nov, 14:56".
  - Overview in eight numbered sections (Members, In the app, Venues and events, Audience, Wine, Travel and wishlists, Accounts and reach, News) with a quiet index that stays at the top while scrolling.
  - Headline numbers with a badge for the change from the period before (green up, terracotta down; below 10 the difference itself, +3, rather than a percentage that says more about chance; nothing when both are 0) and a weekly trend line; the other totals in a calmer row beneath. Most panels carry their period number and change in the corner.
  - One chart style: thin deep green columns and lines, faint gridlines, round axis numbers (0, 100, 200), the exact value and date on hover, and the period still running (this week, this month, today) drawn lighter with "so far". Members over time is now a line.
  - Ranked lists show the share of the total beside the count, the top 8 first with "Show all". Tables number their rows, carry a small bar in the lead column, sort by any number column, and show 10 rows first. Groups under 5 stay "fewer than 5", greyed, with no bar.
  - Loading shows grey shapes the first time and dims the old numbers on a period change; an empty panel says what is missing in a dashed frame. Stars on Basic and Pro in gold, the only gold.
  - Numbers and words in `studio/format.js`, tested in `studio/format.test.js` (`deno test studio/`). `deviceRows` left `website.js`: the device list now shows shares like every other list.
  - Checked in the browser against a local mock of every report (`.claude/mock/`, not committed): every tab, 30 and 90 days, hover, sorting, empty data, the comparison missing, and phone width. Not seen against production, which needs an admin's two-step sign-in.

### Added
- **Hottest Places shows the restaurant's logo.** Product owner, 2026-11-30: "if we chose a restaurant there, can we add the logo of the restaurant instead of the Mantelier placeholder? Can we take that from their instagram or website?" Told that CLAUDE.md has every photo come from the venue, they decided: "Ja, gebruik het logo van de eigen website". Recorded in CLAUDE.md under venue-supplied content.
  - Migration `20261102180000_add_venue_logo_starting_values.sql` (applied to production 2026-11-30, product owner: "Yes, apply it"; dry run listed only it, after `20261102170000_add_studio_compare`; ledger local and remote in agreement through `20261102180000`, 205 rows; checked after: RLS on, `anon` and `authenticated` can read and not insert, the view ends in `logo_url`): `venue_logo_starting_values` (venue type and id, the public `catalogue-media` URL of our copy, the exact source file URL, read date), readable by everyone, no client writes, no function; `hottest_places_current` gains `logo_url` as its last column. Builds that list their columns (1.12.0 (56)) read the view as before.
  - The app reads `logo_url` (and falls back to the old column list on a server without it) and shows the logo on white with the thumbnail's corner, only while the restaurant has no card photo of its own (`HottestPlaceLogo`); if the logo can't load, the placeholder.
  - Data: Tacite's square monogram from its own site's icon, scaled to 512 px, uploaded and loaded the same day (`supabase/data/enrichment/venue_logos/`, `load_20261130.sql`); seen in the simulator on Community. Its margin made it small on the card, so a closer crop is prepared as a new object (`-v2`), with the logos of Petit Péché (its word logo, squared) and Bar Berta (product owner: "kan je ook de logo's van Petit Peche en Bar Berta pakken? Die wil ik straks ook toe gaan voegen aan de hottest places") in `load_20261130b.sql`, uploaded and loaded the same day (product owner: "Yes, upload them"); the first Tacite object stays in storage, unreferenced. Petit Péché's site sits behind a bot check for scripts; it was read in a browser, which passed it without a challenge.
  - Tests in `test/editor_notes_test.dart`.
- **`admin_studio_compare(p_days)`**, migration `20261102170000_add_studio_compare.sql`, applied to production 2026-11-30 (product owner: "Apply and deploy"; dry run listed only it; ledger local and remote in agreement through `20261102170000`, 204 rows; checked after: security definer, executable by `authenticated` and not by `anon`, and as an admin with aal2 inside a rolled-back transaction its 30-day new members equal `admin_studio_report`'s, 43, and the 365-day call runs): each headline number for the period and the same number of days before it (members at the end, new and active members, visits, screen opens, searches, filter changes, venue opens, visitors and taps, new follows, event opens, wishlist and trip additions, wines and members logging them, estate visits, travels, friendships, news opens and readers), counted exactly as the `_in_period` numbers of `admin_studio_report` and `admin_studio_features_report`, which are not changed. Same guard as the other Studio reports (aal2 first, then `is_admin()`), revoked from public and anon in the same file. Replayed from scratch with every migration on a local stack: `anon` cannot execute it, a password-only session gets `mfa_required`, a member gets `not_admin`, and with test rows in both windows its current numbers match `admin_studio_report`'s and its previous ones the rows placed there. Studio works without it, only without the change badges.

## v1.12.0 (56) — 2026-11-30

The first build after 1.11.0 went live in the App Store (product owner, 2026-11-30: "kan je een nieuwe build maken met alles wat we gedaan hebben?"): profiles with a large photo, favourite restaurant, hotel and wine, YouTube and TikTok; Explore search by type, cuisine or country without typing, and "Missing a venue? Let us know" on Explore and in the Wishlist; editor's notes and hottest places; the venue page's list and group actions under Plan your visit; cuisine search in the Guides and the Mantelier Selection; and the app side of the 30 November security fixes. Migrations `20261102140000`, `20261102150000` and `20261102160000` were applied to production before this build. Schema diff before the bump (replay of all 203 migrations on a scratch stack against `supabase db dump --linked`, plus storage and auth compared directly): only the known noise (EXTRACT quoting, blank pg_net lines, the three platform triggers on `storage.buckets`). Data since 1.11.0 (55), already live and shown by earlier builds too: 6 more Selection restaurants (Album, Bar Bordell, Veranda, Blossem, Pikaar, Roze Gastro) with their bios.

### Added
- **Missing a venue? Let us know.** Product owner, 2026-11-30: "bij wishlist toevoegen: ook een optie toevoegen om missende restaurants/venues aan te kunnen melden en na mantelier's latest na het laatste blok een blok met Missing a venue, let us know". Both open the existing missing-listing report (`showReportMissingListingSheet`, so it lands in Review as before; no backend change).
  - Wishlist: in the add sheet (the + on Wishlist), once two or more letters are typed, "Missing a venue? Let us know" sits under the results, with or without matches. The report opens with the search filled in as the name and restaurant, hotel or event already chosen to match the sheet's type.
  - Explore: a last card in Mantelier's latest's row, after the final restaurant (`MissingVenueCard`). Built like the cards beside it after a first version (all ivory, terracotta link) was judged plain (product owner: "kunnen we die missing a venue kaart iets mooier maken? Ook combinatie groen / ivoor?"): a 4:3 panel where their photo sits, in the deep green of their drawings (a lighter forest green first, "te licht"), with a light green emblem ringed in ivory around an ivory pin, and the ivory lower half with "Missing a venue?", one line, and "Let us know" in green. Read as the end of that row; if a separate block at the very end of Explore was meant instead, that is a small move.
  - Tests in `test/missing_venue_entry_test.dart` and `test/add_to_wishlist_sheet_test.dart`.
- **Explore: search by type, cuisine or country without typing.** Product owner, 2026-11-30: "als ik ga zoeken en ik wil alleen op restaurants zoeken, zeker in combinatie met een keuken dan moet ik minimaal 1 letter ingetypt hebben anders gaat die terug naar het hoofdscherm … ik wil puur kunnen zoeken op restaurants, hotels, events of juist de combinatie van restaurants met een type keuken zonder dat ik al letters intyp". Instead of a timed wait (the 5 seconds suggested), search mode now stays open while the search field is active or any filter is set (a type other than All, a country, a cuisine, stars or Keys), and a filter alone searches. "Cancel" beside the field clears text and filters and returns to the feed. Before anything is typed or chosen, search mode shows a short hint rather than loading the whole catalogue. Search results were never built lazily, so each kind now shows 50 at a time with "Show more", the section counts still giving the full number (`ExploreSearchResultsView.limit`, `ExploreSearchResults.take`/`hasMoreThan`). `CsSearchField` takes an optional `focusNode`. Tests in `test/explore_search_without_typing_test.dart`; the screen itself was checked in the simulator (Restaurants alone: 3689 results, Restaurants with Portuguese: 2, Show more, Cancel).
- **Profile with a large photo, favourites, YouTube and TikTok.** Product owner, 2026-11-30, with two screenshots of a members' club app: "Kunnen we de profiel pagina van users in deze stijl maken? Met zo'n grote foto bovenaan? … Favoriete restaurant, hotel, en wijn als opties om in te vullen bij profiel." A mockup came first; the three open choices were agreed as proposed ("Yes all sound good"): restaurant and hotel picked from the catalogue, the wine as text that can be filled from the member's own Cellar, favourites visible like About, and initials on a green panel when there is no photo. On branch `claude/profile-photo-hero`, not merged.
  - Migration `20261102160000_add_profile_favourites_and_channels.sql` (applied to production 2026-11-30, product owner: "Yes, apply it"; dry run listed only it; ledger local and remote in agreement through `20261102160000`, 203 rows; checked after: the five columns and three checks exist, `get_member_profile_extras` executable by `authenticated` and not by `anon`, `anon` cannot select `youtube_handle`, the usage list includes the new names, no row filled yet): `profiles.favourite_restaurant_id` and `favourite_hotel_id` (catalogue ids, `on delete set null`), `favourite_wine` (1 to 120 characters), and `youtube_handle` (`^[a-z0-9._-]{3,30}$`) and `tiktok_handle` (`^[a-z0-9._]{2,24}$`), lower case like `instagram_handle` (product owner, same day: "laten we ook mensen de optie geven om naast hun instagram ook een handle neer te zetten voor hun youtube en of tiktok. Dat maakt het voor creators interessanter"); own row only through the existing column grants; `get_member_profile_extras(uuid)` (favourites and both handles) with exactly the visibility `get_member_about` has had since `20261102140000` (first written from the older `20261101920000` rule, which still let any pending request unlock a hidden member; caught before commit and checked against production's function); revoked from public and anon in the same file. Replayed inside a rolled-back transaction on a local scratch stack and tested by impersonation: `anon` cannot execute it, a member writes only their own row, a malformed handle is refused, a friend and a member who received the hidden member's request see the extras, a member who only sent a request does not, nor does a direct row read. Adds `profile_favourites_saved`, `member_favourite_opened`, `profile_channels_saved` and `member_channel_opened` to the usage events, the list otherwise exactly production's. Builds without this change never read these columns.
  - `MemberProfileHero`: the member's photo across the full width, fading into the page, with the name and `@USERNAME` (on a friend: `· N STAMPS · N STARS`) over its lower edge, back and the "⋯" menu (or Edit on your own) on the photo. Used by your own Profile tab, a friend's profile and a non-friend's profile; replaces the overlapping avatars and the centred portrait. The hero signs the stored photo (at most 1024 px) instead of the 384 px square (`resolveAvatarUrl(fullSize:)`, `MemberAvatarRepository.heroUrlFor`); every other avatar keeps the small one.
  - Under it, `MemberProfileSections` with terracotta labels: Here for, About (occupation and bio), Favourites (the venue rows Passport's pickers use, opening the venue's page, and the wine), Interests as outlined chips, Online (Instagram, YouTube and TikTok, each opening the app or the site). The friends line under the photo has no underline any more and always shows "N friends in common" beside the count on a friend's profile, 0 included (product owner: "Kan je die lijn weghalen onder 18 friends? En naast friends wil ik nog x friends in common"). Your own profile shows one invitation to fill these in while all are empty. `MemberAboutBlock` is gone.
  - Edit profile: a wide preview of the photo as it will show ("Shown large across the top of your profile", product owner: "already show that the picture will be a big hero picture in edit profile"), a Favourites group (restaurant and hotel search, wine field with "Choose from your Cellar"), YouTube and TikTok fields under Instagram (taking "@name", "name" or a profile link), and the bio hint "A few words about you." The sheet now stays below the status bar.
  - Tests in `test/profile_favourites_test.dart`; the header, about, Instagram and non-friend tests follow the new layout. Seen in the simulator on your own profile, Edit profile, the restaurant search and a friend's profile; favourites and handles on a profile shown in widget tests; not yet saved and seen in the app against production.
- **Editor's notes and hottest places.** Product owner, 2026-11-30: "kunnen we nog een Editors note toevoegen? Die is alleen zichtbaar als die gemaakt is door mij? In de toekomst wil ik werken met een paar editors maar nu is dat nog niet", and "Als een restaurant wordt gekenmerkt als hottest place dan wil ik altijd een editors note geven, dus als dit niet gevuld is dan mag dit als taak voor mij als admin komen." On branch `claude/venue-actions-editor-notes`, not merged.
  - Migration `20261102150000_add_editor_notes.sql` (applied to production 2026-11-30, product owner: "Yes, apply and merge"; dry run listed only it, after `20261102140000_security_check_fixes`; ledger local and remote in agreement through `20261102150000`, 202 rows; checked after: RLS on `editor_notes` and `hottest_places`, none of the 7 new functions executable by `anon`): `editor_notes`, one note per restaurant, hotel, private chef or vineyard, a draft until published; anon and members read only a published note's text and dates, never `author_id`. `can_write_editor_notes()` is the one place that says who may write: `is_admin()` (aal2) today, an editor check later, nothing else changes when it does. Writes only through `save_editor_note` (keeps the first publication date across edits), `delete_editor_note` and `get_editor_note_draft`. `hottest_places`, our own editorial pick shaped like `editorial_selections` (current while `removed_on` is null, history kept), set only through `set_hottest_place` (`is_admin()`); `hottest_places_current` for Community; `get_editor_note_tasks()` lists every current hottest place without a published note. Every new SECURITY DEFINER function is revoked from public and anon in the same file. Replayed from scratch on a local stack and tested by impersonation (admin with aal2, admin without, member, anon): only the aal2 admin writes or marks, drafts and `author_id`/`marked_by` stay unreadable, direct insert and update are refused.
  - The note shows above About on the restaurant, hotel, private chef and vineyard pages, signed "Editor's note" with a fine terracotta rule and italic serif, never gold, and never mixed with `venue_about_current`. A writer sees "Write an editor's note" or "Edit editor's note" there (not in a manager's preview), which opens the new editor: publish, keep as draft or take offline, remove, and for a restaurant the "Hottest place" switch.
  - Review lists "Editor's notes to write" above the topics, one row per hottest place without a published note (saying whether a draft is started), and Profile's Review count includes them. Studio has no task list, so nothing there.
  - Community's Hottest Places hero shows up to three current picks ("Chosen by our editors"), and the community's number one, as before, while there are none or the picks cannot be read. Shipped builds keep reading `restaurant_rankings`, which this migration does not touch.
  - Tests in `test/editor_notes_test.dart`.
- **Cuisine in the Guides and the Mantelier Selection.** Product owner, 2026-11-29: "Ik wil bij de guides en mantelier selection ook kunnen zoeken op keuken." Every restaurant guide (MICHELIN Restaurants, The World's 50 Best Restaurants, Gault&Millau, the shared guides such as the regional 50 Best lists and Guía Repsol, and the Mantelier Selection) now has an "All cuisines" control beside the country one, the same `CuisineFilterControl` and cuisine families Explore uses (`restaurants_full.cuisine_family_slugs`: MICHELIN first, then World's 50 Best, then our own sourced choice), restyled for the ivory body with `surface: CsSurface.light`. Its sheet lists only the families present in the places the guide has loaded for its current search, country, year or star filter, each with its count; any number can be ticked, and the trigger itself is the active-filter summary ("Japanese", "French +1"). The filter runs on the device over what the guide already loaded, so a restaurant without a cuisine shows whenever no cuisine is chosen; a chosen family stays in the sheet even when another filter leaves it at 0, so it can always be undone. The control stays hidden while the families load, when none of the places has a cuisine, and when the families cannot be read. Search now matches cuisine too ("sushi", "Japans", "Frans"), on the same `cuisine_search` text Explore searches: server-side for the four server-filtered guides (`cuisine_search` added to their ilike fields), and on the device for the Selection, which now also selects `cuisine_search` (new nullable `Restaurant.cuisineSearch`). Hint text "Search restaurants, cities & cuisines" (countries still match). The family names come from one small `cuisine_families` read (`RestaurantRepository.getCuisineFamilyCatalogue`), read once per app run (after a failed read, the next guide opened tries again). No migration: every column read is already on production and in shipped builds. New tests in `test/guide_cuisine_filter_test.dart` (helpers, Selection filtering, counts, search, the filtered empty state, the hidden control); only the Selection screen is widget-testable, the other four guides build their repository on `Supabase.instance` and are covered by the shared helper and control tests. Not yet seen in the simulator.

### Changed
- **Add to a list and Share to a group moved into Plan your visit.** Product owner, 2026-11-30: "kunnen we die add to list en share to group niet bij het blok plan your visit toevoegen? Dat staat denk ik veel mooier dan nu". On the restaurant page they now sit beside "Plan visit" under PLAN YOUR VISIT, on the hotel page beside "Plan stay" under PLAN YOUR STAY, in the same quiet text style, instead of the line under Directions, Website and Call (the 2026-11-30 "quiet second row"). The event page has no plan block and keeps its own Share to a group line. In a manager's preview they stay visible and inert.
- **Venue actions in one set.** Product owner, 2026-11-30: "Nu staat add to a list en share to a group nogal slordig onder de directions, website en call." Shown three options in the simulator (one icon row, a quiet second row, a "More" sheet) and chose the quiet second row: Directions, Website, Instagram and Call stay as they were, and under a hairline one line holds "Add to a list" and "Share to a group" side by side with their icons (`VenueSecondaryActionsRow` in `venue_utility_actions.dart`), on the restaurant and hotel pages. The event page's lone "Share to a group" link uses the same line. In a manager's preview they stay visible and inert, as before.
- **Website brought up to date with 1.11.0** (product owner, 2026-11-29: "Yes please update the website with all that we have done"). On branch `claude/site-update-1-11`, not merged: `main` deploys straight to mantelier.app.
  - **Account pages follow the stamp rule.** `site-next/src/lib/account/passport.ts` selects `earns_stamp` with each visit (the same computed column the app reads, 20261101930000) and keeps only stamping visits in the booklet; every stay and confirmed event still stamps. The five year cut off is gone, as in the app. STARS stays a sum over stamps. The account home's Entries, the Passport and a friend's "Stamps" now count stamps, not visits; the globe keeps a pin for every place visited, as the app's globe, and its list says "N stamps" for a place with stamps and "N visits" for one without.
  - **Visited** (`/account/visited`, new): every restaurant and hotel, one row per place, all years, with visits, the latest date and its stamps, searchable from eight places; linked from the account home and the Passport page, as the app's Visited list.
  - **Feature copy** (`src/lib/app-features.ts`, `/app`, the home page, `public/lookbook.html`): no longer says every dinner becomes a stamp. Adds Explore made personal, members' lists shared with friends or by link, friends and groups with Chapeau, About you and friends' photos, the My wines globe, and Visited.
  - Restaurant pages show no about text on the site (by design, `src/lib/restaurants.ts`: no descriptive text of our own), so `venue_about_current` needed no change there. All 50 current Selection restaurants have a built page.

---

### Fixed
- **Near-miss: `supabase/tests/journeys_rls_test.sql` failed on a clean replay with "code prefix must match kind did not raise", though the rule was never lost.** `journeys_code_matches_kind` is in `20261101500000_add_journeys.sql`, no later migration touches it, and production has it (checked read-only 2026-11-29: the constraint is present, 0 of 20 journeys break it). The test leaned on catalogue rows (`op_001`, `train_001`, `train_002`, `ship_004`, exactly 20 published) that only `journeys_seed_first_slice.sql` provides, a data file applied to production once and never part of the migrations. On a replay `journey_operators` is empty, so every `insert ... select ... from journey_operators limit 1` inserted zero rows and nothing raised. It would recur with any test that reads seeded data on a stack built from migrations alone. The test now brings its own operator, three published journeys and two routes (codes in the 9xx range), counts published journeys relative to what was there before, and first checks its fixtures are in place, so a missing row fails as such. No migration. Run on a replay of all 199 migrations (through `20261102120000`): 17 of 17 pass; with the seed's journeys and routes loaded on top (20 published) also 17 of 17, where the old test passes 16 of 16 there and fails without them.
- **Explore search listed restaurants and hotels Z to A.** `RestaurantRepository.search` and `HotelRepository.search` ordered by `name` without `ascending: true`, and postgrest-dart's `.order()` defaults to descending, so every name sort ran backwards. The Guides re-sort on the device and never showed it; it surfaced the moment a type alone could list the whole catalogue (ZweiSinn first). Both now sort A to Z. Would recur with any new `.order()` written without `ascending:`; the repositories' own comments already warn about it.
- **Security check of 2026-11-30, fixes.** Product owner, 2026-11-30: "kan je een security check doen op de app en website?", then "fix the risks please". The check itself was read-only; its report stays out of this public repository until these fixes are live. What changed, and why each would recur:
  - Website sign-in: `safeNext` (`site-next/src/lib/account/peek.ts`) now resolves `?next=` with the URL parser and accepts only a path on mantelier.app. The old prefix check let a value with a tab or newline through, which browsers then read as another host. Any future redirect parameter should go through `safeNext`, never a string check of its own.
  - Website headers: `site-next/public/_headers` gains a `/*` block (`X-Frame-Options: DENY`, `nosniff`, `Referrer-Policy`, `Permissions-Policy`, and a CSP limited to `frame-ancestors`, `object-src` and `base-uri`). A script-restricting CSP is not in it yet: the pages carry Astro inline scripts and the Cloudflare beacon, and that needs its own tested step. The Off the beaten track prototype now sets a traveller's name as a property instead of writing it into markup.
  - `delete-account` Edge Function: a member who has two-step sign-in must now call it from an `aal2` session (403 `mfa_required` otherwise). The app and site already stopped a password-only session at the code screen, but the function itself accepted one. Three new Deno tests. Deployed to production 2026-11-30 (version 20).
  - App search (`lib/data/repositories/search_query.dart`): a word holding `,` `(` `)` `.` `:` `"` or `\` is now double-quoted in the PostgREST `or=` filter, so it stays one value. Before, "Clarence, Paris" broke the search and punctuation could add filter conditions. Checked against production PostgREST with read-only catalogue requests. Plain words are sent exactly as before.
  - App photo uploads: visit, attendance and avatar photos take their content type and extension from the file's own bytes (`lib/data/repositories/image_type.dart`, JPEG/PNG/WebP/HEIC), and anything else is refused before upload. Storage checks only the type a client declares; venue photos already re-encode in `prepareVenuePhoto`.
  - Migration `20261102140000_security_check_fixes.sql` (applied to production 2026-11-30; `supabase migration list --linked` shows local and remote in agreement): a pending friend request now unlocks a hidden member's About, Instagram and mutual friends only when that member sent it; a recommendation can no longer be moved to another venue after it is written (trigger, since the app's upsert rewrites those columns unchanged); `member_lists.share_token` is no longer readable from the table, only through the owner's RPCs; the `member_list_items` and `group_members` select policies hide blocked members like `get_group`/`get_group_list` already did (through a new caller-scoped `is_blocked_with_me(uuid)`, because `member_list_blocked` stays closed to clients); a declined group invite cannot be repeated for 7 days; `app_usage_events` insert is granted only on the columns the app sends; a website sign-in within 10 minutes of the previous one is not recorded again. No column, table or RPC that a shipped build reads is removed.
  - Also: `ios/build/` added to `.gitignore`.

## v1.11.0 (55) — 2026-11-29

A third 1.11.0 build for TestFlight (product owner, 2026-11-29: "Yes, make a build"; 1.11.0 (54) went to TestFlight only): Groups with its own Community tab, usage tracking for the features added today, received Chapeaus on your own visit and stay, and Wine regions no longer marking your own regions. Data since 1.11.0 (54), already live and shown by earlier builds too: 28 more Selection restaurants, their bios, and the South African wine regions (round 8). Built from main `1232f7e` plus this version bump; analyze clean and all 3332 tests passing on that commit; `MAPTILER_KEY` present in the archiving checkout's `.env`, target `lib/main.dart`. Schema diff for the version bump (method in `docs/Engineering/NEW_MACHINE_SETUP.md` §4), production against a fresh replay of all 200 migrations: the CLI dump differs only in the known `EXTRACT(day ...)` quoting of `wishlist_planned_month_check` and six blank lines from filtered pg_net grants; storage and auth differ only in the three platform triggers on `storage.buckets` that production's newer storage service creates; Groups' storage policy `visit_photos_read_group` is identical on both sides. No drift. Ledger local and remote in agreement through `20261102130000`.

### Added
- **Groups: share places, evenings and wines with a few friends, answer with Chapeau, keep lists together.** Product owner, 2026-11-29: "I want to be able to make groups and invite friends to the group. Here I want to share venues, events, wines I had and respond with Chapeau's." and "In those groups I also want to make shared lists with the people in the group". Decided by the product owner the same day: shared on purpose only (a Share to a group action with an optional note, nothing enters a group by itself, a shared private visit is visible to the group's members and nobody else); any member invites their own accepted friends, invitees accept or decline, members leave, the creator removes, renames and deletes, never across a block; Chapeau on posts through the existing `chapeaus` table; shared lists on `member_lists`, every member adds and removes, each place shows who added it; an invite is pushed, posts, lists and Chapeaus appear in Notifications without a push, each member can mute a group, notification readers versioned so shipped builds never see the new types. **Not yet applied to production.**
  - **Migration** `20261102130000_add_groups.sql` (applied to production 2026-11-29, product owner: "Yes, apply it"; dry run listed only it; ledger local and remote in agreement through `20261102130000`, 200 rows; checked after: RLS on `groups`, `group_members` and `group_posts`, none of the migration's 58 functions executable by `anon` (all `SECURITY DEFINER`), `anon` cannot select `groups`, `get_notifications_v10` beside v9 and older, storage policy `visit_photos_read_group` present. `send-push` deployed the same day (product owner: "Yes, deploy it") as version 11, `verify_jwt` unchanged (off; the trigger authenticates with its shared secret): before deploying, the live version 10 was downloaded and found identical to main's, so the deploy adds only the group invite; afterwards the live code was downloaded again and is identical to this branch's. Before applying, `supabase/tests/journeys_rls_test.sql` was run on a clean replay of main without this migration: it fails there in the same way ("code prefix must match kind did not raise"), so that failure predates Groups): `groups`, `group_members` (status `invited`/`member`/`declined`, the creator role on the member row so deleting an account never has two foreign keys on one group row), `group_posts` (one typed foreign key per kind, so deleting a venue, event, visit or wine removes the post; `snapshot` jsonb for a visit or wine; `photo_paths`). RLS on all three, reads only for `authenticated`, no direct client write: every write is a `SECURITY DEFINER` RPC with `revoke execute ... from public, anon` in the same file (`create_group`, `update_group`, `delete_group`, `invite_to_group`, `respond_to_group_invite`, `leave_group`, `remove_group_member`, `set_group_muted`, `share_to_group`, `delete_group_post`, `create_group_list`) and reads go through `get_my_groups`, `get_group`, `get_group_feed`, `get_group_post`, `get_group_lists`, `get_group_list`. One more storage policy, `visit_photos_read_group`, lets members read exactly the visit photo paths a post in their group holds. Chapeau: `chapeaus.subject_type` gains `group_post`; `chapeau_subject_owner`, `give_chapeau`, `take_back_chapeau` and `get_chapeaus` extended with the same signatures and result shapes (a group post's Chapeau notifies as `group_post_chapeau`, never as `chapeau_received`, so a shipped build's Chapeau row never meets a subject it cannot open). Lists: `member_lists.group_id` (a group list is always `private`), `member_list_items.added_by` (set by the insert trigger, never by the client); personal-list access (`member_list_access`) never applies to a group list, so `get_member_list`, follow, copy, link reset and every overview pass it by, and `get_my_member_lists` leaves group lists out; the owner policies of 20261102100000 now cover personal lists only, so someone who left a group never writes to its lists. Notifications: four types (`group_invite_received`, pushed; `group_post_added`, `group_list_added`, `group_post_chapeau`, not pushed), `get_notifications_v10` (adds group, post and list columns) on the old v9 as `_v10_base`; v9, v8, v7, v6, v5 (and through them v4 to v1) and every unread count filter the four types out; `get_unread_notification_count_v10`. `notify_push_for_notifications` adds the invite. `app_usage_events` checks: every name from 20261102120000 plus `group_created`, `group_invite_sent`, `group_invite_accepted`, `group_post_shared`, `group_list_created`, `group_list_entry_added`, screens `groups` and `group`.
  - **Decided in this session, for the product owner to confirm:** a shared visit or wine is a snapshot of what the poster saw (venue, date, rating, and the visit note and the photos, at most 6, they ticked; a wine's verdict and note); editing the visit later does not change the post, deleting the visit, wine or a photo removes it from the post. Tapping a shared visit opens the real Visit or Stay page only for someone who may read the visit itself (the poster, or a friend when the visit is shared with friends); everyone else lands on the venue's page, the post already showing what was shared. A shared wine opens its estate's page, else the venue it was drunk at. When the creator leaves or deletes their account, the member there longest takes over; a group left empty is deleted. Leaving takes your posts and your Chapeaus in that group with you; lists you started stay with the group (passed to the creator); places you added stay, shown as added by a former member. A block made later between two members keeps both in but hides each one's posts, list entries, Chapeau names and photos from the other; an invite or a join that would put a blocked pair in one group is refused (the inviter is only told how many were invited). A note on a group list's place is changed only by whoever added it; the list is renamed or deleted by whoever started it or the group's creator. Mute silences posts, lists and Chapeaus from that group, never an invite. Limits: 50 people per group, 30 groups started per member, 50 lists per group.
  - **Edge Function** `send-push` handles `group_invite_received` ("Anna invited you to Supper Club.") on the friends toggle, and skips an invite answered or withdrawn before the push went out; two new Deno tests (31 pass). **Not deployed.** Until it is, the migration's invite rows are simply not pushed (the deployed function ignores types it doesn't list). The friends toggle's subtitle in Notification settings now names group invitations.
  - **App:** Groups has its own tab on Community, next to Friends (product owner, 2026-11-29: "why don't we make a "groups" tab next to friends on community instead of the current flow through friends"); it first sat as a section on the Friends tab. The tab shows the same Groups list as the standalone screen without its back button and title, with a New group button; the standalone screen stays for the link from the share sheet. Groups screen (invitations first with Join and Decline, then your groups; + starts one and offers to invite friends straight away). A group page with Shared (newest first, paged; each post: who, when, their note, the shared item as an ivory card that opens its real page, Chapeau; the poster or the creator can remove it), Lists (the group's lists, New list) and Members (the creator removes a member or withdraws an invite); a menu to invite friends, mute, edit (creator), leave and delete (creator, with a confirmation). An invitee sees the group's name, description and members and answers there. Share to a group on Restaurant and Hotel Detail (beside Add to a list, inert in a manager's preview), on Event Detail, in the menu of your own Visit and Stay (with a switch for your note and the photos to include), and in the sheet of a wine of your own (Cellar or visit). Notifications: the four new rows, the invite answered in place; a tapped invite push opens Notifications. `AnalyticsEvent` gains the six group events, `AnalyticsScreen` gains `groups` and `group`, all name only after success.
  - **Tested:** every migration replayed from scratch on a local stack (scratch copy of `supabase/` without `.temp/`, own project id, ports 5944x): 200 migrations up clean. Then `supabase/tests/groups_test.sql` (`psql -f`, one transaction, rolled back, ends `ALL PASSED`), as `authenticated` with `request.jwt.claims` for each role: creator, member, invited not accepted, friend not in the group, stranger, a blocked pair, a member who declines, and `anon`. Checked: `anon` and `public` cannot execute any new or changed function and cannot read the three tables; internal helpers are not executable by `authenticated`; RLS is on; no direct insert, update or delete by members; a stranger can't be invited, a stranger and a friend outside the group read no group, post, list, item, Chapeau or photo; an invitee sees the group and its members but no posts and can't share or give Chapeau; decline, accept, re-invite; a blocked pair is never put in one group and a later block hides posts, members, list entries, Chapeaus and photos both ways; sharing someone else's visit or wine is refused; a shared private visit shows its snapshot and only the ticked own photo to members while the visit row stays unreadable; Chapeau once per person, never on your own, its notification bundled, taken back with the last Chapeau, silent when muted; v10 shows the new rows with names, v9, v8, v5 and v1 and every count hide them; list rules (anyone adds and removes, only the adder edits a note, only starter or creator renames or deletes, a group list never through the personal-list functions, link visibility refused); deleting a photo, a wine, a post; leaving, removing, succession, the last member leaving deletes the group and its lists; deleting an account that runs groups with posts, lists and Chapeaus (succession, its group lists passed on, its places nameless, no orphan notifications). `supabase/tests/member_lists_test.sql` rerun on the same stack: every check still ok, so personal lists behave as before. Flutter: `test/groups_test.dart` (24 tests: model logic, Groups, a group as member and as invitee, inviting friends, a post card, a group list, the share sheet for a venue and a visit, the push route, the notification types); two analytics tests and the notifications paging test updated for the new names and v10; `flutter analyze` clean; full `flutter test --timeout 60s` passing (3331). Not tested: a real push to a phone, the app against a live database, photos through real signed URLs, and the website (it shows nothing of groups).
  - Privacy policy (`site-next/public/privacy.html`): what groups hold, who sees a shared visit, group invitations by push, usage records, leaving and muting, and what deleting an account does to groups.

- **Wine regions, round 8: South Africa** (product owner, 2026-11-29: "we are also missing quite a few south african wine regions, can you add those?"). `supabase/data/enrichment/wine_regions/wine_regions_seed_round8_v1.sql`, generated by `world_batch/build_round8_batch.py` (round 7's method), adds 12 regions, all drawn from the SAWIS/VinPro Wine of Origin layer (no licence stated, as before): Wellington, Darling, Bot River, Bamboes Bay, Cape Agulhas, Plettenberg Bay, Worcester, Klein Karoo, Calitzdorp, Olifants River, Piekenierskloof and Central Orange River (wr_0276 to wr_0287), 1 grape (gr_0187 Tinta Barroca, with Tinta Barocca as alias), 36 links and 34 names (wa_0801 to wa_0834). The village lists and centres gain the 12 new units; every existing outline and village is unchanged. Held back with reasons in `wine_regions_round8_report.md`: Philadelphia, Lutzville Valley, Overberg and Swellendam (too few sources), Tygerberg and Cape Point (not production areas in SAWIS's February 2026 list). No migration. **Not loaded into production.**
  - **Near-miss:** the brief put Lutzville Valley and Bamboes Bay under Olifants River and Elgin under Overberg; the SAWIS list and Board Notices 10 and 11 of 2019 and 189 and 190 of 2011 say otherwise, and the data follows them. The SAWIS Olifants River statistics area still includes Lutzville, so only its grape order is used.
  - **Near-miss:** the research folder is `za8`, not `za`, because `build_world_batch.py` copies style.json to `world_batch/<folder name>/` and would have overwritten the first South African batch.
  - Checked on a scratch stack: all 199 migrations replay, every wine seed loads in order, then round 8, the outlines and both village files (287 regions, 250 drawn, 187 grapes, 834 names, 1,023 links, 13,305 villages, 13,304 with a centre). Rerunning the seed refuses at its first insert and rolls back; the other files rerun without changes. Seen, not fixed: the committed seeds replay to 987 links where production has 989, since the grape notes files only apply against production's state.
  - **Loaded into production 2026-11-29** (product owner: "Yes, load them"), in order: the round 8 seed; from `outlines/wine_region_outlines.sql` only the twelve updates for `wr_0276` to `wr_0287` (the file rewrites every region's outline; running only the new ones leaves the 238 existing outlines untouched on production rather than relying on them being identical); `prepared_wine_region_communes.sql` (skips existing rows); `prepared_wine_region_commune_centres.sql` (fills empty centres only). Production before and after: regions 275 to 287 (South Africa 13 to 25), with an outline 238 to 250, grapes 186 to 187, region grape links 989 to 1,025, names 800 to 834, villages 13,293 to 13,305, with a centre 13,292 to 13,304 (Funchal still held back, QA-581). No migration.

- **Usage tracking for the features added on 2026-11-29.** Product owner, 2026-11-29: "can you make sure we also track the data on all the new things added to the app?" Sixteen new events, each written to `app_usage_events` by name only after the action succeeded (no ids, no typed text): a card opened from each Explore social section (from your friends, friends' favourites, friends with your taste, popular with members, most saved), a friend's photo opened on a venue page, a request sent from People you may know, another member's Instagram opened, About you saved, own Instagram saved, a visit saved that earns no stamp, a list created, a venue added to a list, a list shared, a recommendation saved, and the My wines layer chosen on the globe. Five new screens for `screen_opened`: Visited, a member's friends, Find friends, My lists, a list. Migration `20261102120000_track_new_features.sql` widens the two checks on `app_usage_events`; the Explore section is part of the event name, not a new column, because `prune_usage_records()` keeps only event name and screen or source in its monthly totals. Replayed locally on top of all 198 migrations. A new test reads the latest migration and fails if the app can send a name the database would refuse (a refused insert is swallowed, so a gap would otherwise go unnoticed); two existing tests updated for the new names. Applied to production 2026-11-29 ("Yes, apply it"): dry run listed only it; ledger local and remote in agreement through `20261102120000` (199); production's two checks now list the new names and screens.

- **Received Chapeaus on your own visit and stay.** Product owner, 2026-11-29: "does a user get a notification when someone responds with a chapeau + can you see it somewhere on your visit that you received a chapeau?" The notification already existed (in Notifications, bundled per item, no push, as decided 2026-11-27); the visit itself showed nothing to its owner. Visit and stay detail now show "Chapeau from Anna and 2 others" under the date for the owner, read only, nothing when there are none. Uses `get_chapeaus`, which already lets the owner read their own items; no migration.

### Changed
- **Wine regions no longer marks the regions you drank from.** Product owner, 2026-11-29: "Dan hoeft bij wine regions nu niet meer de regio's waar je wijn hebt gedronken te worden ingetekend aangezien dit nu in my wines zit". The globe's `marked` flag is now set only on the My wines layer; Wine regions draws every region alike. The region sheet's line "N wines in your Cellar come from here" is unchanged. Analyze clean and all tests pass; no test covers the marking (it sits in `VisitedMapScreen`'s layer getter), and it has not been checked in the simulator.
- **Privacy policy brought up to date** (`site-next/public/privacy.html`, last updated 29 November 2026; product owner: "also update the privacy policy if that's needed"). Added what the features since 25 November hold and show: Instagram and About you, visible to members who can see your profile; friends in common and People you may know (never for members who switched off being found); your friend list, recommendations, lists shared with friends and received Chapeaus, visible to friends; friends' photos on venue pages; tagging; lists shared by link, which show outsiders only the list, its notes and the maker's first name; the anonymous Popular and Most saved totals (at least three other members, private visits never counted); the personal Explore ordering, worked out on open and never shared; the new usage events, name and time only; our starting descriptions on venue pages; and the new items under deleting an account and your choices. Each claim checked against the migrations that implement it. The fallback `site/privacy.html` is not changed.

---

## v1.11.0 (54) — 2026-11-29

A second 1.11.0 build for TestFlight (1.11.0 (53) never went to review): friend discovery and About you, Instagram on profiles, stamps only for starred and World's 50 Best restaurants with the Visited list, Explore's social and personal sections, members' own lists, the My wines globe, and restaurant bios as starting values (data only, shown by 1.10.0 and later already). Product owner, 2026-11-29: "yes let's do a new built". Built from main `6f9212d` plus this version bump; analyze clean, all tests passing; `MAPTILER_KEY` present in the archiving checkout's `.env`, target `lib/main.dart`. Schema diff for the version bump (method in `docs/Engineering/NEW_MACHINE_SETUP.md` §4), production against a fresh replay of all 198 migrations: the CLI dump differs only in the known `EXTRACT(day ...)` quoting of `wishlist_planned_month_check` and six blank lines from filtered pg_net grants; storage and auth differ only in the three platform triggers on `storage.buckets` (`protect_active_lifecycle_states`, `wake_lifecycle_on_policy_write`, `wake_lifecycle_on_versioning_enable`) that production's newer storage service creates. No drift. Ledger local and remote in agreement through `20261102110000`.

### Added
- **Lists of favourites, shared with friends or by link.** Product owner, 2026-11-29: "Ik wil ook dat gebruikers ook hun eigen lijstjes kunnen maken met favoriete restaurants en dat ze die lijstjes ook weer kunnen delen met vrienden in de app maar ook makkelijk kunnen delen naar mensen buiten de app." Decided the same day: each list is private (the default), friends, or anyone with the link (friends see that one too), with one stable link per list that can be reset; the public page shows the maker's first name only; a note per entry (280) and a list description (500); others may both follow a list (live, no notifications) and save a copy of their own; restaurants and hotels. App: Your lists (the list icon beside + on the Wishlist) with the member's lists and those they follow; a list page to edit, reorder, add places (the wishlist first, then search), write notes, share through the iOS share sheet (a private or friends list asks before becoming a link list), make a new link and delete; Follow and Save a copy on someone else's list; Add to a list on every restaurant and hotel page (inert in a manager's preview); a friend's shared lists on their profile; `mantelier.app/l/<token>` opens the list in the app (Universal Link, `/l/*` added to both apple-app-site-association files). Website: `site-next/src/pages/l.astro` (rewritten from `/l/*`), read only, links each restaurant to its page on the site, then the App Store. Migration `20261102100000_add_member_lists.sql`: `member_lists`, `member_list_items`, `member_list_follows`, RLS on all three, column grants so the token and owner are never a client write, triggers for the token, limits (100 lists, 200 places) and venue checks; access decided in one internal function (owner, friend, link holder, follower through the current link; nothing across a block; strangers never see the maker's full name or id); RPCs `get_member_list`, `get_my_member_lists`, `get_followed_member_lists`, `get_member_lists_of`, `follow_member_list`, `copy_member_list`, `reorder_member_list_items`, `reset_member_list_link`, all `SECURITY DEFINER` with `revoke execute ... from public, anon` in the same migration; `get_public_member_list` is the one deliberate anon grant. Numbered after `20261101990000`, the highest on any open branch that day, with a gap for the Explore branch. Tested on a local replay of all 192 migrations: `supabase/tests/member_lists_test.sql` (35 checks: owner, friend, stranger with and without the link, link follower, blocked member, anon, reset link, made private, delete, and that anon can execute only the public function), plus the app's own inserts, updates and deletes through the local API as a signed in member. Widget tests in `test/member_lists_test.dart`. Applied to production 2026-11-29 ("Yes, apply it"). Production already held the Explore branch's `20261101940000` to `20261101990000`, which this branch does not carry, so the push ran from a scratch copy of `supabase/` with those five files taken unchanged from `origin/claude/infallible-greider-074ae0`; the dry run listed only this migration. Checked on production afterwards: RLS on all three tables, 22 functions, `anon` executes only `get_public_member_list` (which answers `unavailable` for an unknown token) and cannot select `member_lists`, `authenticated` cannot update `share_token` or execute `member_list_access`, five triggers, no rows. `supabase migration list --linked` local and remote in agreement through `20261102100000` (with the Explore files present; this branch alone shows those five as remote only until the branches meet in main).
- **My wines globe.** Product owner, 2026-11-24: keep the Wine regions globe as it is and add a third globe for the regions, ideally down to villages, a member has drunk wine from; picked up again 2026-11-29 once the estates database existed. Choices made the same day: a third switch (My places | Wine regions | My wines); the region fills on the globe and a tap lists your wines by village, newest first, each opening its estate, with the region's grapes page one tap further; a friend's map gets Places | Wines, only when that friend shares their Cellar (`can_see_cellar`, so not even the wines on their shared visits show otherwise). A wine is placed only through its linked estate's `wine_region_id` and `commune_code`, never by producer name; the rest is one quiet line, "3 wines not on the map yet". No migration: it reads `vineyards_full` and the existing Cellar reads under their RLS. Village dots: each village with a centre is drawn as a claret dot with an ivory ring inside its region, named from zoom 6 when the name has room. The app reads the centres from `wine_region_communes` and falls back quietly to regions only without them. Applied to production 2026-11-29 (product owner: "Prepare it", then "Yes, download both", then "Yes, apply it"); before: 13,293 rows, all without a centre; after: 13,292 with one, only `PT_310310` empty, all 207 estates with a village now have a centre. Data only, no migration, ledger untouched. `supabase/data/enrichment/vineyards_global/prepared_wine_region_commune_centres.sql`, generated by `build_wine_region_commune_centres.py` from each unit's own official boundary (GISCO LAU 2024 for Europe, the repo's outline geometry elsewhere), centroid of the largest piece, or a point on its surface when the centroid falls outside. 13,292 rows get a centre; one is held back (QA-581): `PT_310310`, where wr_0105 lists the whole municipality of Funchal under one parish's id whose land in LAU 2024 is mostly the Selvagens, 280 km south (near-miss: the first run put Funchal's centre there). 13 whole units land outside their region's drawn outline, 1 to 51 km, because the outline drops or simplifies them, not because the centre is wrong; listed in `wine_region_commune_centres_report.md`. Data only, fills only empty centres, and stops as a whole unless exactly the held back row stays empty; tested on a scratch Postgres with all 13,293 rows loaded (applies, a second run changes nothing, an unknown extra village stops it). On production 4 of 5 logged wines reach a region, 2 of those a village. `loadMyWineCountsByRegion` is replaced by `loadMyWinesMap`, from which the Wine regions globe's own ring now reads.
- **Restaurant bios as a starting value, NL first.** Product owner, 2026-11-29: "starting with the Netherlands, can we write a short bio on all the restaurants using text from their own website? When restaurants claim their page they can change it." Migration `20261102110000_add_venue_about_starting_values.sql` adds `venue_about_starting_values`, which holds about text we wrote from the venue's own site, with `source_url` and `read_on`. It has RLS, `anon` and `authenticated` may only read it, and only `service_role` writes. The migration also redefines `venue_about_current` so the venue's latest approved text still wins and ours shows only when there is none, with a new trailing `source` column. Shipped builds read `about_text` from that view, so no app change is needed. Tested on a throwaway Postgres 17 with stub tables: precedence (approved beats ours, pending does not), anon refused on insert, URL check. The load file `supabase/data/enrichment/nl_restaurant_bios/` holds 124 bios for the 144 NL restaurants; 20 are blank, with a reason for each, including three closures and three moves found on the sites. It ran on the same stub, and it refuses a rerun, a sentence break dash and an award word. Renumbered twice the same day: from `20261101950000`, which clashed with `20261101950000_add_explore_for_you.sql` on the Explore branch, then from `20261101960000`, which would have sorted before `20261101970000` to `20261102100000`, applied to production that day. A full local replay (`supabase start` on a scratch copy) of all 198 migrations, main's plus Explore's `20261101940000` to `20261101990000`, member lists' `20261102100000` and this one, applies cleanly, with RLS on and `anon` holding select but not insert. On that empty replay the load file refuses as it should (no NL restaurants to resolve). Extended the same day to the Mantelier Selection (product owner: "zorg je er gelijk voor dat alle restaurants die in de mantelier selection staan ook een korte toelichting krijgen"): 18 current members. The 15 in NL were already covered (12 written, 3 blank). Candeal, Chez Hugo and Ofício are in `selection_restaurant_bios.csv`, joined later the same day by the nine Amsterdam additions (rest_4228 to rest_4236), so that file holds 12 bios. Its load resolves on code and each row's own country. After the product owner clarified that only the sentence break dash is out ("you can use dashes, just not in the AI way"), ordinary hyphenation was put back in 41 bios (walk-in, 17th-century, non-alcoholic), and both loads' checks now flag only en and em dashes and spaced hyphens. Applied to production 2026-11-29 (product owner: "you have the go for the bio's"): the migration in a push whose dry run listed only it, ledger local and remote in agreement through `20261102110000`; then both loads, each one transaction with its checks passing. Checked after: 136 starting values (124 NL, 12 Selection); every NL restaurant with a text shows `source = 'starting_value'` (133, as none has an approved text of its own yet); 24 of the 27 current Selection restaurants show a bio, the three blank being Troef, Remouillage and Sushi Oodo, whose sites say nothing to write from; `anon` reads the table but cannot insert. Two more loads the same day, at the product owner's go ("Yes, load them"), each one transaction with its checks passing: `selection_restaurant_bios_2_load.sql` (3: InVINcible, Boon & de Koot, Wolf Atelier) and `selection_restaurant_bios_3_load.sql` (13 of the 16 Selection restaurants rest_4240 to rest_4255; Fismuler, Sala de Despiece and Cávala blank, their sites too thin). Production then held 152 starting values, and all 16 restaurants showed theirs. A fourth, `selection_restaurant_bios_4_load.sql` (4: Sushi Misaki, Tewatashi Sushi, Bar Berta, Louise Petit, rest_4256 to rest_4259), the same day on "Yes, load them": 156. A fifth, `selection_restaurant_bios_5_load.sql` (6: Album, Bar Bordell, Veranda, Blossem, Pikaar, Roze Gastro, rest_4260 to rest_4265), on 2026-11-30 on "Yes, load them": 162, all six read back.
- **Friend discovery.** Feedback the product owner passed on, 2026-11-29: "Vrienden zoeken… waar kan ik bijvoorbeeld jouw vrienden bekijken? Gemeenschappelijke vrienden bekijken… Of een tabje met misschien ken je deze persoon?" and "Waar zie ik jouw vrienden? … En waar kan ik bv zoeken tussen jouw vrienden?". Decided the same day: a full friend list is visible "Only their friends"; members who turned off being findable are "Never shown" to anyone not already their friend. A friend's profile shows "12 friends · 3 in common", each opening a list with search (over six members) and Add; a stranger's profile shows who you have in common by name; Find friends shows People you may know (friends of friends, most in common first) before you type. Migration `20261101910000_add_friend_discovery.sql`: `get_member_friends`, `get_mutual_friends`, `get_friend_suggestions`, all `SECURITY DEFINER`, never across a block, with `revoke execute ... from public, anon` in the same migration. Tested on a local replay of all migrations with eight members covering friend, friend of friend, hidden, blocked, declined and stranger; one ordering slip caught there (a member with no relationship sorted behind a declined one) and fixed before commit. Applied to production 2026-11-29 ("Yes, apply all three"), together with `20261101920000` and `20261101930000` in one ordered push; `anon` holds execute on none of the three functions, `authenticated` on all.
- **About you on profiles.** Feedback, 2026-11-29: "Stukje over wie jij bent? Waarom je op deze app zit… Evt functie/beroep? … Interesses?"; decided: all four fields, visible to "Every member" (the Instagram handle's rule). Edit profile gains Occupation (60), Bio (160), I'm here for and Interests (fixed lists, keys in the database, labels in the app); shown under the name on friend and non friend profiles and on your own Profile tab. Migration `20261101920000_add_profile_about.sql`: `profiles.bio`, `occupation`, `here_for`, `interests` with length and key checks and column grants, and `get_member_about`, `SECURITY DEFINER`, anon revoked. Tested on the same replay: unknown keys and a 161 character bio refused, another member's row untouched, hidden and blocked members return nothing. Applied to production 2026-11-29 with the above: the four checks present, `anon` without execute on `get_member_about` or select on `bio`. `supabase migration list --linked` local and remote in agreement through `20261101930000`.
- **Instagram on member profiles.** Feedback the product owner passed on, 2026-11-29: "Laat mensen een connectie maken met instagram / een Instagram link plaatsen naar eigen profiel"; who may see it: "Every member". An optional Instagram field in Edit profile (takes `@name`, `name` or a profile link, stored as the bare lower-case handle); the handle shows as a link under the name on a friend's profile and on a non-friend's profile, and as an Instagram button on each row of the friends list. Migration `20261101900000_add_profile_instagram.sql` adds `profiles.instagram_handle` (format check, column grants) and `get_member_instagram(uuid[])`, `SECURITY DEFINER`, which returns a handle to every member who may see that profile by the same rule as `get_profile_identity` (discoverable, friend or pending request, never across a block); `profiles` itself stays own-row only. `revoke execute ... from public, anon` in the same migration. Tested on a local replay of all migrations. Applied to production 2026-11-29 ("Yes, apply it"): column, format check and grants present, `anon` holds neither execute on the function nor select on the column, `authenticated` holds both; no handles set yet; `supabase migration list --linked` local and remote in agreement through `20261101900000`. The app reads nothing new on a server without it (the RPC's PGRST202 returns no handles).
- **A social layer in Explore, and friends' photos on venue pages.** Tester feedback, 2026-11-29: "Wat ontdekken andere gebruikers? Waar zijn mijn vrienden geweest? Welke restaurants bevelen zij aan? … Welke mensen hebben dezelfde smaak?", "een social component terugzien in Explore is een must", and "Kunnen we afbeeldingen gebruiken van gebruikers die reviews doen… dat wanneer je foto's beschikbaar stelt voor vrienden dat vrienden die foto's ook zien als ze naar een restaurant gaan?". Product owner decisions the same day: members who are not your friends appear only as anonymous totals, never by name ("Anonymous totals"); the social part goes as sections inside the existing Explore feed, hidden when empty ("Sections in the feed"). Branch `claude/infallible-greider-074ae0`, not merged. Migration **applied to production 2026-11-29** (product owner: "Yes, apply it").
  - **Venue pages**: "From your friends" on Restaurant and Hotel Detail, under Personal photos: photos friends took on visits or stays they marked `friends`, each labelled with the friend's name; a photo opens full screen, the name opens that friend's visit or stay. No new permission (`visits_read`, `photos_read` and the `visit_photos_read_friends` storage policy already allow exactly this), and the visit query also filters on `visibility = 'friends'` itself. Members' photos stay in their own section, never in the venue's gallery, cover or card photo. Left out of the manager's preview like the other personal state. Nothing at all, divider included, without photos.
  - **Explore**: sections in the discovery feed, each rendering nothing until it has something to show. "From your friends" (below What's On): each friend's latest visit per place from the past year, newest first, at most two per friend, with the visit's own cover photo where it has one; opens the friend's visit. "Your friends' favourites": places a friend scored 8.5 or higher (the rule Community's "Loved by your friends" already uses) that you haven't been to, shown as "Loved by Anna & Bas", never a score. "Popular with members": anonymous totals, "5 members have been".
  - **Migration** `20261101940000_add_popular_with_members.sql`: `get_popular_with_members(integer)`, `SECURITY DEFINER`, `search_path = ''`, `revoke execute ... from public, anon` in the same file. Counts only visits marked `friends` (private visits never, not even as a number), never the caller's own, one member once per place, in the last 365 days, open restaurants and hotels only, and only where at least 3 distinct other members have been. Returns venue type, venue id and the count; nothing about any member. Before the migration is applied the app gets PGRST202 and shows no section. Applied to production 2026-11-29 from a copy of `supabase/` that also held `20261101910000`, `20261101920000` (friend discovery) and `20261101930000` (stamp rules), already on production but not on this branch, so the dry run listed this one file only. On production afterwards: `SECURITY DEFINER`, `search_path` empty, `has_function_privilege` false for `anon` and `public`, true for `authenticated`; 2 places meet the threshold today. `supabase migration list --linked` from that copy: 192 rows, local and remote in agreement through `20261101940000`.
  - **Checked** on a local replay of every migration (method in `docs/Engineering/NEW_MACHINE_SETUP.md` §4; 3 strangers shown as 3; 2 shared plus 3 private hidden; 2 strangers plus the viewer's own visit hidden; a friend, a hidden member, a blocked member and a stranger counted as 4 with no name; one member's three visits hidden; a visit older than a year and a closed restaurant hidden; a hotel counted; limit respected; no `sub` returns nothing; `anon` refused with permission denied; `has_function_privilege` false for `anon` and `public`, true for `authenticated`). Also on the replay: the viewer reads a friend's `friends` visit and its photo, not the friend's private visit or a stranger's visit. Widget tests for the photo strip and all four sections (empty, names, taps, no score, no member name, text scale 1.0, 1.6 and 2.0). Analyze clean, all tests passing. Not seen on a device or against real data.
  - **Friends with your taste**, friends only. "People with your taste" as asked would name members who are not your friends, which "Anonymous totals" rules out; the product owner chose a friends only version instead, 2026-11-29 ("Let's do a friends only version"). Up to three friends whose visits shared with friends overlap most with the places you have been, at least 3 places in common, as rows in one ivory card ("6 places in common"); tapping opens the friend's profile. Worked out on the device from what Explore already loads; no server change. PRODUCT_RULES allows ranking among friends.
  - Product owner, 2026-11-29, on who counts in "Popular with members": members who turned off being findable, and members you blocked, still count in the anonymous totals ("yes for 3 that's acceptable"). They are never named.
- **Explore made personal.** Tester feedback, 2026-11-29: "Wat maakt het persoonlijk? Denk goed aan hoe TikTok inspeelt op de behoefte van de gebruiker.. ze schotelen enkel content voor die men interessant vindt- op basis van algoritmes. Dus: Meer persoonlijke aanbevelingen. Op dit moment voelt Explore vrij algemeen. Iedereen krijgt dezelfde soort presentatie te zien. Ik zou het interessant vinden wanneer de app steeds persoonlijker wordt op basis van: Restaurants die je opslaat. Keuken/zaken die je interessant vindt. Mensen die je volgt… Bestemmingen waar je naartoe reist… Restaurants die je eerder hebt bezocht... blijft deze persoon enkel in NL of reist deze persoon wekelijks/maandelijks…". Product owner choices the same day: reorder the existing feed rather than add a section ("Reorder everything"), rank on the server, one quiet reason per card, upcoming trips first and then habits. Branch `claude/infallible-greider-074ae0`, not merged. `20261101950000` **applied to production 2026-11-29** (product owner: "Yes, apply it"); its speed fix `20261101970000` **applied 2026-11-29** too.
  - **Migration** `20261101950000_add_explore_for_you.sql`: `get_explore_for_you_restaurants(integer, uuid[])` and `get_explore_for_you_hotels(integer, uuid[])`, `SECURITY INVOKER`, `search_path = ''`, execute revoked from `public, anon`. They run as the member, so RLS decides every row, and they read only the member's own visits (private ones too, they are the member's own), saved places, followed restaurants, trips they own or accepted, and About you interests, plus the catalogue. Signals, strongest first: a destination city of an upcoming trip within a year (by `city_id`, never by name), else its country; a cuisine family shared with a restaurant the member scored 8.5 or more; cuisine families they keep choosing (visited, saved, followed); for members who mostly stay in one country (3 or more visits, under a quarter abroad) that country; for members who travel, countries they went back to. `fine_dining` in interests weighs stars a little more. Never recommends a place the member has been to or saved. A pending trip invite never counts. A second mode scores a given list of ids, to reorder a rail the app already has. Reasons come back as kind, reference and date; the app writes the copy.
  - **App**: Worth the Journey and Stay a Little Longer put the member's own picks first, then the editorial selection; Mantelier's latest is reordered for the member. Each personal card carries one quiet line in forest green italic ("For your trip to Lisbon in March", "Like Boury, which you loved", "Japanese, as you often choose", "Close to home", "In France, where you often travel"); the rail grows by one line only when a card has one. What's On keeps its own event ranking (Step 8A) and Fresh Finds its chronology. A member with no signals, or a server without the migration (PGRST202), sees exactly the editorial feed.
  - **Checked** on a local replay of every migration with the merged history: a homebody with a loved Japanese restaurant, a saved place, a private visit, a Lisbon trip, an old trip and a pending invite to Japan gets Lisbon (trip city) first, then Porto (trip country), then Japanese places "like" the loved one, then French ("as you often choose"), never a visited or saved place and never the pending trip as a reason; hotels: Lisbon by trip, the Netherlands as home; a traveller gets France as a country they return to; a member with no signals gets nothing; another member's visits never change a result; reorder mode keeps unmatched ids with no reason; anon refused; `has_function_privilege` false for `anon` and `public`. Tests for the reason copy (no dashes), the merge and reorder helpers, and the cards with a reason at text scale 1.0, 1.6 and 2.0. Analyze clean, all 3250 tests passing. Not seen on a device or against real data.
  - **Applied** `20261101950000` from a copy of this branch's `supabase/` (the dry run listed only that file): both functions present, `SECURITY INVOKER`, `search_path` empty, `has_function_privilege` false for `anon` and `public`, true for `authenticated`; `supabase migration list --linked` 193 rows, local and remote in agreement through `20261101950000`.
  - **Fixed (near-miss)**: timed on production right after the apply, as a made-up member id so no member's data was read, `get_explore_for_you_restaurants(8)` took 54.8 s (hotels 0.14 s). It read `restaurants_full`, which builds photos, hotel links, awards and cuisines for every row, across the whole catalogue and again inside per-row subqueries; the local replay's dozen restaurants could never show it. No build calls the function yet, so no member waited on it. `20261101970000_speed_up_explore_for_you_restaurants.sql` (first named `20261101960000`, renumbered before any apply: `claude/nl-restaurant-bios` already holds that number) replaces the body only (same signature, scoring, reasons and order) with the base tables, cuisine families worked out once, and joins instead of per-row lookups. Proved on a local replay by loading the original body under another name and comparing both, row by row in order, for four members and both modes: identical. Timed on production as a temporary session-only function, same made-up member: 0.11 s. Lesson: time a new ranking query against production's catalogue (read-only, as a temporary function) before the apply, not after. **Applied** 2026-11-29 (product owner: "Yes, apply all three"): on production, as the same made-up member, 0.42 s on a cold first run, then 0.10 s and 0.095 s.
- **Social proof: friends' recommendations, Most saved by members, and a venue's signature dish.** Tester feedback, 2026-11-29: "Sociale bewijskracht. Michelin, World's 50 Best en Gault&Millau zijn mooie uitgangspunten voor een gecureerd aanbod. MAAR > ik wil ook weten waarom een plek bijzonder is volgens andere mensen (daarvoor is deze app toch?) Bijvoorbeeld: Aanbevolen door iemand die ik volg, met een persoonlijke boodschap daaronder. Favoriet gerecht van een bepaalde chef… met misschien ook een maak het thuis editie… as simple as it can be. Recent bezocht door leden van Mantelier…. Meest opgeslagen restaurants binnen de community… en waarom? Wat maakt deze restaurants uniek? Een aanbeveling van iemand met een vergelijkbare smaak kan soms veel waardevoller zijn dan een officiële beoordeling… want ja anders zoek ik wel op de michelin guide ed". Product owner choices the same day: a recommendation is seen by friends by name and by everyone else only as a count ("Friends, plus a count"); it shows on the venue page and in Explore; "Most saved by members" with a why line that only ever comes from a friend's note or the venue's own about text; the signature dish as the smallest version, text only, reviewed. "Recently visited by members" is the existing "Popular with members". "Someone with similar taste" is the existing "Friends with your taste". Branch `claude/infallible-greider-074ae0`, not merged. `20261101980000` and `20261101990000` **applied to production 2026-11-29** (product owner: "Yes, apply all three").
  - **Recommendations** (`20261101980000_add_venue_recommendations_and_most_saved.sql`): `venue_recommendations`, one note of up to 200 characters per member per restaurant or hotel, insertable only for a place the member has a visit to; readable by the writer and accepted friends (`is_friend`, so never across a block); writes own only; no `anon` access. `get_venue_recommendation_count(text, uuid)`, `SECURITY DEFINER`, counts members other than the caller, NULL under 3. On Restaurant and Hotel Detail, under the friends' photos: "Recommended by your friends" with up to three notes in quotes and each friend's face and name ("And 1 more friend" beyond), "12 members recommend it" for everyone else, and, once the member has been, "Recommend it to your friends" opening a short editor ("Your friends see your words and your name. Other members only see how many people recommend it."), with Edit and "Remove my recommendation". Left out of the manager's preview. In Explore, "Your friends' favourites" shows a friend's note in place of "Loved by …" ("Anna: “Order the eel.”"), and a place a friend recommended joins the list even without a high score, unless the viewer has been.
  - **Most saved by members** (same migration): `get_most_saved_by_members(integer)`, `SECURITY DEFINER`, open venues at least 3 other members currently have on their wishlist, the count only. A rail in Explore after "Popular with members": "8 members saved it", and under it a friend's note when there is one, else the first sentence of the venue's own approved about text, else nothing.
  - **Signature dish** (`20261101990000_add_venue_signature_dish.sql`), venue-supplied and reviewed, copying the venue team's shape: `venue_signature_dish_submissions` (dish name up to 80, story up to 400, optional home version up to 1500, restaurants and hotels), insert only by an active venue manager and only as pending, column grants, `venue_signature_dish_current`, `remove_venue_signature_dish` (manager, no review), `admin_approve_venue_signature_dish` / `admin_reject_venue_signature_dish` (`is_admin()`, reviewer recorded). `get_review_queue` is dropped and recreated from its latest definition (`20261101780000`) with a `venue_signature_dish` branch and three columns at the end, generated from that file's text so nothing else moved. App: a "Signature dish" row on the venue landing page with its own screen (name, story, "Make it at home (optional)", status and the reviewer's note), "Preview my page" shows a pending dish, the review queue shows it under Profiles with a page preview, and the venue page shows "Signature dish" with the dish, its story and, when written, "Make it at home" opening the home version. As with the team: no in-app notification to the manager on a decision and no admin email (`notify-venue-submission` knows three submission types and would refuse a fourth), and no photo yet.
  - **Checked** on a local replay of every migration: the viewer reads only their friend's note, never a stranger's or a blocked member's; the count is 5 for the viewer and for a stranger, NULL with fewer than 3; a note without a visit, or written as someone else, is refused; most saved shows a place 4 others saved, hides one only 2 others saved (plus the viewer's own) and a closed one; a non-manager's dish is refused, a manager's goes in as pending, one inserted as approved is refused (column grants); approving needs an admin with two-step sign-in (a password-only admin is refused); the approved dish is readable by `anon`; the regenerated queue returns an about text and a claim in their own columns next to the dish; `anon` is refused the recommendations table and both count functions; `has_function_privilege` false for `anon` and `public` on all six new or recreated functions. Widget and unit tests for the recommendations block, notes in favourites, Most saved (text scale 1.0, 1.6, 2.0), the dish section and its home version, the review item, and the manager's editor. Analyze clean, all 3271 tests passing. Not seen on a device or against real data.
  - **Applied** together with `20261101970000` from a copy of this branch's `supabase/`; the dry run listed exactly the three files. Before it, production's `get_review_queue` was compared with `20261101780000`'s text, the definition `20261101990000` rebuilds from: same columns, same 12 `union all`, same body hash with whitespace collapsed, so the drop and recreate lost nothing made outside the migrations. On production afterwards: every new or recreated function has no execute for `anon` or `public` and execute for `authenticated`; both new tables have RLS on (4 and 3 policies) and no `anon` select or insert; `anon` reads an approved dish through `venue_signature_dish_current` but not who submitted it; members cannot write a dish's status. `supabase migration list --linked`: 196 rows, local and remote in agreement through `20261101990000`. Near-miss on the way: the dry run seemed to leave out `20261101980000`, because the output filter used to hide the CLI's update notice ("We recommend…") also hid lines containing "recommend", the migration's own name; rerun with a narrower filter, all three were listed. Don't filter CLI output on a word a file name can contain.
  - Not built: reporting a recommendation (`content_reports` has no type for it yet), photos with a dish, and notifications for a dish decision.

### Changed
- **Stamps only for starred and World's 50 Best restaurants.** Product owner, 2026-11-29: "Voor restaurants die niet in de world 50 best zitten en of geen michelin ster hebben krijg je geen stempel in je paspoort. We moeten wel een manier vinden om makkelijk alle restaurants die iemand bezocht heeft terug te vinden." Decided the same day: judged at the visit; hotels, events, journeys and wine estates unchanged; a Visited list in the Passport; the booklet shows all years. Migration `20261101930000_add_visit_earns_stamp.sql` adds `earns_stamp(visits)`, a computed column (not `SECURITY DEFINER`, anon revoked): a restaurant visit earns a stamp with `stars_at_visit >= 1`, or on World's 50 Best (1 to 100) in the visit's year or the year before (the list comes out mid year), or in its hall of fame by then; every hotel stay does. Tested on a local replay with eight visits covering each edge. The app selects `earns_stamp` once the server has it (probed once per run) and otherwise keeps every stamp, so a build can ship before the migration. The booklet and friends' booklets keep only stamps; a friend's "N STAMPS" counts stamps, not visits; a saved visit without a stamp gets a short note instead of the ceremony. New Visited screen above the booklet: every restaurant and hotel, one row per place, all years, searchable, with stamp counts. Applied to production 2026-11-29 ("Yes, apply all three"), after `20261101910000` and `20261101920000` in one ordered push; `anon` cannot execute `earns_stamp`. On production 65 of 74 restaurant visits keep their stamp; seven of the nine without are Selection restaurants, as intended, and two are Spectrum visits (QA-579, below). Ledger local and remote in agreement through `20261101930000`. Known limits: `stars_at_visit` of a back dated visit is still the restaurant's stars when it was logged (`20261101450000`, pending product decision); the website account pages (`site-next`) still stamp every visit. And QA-579: two Spectrum visits (2023, 2024) lost their stamp because they were logged after Spectrum lost its stars and `award_history` for it starts at the 2025 guide; nothing was inferred.

### Fixed
- **Visits before 2022 seemed impossible to add.** Feedback, 2026-11-29: "lukt het mij niet om bezoeken voor 2022 toe te voegen". The date picker allowed twenty years back, but the booklet silently dropped everything older than five calendar years, so an older visit vanished after saving. The cut off is gone ("Show all years"). A test that asserted the old cut off (no ceremony for a ten year old visit) now asserts the new rule instead, a visit without a stamp gets the note, not the ceremony; it had hung the suite rather than failing, because the ceremony it no longer expected waited forever.

---

## v1.11.0 (53) — 2026-11-27

Tag the friends you dined with, Chapeau on friends' visits, challenges and standings among friends, terracotta as the accent colour, and wine estate classifications for Benelux and Bordeaux (data only, read by 1.10.0 already). Product owner, 2026-11-27: "kan je een nieuwe build maken? ik wil dit straks allemaal bekijken in de app". Built from main `7661a43`; analyze clean, all tests passing; `MAPTILER_KEY` present in the archiving checkout's `.env`, target `lib/main.dart`. Schema diff for the version bump (method in `docs/Engineering/NEW_MACHINE_SETUP.md` §4), production against a fresh replay of all 187 migrations: the CLI dump differs only in the known `EXTRACT(day ...)` quoting of `wishlist_planned_month_check`; storage and auth differ only in three platform triggers on `storage.buckets` (`protect_active_lifecycle_states`, `wake_lifecycle_on_policy_write`, `wake_lifecycle_on_versioning_enable`) that production's newer storage service creates. No drift. Ledger local and remote in agreement through `20261101890000`.

### Added
- **Chapeau** (product owner, 2026-11-27: "ook kunnen applaudiceren op bezoeken aan hotels, restaurants, events en andere venues van je vrienden", then "doe maar Chapeau"). Migration `20261101860000_add_chapeau.sql`, tested on the local replay, **applied to production 2026-11-27**. One Chapeau per person per friend's visit, stay or event stamp (`chapeaus`), given and taken back through `give_chapeau` and `take_back_chapeau`, which check the item is one the giver may see and not their own; `get_chapeaus` returns counts, whether you gave one and up to three names. The owner gets one `chapeau_received` notification per item while unread (a new one moves it to the top; the last one taken back removes it), no push. Readers `get_notifications_v9` and `get_unread_notification_count_v9`; v8 and older filter the type out. In the app a small top hat under each visit, stay and event stamp in Friends' Activity ("Chapeau from Anouk and 2 others", light terracotta once you gave one), and the notification ("And 2 others: Chapeau for your evening at Tacite.").
- **Challenges and standings among friends** (product owner, 2026-11-27: "Ik wil dat er vaste doelen komen en dat je in een mooi overzicht kan zien waar jij en je vrienden staan op de ranglijst", "iedereen doet automatisch mee, prive bezoeken tellen niet mee. En ja eens met 3", and "kunnen we ergens ranglijsten maken tussen vrienden met sterren restaurants bezocht, world 50 best restaurants bezocht? Mantelier selection bezocht?"). Migration `20261101870000_add_challenges_and_standings.sql`, tested on the local replay, **applied to production 2026-11-27**. Pushed from a copy of `supabase/` without the two wine estate migrations still awaiting their own apply (`20261101790000`, `20261101800000`); after it, `supabase migration list --linked` differs only in those two. On production: no new function executable by `anon`, the internal helpers not executable by `authenticated` either, RLS on `visit_companions`, `chapeaus` and `challenges`, no `anon` select on them, the three challenges seeded, three open three-star restaurants in the Benelux. `challenges` holds Mantelier's fixed challenges (no member writes); three to start: Three stars this month (monthly), Five countries this year (yearly), Every three-star in the Benelux (open, target the current count, 3 today). Progress is computed on read from dated visits shared with friends only, the same place once per period; `get_challenge_ranking` ranks you and your accepted friends (done first, by the day it was done, then progress); `get_friend_standings` gives all-time counts of starred restaurants (stars at the visit), restaurants on the current World's 50 Best list and restaurants in the Mantelier Selection. In the app a Challenges section in Community, Friends (your ring and place per challenge, and "Standings among friends"), and a Challenges screen with each challenge's ring and top three, a full ranking, and the standings with Stars, 50 Best and Selection.
  - Checked on the local replay: Chapeau refused on your own item and from a stranger, bundled into one notification, gone when taken back, hidden from v8; a private visit not counted in a challenge or a standing, a stranger not on the ranking, a completed challenge dated by the visit that completed it; anon has no execute on any new function, and the internal helpers no execute for members either. Analyze clean, all tests passing. The Challenges screen was rendered with sample data; not seen on a device against real data, which needs the migrations.
- **Tag the friends you dined with** (product owner, 2026-11-27: "kunnen we ook als je ergens gegeten hebt vrienden hier toevoegen? Dat je dan ook in de feed van vrienden ziet wanneer er vrienden van je samen gegeten hebben", and "stel ik ga eten met Pieter en Pieter is niet bevriend met mijn andere vrienden dat mijn andere vrienden wel kunnen zien dat ik met Pieter ben gaan eten"; design approved: "bovenstaande is top en mag je bouwen"). Migration `20261101850000_add_visit_companions.sql`, tested on a local replay of every migration, **applied to production 2026-11-27** (product owner: "Yes, apply all"); `send-push` **deployed** the same day from `claude/visit-companions` (answers 401 without the webhook secret).
  - **Database**: `visit_companions` (one row per friend on a visit, pending, accepted or declined, and the friend's own copy), readable directly only by the two people on it. Every write is a security definer function: `set_visit_companions` (owner only, accepted friends only, at most 12, never on a shared copy), `respond_to_visit_tag` (accept with or without a copy in the Passport, or decline; a copy is made like an invite link's, linked by `shared_from_visit_id` so the date follows the original), `remove_visit_tag` (either side; a copy stays the friend's), `get_visit_companions` (accepted companions for everyone who may read the visit, including members who don't know the companion; every tag for the owner; nobody across a block). Ending a friendship drops tags still pending. New notification types `visit_tag_received` (pushed, on the friends toggle) and `visit_tag_accepted`; readers `get_notifications_v8` and `get_unread_notification_count_v8`, with v7 and older filtering both types out so 1.10.0 never sees them. All new functions revoked from `public, anon`.
  - **App**: "Who were you with?" on the visit sheet and on Visit Detail (the invite link card stays, now for "Not on Mantelier yet?"); a friend picker; the tag in Notifications with "I was there" (Add to my Passport, or Yes, but not in my Passport) and "Not me"; "With Pieter" on a friend's visit; in Friends' Activity one row per shared dinner: "Kylan and Pieter dined together at Tacite" when the viewer knows both, "Kylan dined with Pieter at Tacite" otherwise, the companion's own copy folded into it.
  - Checked: the scenario on the local replay (tagging a stranger refused, nothing visible before the friend answers, a friend of the owner who doesn't know the companion sees them after, a stranger and a private visit show nothing, the copy follows a date change, unfriending drops pending tags, a removed tag keeps the friend's copy, v7 shows no tag rows, anon has no execute on any new function); `send-push` tests 29/29; analyze clean, 3195 tests. In the simulator against production (without the migration): the field and the friend picker on Visit Detail. Not seen on a device: the full tag and accept round trip, which needs the migration.
  - Not in this version: tags on undated visits and on Stay Detail's own screen (stays can be tagged from the visit sheet), and reporting a tag.

### Changed
- **Wine estates batches 3 and 4 applied to production 2026-11-27: 238 estates and the Bordeaux classifications** (product owner: "Yes, apply both", after 1.10.0 (52), which searches estates on the server, went live in the App Store). Production now holds 340 estates (was 102) and 154 recognitions on 153 estates; the Guides screen of 1.10.0 and later shows the Bordeaux Classifications card with four lists (1855 Médoc 58, Sauternes and Barsac 23, Graves 14, Saint-Émilion 59). QA-550 to QA-562 added to `qa_issues.csv`.
  - **Migrations renumbered twice before applying.** `20261101790000_add_vineyard_official_register_reason.sql` became `20261101880000_...` and `20261101800000_add_vineyard_recognitions.sql` became `20261101890000_...`. First `20261101810000` (website sign ins) reached production, so they moved to 820000 and 830000; then, between the dry run and the push, `20261101850000` to `20261101870000` (visit companions, Chapeau, challenges) were applied from another session, and `supabase db push` refused with "Remote migration versions not found in local migrations directory". Neither file qualifies as an in between backfill, so both moved after the highest again; none of the three new migrations touches estates. Near-miss worth keeping: with several sessions applying migrations on the same day, the number chosen at dry-run time can be stale by the push. Check the remote ledger right before pushing, not only at the start.
  - **Dry run** on a scratch stack replayed from every migration up to 20261101830000, loaded with production's estate data exported the same day (identical to the 2026-11-25 export): batch 3 then batch 4 gave 340 estates, 154 recognitions, Haut-Brion on both its lists, and a second run of either batch refused. `supabase db push --linked --dry-run` then listed only the two vineyard migrations.
  - **Applied** by `supabase db push --linked` from a scratch copy of `supabase/` equal to this branch's, then `prepared_batch03.sql` and `prepared_batch04.sql` with `supabase db query --linked --file`.
  - **Checked on production after:** 195 estates after batch 3 (93 `official_register`), 340 after batch 4 (highest code vine_0351), 207 with a village, none with an empty `search_text`. `vineyard_recognitions`: RLS on, one policy, grants select only to `anon` and `authenticated`; with the public key a read returns all 154 rows and an insert is refused (401). No SECURITY DEFINER function with "vineyard" in its name is executable by `anon` (`has_function_privilege`); these migrations create no function. `vineyards_full` returns the class for Lafite Rothschild (Pauillac, Premier Cru) and `search_vineyards('leoville poyferre')` finds Château Léoville Poyferré. **Ledger: local and remote in agreement, 187 migrations ending at `20261101890000`.**

### Changed
- **Terracotta becomes the accent; gold goes back to stars and Keys** (product owner, 2026-11-25: "Ja terracotta is het beste", after a private board comparing claret, ink, plum and six terracottas on twelve screens, then terracotta and brick side by side; build approved with "Yes, build it"). New tokens in `AppColors`: `terracotta` #9E4F35 (5.2:1 on the background as text), `terracottaOnDark` #D9967C (5.4:1 on deep green), `terracottaTint`, `terracottaAlpha10`, `terracottaBorder60`; `accent` now points at terracotta.
  - **Theme** (`AppTheme.mantelier`, the one `app.dart` uses): `primary` was gold, so every Material default (focus, progress, text selection, plain text buttons) was gold. Primary is now deep green so nothing turns into a terracotta fill by accident; `secondary` is terracotta; the focused field border and a selected chip are terracotta.
  - **Terracotta, for what the member does or chooses**: selected venue type, year and country filters, the rating dialog (slider, chosen option, button), the active tab underline (`CsEditorialTabs`, and the light variant on green in `CsEditorialTabBar`), focused `CsTextField`/`CsSearchField`, Add photos and its links, Retry, the link in Plan a dinner.
  - **Deep green or ivory, for loading**: the loaders on Profile, Events and photo tiles, and pull to refresh on Profile and Events. A spinner is not a choice.
  - **Neutral, for decoration**: the venue host welcome screen's eyebrows and icons, the venue team placeholder initials, the trip map date line, a friend's avatar ring, and empty avatar backgrounds (forest green instead of deep gold).
  - **Unchanged gold**: MICHELIN stars and Keys, award icons and World's 50 Best lines, the Add places award label, and the whole Passport (cover, stamp inks, guilloche, stats). Ornament dividers, the invitation card border and the venue image fallback keep their brass: printed ornament, not an accent. Wine keeps claret.
  - **More terracotta, second step** (product owner, 2026-11-25: "willen we niet iets meer terracotta laten zien?", then "stel we doen dit allemaal, kan je dat in de simulator laten zien?"): a chosen Going or Interested is a terracotta pill (`EventIntentControls`); Following is a terracotta pill with ivory text (`FollowToggleButton`); a selected `CsFilterChip` is terracotta on light and light terracotta on green. The follow button test updated to the new colours. The active tab icon in `FloatingNavBar` was tried in light terracotta and kept ivory (product owner: "alles doen behalve de actieve tab onderin"). Seen in the simulator: the guide's All chip, Following on ABAC and Interested on an event, both switched back off afterwards.
  - Analyze clean, 3189 tests passing. Checked in the simulator: Explore, News, Passport, the MICHELIN guide list with gold stars, and the country search sheet with its terracotta focus border. Not looked at on device: the rating dialog, photo upload and the venue host welcome screen.

---

## v1.10.0 (52) — 2026-11-25

1.10.0 (51) plus claiming a venue at sign up (the Link your venue line when the Passport is issued, a three page explainer, How claiming works kept reachable from Profile), claiming and managing wine estates (migration `20261101780000`, applied), wine estate classifications shown on estate pages (the code reads `vineyard_recognitions`, still empty until migration `20261101800000` and batch 4 are approved), and the Studio website tab (Studio only, no app change). Product owner, 2026-11-25: "51 is not in review, it's only visible to me through test flight"; 52 replaces it before review. The website part of claiming (`claude/venue-claim-website`) goes live once this build is in the App Store. Built from main `e6e2edc`: analyze clean, 3189 tests passing; `MAPTILER_KEY` present in the archiving checkout's `.env`, target `lib/main.dart`. No schema diff: the version stays 1.10.0, diffed for 51 the same day; since then `20261101780000` and `20261101810000` were applied, each checked on its own, and `20261101790000` and `20261101800000` are prepared, not applied.

### Added
- **Studio: a Website tab with mantelier.app's visitors** (product owner, 2026-11-25: "de web analytics staat aan op cloudflare, maar de taal is best technisch. Kunnen we wat we op cloudflare zien niet naar het dashboard halen van mij in mantelier studio?"; plan https://claude.ai/artifact/JumVvtZWi8RNevSQKYDp2w approved: "Ja helemaal goed en eens met het plan, ja graag voor 2 en ja graag voor 3"). Built on `claude/studio-website`, merged to main as PR #18 (`4f9d2d2`).
  - **Studio** (`studio/index.html`, `studio/studio.js`, new `studio/website.js`): a fourth tab, Website, with the same period picker. Visits (and the change on the period before), pages opened, went to the App Store, members signed in; visits per day; most visited pages; how visitors found us; countries; devices. Cloudflare's words become plain ones: page views are "Pages opened", an empty referrer is "Typed in or bookmarked", mobile and desktop are Phone and Computer, paths get page names. It says plainly that visits are not people. Without the Cloudflare key, or when Cloudflare doesn't answer, the tab says so and still shows the sign-ins. `website.js` is served no-cache like `studio.js`; `scripts/deploy-studio.sh` leaves `*.test.js` out of the upload.
  - **Edge Function `studio-web-analytics`** (new, `verify_jwt = true`): Studio calls it with the admin's own session. It first calls `admin_studio_website_report` as that user, so aal2 and `is_admin()` decide before Cloudflare is asked anything. Then Cloudflare's GraphQL Analytics API, `rumPageloadEventsAdaptiveGroups`, for `mantelier.app` and `www.mantelier.app` only, known bots out. Cloudflare's own settings node says how long one query may span and how far back it keeps data; the period is split into windows that fit (at most 24 per load, inside Cloudflare's 300 queries per 5 minutes), and history Cloudflare no longer keeps is reported to Studio as "keeps visits from …", never filled in. Answers are kept in memory for 5 minutes. No table: Studio reads live. Secrets it needs, set by the product owner, never in the repository: `CLOUDFLARE_ANALYTICS_TOKEN` (Account > Account Analytics > Read) and `CLOUDFLARE_ACCOUNT_ID`.
  - **Went to the App Store**: Cloudflare counts page loads, never clicks to another site, so every App Store button on the site (`AppCta`, the invite page `/i`, `journey.html`, `venue-guide.html`) now goes to a new `/app-store` page (`site-next/src/pages/app-store.astro`) that sends the visitor on to Apple once the page and Cloudflare's beacon have loaded (meta refresh after 2 seconds without script, and a link). Its page view is the count; it is left out of "Most visited pages". `APP_STORE_LINK` in `config.ts`. Nothing new is recorded, and the privacy policy's "which pages are opened" already covers it.
  - **Members signed in on the website**: new migration `20261101810000_add_website_sign_ins.sql`, **not applied**. Table `website_sign_ins` (member, time), RLS on, self-attributed insert only with no backdating, no read for any client role, cascading from `profiles`. `admin_studio_website_report(p_days)` (SECURITY DEFINER, aal2 then `is_admin()`, `revoke execute ... from public, anon`) returns members signed in, sign-ins, and members signed in the period before. `prune_website_sign_ins()` (SECURITY DEFINER, revoked from public, anon and authenticated) keeps 24 months like every other usage table, rolling older months into `usage_monthly_totals` without a user id; pg_cron runs it on the 2nd at 03:20 UTC. The site records one row when a sign-in completes (`recordWebsiteSignIn`, best effort, at most 1.5 seconds), whatever the way in; an already signed-in visit records nothing. Until the migration is applied the insert fails quietly and sign-in works as before.
  - **Privacy policy** (`site-next/public/privacy.html`, last updated 25 November 2026): one sentence under "When you visit this website" that signing in on the website is recorded, linked to the account, and is a usage record; the retention line names it under the 24 months. **This must be live before the migration is applied.**
  - **Live, 2026-11-25, in this order, each on the product owner's yes** ("ja doe maar", then "Yes, go ahead" for the rest):
    - PR #18 merged to main; mantelier.app redeployed with the privacy sentence and `/app-store` (checked live before anything else).
    - **Migration `20261101810000_add_website_sign_ins.sql` applied to production** by `supabase db push --linked` from a copy of `supabase/` without the prepared, unapproved `20261101790000` and `20261101800000`; the dry run listed only `20261101810000`. Checked on production after: `anon` has no execute on `admin_studio_website_report` or `prune_website_sign_ins`, `authenticated` has execute only on the report, `anon` has no insert or select on `website_sign_ins`, RLS is on, the cron job `prune-website-sign-ins` exists. **Ledger: local and remote in agreement, ending at `20261101810000`** (main's own copy still holds `20261101790000` and `20261101800000` unapplied).
    - **Edge Function `studio-web-analytics` deployed**, then once more with a fix (`96cba5f`): a caller with only the public key got `502` with the database's "permission denied" text; it now gets `403 not_admin`, and no database text reaches a reply. Checked live: no Authorization header gives 401 from the gateway, the public key gives 403, and neither reaches Cloudflare.
    - **Studio deployed** with `scripts/deploy-studio.sh` at `96cba5f`; studio.mantelier.app has the Website tab and serves `website.js`; `website.test.js` was not uploaded.
  - **Cloudflare Web Analytics was set to "Enable, excluding visitor data in the EU"** for mantelier.app (found 2026-11-25 in the dashboard; created about three months earlier), so no visitor from the EU got the beacon and Cloudflare saw 5 visits in 24 hours. Switched to **Enable** on the product owner's yes ("Yes, count EU visitors"); the privacy policy already covers it. Afterwards the beacon appeared in one fetch at 12:37 and in none of the checks over the next fifteen minutes.
  - **The Cloudflare snippet, installed by hand** (product owner, 2026-11-25: "Yes, add the snippet"). Cloudflare's automatic setup never reliably reached the pages the `mantelier` Pages project serves, so the site now loads `beacon.min.js` itself: in `Base.astro` (every Astro page), in `app-store.astro` (before the hop's own script), and in the seven static pages in `site-next/public/` (`hosts`, `journey`, `lookbook`, `privacy`, `support`, `terms`, `venue-guide`). Not in `auth/confirm.html` or `auth/reset-password.html`, which carry sign-in links. The site token is in `config.ts` as `CF_WEB_ANALYTICS_TOKEN`; it is public by design and can only report a page view. In the dashboard the site is now "Enable with JS Snippet installation", so Cloudflare no longer injects a second copy. The build was checked: every built page but the two auth pages carries the snippet.
  - **Snippet live and the App Store count checked, 2026-11-25** (PR #19, `e6e2edc`, on the product owner's "Yes, merge it"). After the site deployed, the snippet was on every page checked (`/`, `/events`, `/app-store`, `/lookbook`, `/privacy`), and a browser load of `/events` fetched `beacon.min.js` and reported to `cloudflareinsights.com/cdn-cgi/rum`. Then `/app-store` was opened 10 times between 11:54 and 11:56 UTC; each landed on the App Store. A few minutes later Cloudflare showed 11 visits and 11 page views for the last 30 minutes, bots excluded or not: the one `/events` load and all 10 hops. So the beacon reports before the hop leaves, and "Went to the App Store" counts every tap. Those 10 are test visits and will show in Studio's App Store count for today.
  - **Studio after the first real numbers:** Cloudflare's numbers came back in tens (70 visits, 60, 10, 40, 30): it records a share of visits and scales them up. So the comparison tile says "Too few visits to compare yet" while both periods are under 200 visits, and the footer says small numbers are rough. Long labels now wrap instead of being cut off ("Typed in or bookmarked"), and the static pages have names (Lookbook, The journey, Guide for venues, For hosts) instead of paths.
  - **Checked against Cloudflare, 2026-11-25:** the product owner opened the Website tab and Cloudflare answered through the function with real numbers, so the dataset and every field name are right. the field names (`requestHost_in`, `bot`, `requestPath_in`, `refererHost`, `countryName`, `deviceType`, `date`) follow Cloudflare's Web Analytics dataset but no token existed to run them; the first call with the real token checks them, and whether `/app-store` is counted reliably (open it a known number of times, then compare with Studio) is checked then too, before anyone relies on that number.

- **Claim your venue from the first minute** (product owner, 2026-11-25; canvas https://claude.ai/artifact/TiM3WfXrgJDc3uZWkxffTT, approved with decisions 1 to 3).
  - When a Passport is issued, one quiet line under Show me around: "Run a restaurant, hotel or private dining? Link your venue". It opens `VenueClaimIntroScreen`: three pages in the welcome flow's style (your page, your guests and the venue's invite link, how claiming works), ending on Claim my venue (the existing `ClaimVenueScreen`) or Later. Afterwards the member is back on Show me around, so the guests' welcome flow still follows.
  - The claim screen gains "How claiming works", opening the same pages with Back to my claim.
  - The welcome flow's last page gains one line: "Own a venue? You can claim it any time in Profile."
  - **From the website's venue guide.** Download Mantelier now points at `mantelier.app/claim` (new `site-next/src/pages/claim.astro`, and `/claim` in apple-app-site-association). With the app installed it opens the explainer (Universal Link from other sites; the page's Smart App Banner from mantelier.app itself, since iOS keeps same-domain links in Safari). Without it, the App Store button copies the link, and the entrance's Paste (now "Opening a link from Mantelier? Paste it") keeps it in the new `PendingClaim`. After sign-up `ClaimLinkGate` opens the explainer and `OnboardingGate` leaves the guests' welcome flow out and marks it seen (decision 1). App Store link parameters were checked and ruled out: they reach only App Store Connect's analytics.
  - Nothing grants anything: a claim stays a request reviewed by hand, and permission still comes only from `is_active_venue_manager()`. No database change.
  - **Deploy order:** the site changes go out on merge to main, but `/claim` only opens the explainer once a build with this is in the App Store. Until then the page still sends people to the App Store, and the venue guide's Profile route stays in its text.

- **Wine estates can be claimed** (product owner, 2026-11-25: "Ja laten we dat claimen van wijngaarden bouwen"; canvas boards 7 and 8). The first part: the claim, the estate's own text and photos, its website, following an estate and its invite link. Visits, opening hours and estates hosting events follow in a later migration.
  - Claim your venue offers **Vineyard** as a fourth kind, searching estates with `search_vineyards`. A claim is still a request reviewed by hand in the app; approval grants the estate through the same `approve_venue_claim`.
  - An approved estate appears under My venues with Profile, Website (no phone: estates have none yet), Photos and Invite guests to follow. No Events, Team, Opening hours or Booking window rows yet.
  - The estate page shows the estate's approved text under "The estate", its first published photo in place of the drawing, and a Follow button. Preview my page renders this real page with the pending text and photos and the preview marker, like every venue.
  - The "For venues" explainer and the sign-up link now say "restaurant, hotel or vineyard" (the product owner's wording).
  - `notify-venue-claim` and `notify-venue-submission` know `claims_vineyards` and `'vineyard'`, so the admin and welcome emails name the estate. **They need deploying with the migration.**
  - Before the migration is on the server, the app keeps working: the vineyard claim and manager reads, the estate's text, photos and follow state all fail quietly and leave the page as it was.
- **Migration `20261101780000_add_vineyard_claims.sql`, applied to production 2026-11-25** (product owner: "Yes, do that"). By `supabase db push --linked` from a copy of the branch's `supabase/`; the dry run listed only it. The two prepared, unapplied wine estate migrations on main (`20261101760000`, `20261101770000`) were renumbered to `20261101790000` and `20261101800000` first, so filename order stays apply order. Checked after: RLS on `claims_vineyards`, `venue_managers_vineyards`, `vineyard_photos` and `follows_vineyards`; none of the sixteen functions this migration creates or redefines is executable by anon (`has_function_privilege`); `supabase migration list --linked` from that copy, 181 of 181. `notify-venue-claim` and `notify-venue-submission` deployed the same day from the branch, `verify_jwt` false as before. **Merged to main without its website part:** `site-next/` (the `/claim` page, the `/claim` Universal Link in the apple-app-site-association file, the venue guide's Download copying the claim link) stays on `claude/venue-claim-website` until a build with this flow is in the App Store, since main deploys the site and 1.10.0 does not know the link. Earlier wording of this entry follows: New tables `claims_vineyards`, `venue_managers_vineyards`, `vineyard_photos` and `follows_vineyards`, each shaped like its private chef counterpart, with RLS on all four and no anon access except reading published photos. `is_active_venue_manager()` gains a vineyard branch and stays the only source of permission. `'vineyard'` is added to the venue type checks on about texts, photo submissions, contact edits and invite links. Fifteen functions are redefined from their current definitions (read from a stack with every migration replayed) with only a vineyard branch added: the claim and photo review functions, photo order, framing and card photo, `set_venue_contact`, the four invite link helpers, `get_review_queue` and `get_notifications_v6_rows`. `CREATE OR REPLACE` keeps their grants; the one new function, the photo limit trigger, is revoked from public and anon. `vineyards_full` is deliberately left alone, since the prepared `20261101770000` on claude/vineyards-global redefines it.

### Checked
- Studio Website tab: 14 Deno tests for `studio-web-analytics` (refused without a JWT, for a member, and for an admin without two-step, all before Cloudflare is called; the period clamped; not configured and unavailable answered in words with the sign-ins still there; windows without gaps or overlap; the window cap; history Cloudflare no longer keeps reported; the App Store page left out of pages and counted; labels), and 6 for `studio/website.js` (comparison, pages per visit, tiles with and without Cloudflare, no dashes in what Studio says). `deno check` and `deno lint` are clean. The migration ran on a throwaway local Postgres with stubbed `auth`, `profiles`, `admins`, `cron` and `usage_monthly_totals`: `anon` has no execute on the report (`has_function_privilege`), nobody but cron may prune, a member can insert only their own row and cannot backdate or read, an admin without aal2 gets `mfa_required`, a member with aal2 `not_admin`, the counts are right, rows go with a deleted account, and the prune rolls months older than 24 into totals. Not a full replay of every migration. The tab was looked at in a browser with sample data; it was not seen signed in to production.
- Vineyard claims: `flutter analyze` is clean and `flutter test` passes all 3,184 tests, including the estate's management screen and the Vineyard claim type. The Edge Function tests pass (56, with a new estate welcome email test).
- The migration replayed from scratch with all 181 earlier ones on a scratch `supabase start` stack, and `supabase/tests/vineyard_claims_test.sql` passed on it: claiming as yourself only, no pre-approved claims, no management before approval, approval granting permission and both notifications naming the estate, the website edit and its log, about and photo submissions, refusal for a non-manager, the review queue naming the estate, publishing, reorder, framing and card photo, the image itself not editable, anon reading photos but not claims, the five-photo cap, the invite link and following through it, rejection, and an unknown type refused. `has_function_privilege` shows anon can execute none of the sixteen functions.
- In the simulator on a dedicated device, against that scratch stack only (a throwaway build, a test member created there): the claim and approval notifications, My venues, the estate's management screen and host welcome, Preview my page, the estate page with its own text, Follow, and Vineyard with its search in the claim flow.
- Not checked: photo upload from the device to the scratch stack's storage, and the two Edge Functions running for real (they deploy with the migration).
- `flutter analyze` is clean and `flutter test` passes all 2,997 tests. New tests (`venue_claim_onboarding_test.dart`) cover the claim link recognition, the explainer's pages, Skip, Claim my venue, Later and the claim screen variant, no dashes, three phone sizes, `ClaimLinkGate`, `OnboardingGate` leaving the welcome flow out, the entrance strip, and the welcome flow's new line.
- In the simulator (a dedicated "Claim preview" device, preview entry point with fake saves, nobody signed in): the sign-up steps, Link your venue, all three pages, and Claim my venue opening the real claim screen with How claiming works. The paste and Universal Link routes were not exercised on a device: they need a build with the site's apple-app-site-association live. `site-next` builds; `/claim` and the venue guide link were checked in the browser at phone width.

---

## v1.10.0 (51) — 2026-11-25

1.9.0 (49) plus visits without a date from My Map, friends' Cellars with a sharing switch and Palate, the Friends screen opening on friends with inviting behind the person plus icon, venue invite links, wine estates searched on the server with villages, the Selection's cuisines, the wine sheet's Close control, sheets that reach the screen's bottom edge, and the email code and sign up mail fixes (product owner, 2026-11-25: "laten we alles wat nog niet gemerged is mergen ... en dan de volgende build maken van alles wat al af was"). Wine estates batch 3 and its migration `20261101790000` are prepared only, not applied.

**Archived 2026-11-25** with `flutter build ipa --release` from the session worktree at main `ae4324d` (the main checkout had another session's unfinished merge, so it was left alone; this worktree's `.env` carries `MAPTILER_KEY`, `FLUTTER_TARGET` is `lib/main.dart`). The archive reads 1.9.0 (50) and is copied to Xcode's Archives as `Runner 1.9.0 (50).xcarchive`; the IPA export also succeeded (`build/ios/ipa/Mantelier.ipa`). Full suite green on the merged code (3168). No schema diff: the version stays 1.9.0, only the build number moved. Upload is the product owner's.

**Became 1.10.0 (51).** Xcode's upload of 1.9.0 (50) was refused: "The train version '1.9.0' is closed for new build submissions" and the version must be higher than the approved 1.9.0, so 1.9.0 had already been approved. Version bumped to 1.10.0, build 51; build 50 never reached App Store Connect. **Schema diff for the version bump, 2026-11-25,** as in `NEW_MACHINE_SETUP.md` §4: every applied migration (180, without the prepared `20261101790000`) replayed with `supabase start` on a scratch copy of `supabase/` without `.temp/`. Half 1, `db dump --linked` against `--local`: one line differs, `EXTRACT(day ...)` against `EXTRACT("day" ...)` in `wishlist_planned_month_check`, the dump tool's quoting, not a schema difference. Half 2, storage and auth compared directly: buckets, the `storage`/`auth` policies (hashed) and RLS on `storage.objects`/`storage.buckets` identical; production has three more triggers on `storage.buckets` (`protect_active_lifecycle_states`, `wake_lifecycle_on_policy_write`, `wake_lifecycle_on_versioning_enable`), made by the newer platform storage service, the same kind of noise as `enforce_versioning_status_transition` in the method's notes. No drift. After 1.10.0 is released, `app_release.latest_version` goes to 1.10.0 in the dashboard.

### Added
- **Guides: a Bordeaux Classifications card** (product owner, 2026-11-25: "oke let's do it I like your plan", replacing the first idea of one long screen with a section per list). One row per list (1855 Médoc, 1855 Sauternes and Barsac, Graves, Saint-Émilion), each opening its estates in class order with the class in claret and the estate's village ("Pauillac, France") instead of the shared region (`VineyardsScreen(scheme:)`, `classifiedEstates`, `VineyardRepository.getRecognitions`, `Vineyard.villageLine`). The card appears only once a list has estates, so builds against today's database show nothing new. The Vineyards row under The World's 50 Best stays the 50 Best alone. A classified card has no empty rank column. Run in the simulator against a local stack holding batch 4. Full suite passes, `flutter analyze` clean.
- **Wine estates batch 4 (Bordeaux classifications), prepared** (applied 2026-11-27, see Unreleased). 145 new estates and 154 recognitions from the Conseil des Grands Crus Classés en 1855, the Pessac-Léognan body (Graves) and INAO (Saint-Émilion 2022, 45 of 71 Grands Crus Classés so far); 8 held back (`vineyards_global/batch_04_bordeaux/`). Needs migration `20261101800000_add_vineyard_recognitions.sql` (prepared, NOT applied): `vineyard_recognitions`, one row per estate per list, and `vineyards_full.recognitions`. **Fixed before testing:** the first assembly merged châteaux that share an owner's website (Lafite and Duhart-Milon, Léoville and Langoa Barton); two rows are now one estate only with the same domain and the same printed name on two lists (only Haut-Brion). Names are each estate's own spelling from its own site where that is the same name as the official print once accents and case are folded (product owner: "use the estates own spelling"): 125 of 145; the print is kept in aliases. Tested on a scratch stack: 247 estates, 154 recognitions, accent-free search finds the accented names. QA-557 to QA-562 proposed.
- **Visits without a date, added from My Map** (product owner, 2026-11-23: "je moet een visit kunnen toevoegen zonder datum, deze komt dan niet in je paspoort", then choosing the globe direction on https://claude.ai/artifact/TfEpmHfZkNdiUbFM2gFkY7 and "build places first"). My Map gains Add places: choose a country, tick the restaurants and hotels you remember (starred and Keyed first, searchable, one visibility for the batch, private by default), and they light the globe as dashed pins. A dashed pin's sheet offers Add the date, which turns it into a dated visit and plays the stamp ceremony, and Remove. Friends see the ones shared with them on their map of you.
  - **Migration applied to production 2026-11-24** (product owner: "Yes, apply 20261101700000_add_undated_visits.sql to production"): `20261101700000_add_undated_visits.sql`, by `supabase db push --linked`; `supabase migration list --linked` shows local and remote in agreement. Checked on production after: RLS on, the four policies and the award trigger present, anon has neither select on the table nor execute on either function, authenticated can execute `date_undated_visit`. Tried end to end in the simulator on the product owner's own account: Boury added from the tick list (row written private, three stars frozen), `date_undated_visit` run inside a rolled back transaction (row moved, then restored by the rollback), and Remove from the dashed pin's sheet (row gone, table back to empty). Add the date was not run for real, so no visit or stamp was created on the account. A table of its own, `undated_visits`, because shipped builds parse `visits.visited_on` as never null (`lib/models/visit.dart`), so a nullable date would break 1.8.0 and 1.9.0 for the member and their friends. One row per member and venue; award frozen when logged by a trigger; RLS as visits (own rows, friends read `friends` rows); `date_undated_visit()` moves a row into `visits` in one transaction, security invoker, with `revoke execute ... from public, anon`. Tested on a scratch Postgres 17 with stand-ins for profiles, restaurants, hotels, visits (with its real freeze trigger) and `is_friend`, not on a full Supabase stack (no container runtime on this machine): frozen award, duplicate refused, insert for another member refused, venue change refused, friend sees only `friends` rows and cannot date or delete them, stranger sees none, a future date is refused and leaves the row, dating moves it, anon has no execute or select.
  - A build without the table (older than the migration) shows nothing new: the undated load fails quietly and the Add places button stays hidden.
  - My Map's header: the four filter chips became one button showing the active filter, opening All, Restaurants, Hotels and Events, with "+ Add places" on the right of the same row (product owner, 2026-11-23).
  - Not yet: tapping a country on the globe to open its list (Add places is the way in), and the visit sheet's own "Not sure" option.
- **Friends in the Cellar, built 2026-11-24 on `claude/friends-cellar`** (product owner: "ik wil van mijn vrienden kunnen zien wat voor wijnen zij hebben gedronken en andersom ook", then on the plan at https://claude.ai/artifact/DAqg8Aikb8T4qBkVUBx9Ra: "ik hoef geen friends switch in mijn eigen cellar. Ik wil wanneer ik naar een vriend ga een cellar tab hebben", "let's do it for the whole cellar then someone doesn't have to do that for every wine", "oke dit kunnen we bouwen").
  - **A Cellar tab on a friend's profile,** the fifth tab: the friend's Cellar exactly as they see it (counts, regions, estates, the Would drink again filter), read only. It is the real `CellarBody` given the friend's id, not a copy: no edit sheet, no Add a wine, and under each wine where and when (the venue of the shared visit and its day, or the kept wine's own place and day). The visit places come from the visits the profile already loads; no new read.
  - **Share my Cellar with friends,** one switch for the whole Cellar in Privacy, on by default. Off: the friend's Cellar tab says the Cellar is private and loads nothing, the wines kept without a visit are hidden by the database, and Community's "Loved by your friends" leaves that friend's wines out. Wines on a shared visit still show on that visit, as decided. A line at the foot of your own Cellar says what friends see and opens the switch. Your own Cellar has nothing of friends in it.
  - **Taste is now Palate:** the friend's palate next to yours. "In {name}'s glass" moved out (the wines are in the Cellar tab), "Recommended by" moved in from Overview as "{name}'s favourites", and a new line names the cuisines they return to (MICHELIN's first cuisine label, once per restaurant, at least two places). Still no overall match figure and no ranking of friends.
  - **Migration `20261101730000_add_cellar_sharing.sql`, applied to production 2026-11-24** (product owner: "Yes, apply it"): (written as 20261101710000, renumbered before any apply to follow 20261101720000, which another session applied first) `profiles.cellar_shared` (default true, additive, builds up to 1.9.0 never read it); `can_see_cellar(uuid)`, `SECURITY DEFINER`, true only for yourself or an accepted friend who shares, with `revoke execute ... from public, anon` and a grant to `authenticated` in the same migration; `cellar_wines_select` rewritten to use it. `visit_wines` untouched. A build without the migration behaves as today: the switch stays out of Privacy, a missing function reads as shared.
  - **How it was applied:** production checked read only first (no `cellar_shared` column, no `can_see_cellar`, `cellar_wines_select` still `user_id = auth.uid() OR is_friend(user_id)`, 2 kept wines). Production also held 20261101700000 (places-globe) and 20261101720000 (cuisines source), which are not on this branch; copies of both were placed in the migrations folder for the push only and removed after, so `supabase db push --linked --dry-run` listed only this migration. Then `supabase db push --linked`. Checked after on production: all 48 profiles have `cellar_shared` true, so no member's Cellar changed for friends; `can_see_cellar` is SECURITY DEFINER, `anon` cannot execute it, `authenticated` can, PUBLIC is not in its ACL; `cellar_wines_select` is `can_see_cellar(user_id)` with RLS on. `supabase migration list --linked`: local and remote agree through 20261101730000. The switch and the private state show only in a build from this branch; no shipped build reads the column.
  - **Checked on a scratch stack, 2026-11-24** (every migration replayed with `supabase start`, own project id and ports, stopped after): the switch defaults to true; shared, the friend reads the kept wine and `can_see_cellar` is true, a stranger reads none; switched off by the owner on their own row, the friend reads none and gets false, the owner still reads theirs; a friend's update of the owner's switch changes nothing. `has_function_privilege('anon', 'public.can_see_cellar(uuid)', 'EXECUTE')` false, `authenticated` true, PUBLIC not in the function's ACL. Not checked: production, and the app against a database with the migration.
  - **Seen in the simulator, 2026-11-24** (iPhone 18 Pro, the product owner's own account against production, before the migration, nothing changed): five tabs fit; a friend's Cellar shows her one wine by region and estate with "At Mayta, 11 Nov 2025"; tapping it opens the estate page, never the edit sheet; a friend without wines gets the empty line; Palate shows her country and city. Fixed from that look: the date read "11 November 2025", now "11 Nov 2025" like the rest of the profile. Not seen: the private state and the switch (both need the migration), favourites and cuisines (no friend with enough visits).
  - **Tests:** `test/friends_cellar_test.dart` (the read only tab, the private and empty states, the switch and a failed save, cuisines), `friends_round_one_test.dart` moved to Palate. Full suite: 3,140 passing; `flutter analyze` shows no errors or warnings.
- **Wine estates batch 3 (Benelux), prepared** (applied 2026-11-27, see Unreleased). 93 estates named by official producer lists (Dutch BOB documents, the Flemish list of appellation producers 2025, the Walloon 2016 list, the Luxembourg sector's list), 8 held back; region from the designation each uses, village from its municipality (`vineyards_global/batch_03_benelux/`). Needs migration `20261101790000_add_vineyard_official_register_reason.sql` (prepared, NOT applied): a fifth `inclusion_reason`, `official_register`, kept apart from `official_classification` so a registered BOB producer is never taken for a recognised estate. Both tested on a scratch stack with production's data: 195 estates, 163 with a region, 93 with a village, the collection unchanged at 97. Waits for review and for a build with server search, since shipped builds list every estate in the collection. QA-550 to QA-556 proposed.
- **Wine estates: the collection shows only recognised estates, every picker searches on the server** (product owner, 2026-11-24: "we willen alleen die top erkende wijnhuizen echt in de collectie in de app tonen en de rest gewoon via zoeken vindbaar maken"). The Wine Estates collection reads only estates on the current World's 50 Best Vineyards list, in rank order (`VineyardRepository.getRecognised`); an official classification joins it once its table exists. The + Add estate picker and the Wishlist's add sheet use `search_vineyards`; Explore searches names on the server, then region, wine region and town with a plain `ilike` (not accent folded, so "lujan" does not find Luján), and reads its estate countries as three short columns per estate. Each falls back to the on-device match while the function is missing. Nothing in the app downloads every estate any more except that fallback. Full suite passes, `flutter analyze` clean; the Explore place query checked against production read only. **Run in the simulator** (iPhone Air, 2026-11-25) against a local stack holding production's estates, regions and villages, with a local test account: Explore "Rioja" finds the four Rioja estates by region; the Wine Estates collection lists the ranked estates in rank order; the wine sheet's "chateau" suggests Château Palmer and Château D'Yquem from the server and picking one links it; the Wishlist's "kleine" finds De Kleine Schorre, which is in search but not in the collection. The + Add visit estate picker was not opened. The same run showed a suggestion reading "Sauternes, Sauternes" (town and region spelled alike); `Vineyard.placeLine` now shows such a region once.
- **Wine estates: server search and villages, applied to production 2026-11-24** (product owner, 2026-11-24, on the global estates plan https://claude.ai/artifact/12zjJDehFJAwfiaEuSypDT: "Migration + server search", then "Yes, apply them"). Plan: `docs/Architecture/VINEYARDS_GLOBAL_DATABASE_PLAN.md`.
  - Migration `20261101740000_add_vineyard_villages_and_search.sql`: `wine_region_communes` (the repo's official commune lists as a read only table, the village an estate points at); on `vineyards` `commune_code` (composite foreign key with `wine_region_id`, so a village can only be a unit of the estate's own region), `aliases`, `inclusion_reason`, `source_url`, `search_text` (trigger, trigram index); region name, village and aliases appended to `vineyards_full`; `search_vineyards(query, country, limit)`, security invoker, granted to anon and authenticated, revoked from public. Data: `prepared_wine_region_communes.sql` (13,293 units in 238 regions) and batch 1 part B (24 villages).
  - App: the wine sheet's estate suggestions come from `search_vineyards` (250 ms after typing pauses; an answer for letters no longer typed is dropped). Until the migration is on production the server answers PGRST202 and the repository falls back to the on-device match every build used, so this build works on either side of the apply. `VineyardRepository.getAll` now pages in a fixed order, so the collection and the other pickers never lose estates past the server's 1,000-row limit.
  - Checked: every migration replayed from scratch on a local stack, with production's regions, estates and ranks loaded read only; the communes load and part B applied there (40 regions, 24 villages, search text on all 44); search through REST as anon; anon cannot call the trigger functions or write the new table; a village in the wrong region is refused. **Fixed before it shipped:** the first draft's check "a village needs a region" blocked deleting a region that holds an estate with a village (the existing on-delete-set-null cleared the region but not the village); a trigger now clears the village with it. Not tested: the app in the simulator. Full suite passes, `flutter analyze` clean.
  - **Applied:** the migration by `supabase db push --linked` (dry run listed only it; pushed from a copy of `supabase/` that also held 20261101700000, 720000 and 730000 from other branches, already on production), then `prepared_wine_region_communes.sql` and batch 1 part B by `supabase db query --linked --file`. Checked after on production: 13,293 units in 238 regions (446 partial); 44 estates match the reviewed CSV (40 regions, 24 villages); search text on all 44; anon can call `search_vineyards` and gets region and village names over REST, cannot call either trigger function or write `wine_region_communes`; the shipped build's column list on `vineyards_full` still reads. `supabase migration list --linked`: local and remote agree, 179/179.
- **Venue invite links: a venue's managers share one link, and whoever opens it follows the venue** (product owner, 2026-11-23: "veneu houders moeten ook een uitnodiging kunnen sturen vanuit de venue dat iemand gelijk hun volgt", then "Ja, bouw het" to the plan at https://claude.ai/artifact/9zwabtq2KGPTr529wFFaHY). A fourth kind on the invite links of 1.9.0, so the `/i/` page, the Universal Link, the paste after installing and the 8 character code all work for it unchanged. **Migration `20261101750000_add_venue_invite_links.sql` written and tested, not applied to production.**
  - **What it does:** "Invite guests to follow" on a venue's landing page (`VenueManagementScreen` → `VenueInviteScreen`, restaurants, hotels and private chefs): the link, its code, a QR code to share as a print ready image, and how many followed through the venue's links. One standing link per venue, for any number of people, no end date; any active manager (`is_active_venue_manager()`) sees and shares the same one, and it keeps working when whoever made it leaves. "Make a new link" stops it and its QR code. Opening it asks one thing, Follow (following sends that venue's event pushes, so it still waits for the tap); there is no friendship and the manager is never named. The venue sees a count, under 5 hidden (`studio_suppress`), never who; nobody is notified per follow.
  - **Database:** `invite_links` gains `venue_type`, `venue_id` and kind `venue`; `max_uses` and `expires_at` may be null for a venue link only (a check keeps every other kind as it was), one open link per venue by a partial unique index. New SECURITY DEFINER functions, each revoked from public and anon in the migration: `get_venue_invite_link`, `create_venue_invite_link` (managers only), `get_invite_link_preview_v2` (granted to anon on purpose, as v1, for the page), `get_invite_link_preview_by_code_v2`, and four internal helpers revoked from authenticated too. `redeem_invite_link` follows instead of befriending for a venue link; `invite_link_state` knows `following`; `get_my_invite_links`, `get_invite_link_redemptions`, Remove and the creator's half of the redemptions policy leave venue links out, so whoever shared one never reads who used it.
  - **Older builds:** 1.9.0 reads v1, which now answers `unavailable` for a venue link, so it never shows a card it doesn't know. The app reads v2 and falls back to v1 while the server predates it (`PGRST202`); the page does the same on a 404.
  - **Tested** on a scratch stack replaying every migration: `supabase/tests/venue_invite_links_test.sql` (18 checks, among them privileges via `has_function_privilege`) and the existing `invite_links_test.sql`, all ok. App tests in `test/venue_invite_screen_test.dart` and the landing page test; `qr_flutter` 4.1.0 added (pure Dart). Not checked on a device.
  - **Migration `20261101750000_add_venue_invite_links.sql` applied to production 2026-11-25** (product owner: "Yes, apply it", for the next build). By `supabase db push --linked` from a copy of `supabase/` holding every applied migration but not the prepared, unapplied `20261101790000` (wine estates batch 3); the dry run listed only `20261101750000`. Checked after with `has_function_privilege`: anon may execute only `get_invite_link_preview` and `get_invite_link_preview_v2`, as intended for mantelier.app/i/; every other invite link function is closed to anon. `supabase migration list --linked` from that copy: local and remote agree, 180 of 180. From main, `20261101790000` shows local only until batch 3 is approved.

### Changed
- **Friends opens on the friends, not on inviting** (product owner, 2026-11-24, with a screenshot: "wat ik niet mooi vind is dat ik nu allemaal open links te zien krijg en die share a link pakt de hele bovenkant van mij scherm voor vrienden", then "ja doe maar 1"). The green "Bring someone to Mantelier" block and the YOUR LINKS list above the friends are gone. The person-plus icon opens a short sheet: Share a link, Find by username (the search it opened before) and Enter a code (the "Have an invitation code?" line moved here). Under the list, one quiet line, "3 open links", only while a link is open; it opens the open links, with expired, cancelled and used ones folded under "Show earlier links", still there for a Remove or a late trip request. A friend link is now "Personal link" or "Group link for 8" instead of "Friend link", with "13 days left", "3 of 8 joined" or "Accepted by Claudia" under it. The empty state's button is Add a friend, opening the same sheet. Venue links already follow the pattern ("neem dit inderdaad mee voor wanneer venues uitnodigingen sturen"): one row on the venue's landing page, one standing link inside, a replaced link never listed. Tests in `test/friends_invite_links_test.dart`. `friends_screen_states_test.dart` and `community_friends_foundation_test.dart` test replicas of the screen, not the screen, and still pass unchanged.
- **Wine estates batch 2 applied to production 2026-11-24: 58 estates** (product owner: "Yes, apply batch 2", after deciding that addresses read from the page HTML under an unanswered client-side age check may stay; clicking one stays off limits). The World's 50 Best Vineyards 2026 ranks 51 to 100 (49, as vine_0056..vine_0105; Château Mukhrani held back), four of the six held back from 1 to 50 (Tio Pepe, Almaviva, El Enemigo, Philipponnat; Salentein and Santa Rita still held) and the five Dutch estates staged in `vineyards_editorial/` (`editorial_selection`). Region and village decided per estate in `batch_02_w50b/assemble_batch02.py` and checked; the check took Babylonstoren out of Franschhoek, since its own coordinates lie in the Paarl district. `prepared_batch02.sql` by `supabase db query --linked --file`, tested first on a scratch stack. Checked after: 102 estates, every batch row as reviewed, 92 with a region, 61 with a village, 97 ranked (what the collection shows), 44 with a pin. QA-544 to QA-549.
- **Wine estates placed in their wine region, applied to production 2026-11-24** (product owner, after reviewing the plan https://claude.ai/artifact/12zjJDehFJAwfiaEuSypDT: "Yes, apply part A"). `vineyards.wine_region_id` set for 40 of the 44 estates by `prepared_batch01_part_a_regions.sql` (`supabase db query --linked --file`), keyed on `vineyard_code` and `region_code` only. Each region chosen by hand with its reason in `supabase/data/enrichment/vineyards_global/batch_01_existing_44/assign_regions.py`, then checked against the atlas, the official commune lists and, where the estate has a pin, the region outline. No migration. Checked after: 44 rows match the reviewed CSV (40 set, 4 empty), and all 4 wines linked to an estate now reach a region (Bekaa Valley, Valle de Colchagua, Bordeaux, Margaret River).
  - Left empty, no atlas region yet: Gusbourne (Kent), Perelada (Empordà), William Chris (Texas Hill Country), Colomé (Molinos, Salta). QA-540.
  - Near-misses: Yquem placed in Bordeaux (the atlas has no Sauternes region; Bordeaux is defined to include it), Jordan and Aperture in Sonoma County, Gramona in Penedès although its commune is also in Cava. QA-542. Villages wait for the proposed migration (part B); QA-541, QA-543.
- **Cuisines for the Mantelier Selection; migration `20261101720000_allow_editorial_cuisine_source.sql` applied to production 2026-11-24** (product owner: "we moeten voor de mantelier selection wel het type keuken voor alle 6 erin zetten", then "Yes, all five"). `restaurant_cuisines.source` took only `michelin`, `worlds_50_best` and `legacy`, so a Selection restaurant without a guide had no way to carry a cuisine; the migration adds `editorial` to the check. `restaurant_cuisines_effective` is unchanged: it ranks every source after the two guides, so a guide's cuisine still wins. No app change: `restaurants_full.cuisine_names` already reads the effective view.
  - **Data,** `supabase/data/enrichment/selection_cuisines/selection_cuisines.sql`, sources per restaurant in `selection_cuisines_sources.csv`: Camarat French, Scandinavian; Dame aan de Kade Mediterranean Cuisine; Mont Blanc Alpine (the site's "Savoie", MICHELIN's "Savoyard"; Savoyard is not a cuisine in our list); Petit Péché Seasonal Cuisine; Tacite French, Seasonal Cuisine. Each from the restaurant's own site plus one independent source (AmsterdamNow, Bart's Boekje, the MICHELIN Guide), except Petit Péché, which names no cuisine anywhere but its own site and was approved on that one source; Dame aan de Kade's own site names no cuisine, so its two sources are both independent. Troef keeps its MICHELIN Modern French. `restaurants.cuisine_id`, which older builds read, set to the first cuisine where it was empty. The file fills only restaurants with no cuisine and stops as a whole otherwise.
  - Tested first on a local stack replaying every migration, with production's cuisines and the six restaurants loaded: the effective cuisines came out as above and a second run stopped. **Checked after on production:** the same six lines from `restaurants_full`.
  - **The push:** production already held `20261101700000` from the places-globe branch, which this branch does not have, so the push ran from a scratch copy of `supabase/` with that file taken verbatim from `origin/claude/places-globe`; the dry run listed only `20261101720000`. With that copy `supabase migration list --linked` shows local and remote in agreement, 177 of 177. `20261101710000` is reserved by the unapplied friends-cellar migration, which was asked to renumber after this one.
  - **Held, not changed:** Camarat's address. We hold Johan van Hasseltweg 51; AmsterdamNow and an openingstijden.nl listing give Gedempt Hamerkanaal 4. The product owner says Camarat is in the building where Chateau Amsterdam was, so both may name the same building; left as it is.
- **Two sign-up test accounts deleted from production, member numbers reset, 2026-11-24** (product owner: "kan je de 2 laatste accounts dus Kylan2 en het account zonder iets van net daarvoor verwijderen en dan de nummers van het paspoort ook terugzetten. Dat zijn 2 pogingen van mij", then "Yes, delete both"). Members 51 (Kylan2, klm.com) and 50 (no username, ziggo.nl), both the product owner's own tests of the email code sign-up. Deleted from `auth.users` in one transaction that stopped unless exactly those two went and the highest remaining member number was 49; everything tied to them cascaded (profile, identities, a session, one push device, a few usage and impression rows; no visits, photos or files). `profiles_member_number_seq` set to 49, so the next member is number 50. Checked after: neither id left in `auth.users` or `profiles`, highest member number 49, sequence at 49. Member 47 (no username, gmail.com) was left alone, not named in the request.
- **Grape notes, open points from rounds 2 to 4 applied to production 2026-11-23** (product owner, after the review at https://claude.ai/artifact/8dXsdFALao3JLMspFQgoXv: "Voer alle voorstellen uit: de herschrijvingen en spellingen via een getest SQL-bestand, en zet de punten voor een volgende ronde klaar als ronde 5"). Data only, `supabase/data/enrichment/wine_regions/grape_notes_open/`; both files applied by `supabase db query --linked --file`, each tested first on a scratch stack holding production data of the same day, where a second run stopped as it should.
  - **Corrections,** `grape_notes_corrections.sql`: 40 field changes and one link removed, each keyed on ids and guarded on the exact text production held, the file stopping as a whole otherwise; point per row in `corrections.csv`. Shares and rankings by planted area rewritten out (Central Otago, General Roca, San Juan, Elgin, Yamanashi, Colares and others); spellings to the official form (Tinto del País in Cigales, Aragonês in Dão, Sárgamuskotály in Tokaj); Bekaa Cinsault no longer "a lighter red"; Zenata Syrah's "full bodied" emptied, no source supporting it; the Tempranillo link in Les Coteaux de l'Atlas removed, no wine made from it being found; Mavro in Krasochoria Lemesou applied without the disputed share; Graubünden's Müller-Thurgau named Riesling-Silvaner. Proper names now keep their own hyphen (Hemel-en-Aarde, Saint-Émilion, Pouilly-Fumé, Côte-Rôtie, Châteauneuf-du-Pape and six more), in eleven texts; Côtes du Rhône and Côtes du Roussillon are officially written without and stay so. Found in passing and fixed: Tulbagh's local name "Steen." carried a full stop, so older builds read "Called Steen. here."
  - **Weak fields, W1 and W2,** `grape_notes_w1_w2.sql`: 67 empty fields filled. 41 role notes from an official specification, each read again and trimmed to what the specification states (`w1_check.csv`); 26 fields with two good sources that a checking pass confirmed as two independent organisations, most trimmed to the part both support (`w2_check_a.csv`, `w2_check_b.csv`, applied rows in `w_applied.csv`). Two the pass passed were held at review because one source is a tourism site. Checked after both files: names 186 to 189, roles 692 to 748, tastes 262 to 271; no dashes outside proper names; every `local_note` equal to its composition from the three fields.
  - **Dropped, as proposed:** the 22 weak fields with no good source, Blanc Fumé for the whole Loire, Sauvignon in Friuli, Schilcher, and five identical Thrace roles.
  - **Round 5 prepared, not started:** `grape_notes_round5/` with a README and `round5_queue.csv`, 171 rows: 81 fields with one good source, 51 W2 fields the pass could not confirm, 3 specification questions (Vale dos Vinhedos, Cotnari Tămâioasă), the eight South African Shiraz names, 11 held texts, 11 grape level taste items, three flags kept for a recheck, and three found in passing (Cigales planting share, Friuli Merlot "most planted", Mudgee Syrah's role and taste repeating each other).
- **Grape notes, round 4: the remaining 26 countries, strong part applied to production 2026-11-23** (product owner: "Ga door met ronde 4: de overige landen (Zwitserland, Griekenland, Kroatië, Roemenië, Hongarije en de rest)", then after the review at https://claude.ai/artifact/Esb3QfGkA3T8yE2WsxVRSK, "Pas alleen het sterke deel van ronde 4 toe op productie en merge daarna naar main"). Data only, `supabase/data/enrichment/wine_regions/grape_notes_round4/`: Switzerland, Hungary, Czechia, Slovenia, Croatia, Romania, Moldova, Bulgaria, Serbia, Greece, Cyprus, Turkey, Israel, Lebanon, Georgia, Armenia, Japan, China, India, Ethiopia, Morocco, Canada, Mexico, Brazil, Uruguay and England; 317 links in six groups, one research agent and one folder each.
  - **Applied:** `grape_notes_round4_strong.sql` by `supabase db query --linked --file`: 145 empty region grape fields filled (87 roles, 57 tastes, one local name, Mandilari on Crete) on 121 links, each with two independent organisations as sources, and `local_note` rebuilt from the three fields for builds up to 1.9.0 (48). The file fills only fields still empty and stops as a whole otherwise. Checked after: names 185 to 186, roles 605 to 692, tastes 205 to 262; no dashes in any field; every `local_note` equal to its composition from the three fields. Tested first on a scratch stack holding production data of the same day, with the weak part on top. The Sussex roles quote the specification's 90 percent rules, allowed as rules rather than dated figures; one Pálava note's "Müller Thurgau" was put back to its proper name, Müller-Thurgau.
  - **Held, not applied:** `grape_notes_round4_weak.sql` (91 fields, mostly where the only second source is a tourism site, an importer, one estate or Vivino: all of Moldova, Cotnari, Murfatlar, Ethiopia, Morocco). Seven fields held back outright, in `round4_held.csv`: five identical Thrace roles that say little, the Krasochoria Lemesou Mavro share (60 or 70 percent, specification unreadable), and Graubünden's "Riesling x Silvaner", a rewrite of the canton's Riesling-Silvaner that waits on the proper name hyphen question.
  - **Left empty on purpose:** no two independent sources for every taste in Moldova, Bulgaria, Cyprus and Serbia, most of Slovenia and Croatia, all of Nashik (every source traces back to one producer) and most of Brazil.
  - **Open, not changed:** twelve existing notes a source questions, in the `round4_*_flags.csv` files, among them Bekaa Cinsault ("a lighter red", Decanter: dense and firmly tannic) and Zenata Syrah ("full bodied", The Wine Society: medium bodied).
- **Grape notes, round 3: Germany, Austria, Portugal and the New World, strong part applied to production 2026-11-23** (product owner: "kan je verder gaan met de wijn rondes?", then after the review at https://claude.ai/artifact/GugFuxS53nZTA2GfSyFEFY, "Pas alleen het sterke deel van ronde 3 toe op productie en merge daarna naar main"). Data only, `supabase/data/enrichment/wine_regions/grape_notes_round3/`. Shown by 1.9.0 (49) and later through the three fields, by older builds through `local_note`.
  - **Applied:** `grape_notes_round3_strong.sql` by `supabase db query --linked --file`: 359 empty region grape fields filled (224 roles, 101 tastes, 34 local names, among them Shiraz in Australia and Steen in South Africa) on 274 links, each with two independent organisations as sources, and `local_note` rebuilt from the three fields for builds up to 1.9.0 (48). The file fills only fields still empty and stops as a whole otherwise. Checked after: names 151 to 185, roles 381 to 605, tastes 104 to 205; no dashes in any field; every `local_note` equal to its composition from the three fields. Tested first on a scratch stack holding production data of the same day, with the weak part on top.
  - **Held, not applied:** `grape_notes_round3_weak.sql` (81 fields resting on a lower tier or sponsored source, such as WineAlign paid by Austrian Wine, ProWein or travel sites). Seventeen fields held back outright: eight South African Shiraz names, three Durbanville roles and the Rutherglen Muscat taste on one organisation each, four German and Wachau tastes on a single source, and Schilcher, which names the wine, not the grape.
  - Each research agent worked in its own folder this round, after round 2's near-miss; no files crossed.
  - **Open, not changed:** twenty existing notes that sources contradict, mostly dated shares and rankings (Central Otago, General Roca, San Juan, Walla Walla) and one spelling (Aragonês), listed in the `round3_*_flags.csv` files; and whether proper names keep their own hyphen (Hemel-en-Aarde, as Müller-Thurgau does), which the round wrote as "Hemel en Aarde".

### Fixed

- **Sheets built on `CsContentSheet` stopped short of the screen's bottom edge.** Reported by the product owner, 2026-11-24, with a screenshot of the friends notification prompt: under the sheet a strip of the dimmed screen showed through ("You accepted"). The shell wrapped its background in `SafeArea`, so the home indicator's inset sat outside the sheet, transparent. The background now runs to the edge and the safe area pads the content inside it. This applies to every sheet on the shell: the push prompts, the update gate, invite sharing and links, and the trip city, venue and members pickers. The prompt's Turn on notifications button now spans the sheet, centred over Not now. Checked by rendering the prompt with an iPhone's 34pt home-indicator inset; full suite green (3132). Not checked on a device.

- **The venue guide's Download Mantelier link was browser blue.** Reported by the product owner, 2026-11-24, with a screenshot of Step 1 on mantelier.app/venue-guide. The link inside the numbered steps had no colour of its own; `.steps a` now takes the ivory of the bold words beside it (ink on a light chapter), still underlined. `site-next/public/venue-guide.html` only.

- **The sign-up mail's button no longer confirms by itself, and the code leads.** Reported by the product owner, 2026-11-24: a new klm.com address got "This link has expired or was already used" on tapping Confirm my email. Production showed the address confirmed 18 seconds after the mail went out and never signed in: the company's mail scanner opened the link first, and since the link and the code are one token, the code in that mail was spent too. The same pattern (confirmed, never signed in, then a password reset) appeared for a ziggo.nl address that evening. The mail also still said "sign in with your email and password" to members signing up with a code, and Outlook showed its em dashes as ",Ai".
  - `supabase/templates/confirmation.html` (subject now "Welcome to Mantelier"): the code first; the button, for password sign-ups (1.8.0), now links to `https://mantelier.app/auth/confirmed?token_hash={{ .TokenHash }}&type=email` instead of GoTrue's `/verify`; no dashes; ASCII only, with entities. `magic_link.html` and `recovery.html` are ASCII only too, and magic_link's header comment named the wrong template.
  - `site-next/public/auth/confirm.html`: with `?token_hash`, the page shows Confirm my email and spends the token only on that tap (POST `/auth/v1/verify`, the session it returns dropped); the token leaves the address bar at once. `/auth/confirmed` is deliberately not a Universal Link, so it opens in the browser even with the app installed. The old `?code` and `#error` paths are unchanged.
  - Tested on a local stack with confirmations on and the new template: a password sign-up with PKCE (as 1.8.0 sends it), a new address by code with PKCE (as 1.9.0 sends it) and both without PKCE each confirm on the first tap and answer `otp_expired` on a second; the code from the same mail still signs in when the button is left alone; the rendered mail has no character above ASCII. Not testable here: the page in a real browser against production, and Outlook's own rendering.
  - **Order matters:** the site must be live before the template is pasted into the dashboard (Authentication, Email Templates, Confirm signup), or new links land on the old page, which ignores `token_hash` and shows "Your account is confirmed" while confirming nothing. **Live 2026-11-24:** merged to main (f8c050f), the page checked live against production with a made-up token (button shown, token cleared from the address bar, the refusal shown as expired), then the template pasted into the dashboard by the product owner ("het is gefixt").

- **Email code sign-in failed on production: codes were 8 digits, the app and the site take 6.** Reported by the product owner, 2026-11-24 ("Je kan een code invullen van 6 tekens en de e-mail geeft er 8"). The app's `EmailCodeScreen` and the site's `/account/sign-in` verify on the sixth digit and stop accepting input there, and `supabase/config.toml` sets `otp_length = 6`, but production's Email OTP Length was 8, so no emailed code could ever match, in 1.9.0 and on mantelier.app alike. No code changed: the product owner set Email OTP Length to 6 in the dashboard (Authentication, Email provider) the same day. Codes already sent stay 8 digits; a new code is needed. **Near-miss, why it slipped through:** auth settings live only in the dashboard, and the schema diff at each version bump (`NEW_MACHINE_SETUP.md` §4) leaves `auth` out entirely, so a setting that differs from `config.toml` is caught by nobody. Worth adding to that check: compare production's auth config (OTP length and expiry, providers, redirect URLs) with `config.toml`.

- **The wine sheet now has a Close control.** Opened from the Cellar's
  Add a wine, the sheet could fill the screen, leaving no backdrop to tap,
  and its scroll view took the swipe down, so a member who changed their
  mind had no way out. It now carries the shared `SheetDismissHandle`,
  like Create Trip, which pops with no result and saves nothing. The same
  sheet serves a visit's wines, so they get it too. Reported by the
  product owner, 2026-11-23. Test: `wine_verdicts_test.dart`.

---

## v1.9.0 (49) — 2026-11-22

1.9.0 (48) plus grapes by region (names only on a region's sheet, the region's own words on the grape screen) and the Mantelier Selection's invitation to suggest a restaurant (product owner: "En dan was er nog een build die je wilde doen toch? laten we dat nog doen"; "van die andere sessie moet ook mergen en naar main"). Built from main after merging `claude/selection-suggest` (one conflict, in this changelog only: the branch's entry sat in an older section; moved here) and the Selection session's data log commit `3a23954`. One migration since 48, `20261101690000_split_region_grape_notes.sql`, applied to production before this build; ledger 175/175. **Schema diff for this bump**, as in `NEW_MACHINE_SETUP.md` §4: all 175 migrations replayed on a scratch stack, then `supabase db dump` of both: the same single quoting difference as for 44 and 47 (`EXTRACT(day ...)` against `EXTRACT("day" ...)`) and six filtered blank lines, the three new `wine_region_grapes` columns identical on both sides; storage and auth identical apart from the same three platform `storage.buckets` triggers in production. `MAPTILER_KEY` present. `flutter analyze` clean, `flutter test` 3,131 passing. Archived with `flutter build ipa --release` (the export fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (49).xcarchive`, version checked with PlistBuddy, entitlements carrying `com.apple.developer.applesignin` and `applinks:mantelier.app`, for upload from the Organizer. Supersedes 48.

### Added
- **The Mantelier Selection invites suggestions** (product owner, 2026-11-22: "Miss a restaurant in our selection, let us know?", copy chosen: "Know a table that belongs here? Tell us."). The Selection catalogue on Guides ends with that one line, text only, in forest green. It opens the existing missing-listing sheet with Restaurant chosen, so suggestions land in the same `missing_listing_reports` table and review as Explore's empty search. No migration.
  - Not tagged with where it came from: `missing_listing_reports` has no column for that, and adding one is a migration. A Selection suggestion and an Explore report read the same in review until then.
  - Checked: a widget test (the line is there, tapping it opens the sheet with only Restaurant chosen); full suite 3091 passing; `flutter analyze` clean. Built for the simulator, but not looked at on it: a fresh simulator needs a production sign-in.

### Changed
- **Grape notes, round 2: Benelux, France, Italy and Spain, strong part applied to production 2026-11-22** (product owner: "ja doe maar" on round 2, then after the review at https://claude.ai/artifact/QJTbMd9XjN5wUVxT76UDZj, "Pas alleen het sterke deel van ronde 2 toe op productie. Het zwakke deel houden we aan"). Data only, `supabase/data/enrichment/wine_regions/grape_notes_round2/`.
  - **Applied:** `grape_notes_round2_strong.sql` by `supabase db query --linked --file`: 201 empty region grape fields filled (136 roles, 62 tastes, 3 local names), each with two independent organisations as sources, and `local_note` rebuilt from the three fields for builds up to 1.9.0 (48); 30 grape fixes on 29 grapes (27 style only: hyphens out of summaries, aged and similar notes; Verdelho and Semillon tastes and the St. Laurent summary with two sources). The file fills only fields still empty and stops as a whole otherwise. Checked after: names 148 to 151, roles 245 to 381, tastes 42 to 104, no dashes in any `local_note`, 29 grapes updated, no hyphenated words left in grape text apart from proper names. Tested first on a scratch stack holding that day's production data, with the weak part on top.
  - **Held, not applied:** `grape_notes_round2_weak.sql` (52 fields: a lower tier or sponsored source, or for the Netherlands two texts from the same applicant's file; Papazkarası's tastes). Six fields held back outright: Blanc Fumé as a Loire wide name (it is Pouilly's), and five resting on one organisation.
  - **Near-miss:** the round 2 agents for France and Spain wrote their working files under the same names in one folder and overwrote each other's. Both rebuilt from their own saved sources and every row was then checked against its own worklist (region and grape ids); none crossed over. Parallel research agents get a folder or prefix each from now on.
  - **Open, not changed:** Corsica Sciaccarellu ("at least 40 percent", two sources say 60), Getariako Txakolina Hondarrabi Zuri ("about 90 percent", sources 85 to 95), Cigales "Tinta del País" (the rules spell it Tinto del País), and eleven grapes still without two sources for their tastes.

- **Grapes by region: names only on the region sheet, the region's own words on the grape screen** (product owner, 2026-11-22: "We kunnen beter onder 'the grapes' echt alleen de druif naam zetten en als je dan doorklikt de uitleg over die druif en de smaken van die druif als ze uit dat gebied komen"; after the audit at https://claude.ai/artifact/XuRXST3Vjxow9RhL5bqopi, "Kies voor drie velden (naam daar, rol, smaak daar)"). Branch `claude/grapes-by-region`, merged into main 2026-11-22.
  - **Migration `20261101690000_split_region_grape_notes.sql`, applied to production 2026-11-22:** `wine_region_grapes` gets `local_name`, `role_note` and `taste_note` beside `local_note`, which builds up to 1.9.0 (48) still show and which the data round keeps correct. Columns only; the table's public read covers them.
  - **App:** `THE GRAPES` lists names only. `GrapeScreen` opened from a region (`fromRegion`) leads with an "In {region}" block: the taste there in serif, else "Called {name} here.", else the role, with the rest below; a region that says nothing gets one quiet "Grown in {region}." line, never made up; a grape the region doesn't list gets no block. "Where it grows" lists names only, the region you came from first. Before the migration the repository falls back to the old note (42703), shown as the lead.
  - **Data round 1, applied to production 2026-11-22** (`supabase/data/enrichment/wine_regions/grape_notes_round1/`, review page https://claude.ai/artifact/57MKeSSFxStkPpBsf1PcXr): all 434 written notes split into the three fields with the audit's fixes, no new facts (148 names, 245 roles, 42 tastes, 57 emptied as repeats, dated figures or off topic); 34 grape corrections with two independent sources each, 13 held back. `grape_notes_round1_v1.sql` keys on ids and checks the count before commit.
  - **How it was applied** (product owner, after reviewing the round: "Test de migratie en ronde 1 eerst op een scratch stack, pas ze dan toe op productie, en merge claude/grapes-by-region naar main voor de volgende build"): every migration replayed on a scratch stack (own project id and ports beside the other sessions' stacks); production's `wine_regions`, `grapes` and `wine_region_grapes` loaded into it read only; round 1 run there: 468 updates, each one row, the count check passed, no dashes, anon reads the new columns over REST. Then a read only check that production's 434 notes still matched the export (0 changed), `supabase db push --linked` (dry run listed only this migration), and the round by `supabase db query --linked --file`. Checked after on production: 377 links with a field set (148 names, 245 roles, 42 tastes), `local_note` rewritten on the same 377, 30 grapes updated (34 statements: some grapes got both tastes and summary), no dashes, Grenache Blanc no longer tastes of plum. `supabase migration list --linked`: local and remote agree, 175/175. Merged into main for the next build.
  - Tests: `test/grapes_by_region_test.dart`; `flutter analyze` clean, `flutter test` 3,130 passing. Seen as rendered screenshots, not on a device.


### Fixed
- The missing-listing sheet's thank-you read "Thank you — we'll take a look." with a dash; now "Thank you, we'll take a look." (no dashes in copy).

---

## v1.9.0 (48) — 2026-11-22

1.9.0 (47) plus editing and deleting estate visits and train and ship journeys, and dates day month year (product owner: "ja bouw dit maar. Alleen wil ik dat je ook nog toevoegd dat de data die je invult voor een bezoek de Europese notatie volgt en niet de Amerikaanse"). Branch `claude/estate-visit-edit`, fast forwarded into main. No migration since 47 (`supabase migration list --linked`: local and remote agree, 174/174), so 47's schema diff stands. `MAPTILER_KEY` present. `flutter analyze` clean, `flutter test` 3,120 passing. Archived with `flutter build ipa --release` (the export fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (48).xcarchive`, version checked with PlistBuddy, entitlements carrying `com.apple.developer.applesignin` and `applinks:mantelier.app`, for upload from the Organizer. Supersedes 47.

### Changed
- **Dates read day month year everywhere** (product owner, 2026-11-22, above). The app had no localizations, so Flutter used its American defaults: a date picker's typed entry was month first (06/02/2019 for 2 June) and its header "Sun, Jun 2". `MaterialApp` now runs in British English (`lib/core/l10n/app_locale.dart`: `en_GB`, `GlobalMaterialLocalizations.delegates`, new SDK dependency `flutter_localizations`, which pins `intl` at 0.20.2, one patch below the 0.20.3 resolved before). The copy stays English; only formatting follows the locale. This reaches every date and time picker in the app, so the venue managers' time pickers (event times, booking window, opening hours) now show a 24 hour clock, as is usual in Europe. The wine's "drunk on" day and an estate's "last on" now show the year too (`formatVenueVisitDate`). Test: the app's own locale settings give 02/06/2019 in the picker's typed entry.

### Fixed
- **Estate visits and train and ship journeys could be added but not changed or removed** (product owner, 2026-11-22: "for the wine estates I can see my visits but I cannot remove or adjust anymore ... It should work similarly with logging visits for hotels and restaurants", then "I see we have the same problem for ships and trains"). The database always allowed it (`vineyard_visits_update`/`_delete`, `journey_travels_update`/`_delete`, own rows only) and `deleteVisit`/`deleteTravel` existed, but no screen called them. Each entry under IN YOUR PASSPORT on an estate's or a journey's page is now an `OwnPassportEntryRow`: tapping it, or Edit in its menu, reopens the sheet it was added with, filled in ("Your visit" / "Your journey", "Save changes"); Delete asks first in the restaurant visit's dialog style and removes the entry and its stamp. New `VineyardRepository.updateVisit` and `JourneyRepository.updateTravel`, with pure `buildVineyardVisitUpdate` (an emptied note cleared to null) and `buildJourneyTravelUpdate` (a cleared route or arrival written as null, `source` never touched). The Passport reloads on return, as it already did. No migration.
- **Estate and journey dates had no year** ("Sun, Jun 2"): `formatMediumDate` leaves it out, so a visit seven years back read like this year's. The page lines and both sheets now use `formatVenueVisitDate` ("2 June 2019"), as restaurant visits do. The sheets' date pickers also reach back to an edited entry's own date when it is older than twenty years.
- Tests: `test/edit_passport_entries_test.dart`. `flutter analyze` clean, `flutter test` 3,119 passing then. Not seen on a device.

### Changed
- **Privacy policy: the website's visit counts** (product owner, 2026-11-22: "Ja, pas het privacybeleid aan voor Cloudflare Web Analytics en zet het live via main. Ik zet daarna de analytics aan in Cloudflare"). `site-next/public/privacy.html` said "we use no third-party analytics", which turning on Cloudflare Web Analytics for the `mantelier` Pages project would make untrue, so the policy changes first, the same order as for every migration the policy has to cover. New section "When you visit this website" (pages, referring site, country, device and browser, load speed; no cookies, nothing stored on the device, totals only), the app's own sentence now says "the app uses no third-party analytics", the legitimate interest line names the website visit counts, and Cloudflare's processor line adds "and counting visits to it". Site text only; no code, no database change. Web Analytics itself is a switch in the Cloudflare dashboard, left to the product owner.

---

## v1.9.0 (47) — 2026-11-22

1.9.0 (46) plus asking members to update (product owner: "oke krijgen we een nieuwe build?"). One migration since 46, `20261101680000_add_app_release.sql`, applied to production before this build; ledger 174/174. **Schema diff for this bump**, as in `NEW_MACHINE_SETUP.md` §4: a full replay on a scratch stack, then `supabase db dump` of both: the same single quoting difference as for 44 (`EXTRACT(day ...)` against `EXTRACT("day" ...)`), `app_release` identical on both sides; storage and auth identical apart from the same three platform `storage.buckets` triggers. `MAPTILER_KEY` present. `flutter analyze` clean, `flutter test` 3,111 passing. Archived with `flutter build ipa --release` in the `claude/update-prompt` worktree, which matches main (the export fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (47).xcarchive`, version checked with PlistBuddy, entitlements carrying `com.apple.developer.applesignin` and `applinks:mantelier.app`, for upload from the Organizer. Supersedes 46.

### Added
- **Asking members to update** (product owner, 2026-11-22: "oke bouw maar", after choosing versions kept in Supabase over asking the App Store). Branch `claude/update-prompt`, merged into main 2026-11-22. Not in a build yet.
  - **Applied to production 2026-11-22** (product owner: "Ja, zet migratie 20261101680000 op productie en push claude/update-prompt naar main"). Checked after: one row, 1.6.0 and 1.0.0, so nobody is asked anything yet; RLS on; anon and authenticated hold SELECT only; a REST read with the app's public key returns the row. `supabase migration list --linked`: local and remote agree, 174/174.
  - New migration `20261101680000_add_app_release.sql`: one row, `latest_version` and `minimum_version`, edited by hand in the dashboard after each App Store release. RLS on, readable by anon and authenticated (the entrance too), no client writes, no function. Seeded at 1.6.0 and 1.0.0, so applying it asks nobody anything until the row is edited.
  - `UpdateGate` above `AuthGate` in `app.dart`: below `minimum_version` a deep green "Time for an update" screen with only Update, over everything; below `latest_version` a sheet "A new version of Mantelier" with Update and Later, once per version (shared_preferences). Checked at launch and on return to the app, at most hourly unless blocked. Versions compare part by part as numbers (1.10.0 is newer than 1.9.0); a missing row, a failed read or an unreadable version asks nothing. Update opens the App Store listing.
  - Works only from the build that carries it; older installs never see it.
  - Checked: a full replay on a scratch stack with the new migration, then on it: anon reads the row, anon can't update, authenticated can't insert, a second row and a malformed version are refused. `flutter analyze` clean, `flutter test` 3,111 passing, new `test/update_gate_test.dart`. Not seen on a device.

---

## v1.9.0 (46) — 2026-11-22

1.9.0 (45) plus the friend link's new message (product owner: "Push f6e4429 naar main en maak een build 46."). No migration since 44 (ledger 173/173), so 44's schema diff stands. `flutter analyze` clean, `flutter test` 3,105 passing. Archived with `flutter build ipa --release` in the `claude/invite-links` worktree, which matches main (the export fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (46).xcarchive`, version checked with PlistBuddy, entitlements carrying `com.apple.developer.applesignin` and `applinks:mantelier.app`, for upload from the Organizer. Supersedes 45.

### Changed
- **The friend link's message** (product owner, 2026-11-22, on the text the share sheet starts with: "het moet worden. Find unique events, experience impeccable hospitality, share memories with friends"). Now "{name} invited you to Mantelier. Find unique events, experience impeccable hospitality, share memories with friends." followed by the link; the invite page on the site uses the same line for a friend link. The visit and trip messages are unchanged. On the site since main reached it on 2026-11-22 (deploy succeeded).

---

## v1.9.0 (45) — 2026-11-22

1.9.0 (44) again under a new build number: the product owner already had a 44 ("die 44 had ik al, kan je een 45 maken?"). Same code as 44, no migration since (ledger 173/173), main unchanged, so 44's schema diff and test run stand. Archived the same way: `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (45).xcarchive`, version checked with PlistBuddy, entitlements carrying `com.apple.developer.applesignin` and `applinks:mantelier.app`, for upload from the Organizer.

---

## v1.9.0 (44) — 2026-11-22

Superseded by 1.9.0 (45) before upload. 1.9.0 (43) plus invite links (product owner, 2026-11-22: "oke then let's do the build"). Built from `claude/invite-links`, which was main at the time (main was fast-forwarded to it the same day). One migration since 43, `20261101670000_add_invite_links.sql`, applied to production before this build; ledger 173/173. **Schema diff for this bump, 2026-11-22**, as in `NEW_MACHINE_SETUP.md` §4: a full replay on a scratch stack, then `supabase db dump` of production against the replay: the only difference is `EXTRACT(day ...)` against `EXTRACT("day" ...)` in `wishlist_planned_month_check`, the two Postgres versions quoting the same expression, plus filtered blank lines. Storage and auth: buckets, every storage and auth policy hash, the `auth.users` triggers and storage RLS identical; production has three more `storage.buckets` triggers (`protect_active_lifecycle_states`, `wake_lifecycle_on_policy_write`, `wake_lifecycle_on_versioning_enable`), all functions in the `storage` schema from production's newer storage service and in none of our migrations, the same platform noise the method already lists. `MAPTILER_KEY` present in `.env`. `flutter analyze` clean, `flutter test` 3,104 passing. No CocoaPods: iOS takes plugins through Swift Package Manager, and the two new ones (`share_plus`, `app_links`) ship Swift packages. Archived with `flutter build ipa --release` in the `claude/invite-links` worktree (the export fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (44).xcarchive`, version checked with PlistBuddy, entitlements carrying `com.apple.developer.applesignin` and `applinks:mantelier.app`, for upload from the Organizer.

### Added
- **Invite links** (product owner, 2026-11-22: "dat wanneer ze via die link de app downloaden ze gelijk die visit, of reis krijgen en dus gelijk jou als vriend"; plan and decisions on https://claude.ai/artifact/RtHCcxFjz7pHsqcPBiGJ24). Branch `claude/invite-links`. Not in a build yet.
  - **Production, 2026-11-22** (product owner: "Ja, zet migratie 20261101670000 op productie en deploy send-push"): `send-push` deployed (an unauthenticated probe gets the function's own `Unauthorized`, so `verify_jwt = false` held and the database's webhook still reaches it; the new copy only runs for the new types, so it is safe before the migration). **Migration applied the same day**, after the product owner allowed `supabase db push` (the first attempt was refused by this session's permission settings and had changed nothing). The push finished normally; checked on production after: `invite_links`, `invite_link_redemptions` and `invite_link_code_attempts` exist with RLS on, `visits.shared_from_visit_id` exists, anon executes only `get_invite_link_preview` and has no grant on the new tables, `get_notifications_v7` is for authenticated only and `get_notifications_v7_base` for nobody, and the push hand-off carries the two new types. `supabase migration list --linked`: local and remote agree, 173/173. **Website live on main the same day** (product owner: "Ja, merge claude/invite-links in main zodat de uitnodigingspagina live gaat"), a fast-forward of main to this branch; the site deploy succeeded. Checked live: the apple-app-site-association lists `/i/*`, `mantelier.app/i/<token>` serves the invite page, and with a made-up token it reaches production and says "This invitation is no longer available". Apple fetches the AASA through its own CDN, so phones may take up to a day to open `/i/` links in the app. Checked before applying: only this file was pending, and production's `notify_push_for_notifications` was byte for byte the 20261101400000 body this migration replaces.
  - **Sharing:** "Who was with you?" on your own visit, "Invite with a link" in a trip's Travelling with sheet, and "Bring someone to Mantelier" at the top of Friends. Each asks one person or a group (up to 12), makes a link `mantelier.app/i/<token>` open for 14 days and opens the iOS share sheet with a message ready to send (`share_plus` 13.3.1, new). Friends lists your links of the last 60 days; Manage shows who used one, with Let in or Decline for a trip request, Remove per person and Cancel link.
  - **Opening:** with the app installed the link opens it (`/i/*` added to both apple-app-site-association files). Without it, `site-next/src/pages/i.astro` shows who invited you and for what (sender's name, place and date, or a trip's name and months, as approved), and its App Store button copies the link on that tap. On the entrance the app offers "Opening an invitation? Paste it" when there is text on the clipboard, which iOS reports without showing it; only that tap reads it, and iOS asks first. The page also shows an eight character code, entered under Friends. The token waits on the phone (`PendingInvite`, shared_preferences) through the sign-up steps.
  - **Accepting:** `InviteLinkGate` sits between `ProfileSetupGate` and `OnboardingGate`, so a new member sees `InviteConfirmScreen` right after "Your Passport is ready" and before the welcome flow; an existing member sees it over whatever is open. Nothing happens without Accept: friends always, the visit unless unticked, the trip directly or, through a group link, once the sender or the trip's owner lets the person in.
  - **A shared visit** is the recipient's own row with only the place, the date and the award; score, notes and price stay the sender's. Its date follows the sender's (`visits.shared_from_visit_id`, two triggers); the recipient's editor explains instead of opening the date picker. If the sender deletes the visit the copy stays and its date becomes free.
  - **Notifications:** four types (`invite_link_accepted`, `invite_link_join_request`, `invite_link_join_approved`, `invite_link_join_declined`) through `get_notifications_v7`; v6 and every older reader and unread count leave them out. The first two are pushed on the friend-request toggle (`send-push`, needs a deploy).
  - **Counting** links sent and redeemed (product owner): straight from the tables, no client analytics event, since `app_usage_events` only takes a fixed list of names. Sent: `select count(*) from invite_links`; redeemed: `select count(*) from invite_link_redemptions where status <> 'removed'`, by `kind` or by week as needed.
  - **Migration** `20261101670000_add_invite_links.sql`: `invite_links`, `invite_link_redemptions`, `invite_link_code_attempts`, all RLS on, no client writes. Every function revokes `public, anon`; only `get_invite_link_preview` is granted back to anon, deliberately, for the web page. Code lookup only for signed-in members, ten misses an hour.
  - **Checked:** a full replay of every migration on a scratch local stack, then a behaviour script against it: preview signed out, redeem by token and by a sloppily typed code, used up, redeemed twice, date lock and propagation, group trip request, approve and decline, Remove of a visit and of a trip place, a deleted original freeing the copy, revoke, the code limit, and `has_function_privilege` for anon (only the preview). `flutter analyze` clean; new `test/invite_link_test.dart`; `send-push` tests 28 passing. **Not tried:** a real phone (Universal Link, the paste prompt, `Clipboard.hasStrings` staying silent, the share sheet, links opened from WhatsApp or Instagram), the web page against production, and push delivery.

### Fixed
- **Code guessing would never have been limited.** The first version raised "code not found" from the same call that recorded the failed attempt, so the error rolled the record back and the limit never counted (caught by the local behaviour script, not in production). A miss now answers with state `not_found` instead of an error, and `redeem_invite_link` takes a token only, so every typed code goes through the counted lookup.
- **Someone turned away from a trip read as "already accepted"** in the first version; a declined or removed use now reads as no longer available for that person.

---

## v1.9.0 (43) — 2026-11-22

1.9.0 (42) plus Ways to sign in with Link Apple, and the website's Apple and email-code sign-in (site only, already live). The product owner asked for it in the same build ("Ja bouw dat maar, voeg het daarna toe aan die build 42, dan kunnen we die bouwen en daarna naar testflight pushen"); 42 was already archived, so this is 43 and 42 is superseded. No migration since 42; ledger 172/172. `flutter analyze` clean, `flutter test` 3,095 passing. Archived with `flutter build ipa --release` (export fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (43).xcarchive`, entitlements carrying `com.apple.developer.applesignin`, for upload from the Organizer to TestFlight.

### Added
- **Ways to sign in, with Link Apple** (product owner, 2026-11-22, after a hidden-email Apple sign-in on the website made a second, empty account: "Ja bouw dat maar"). A new row in Profile's ACCOUNT section opens `SignInMethodsScreen`: the account's email (a code sent there always works) and Apple, linked or not. "Continue with Apple" (one of the titles Apple's guidelines allow on its button) links Apple to the signed-in account with `linkIdentityWithIdToken` (`AuthRepository.linkApple`), so a member can sign in with Apple too, also when Apple hides their email; the authorization code goes to `apple-token` as at sign-in, so deleting the account revokes it. An Apple ID already on another account says so. No unlinking. **Needs "Allow manual linking" on** in the project's Auth settings, else linking answers that it isn't available yet. Tests: `test/sign_in_methods_test.dart`. Seen as a rendered screenshot; linking itself needs a phone and a real Apple ID.

- **The website signs in with Apple and with an email code too** (product owner, 2026-11-22: "we moeten op de website ook kunnen inloggen met apple nu toch? Anders kunnen mensen met die nieuwe accounts daar straks niet inloggen"). `site-next/` only; no migration.
  - `/account/sign-in`: Continue with Apple and Continue with email above the password form ("or with your password"). The email step sends a six digit code and signs in on the sixth digit; two-step sign-in follows where the account has it, as before.
  - Still no sign-up on the site (decision of 2026-11-16): a code is sent only to an address with an account (`shouldCreateUser: false`), and the answer is the same either way ("If … has a Mantelier account, a code is on its way"). An Apple account without a username, never set up in the app, is signed out again with "Make yours in the Mantelier app first". Supabase does create the bare account in that case; the app picks it up at setup with the same Apple ID.
  - Apple's sign-in returns with a `?code=` the page exchanges itself (`flowType: 'pkce'`), to `https://mantelier.app/account/sign-in`, which has to be in the production project's Redirect URLs (Authentication > URL Configuration); added to `config.toml` for the local stack. Production takes it from the dashboard.
  - Checked: `astro build` clean; in the browser at phone width the buttons and the email step open and go back. Not tried: a real code or a real Apple sign-in, both need production and a real account.
  - **Live on main 2026-11-22** (product owner: "Ik heb https://mantelier.app/account/sign-in toegevoegd aan de Redirect URLs. Zet de website-inlog live via main"); the deploy succeeded and the live page shows both buttons. **Found on the live page:** Continue with Apple stopped at Supabase with `Unsupported provider: missing OAuth secret`. The Apple provider had the IDs but no Secret Key (for OAuth), which only the web flow needs; the app's native sign-in never did. New `scripts/apple-oauth-secret.mjs` makes that secret (an ES256 JWT from the Sign in with Apple key, valid six months at most, printed only into the clipboard), tested with a throwaway key. Until the product owner pastes it, the Apple button on the site fails; the email code and the password are unaffected. The secret has to be made again before it expires. **Pasted the same day** by the product owner, with the provider's Client IDs reordered to `app.mantelier.web,app.mantelier` (the Services ID first, for the web flow). Checked after: the site's Apple button now opens Apple's own sign-in ("Gebruik je Apple Account om in te loggen op Mantelier", `client_id=app.mantelier.web`, back to `auth.mantelier.app/auth/v1/callback`). Not yet tried: signing in there, which is where Apple checks the secret.

---

## v1.9.0 (42) — 2026-11-22

1.9.0 (41) plus Friends round one: `claude/friends-together` (PR #15) merged into `claude/signup-flow` and from there into main on 2026-11-22 (product owner, after hearing PR #15 was not in 41: "oke kunnen we dat ook toevoegen?"). Merged without conflicts; no migration, so the schema diff of 41 stands (ledger 172/172). `flutter analyze` clean and `flutter test` 3,090 passing on the merged tree (3,097 on the Friends branch alone, which lacked the sign-up flow's test changes). 1.9.0 (41) was archived before this and is superseded. Itself superseded by 1.9.0 (43). Archived with `flutter build ipa --release` (the export step fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (42).xcarchive`, entitlements carrying `com.apple.developer.applesignin`, for upload from the Organizer. GitHub marks PR #15 merged.

### Added
- **Friends round one** (product owner, 2026-11-22, on the Friends Ideas canvas https://claude.ai/artifact/YDgLjzkQhgQp75ANiLZjfV: "Je mag best een extra tab onder friends zetten ... 2 vind ik ook wel nice naast 1 en 3. Daarnaast vind ik 4 wellicht iets voor later"). Ideas 1, 2 and 3, the parts that need no migration; idea 4 is for later.
  - **Community → Friends:** "Plans in motion" (your venue invites that are pending, or accepted in the last 30 days, and upcoming trips you share with friends), "Coming up with friends" (upcoming events friends are going to or interested in, one row per event, soonest first, with your own intent beside it), and "Loved by your friends" in place of the "Friends' Top Visited" placeholder (places friends scored 8.5 or higher that aren't in your Passport, then wines friends would drink again). Plans and Coming up show only when they have something; Loved keeps its quiet empty line.
  - **Friend profile, Overview:** "Coming up" (their Going and Interested events, the event's own timezone, date-only events kept date-only) and "Recommended by {name}" (their best visit per place scored 8.5 or higher, at places you haven't been).
  - **Friend profile, Together:** "Events you could go to together" (events where you both have an intent) and "Trips together" (upcoming trips you're both on), above the shared wishlist.
  - **Friend profile, new Taste tab:** the countries they eat in most, "Where your tastes meet" (places you've both been, each one's latest score side by side, no overall match figure), their cities (each opens their visits there), and "In {name}'s glass" (their shared wines with verdict and note, Again first).
  - **Reads added, no migration:** `EventAttendanceRepository.getMyIntents`, `PlannedTripsRepository.loadAcceptedMemberIds`, `VenueInviteRepository.loadPlansInMotion` (direct read under the existing `venue_invites_select`), `VisitWineRepository.loadAgainWinesFor`, `VisitedRepository.loadVisitedVenueKeys`, `FriendActivityRepository.loadExtras`. Every one reads only what RLS already lets the viewer see.
  - **No more decorative gold on the friend profile** (product owner, 2026-11-22, seeing it in the simulator: "the gold colour with together looks very odd. Also that gold line is odd"): the active tab's underline, the "Suggest going together" button (now ivory with deep-green text), the Suggest pill and the venue tiles' borders were gold; they are ivory or a hairline now, and gold stays on stars and Keys only, as the design register says.
  - **Seen in the simulator against production data** (one test account with one friend): Loved by your friends with the wines, Recommended by, and the Taste tab all show real rows. Three things fixed from that look: "Most often in the Netherlands" (was "in Netherlands"), the score column headed with the first name only (the full name was cut off), and a small "In their glass" label above friends' wines. Not seen with real data: Plans in motion, Coming up, events together and trips together, since that account had no shared trips, invites or friend intents.
  - **Left out on purpose, pending the product owner:** saved events on a friend's wishlist (RLS lets a friend read them, but "saved" has never meant "shared") and visit notes (friend-readable by RLS, never shown so far). "Propose a few evenings" and inviting a friend to an event need a migration (`venue_invites` takes only restaurants and hotels, and has no dates) and are not built.

---

## v1.9.0 (41) — 2026-11-22

1.9.0 (40) was archived before the sign-up flow and is superseded. Itself superseded by 1.9.0 (42), which adds Friends round one. `claude/signup-flow` fast-forwarded into main on 2026-11-22 (product owner: "Ja, merge claude/signup-flow naar main en maak 1.9.0 (41) klaar om te archiveren"), then again with the Studio work. `flutter analyze` clean, `flutter test` 3,079 passing. Schema diff at the bump (`NEW_MACHINE_SETUP.md` §4), before the Studio migration: all 171 migrations replay cleanly on a fresh scratch stack; the `db dump` diff is the same single quoting line as at 1.7.0, 1.8.0 and 1.9.0 (40), not drift; buckets, `storage`/`auth` policies, the `auth.users` trigger and storage RLS identical, production again having only the three platform triggers on `storage.buckets`. The Studio migration, applied after it, creates one function and nothing else; ledger 172/172. Archived with `flutter build ipa --release`, which worked again from the command line now that Xcode has refreshed the provisioning profile with Sign In with Apple (the export step fails without a command-line Apple account, as expected): `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 1.9.0 (41).xcarchive`, its entitlements carrying `com.apple.developer.applesignin`, for upload from the Organizer.

### Changed
- **A new sign-up flow: one way in, then the Passport filled in one question at a time** (product owner, 2026-11-22: "Ik denk dat we nieuw account aanmaken veel mooier en vloeiender kunnen maken"; canvas at https://claude.ai/artifact/52X3JjNRkYriERiRx2odGe; then "bouw deze aanmeldflow in de app voor 1.9.0, met dezelfde keuzes als op het canvas"). Client only: no migration, no Edge Function, no new data.
  - **The entrance** (`LoginScreen`): the official lockup (`assets/branding/wordmark-ivory.svg`, which already carries the emblem and the tagline; product owner: "you're using the wrong Mantelier Logo"), Continue with Apple, Continue with email, "New or returning, it is the same step" with the terms, and a quiet "I have a password". Sign-in and sign-up are no longer two doors.
  - **Signing in with a password** moved, unchanged, to its own `PasswordSignInScreen`: the form, the unconfirmed-email resend and Forgot password?.
  - **Making an account with a password is gone**: `SignupScreen` and its test are deleted, so no new member waits on a confirmation link. Existing password accounts keep working, and the confirmation link handling in `AuthGate` stays for links already sent.
  - **Continue with email** (`EmailCodeScreen`): "Your email", then "Check your mail" with six boxes over one invisible field, so typing, pasting and iOS's one-time-code suggestion from Mail all work; the sixth digit verifies, no button; "Send a new code" after a minute (Supabase's own wait between codes), "Other address", and "Use my password instead".
  - **Setting up** (`ProfileSetupScreen`), one question per screen with the Passport's data page filling in above (`PassportPreviewCard`): the name (Apple's, said so), a username made from it (`UsernameRules.suggestionsFor`: first.last, firstlast, first.l, flast, accents dropped) checked at once with up to three free alternatives, and home, preselected from the device region with the Benelux and neighbours listed and a search for the rest, or Skip. A refused save returns to the username with the reason.
  - **Passport issued**: the page with the member number, the issue date and a green welcome stamp (stamp ink, not gold), on the leather cover; "Show me around" opens the welcome flow as before. Its last page also says "Your Passport is ready"; left as it is for now.
  - The shared step layout (`AuthStepLayout`, `AuthBackButton`, `AuthStepProgress`, `AuthQuietAction`) is in `auth_presentation.dart`.
  - Tests: `sign_in_options_test.dart` rewritten for the flow (the code boxes and the minute, the three questions, Skip, a refused save, a short phone at 1.4x text), `auth_screens_test.dart` for the entrance and the password screen, the unconfirmed-email tests now on `PasswordSignInScreen`. `flutter analyze` clean, `flutter test` 3,079 passing. Seen as rendered screenshots with the bundled fonts rather than in the simulator: driving the simulator's input was unreliable this time, and the product owner's own simulator is signed in.

### Added
- **Studio shows what was added since its first report: wine, estates, trains and ships, friends, sign-in, push, reminders and news** (product owner, 2026-11-22: "van alle dingen die we hebben toegevoegd de afgelopen tijd wil ik ook de data hebben in mantelier studio. Zeker nu we het hele wijn ding hebben toegevoegd ook. Dus dit nog voor die nieuwe build"). Studio is its own site, so nothing here ships in the app build.
  - **Migration `20261101660000_add_studio_features_report.sql`, applied to production 2026-11-22** (product owner: "Ja, pas de Studio-migratie toe op productie, deploy Studio"; the dry run listed only it; ledger 172/172; anon has no execute, authenticated has; run once read-only as an aal2 admin inside a rolled-back transaction, it returned production's counts without error): one more SECURITY DEFINER report, `admin_studio_features_report(p_days)`, with the same guard as `admin_studio_report` (aal2 first, then `is_admin()`) and its own `revoke execute ... from public, anon`. Counts only; a tasting note is counted, never returned. Sign-in method comes from `auth.users`/`auth.identities`: an Apple identity, else a non-empty password, else an email code.
  - Tested on a fresh local replay of all 172 migrations: anon has no execute, an aal1 session gets `mfa_required`, an aal2 admin gets the report, and two Cellar wines (one Would drink again with a note at home, one at an estate without a verdict) counted as they should.
  - **Studio** (`studio/index.html`, `studio/studio.js`): under the existing overview, Wine (tiles, verdicts, the Cellar's settings, estates, the estates most linked), Travel and wishlists (trains and ships, wishlist by kind), Members (signing in, friends, reminders and push) and News. If the report fails, those panels say so and the rest of the overview stands. Deployed with `scripts/deploy-studio.sh` at `5bc7db7`; studio.mantelier.app serves `studio.js?v=5bc7db7`, which calls the new report. Not yet seen in a browser: Studio needs an admin's two-step sign-in.

### Fixed
- **A test that only passed on timing** (`signup_confirmation_link_test.dart`, "a later session clears the notice"): it expected the app two frames after sign-in, but the gate chain (ProfileSetupGate, then OnboardingGate) needs three. It began failing with this change without any gate changing; why the extra frame appeared now was not found. Now pumps three frames, with a comment.

---

## v1.9.0 (40) — 2026-11-22

From `claude/sign-in-options`, fast-forwarded into main on 2026-11-22, on top of the site detail pages merged earlier the same day. `flutter analyze` clean and `flutter test` 3,086 passing on the bumped tree. Gone live in order: the privacy policy, the migration, the two functions (details under Added). Schema diff at the bump (`NEW_MACHINE_SETUP.md` §4): all 171 migrations replay cleanly on a fresh scratch stack; the `db dump` diff is the same single quoting line as at 1.7.0 and 1.8.0 plus blank lines, not drift; buckets, `storage`/`auth` policies, the `auth.users` trigger and storage RLS identical, production again having only the three platform triggers on `storage.buckets`. **`flutter build ipa --release` refused to archive**: the cached "iOS Team Provisioning Profile: app.mantelier" lacks the Sign In with Apple capability and entitlement, and the command line has no Apple account to fetch a new one. It recurs with every new capability. Archived from Xcode instead (Product, Archive), which refreshes the profile with the signed in account: `~/Library/Developer/Xcode/Archives/2026-11-22/Runner 22-11-2026, 13.10.xcarchive`, 1.9.0 (40), its entitlements carrying `com.apple.developer.applesignin`, for upload from the Organizer. Both email templates (Magic Link with subject "Your Mantelier sign-in code", and Confirm signup) pasted into the dashboard by the product owner the same day.

### Added
- **Sign in with Apple and with a code by email** (product owner, 2026-11-22: "Can we do extra login options? I was thinking e-mail, apple login and phone number"; plan at https://claude.ai/artifact/AczNFsnx2mooX18g1N3iwS; "build sign in with Apple and the email code in the app, keeping passwords"). Phone sign-in waits, by the plan: an SMS provider per message, SMS pumping, and a new personal data item.
  - **The login screen** offers Continue with Apple (iOS only, Apple's own white button) and Continue with email above the password form, which stays for members who have a password (`LoginScreen`).
  - **Continue with email** (`EmailCodeScreen`): the address, then a six digit code (`signInWithOtp`, `verifyOTP` type email). A new address becomes a new account; nothing says whether an address had one.
  - **Profile setup** (`ProfileSetupScreen`, `ProfileSetupGate` in `AuthGate`): an account made with Apple or a code has no username, so name, username and country come before the welcome flow, with the terms agreement; Apple's name, shared only the first time, is offered. Production had 0 of 30 profiles without a username, so no existing member sees it. A failed check opens the app rather than locking anyone out.
  - **Sign in with Apple, natively** (`sign_in_with_apple`, `signInWithIdToken` with a SHA-256 nonce; entitlement `com.apple.developer.applesignin` in `RunnerProfile.entitlements`). Same-email accounts are linked by Supabase; a hidden Apple address makes a new account.
  - **Revoking Apple on account deletion**, as App Review requires (5.1.1(v)): the app hands Apple's one-time authorization code to a new Edge Function, `apple-token`, which exchanges it for a refresh token and keeps it in `public.apple_sign_in_tokens` (service_role only); `delete-account` revokes it before deleting the user, best-effort and logged, never blocking a deletion. Both sign with a key that has Sign in with Apple enabled: `APPLE_SIGNIN_KEY_P8`/`APPLE_SIGNIN_KEY_ID`, else the push key `APNS_KEY_P8`/`APNS_KEY_ID` once Sign in with Apple is enabled on it. Shared code in `supabase/functions/_shared/apple_sign_in.ts`.
  - **Email templates:** a new sign-in code mail (`supabase/templates/magic_link.html`, in `config.toml`), and the confirmation mail now also carries the code, for new addresses. Production takes both from the dashboard, pasted by hand.
  - **Privacy policy** (`site-next/public/privacy.html`, and the fallback `site/privacy.html`): signing in with a code or with Apple, what Apple gives us and the token kept only for deletion.
  - **Gone live 2026-11-22 in the planned order** (product owner: "Merge claude/sign-in-options into main so the privacy policy goes live, apply the migration, deploy apple-token and delete-account, then tell me which email templates to paste and build the next version"). The Apple key secrets `APPLE_SIGNIN_KEY_P8`, `APPLE_SIGNIN_KEY_ID` and `APPLE_TEAM_ID` were set by the product owner from the terminal, never shown here; listed present, and `APPLE_TEAM_ID`'s digest equals `APNS_TEAM_ID`'s. Main fast-forwarded to the branch and the site deploy succeeded; the live `/privacy` names Sign in with Apple. Then `20261101650000_add_apple_sign_in_tokens.sql`, whose dry run listed only it: RLS on, no policy, no select for anon or authenticated; ledger 171/171 in agreement. The header now says applied (changed before the apply, not after). Then `apple-token` and `delete-account` deployed; both answer 401 to a call without a session. Not yet seen: a real Apple sign-in storing a token, and a deletion revoking one; both need a device and an account to spend. The two email templates are pasted in the dashboard by hand.
  - Tests: `test/sign_in_options_test.dart` (the login options, a cancelled and a failed Apple sign-in, the code screen's steps, profile setup, AuthGate's routing), `supabase/functions/_shared/apple_sign_in.test.ts` (client secret claims, exchange, revoke, config fallback), two more in `delete-account/index.test.ts` (revoke before delete; a failed revoke never keeps the account). The login tests scroll to the password button, which now sits lower. `flutter analyze` clean, `flutter test` 3,086 passing, `deno test` 26 passing. Not seen in the simulator: the signed-in session there is the product owner's, and showing the login screen would sign it out.

### Fixed
- **Push notifications never reached a phone since they were introduced** (product owner, 2026-11-22: "I don't think the push notifications are currently working. I am not getting any messages on my phone, only in app"). Every call from the database to `send-push` came back 401: the vault's `send_push_webhook_secret` held the placeholder brackets from the migration's own example (`<...>`) around a value that differed from the function's `SEND_PUSH_WEBHOOK_SECRET` as well. Found by comparing their SHA-256 digests, without reading either value. **Fixed in production 2026-11-22**: one new 64 character value set in both places (`supabase secrets set` and `vault.update_secret`), never printed; digests then matched; an empty call made exactly as the trigger makes it returned 200 where every earlier one returned 401. The APNs key, the function and the 9 registered devices were fine all along. Notifications from before the fix are not sent again. Not yet seen: a real push arriving on a phone.

### Changed
- **Website: event and restaurant pages in the Keynote style, a Filters affordance on /events, and a calmer header** (product owner, 2026-11-22, after the design review of 2026-11-21 at https://claude.ai/artifact/BwQgmW2wd6Ed8zhtQ1UDem: "Begin met de event- en restaurantpagina's (1), daarna de eventfilter en sortering (2) en de navigatie (3)"). Branch `claude/site-detail-pages`, `site-next/` only, no database change. Previewed on next.mantelier.pages.dev, then **merged into `main` on 2026-11-22** (product owner: "Ja, merge PR #14 naar main zodat het live gaat op mantelier.app"), which publishes it.
  - **Event and restaurant pages** (`src/pages/events/[slug].astro`, `src/pages/restaurants/[slug].astro`): a green band with a breadcrumb, the title, the host and place, and a figure set large (the event's days on a claret tile; the restaurant's strongest current recognition, gold only for MICHELIN stars), then a reading column with a sticky facts card beside it, on the header's edges (1200px) instead of a half-empty left column. Restaurants on an event show their stars. The Going call to action reads "Say you’re going in the app", "Event website" is left out when it is the ticket link, and the sign-in and ticket links have room to tap. No photo or about text yet: production holds no published venue photo, no approved about text and no event image (all three counted 0 on 2026-11-22), so the pages are typographic until they exist.
  - **/events:** one Filters button (country and kind, each listed with its count) with a quiet summary of what is on and a Clear, kept in the address (`?country=NL&type=Dinner`); it runs in the browser after HideEnded, so an ended event stays hidden. The featured evening is now the next Benelux event that hasn't begun, else the next festival as before.
  - **Header:** Events first; Trends leaves the header until it has content (its page stays). Phone header links are 44px tall. A short page keeps its footer at the bottom of the screen.

### Fixed
- **Events on one day were in id order, not time order** (`src/lib/events.ts`): the read ordered `start_date,id`, so on 22 Nov a 13:00 lunch came before a 12:30 dinner on /events and the home page. Now `start_date,start_time.asc.nullsfirst,id`: date-only events first, then by local start time. It recurs wherever an order names only the date; the app orders the same way and may want the same tiebreak.

---

## v1.8.0 (39) — 2026-11-21

Merged into main on 2026-11-21 from `claude/wine-regions` (wine regions rounds 1 to 7, the wine verdicts and wines kept without a visit, the wine-list search fixes), `claude/journey-visuals-2` (train and ship pages, round two) and `claude/relaxed-mirzakhani-0618b5` (stamp text inside its frame). Conflicts in this changelog only; both sides kept. `flutter analyze` clean and `flutter test` 3,075 passing on the merged tree. Order for the wine verdicts, as their migration requires: the privacy policy (`site-next/public/privacy.html`) published first, then `20261101640000_add_wine_verdicts_and_cellar_wines.sql`, then this build. Done that way on 2026-11-21 (product owner: "push main so the updated privacy policy goes live on mantelier.app, then apply the wine verdicts migration to production, run the schema diff, and archive 1.8.0 (39)"): main pushed and the site deploy succeeded, the live `/privacy` names the verdicts; then the migration, whose dry run listed only it: `visit_wines` gains its two columns, `cellar_wines` exists with RLS on and four policies, anon has no select and the REST read is refused (401); ledger 170/170, local and remote in agreement. Schema diff at the bump (`NEW_MACHINE_SETUP.md` §4): all 170 migrations replay cleanly on a fresh scratch stack; the `db dump` diff is the same single quoting line as at 1.7.0 plus blank lines, not drift; buckets, `storage`/`auth` policies, the `auth.users` trigger and storage RLS identical, production again having only the three platform triggers on `storage.buckets`. Archived with `flutter build ipa --release` (the export step fails without a command-line Apple account, as expected) and copied to `~/Library/Developer/Xcode/Archives/2026-11-21/Runner 1.8.0 (39).xcarchive` for upload from the Organizer.

### Added
- **Wine verdicts, and wines kept without a visit** (product owner, 2026-11-21: "Stel je kan bijhouden wat je echt lekker vond zou je later zelf die wijn kunnen bestellen"; plan with mockups at https://claude.ai/artifact/FR6GKmiV91PrSzmJ48XHJb, decisions the same day, then "jaa dat wine verdicts plan mag je bouwen"). Step 1 of three; step 2 links a wine to its estate's shop, step 3 is wine merchants.
  - **A verdict per wine:** Would drink again, It was fine or Not for me, and "A line to remember it by" (up to 280 characters), in the wine sheet on a visit and in the Cellar. All optional. Tapping the chosen verdict again clears it. Shown beside the wine as "Again" in claret, or a quieter "Fine" / "Not for me"; the note in italics under it. Never gold, never a score, never a stamp.
  - **Wines without a visit:** "Add a wine" in the Cellar asks where (At home, At an estate, Somewhere else, with an optional place) and when, then the usual fields. The estate link works as on a visit: picked by the member, never matched by name.
  - **The Cellar:** wines from visits and kept ones together, newest first; one filter at the top, All wines or Would drink again with its count (a filter, not a sort, by decision); every wine opens for editing.
  - **An estate's page:** "You'd drink 2 of their wines again" over the member's wines from that estate, with the count and the last day.
  - **Who sees it:** friends see the verdict and note wherever they see the wine (product owner: "dit mogen vrienden altijd zien inclusief notitie"): on a visit shared with friends, and every wine kept without a visit. A wine on a private visit stays private, or the visit itself would show.
  - **Migration `20261101640000_add_wine_verdicts_and_cellar_wines.sql`, applied 2026-11-21 after the privacy policy went live (see this version's notes).** Adds `visit_wines.verdict` and `tasting_note` (additive; 1.6.0 and 1.7.x select fixed columns and never see them) and a new `cellar_wines` table, not a nullable `visit_wines.visit_id`, since shipped builds cast every visit wine's `visit_id` to a string and would break on a row without one. RLS: the owner writes; the owner and accepted friends read. No function. Checked on a fresh scratch stack with all 169 migrations: the owner and a friend read a kept wine with its note, a stranger reads nothing, a friend updates nothing.
  - **Reads degrade step by step** (verdict and estate, then estate only, then the original columns), and `cellar_wines` is read only when it exists, so this build shows wines against a database without the migration; saving a verdict or a kept wine needs it. **Order:** the privacy policy first (`site-next/public/privacy.html`, the live one, and `site/privacy.html`, the fallback: verdicts and notes, wines kept without a visit, who sees them, and deletion), then the migration, then a build.
  - Tests: `test/wine_verdicts_test.dart` (verdict values, which columns go to which table, setting and day, the row with its verdict and note, the sheet's new parts, the estate line). `flutter analyze` clean, `flutter test` 3,053 passing. Seen in the simulator against production (read only, nothing saved): the Cellar with the filter and Add a wine, and the sheet for a kept wine. Fixed on the way: the taller sheet ran under the status bar; it now stops below it (`useSafeArea`).
- **Wine regions, round 7: more of the New World and Asia** (product owner, 2026-11-21: "oke kan je nog meer ontbrekende wijngebieden toevoegen?"). `supabase/data/enrichment/wine_regions/wine_regions_seed_round7_v1.sql`, generated by `world_batch/build_round7_batch.py`, adds 37 regions (wr_0239 to wr_0275), 34 drawn and 3 points, 9 grapes (gr_0178 to gr_0186: Bonarda, País, Durif, Muscat à Petits Grains Rouges, Colombard, Viognier, Barbera, Delaware, L'Acadie Blanc), 84 wine-list names and synonyms on four existing grapes (Steen for Chenin Blanc, Hanepoot, Carignane, Cabernet Gernischt for Carménère). No migration: every country is already in `countries`.
  - **Drawn:** Chile's Elqui, Limarí, Aconcagua, San Antonio (with Leyda), Maule, Itata and Biobío from the comunas Decreto 464 lists (BCN); Argentina's I.G.s Añelo and General Roca (one departamento each, where 90% and 70% of their provinces' vineyards are, not the whole Patagonian provinces) and San Juan (IGN Argentina); Altos de Pinto Bandeira (Embrapa's DO line, no licence stated); Eden Valley, Mornington Peninsula, Heathcote, Rutherglen, Beechworth, Orange, Mudgee, Great Southern and Canberra District (Wine Australia, CC BY 4.0); Hemel-en-Aarde inside Walker Bay, Durbanville, Tulbagh, Robertson, Cederberg and Breedekloof (SAWIS/VinPro, no licence stated); Santa Lucia Highlands, Anderson Valley, Lodi, Sierra Foothills and Monticello (TTB, CC0); Nova Scotia (StatCan, OGL Canada; its wine law takes the whole province); Yamagata and Osaka (MLIT N03, CC BY 4.0). **Points:** Prince Edward County, Nashik, Yantai.
  - **País** is its own grape (Listán Prieto, Mission, Criolla Chica), not an alias of Listán Negro, which a 2022 DNA study treats as distinct.
  - **Near-miss:** each group's geometry is copied into `outlines/geometry/` under its file name, and round 7's `sa_units.geojson` overwrote the Americas file of the same name; the build then failed on 90 missing units. Restored from git before anything was committed; round 7's files are now `sa7_units`, `au_za7_units` and `na_asia7_units`. The import now refuses to overwrite a geometry file holding other units.
  - Checked on a fresh scratch stack with all 170 migrations: every content file from the first seed loads in order (275 regions, 238 drawn, 186 grapes, 800 names, 990 links); the outlines already in production are unchanged. Then **loaded into production 2026-11-21** (product owner: "Load wine regions round 7 into production, then show them in the simulator"): before 238 regions (204 drawn), 177 grapes (to gr_0177), 716 names (to wa_0716), 836 links; after 275 regions (238 drawn), 186 grapes (to gr_0186), 800 names, 990 links, matching the scratch run; all 238 outlines in production equal `outlines.json`; anon reads Eden Valley and cannot insert a grape (401); ledger unchanged (content only), `20261101640000` still local only on purpose. Seen in the simulator: "Leyda" finding Valle de San Antonio and its Leyda zone, and San Antonio fitted on the globe below Casablanca.
- **Wine regions, round 6: Eastern Europe and the Eastern Mediterranean** (product owner, 2026-11-21: "Start round 6: Eastern Europe and the Eastern Mediterranean (Moravia, Romania, Bulgaria, Serbia, Moldova, Armenia, Israel, Cyprus, Turkey, more of Greece), same method as before"). `supabase/data/enrichment/wine_regions/wine_regions_seed_round6_v1.sql`, generated by `world_batch/build_round6_batch.py`, adds 26 regions (wr_0213 to wr_0238), 12 drawn and 14 points, 31 grapes (gr_0147 to gr_0177), 44 wine-list names and synonyms on eleven existing grapes (among them Rulandské bílé, šedé and modré, Ryzlink rýnský, Burgund Mare, Tămâioasă Românească, Moschoudi); Crete gains Mandilaria, held back in round 5 and now sourced twice.
  - **Drawn:** Morava (vyhláška 254/2010 Sb. as amended in 2025, its katastrální území resolved to obce through ČÚZK RÚIAN), Dealu Mare, Cotnari and Murfatlar (EU single documents, villages checked against INS SIRUTA), Rapsani, Mantinia, Goumenissa, Patras (the union of the four Patras PDOs, named as appellations; they overlap without nesting), Drama, Paros, Monemvasia (Greek technical files, ELSTAT 2021 settlements) and Commandaria (its 14 communities).
  - **Points:** Melnik and Krasochoria Lemesou (every unit only partly in), Sakar, Fruška Gora (a boundary line), Moldova's Codru, Ștefan Vodă and Valul lui Traian (not in eAmbrosia; their national delimitation is a 1:500,000 paper map), Samos (its text is unreadable), Vayots Dzor (no registered GI found), Israel's Galilee, Judean Hills and Negev, Turkey's Thrace and Cappadocia (no wine GI; Avşa, Turkey's one, is a 21 km² island, held).
  - **Israel, by the internationally recognised borders:** nothing is drawn or named beyond the pre-1967 lines. The Golan, the Samarian and Judean Mountains beyond the Green Line and Yatir are held back; each point was checked against OCHA's State of Palestine and Syria boundaries. The Judea and Negev appellation names wait until their registered maps can be seen.
  - Needs migration `20261101630000_add_md_am_il_cy_countries.sql` (Moldova, Armenia, Israel and Cyprus in `countries`; data only, no function).
  - Checked on a fresh scratch stack with all 170 migrations: every content file from the first seed loads in order (238 regions, 204 drawn, 177 grapes, 716 names, 836 links); the outlines already in production are unchanged.
  - **Applied to production 2026-11-21** (product owner: "Apply the MD/AM/IL/CY countries migration and load wine regions round 6 into production, then show them in the simulator"). The dry run listed the countries migration and the unapplied wine verdicts one; the verdicts file was set aside for the push (it waits for the privacy policy) and put back after, so the second dry run and the push listed only `20261101630000`. MD, AM, IL and CY absent before, present after. Before 212 regions (192 drawn), 146 grapes, 672 names, 726 links; after 238 regions (204 drawn), 177 grapes (to gr_0177), 716 names, 836 links, matching the scratch run; all 204 outlines in production equal `outlines.json`; anon reads Commandaria and cannot insert a grape (401). Ledger: 169 applied, local and remote in agreement; `20261101640000` (wine verdicts) local only, on purpose. Seen in the simulator: "Morava" finding Moravia with its grapes, and Moravia on the globe north of Austria's regions.
- **Wine regions, round 1: the classics, Lebanon and Uruguay** (product owner, 2026-11-21: "ja begin daar maar mee"). `supabase/data/enrichment/wine_regions/wine_regions_seed_classics_v1.sql`, generated by `world_batch/build_classics_batch.py`, adds 38 regions in round 1: Germany (Rheingau, Pfalz, Rheinhessen, Nahe, Franken, Baden, Ahr), Italy (Valpolicella, Soave, Prosecco, Alto Adige, Friuli, Etna, Franciacorta, Taurasi), Spain (Priorat, Rías Baixas, Jerez, Penedès, Rueda, Bierzo, Toro), Portugal (Vinho Verde, Dão, Bairrada, Madeira, Setúbal), France (Alsace, Beaujolais, Languedoc, Roussillon, Provence, Jura, Cahors, Savoie), Uruguay (Canelones, Maldonado) and Lebanon (Bekaa Valley, a point: Lebanon has no legally defined wine region). 41 grapes and 163 wine-list names. Grapes are matched across countries: Silvaner carries Sylvaner, Albariño Alvarinho, Carignan Cariñena, Samsó and Mazuelo. Boundaries from the municipalities each official text lists (EU product specifications, INAO commune lists, pliegos, disciplinari), on Eurostat LAU; Uruguay from INE Uruguay's departments. Held back with reasons in each region's notes: Württemberg, Alentejo, Colares, Friuli Colli Orientali (no commune list), Mount Lebanon.
  - **Real overlaps are kept.** The sliver fix now removes an overlap only when it is under 6% of the smaller region. Larger ones are real and stay: the Beaujolais crus are also inside AOC Bourgogne (26%), and the Valpolicella and Soave texts both list Verona and the eastern valleys (57%).
- **Wine regions, round 2: Europe wider** (product owner, 2026-11-21: "kunnen we al met 2: Europa breder?"), in the same seed so its grapes reuse round 1's. 16 regions: Hungary (Tokaj, Villány, Eger, Somló), Slovenia (Goriška Brda, Vipavska dolina: their texts draw a line, so they are approximated by the municipalities it crosses, marked partial), Greece (Santorini, Naoussa, Nemea), Belgium (Hagelandse, Haspengouwse and Heuvellandse wijn, Côtes de Sambre et Meuse), Luxembourg (Moselle Luxembourgeoise), England (Sussex: East and West Sussex from ONS, OGL v3, with Brighton and Hove, which the specification's map includes) and Georgia (Kakheti, its eight municipalities, from OCHA COD-AB / Geostat, CC BY-IGO). 13 more grapes (Furmint, Hárslevelű, Kadarka, Portugieser, Juhfark, Assyrtiko, Xinomavro, Agiorgitiko, Elbling, Saperavi, Rkatsiteli, Mtsvane Kakhuri, Kisi) and 53 more names, among them Kakheti's 20 appellations. Held back: Amyndeon, Badacsony, Štajerska Slovenija, Kent (no designation), Côtes de Grevenmacher and Côtes de Remich (no current official text). Needs the migration `20261101620000_add_ge_country.sql` (Georgia in `countries`; data only, no function).
  - **An overlap across a national border is always a sliver** (the Mosel against the Luxembourg Moselle, Brda against Friuli), whatever its share. The 71 outlines in production are unchanged.
  - Checked on a fresh scratch stack with all 168 migrations: every content file from the first seed loads in order (133 regions, 124 drawn, 104 grapes, 424 names, 465 links). Then **applied to production 2026-11-21**, rounds 1 and 2 together: the dry run listed only `20261101620000_add_ge_country.sql`; Georgia absent before, present after; before 79 regions, 50 grapes (to gr_0050), 208 names (to wa_0208); after 133 regions (124 drawn), 104 grapes, 424 names, 465 links, matching the scratch run; all 124 outlines in production equal `outlines.json`; anon reads Tokaj and cannot insert a grape (401); ledger 168/168. Seen in the simulator (welcome skipped on the product owner's say-so, which marks that account's welcome as seen): the new regions over Europe, Tokaj's page with Furmint and Hárslevelű and its outline against the Slovak border, and Kakheti fitted whole.
- **Wine regions, round 4: more of the Americas, Japan and China, and the European regions held back** (product owner, 2026-11-21: "oke laten we nog meer wijngebieden toevoegen"). `supabase/data/enrichment/wine_regions/wine_regions_seed_round4_v1.sql`, generated by `world_batch/build_round4_batch.py`, adds 26 regions (wr_0134 to wr_0159), 19 drawn and 7 points, 9 grapes (Vidal Blanc, Koshu, Muscat Bailey A, Kerner, Marselan, Kéknyelű, Schioppettino, Picolit, Malvasia de Colares) and 83 wine-list names. No migration: every country was already in `countries`.
  - **Drawn:** United States (Sta. Rita Hills, Santa Maria Valley, Russian River Valley, Columbia Valley, Walla Walla Valley inside it, Santa Cruz Mountains) from TTB's AVA polygons (CC0), checked against 27 CFR part 9; Long Island from the Census Bureau's Nassau and Suffolk outlines, since TTB's polygon runs into the water (7,312 km² against the regulation's ~3,030). Brazil: Vale dos Vinhedos from Embrapa's DO line (its dataset states no licence), Vale do São Francisco from five IBGE municipalities. Mexico: Querétaro, the country's one wine GI (IMPI, DOF 2025), the whole state from INEGI. Japan: the NTA's GIs Yamanashi, Hokkaido and Nagano are whole prefectures, from MLIT N03 2026 (CC BY 4.0); Hokkaido leaves out the islands Russia administers. Europe, earlier held back: Württemberg from the 274 Gemarkungen its specification numbers (LGL Baden-Württemberg, dl-de/by-2-0; Stetten, 761, not in the register, stays out) plus its Bavarian Bodensee Gemeinden; Vulkanland Steiermark per Weingesetz § 21; Badacsony from the amended specification; Amyndeon with its two renamed communities resolved; Friuli Colli Orientali from the new specification's 19 comuni "in tutto o in parte", all partial; Colares from DGT's pre-2013 freguesias.
  - **Points, with no official geometry:** Niagara Peninsula and Okanagan Valley (their official maps are PDFs only), Campanha Gaúcha (Embrapa's layer not obtainable, two districts only partly inside), Valle de Guadalupe (no GI), the Helan Mountain East Foothill (defined by 30 townships and state farms), Alentejo and Štajerska Slovenija (defined by boundary lines).
  - Checked on a fresh scratch stack with all 168 migrations: every content file from the first seed loads in order (159 regions, 143 drawn, 113 grapes, 507 names, 590 links); the 124 outlines already in production are unchanged in `outlines.json`. Then **loaded into production 2026-11-21** (product owner: "Load wine regions round 4 into production, then show them in the simulator"): before 133 regions (124 drawn), 104 grapes, 424 names, 465 links, all 13 countries present; after 159 regions (143 drawn), 113 grapes (to gr_0113), 507 names, 590 links, matching the scratch run; all 143 outlines in production equal `outlines.json`; anon reads Yamanashi and cannot insert a grape (401); ledger unchanged at 168/168 (content only). Seen in the simulator: Alentejo and Badacsony over Europe, Koshu found by the wine-list search, Yamanashi's page and its outline against Nagano's, and Columbia Valley with Walla Walla inside it and the Okanagan point above.
- **Wine regions, round 5: Europe filled in** (product owner, 2026-11-21: "Start round 5: fill Europe (Italy, Spain, the rest of Germany and Austria, Portugal, France's southwest and Corsica, Greece's Crete), same method as before"). `supabase/data/enrichment/wine_regions/wine_regions_seed_round5_v1.sql`, generated by `world_batch/build_round5_batch.py`, adds 53 regions (wr_0160 to wr_0212), 49 drawn and 4 points, 33 grapes (gr_0114 to gr_0146) and 165 wine-list names, and gives eight existing grapes the synonyms the research confirmed (Cannonau for Grenache, Chiavennasca for Nebbiolo, Pinot Bianco, Aragonez, Nielluccio, Malvoisie de Corse, Bouchy, Moschato Aspro). No migration.
  - **Italy (16):** Abruzzo, Verdicchio di Matelica, Primitivo di Manduria, Sardinia (the whole island: Cannonau di Sardegna's text says "regione Sardegna"), Gallura inside it, Marsala, Cerasuolo di Vittoria, Trentodoc, Lugana, Lambrusco di Sorbara and Grasparossa, Montefalco, Fiano di Avellino, Greco di Tufo, from the MASAF disciplinari; Castelli di Jesi and Valtellina are points (boundary lines only). **Spain (15):** Valdeorras, Ribeiro, Monterrei, Getariako and Bizkaiko Txakolina (whole provinces, as their texts say), Navarra, Cigales, Somontano, Calatayud, Campo de Borja, Jumilla, Montsant, Cava (157 municipios in ten provinces, drawn as the scatter it is) and the Canary Islands, from the pliegos; Ribeira Sacra a point (its parishes make 19 of 20 municipios partial). **Germany (4):** Mittelrhein, Saale-Unstrut, Sachsen, Hessische Bergstraße, so all 13 Anbaugebiete are in; Gemarkungen resolved to their Gemeinden through each Land's ALKIS register. **Austria (8):** Wien, Carnuntum, Thermenregion, Traisental, Weststeiermark, Rosalia, Mittelburgenland, Eisenberg, per Weingesetz § 21 and the DAC Verordnungen. **Portugal (3):** Lisboa (the IG; its DOs need pre-2013 freguesia parts), Tejo, and Açores as a point (land below 100 m). **France (6):** Jurançon, Madiran, Bergerac, Gaillac, Irouléguy and Corsica, from INAO's commune lists. **Greece:** Crete, from its seven PDO specifications.
  - **Baden gains Malsch** (Gemarkung 3260 resolved through LGL Baden-Württemberg's register to DE_08226046, Rhein-Neckar-Kreis; held back since round 1). Baden is the only existing outline that changes.
  - Held back with reasons in each region's notes, among them Zierfandler, Rotgipfler and Neuburger (no second readable source), Mandilaria and Kotsifali, the Lisboa DOs as their own outlines, and a handful of single places whose name and register disagree (Breitscheid, Graitschen, Glashütte, Sansoaín).
  - Checked on a fresh scratch stack with all 168 migrations: every content file from the first seed loads in order (212 regions, 192 drawn, 146 grapes, 672 names, 726 links). Then **loaded into production 2026-11-21** (product owner: "Load wine regions round 5 into production, then show them in the simulator"): before 159 regions (143 drawn), 113 grapes (to gr_0113), 507 names (to wa_0507), 590 links; after 212 regions (192 drawn), 146 grapes (to gr_0146), 672 names, 726 links, matching the scratch run; all 192 outlines in production equal `outlines.json`, Baden's with Malsch; Grenache reads `{Garnacha,Cannonau}`; anon reads Sardinia and cannot insert a name (401); ledger unchanged at 168/168 (content only). Seen in the simulator: the new regions over Europe (Sachsen, Sardinia, Corsica, Jumilla, Cerasuolo di Vittoria, the Castelli di Jesi point), "Cannonau" finding Sardinia and Cannonau di Sardegna, and Sardinia fitted whole with Gallura inside it and Corsica above.

### Fixed
- **The wine-list search no longer autocorrects wine names** (seen in the simulator, 2026-11-21: tapping a result turned "Kakheti" into "Katherine", which matched nothing). `CsSearchField` takes `autocorrect` (default true, so other searches are unchanged); the wine-list search turns it and suggestions off.
- **A region found by search is always fitted on the globe.** Flying to a region never zoomed out, so Kakheti, reached from a close-up of Tokaj, opened zoomed in past its own edges. A tapped region still stays as close as it was; one found by search now fits.

### Changed
- **Everyone sees the welcome flow once more** (product owner, 2026-11-21, after 1.6.0 went live in the App Store: "reset alles maar nu"). `profiles.has_seen_welcome` set back to false for all 23 profiles that had it (28 profiles; 0 seen afterwards), so members opening 1.7.x see the new six-page welcome. Accepted trade-off, named to the product owner beforehand: members still on 1.6.0 from the App Store see the old welcome again once, since that build reads the same flag. Data only, no migration.
- **The signed-in pages in the Keynote style** (product owner, 2026-11-21: "ik wil achter de login ook aanpakken, dat is nu heel matig"; after the designs, "je mag het bouwen"; after the preview, "Ja, zet de pagina's achter de login en de venues-tekst live op mantelier.app"). Branch `claude/site-visuals-20cbbb`, **merged into `main` on 2026-11-21**.
  - **Account home** (`/account`): a welcome with the member's Passport beside it (entries, countries and stars, read as the Passport page reads them), the next three evenings they are Going to or Interested in, and a tile for each section, with the unread count on Notifications.
  - **Sign in:** the form on an ivory card beside "Your Passport, on the web."; the steps, the two-step code and every message are unchanged.
  - **Lists** (wishlist, your events, following, friends, notifications, the globe's places, a friend's page, a visit): white rounded cards in a grid, group headings in light Spectral, tabs as one segmented control. Notifications stay one column, newest first. Wishlist, events and friends pages gain a one-line intro.
- **"Venues", not "kitchens"** (product owner, 2026-11-21: "Ik zie veel 'the kitchens you follow' maar dan gaat het over hotels, restaurants en events ... Dit gaat vaker mis, kan je dat overal veranderen?"): the home page, the features list on `/app` and the journey page say "Follow the venues you love"; the journey's first stop says "Lotte follows Ciel Bleu". A literal kitchen stays a kitchen ("a collaboration with another kitchen" for hosts, "who runs the kitchen" in the app). The app had no "kitchens you follow" copy.
- **The website in direction B, "Keynote"** (product owner, 2026-11-21: "Mantelier x Art gallery x Apple design"; from four concepts on the design canvas, "Werk richting B (Keynote) verder uit", then "Ja, bouw richting B in site-next/ op een eigen branch, eerst als preview op next.mantelier.pages.dev, nog niet naar main"; after the preview, "Ja dit is top, zet maar live"). Branch `claude/site-visuals-20cbbb`, **merged into `main` on 2026-11-21**, which publishes it to mantelier.app.
  - **Type:** the app's own fonts, Spectral and Hanken Grotesk, replace Cormorant Garamond and IBM Plex across `site-next/src`. Large headlines are Spectral Light. The static pages in `public/` (Privacy, Terms, Journey, the guides for hosts) keep their own styling for now.
  - **Navigation:** a slim glass bar that stays at the top while scrolling. The footer is the deepest green.
  - **Home:** a centred hero with three app screenshots from the lookbook (demo content), a sideways row of the next eight events as cards, a Passport story where the phone holds still while three steps scroll by, one restaurant across every guide (same rule as before), a claret wine section with a drawn globe, tiles for the wishlist, friends and the latest interview, the latest stories, and a closing call to the App Store.
  - **Events:** a centred hero, then a featured festival, chosen by rule (the next one not cancelled that hasn't begun, else one already running) and shown in type only, since we hold no photo of the event itself; event rows carry their type as a label. Unknown clock times stay unshown, as before.
  - **Section headers** on every other page are larger and lighter. `AppCta` gains a large size.
  - Copy without dashes: "four hands dinners" on the events page.
  - **Headlines rewritten after the preview** (product owner: "Shared, if you choose en die A wishlist, by place. Dat klinkt gek, de zinnen daaronder zijn prima"): clipped headlines with a comma read oddly, so they are plain sentences now, the text under them unchanged. Home: "Dinners that happen only once.", "Follow the kitchens you love.", "Plan it together.", "Keep every evening.", "See what every guide says.", "Know what is in your glass.", "Also in the app.", "Save places for later.", "Share only what you want."; the interview tile shows the story's opening lines instead of its date; the events page closes with "Going? Tell your friends.". The same titles in `src/lib/app-features.ts` (shown on `/app`) changed with them.
- **The new site becomes mantelier.app, with the app's features up to 1.7** (product owner, 2026-11-21: "Kan je in een aparte sessie de website updaten?"; then "We kunnen ook de nieuwe website pakken, daar wel gewoon alles al opzetten tot 1.7"; then "Ja, bouw het zo, inclusief automatisch publiceren naar mantelier.app elke drie uur"). The old `site/` still said the app was coming, asked for a waiting list and listed events that had passed, while Mantelier 1.6.0 has been on the App Store since 2026-11-20 (id6806217056). Branch `claude/website-update-790380`; **not merged and not live**: merging it into `main` is what publishes it.
  - **Launch switches** (`site-next/src/config.ts`): `HIDDEN = false`, so pages carry a canonical link instead of noindex; `public/_headers` no longer sends `X-Robots-Tag: noindex` and `robots.txt` allows everything; `APP_STORE_URL` is the store link without a country, so every "Get the app" and "in the app" call to action now links to the App Store.
  - **The static pages moved into `site-next/public/`** as they were: Privacy, Terms, Support, Hosts, Journey, the venue guide and the lookbook with their screenshots, `auth/` (the confirm and reset links the app sends), `.well-known/apple-app-site-association` (still served as JSON), `brand/`, `_redirects` (`/auth/confirmed`) and the share image. The footer links are relative now, with The app and The journey added.
  - **New page `/app`** and an **"In the app" band on the home page**: events, every guide in one place (with private chefs, trains, ships and the 50 Best Vineyards), wine regions on the globe, the wishlist by place with the planned month and the booking reminder, the Passport with journeys and estate visits, friends. One list in `src/lib/app-features.ts`, every line checked against this changelog; no counts.
  - **/journey** has the App Store button where its waiting-list form was. The venue guide's "Download Mantelier" links to the store.
  - **No dashes in the site's own copy** (product owner: they read as machine written): event dates read "19 to 22 Nov 2026" and times "19:00 to 23:00"; an empty guide score is a middle dot; page titles use "|"; the em dashes in Privacy, Terms, Support and the auth pages are rewritten as full stops, colons or brackets. Dashes inside venue names and venue-written event text are data and stay.
  - **Privacy, updated 21 November 2026**, for what the app already records and did not say: trains and ships you travelled on (since 1.6.0), wine estates you visited (1.7.0), the month you'd like to go to a wishlisted restaurant (owner only) and the booking reminder push; friends' visibility and account deletion name journeys and estate visits (both tables cascade from `profiles`); the waiting list is described in the past tense; Google Fonts is named for the website and app versions before 1.6.1, since the app bundles its fonts since then.
  - **Published automatically** (`.github/workflows/site-next.yml`): from `main` every three hours and on each push to `site-next/`, to the Pages production branch, which is mantelier.app; from any other branch still to the `next` preview. The "already deployed" cache key now includes the target, so an output sent to the preview is never mistaken for one already live.
  - `site/` stays in the repository as a fallback only; deploying it by hand would replace the new site until the next scheduled run.

### Fixed
- **A stamp's text ran out of its frame on the welcome flow's Passport page** (product owner, 2026-11-21, page 5 of the welcome flow). The third sample stamp, the double frame printing "Four hands" in Copenhagen with a dinner, put "COPENHAGEN · DK" on the top border and the date on the bottom one. Cause: a name of 10 characters or fewer gets the largest size (30pt on the double frame); "FOUR HANDS" is too wide for one line at that size, so it was balanced onto 2 lines, and the stack (city, 2 name lines, award, rule, date and the gaps) came out taller than the frame. `fitStampNameBalanced` capped every width and nothing capped the height. It now takes an optional `maxHeight` and steps down through the smaller sizes until the name fits it too; `DoubleFramePainter` and `OvalPainter` pass the height their border has left once every other line is in. The oval had the same fault with any short name that wraps; the welcome's own oval ("Stay") never did. Both are real Passport designs, so this also fixes members' own stamps with such names (a single long word like "Plénitude" overran the double frame the same way). Names that already fitted are drawn exactly as before.
  - **Near miss, why no test caught it:** the welcome flow tests at 320×640 to 440×956 look for Flutter overflow errors, and a `CustomPainter` drawing past its own shape never raises one; nor does phone size change anything, since every stamp is drawn at its fixed design size and scaled whole by a `FittedBox`. The painter tests only asserted that painting doesn't throw. New `test/passport_stamp_frame_fit_test.dart` renders the double frame and the oval with the welcome sample and five harder names and checks the band between each stamp's two borders holds no ink; on the old painters 4 of its 12 cases fail.
  - **Not fixed:** the lozenge design overruns its band the same way with a short name that wraps. It is not on the welcome page and is laid out differently; left for its own change.
  - **Checked:** `flutter analyze` clean on the changed files; the stamp, Passport and welcome flow tests pass (224); page 5 seen in the iOS simulator on the iPhone 17e with all three stamps inside their borders.
- **The lozenge stamp's date ran over its banderole** (the lozenge left open by the entry above). A short name that wraps, such as "MMMMM WWWW" with three stars in Copenhagen, was set on 2 lines at the largest size (19pt), and the name and date together stood taller than the banderole's inner rule: the date sat on the lower rule. Same cause as the double frame: the name's width was capped, its height was not. `LozengePainter` now passes `fitStampNameBalanced` the height the inner rule leaves once the date and the gap are in (3pt clear above and below), so such a name steps down to one line at a smaller size. Names that already fitted are drawn exactly as before: rendered before and after, the welcome sample, a middle length name, a long name and two single words come out byte for byte identical; only the two wrapping cases changed.
  - **Test:** `test/passport_stamp_frame_fit_test.dart` now checks the strip between the banderole's two rules on the lozenge too, with the same six names. On the old painter 2 of the 6 fail (the wrapping name with and without an award); all 18 pass now.
  - **Not fixed:** the city in the lozenge's upper point truncates ("COPENHA…", "HONG KO…") with any name, because the point is narrow where the city sits. It does not depend on the name and changes how every long city reads, so it is left for its own change.
  - **Checked:** `flutter analyze` clean on the changed files; the stamp, Passport and welcome flow tests pass (220).
- **Canonical links pointed at `.html` addresses** (`https://mantelier.app/app.html`, `/index.html`), which Pages redirects. Harmless while the site was hidden (it had noindex instead), wrong the moment it is indexed. `Base.astro` now drops `.html` and a trailing `index`. Near miss: it only showed because launching turned the canonical on.

### Checked
- Signed-in pages: `npm run build` passes. Sign in looked at in a local preview at 1440 wide and 375 pt with no horizontal scroll. The account home and wishlist were looked at with their scripts removed and sample content filled in by hand, since signing in to production is not something I may do: layout only. **Not checked:** any signed-in page with a real session, and the account home's data calls (they reuse the Passport, events and notification helpers the other pages already use).
- `npm run build` builds 3,766 pages from production. In a local preview at 1440 wide and at 375 pt: home and events show every section, no horizontal scroll, no console errors; the card row starts inside the page margin; the featured festival is Weinberg Arlberg (3 to 13 Dec). Guides looked at as a sample of the other section pages. **Not checked:** every other page one by one, the signed-in account pages, and the preview deploy itself (it runs on push).
- `npm run build` in `site-next/` builds 3,766 pages from production. Every root-relative link and image in `dist/` resolves to a file. In a local preview at 375 pt and desktop: home, `/app`, `/journey`, Privacy, the venue guide (12 images) and the lookbook (17 images) load with no horizontal scroll and no broken image; the journey script passes a syntax check after the form was removed. The workflow file parses as YAML; it has not run, since it only runs once it is on `main` or on push.
- **Not checked:** the workflow's first production deploy, and the live site; both happen on merge.

### Changed
- **Train and ship pages, round two** (product owner, 2026-11-21: "kan je met een paar visualisaties komen om deze pagina's van ships en trains nog mooier te maken? Die onboard cabins met die vierkantjes en rondjes doen ook niet zoveel voor mij"; on the canvas https://claude.ai/artifact/1CJcQx1zLaMjXSxMyPCAH5: "Bouw A (reisroute), B1 (manifest in plaats van de vierkantjes), C (de tafel aan boord) en D (de stempel). E laten we weg."). All from data the journeys already have; no schema or data change.
  - **The itinerary:** under the globe, the selected route stop by stop as a vertical rail (`JourneyItinerary`): Depart, every stop the operator names, Arrive or Return. Where a route crosses a border, a stop carries its country (from `countries`, one lookup, only when a route spans more than one). A journey with one drawn route no longer repeats it in a Routes list.
  - **The cabin manifest replaces the squares and portholes** (`JourneyCabinManifest`, `JourneyCabins` removed): when the cabins text names its types with counts, a menu card with dotted leaders and the total; any other cabins text stays the operator's sentence.
  - **The table aboard** (`JourneyDining`, was "Dining"): the dining text as an italic pull quote between two brass rules, and the dining partners as a short list with city and their own MICHELIN stars (gold, as everywhere a star is drawn), each opening the restaurant. `getDiningPartners` now reads name, city and stars from `restaurants_full`.
  - **The stamp you travel for** (`JourneyPassportStamps`): after a confirmed travel, the Passport's own stamp for it (same design, ink and tilt, all derived from the travel id); before, an uninked dashed outline with the journey's name and "Not yet in your Passport.", never a drawn stamp, since a real one carries a date there is none of yet.
  - A travel spanning two days now reads "19 Nov 2026 to 21 Nov 2026" instead of using a dash.
  Tests: `test/journey_visuals_test.dart` (manifest, itinerary borders and round trip, the table aboard, the uninked stamp). Checked in the simulator on the Andean Explorer (itinerary, inked stamp), the Royal Scotsman (round trip, three partner restaurants, uninked stamp) and the Venice Simplon-Orient-Express (border labels, manifest).

### Fixed
- **Manifest counts not flush right**, caught in the simulator before commit: the cabin name and the dotted leader were both flexible and split the line in half, so a long name ("L'Observatoire Suite") wrapped and every count sat at a different place. The name now takes its own width up to most of the line and the leader fills the rest.

---

## v1.7.1 (38) — 2026-11-20

Merged into main on 2026-11-20 from `claude/wine-regions` (the wine regions of South Africa, Australia, New Zealand, Croatia, Switzerland and Austria; neighbouring regions meeting edge to edge) and `claude/journey-visuals-f7b7ec` (visuals on the train and ship pages: figures, the route globe, cabins). One conflict, in this changelog only: both added entries under Unreleased; both kept. All database changes this build reads were applied to production before the build. `flutter analyze` clean and `flutter test` 3,038 passing on the merged tree. Schema diff at the bump (2026-11-20, per `NEW_MACHINE_SETUP.md` §4): all 167 migrations replay cleanly on a fresh scratch stack; ledger 167/167. The `db dump` diff is the same single quoting line as at 1.7.0, not drift; buckets, `storage`/`auth` policies, the `auth.users` trigger and storage RLS hash identical, production again having only the three platform triggers on `storage.buckets`.

### Added
- **Wine regions of South Africa, Australia, New Zealand, Croatia, Switzerland and Austria** (product owner, 2026-11-20: "can you add the wine regions of South-Africa, Australia and New zeeland?", then "Austra, Swiss and Croatia", and "let's try to draw the borders as good as possible"). `supabase/data/enrichment/wine_regions/wine_regions_seed_world_v1.sql`, generated by `world_batch/build_world_batch.py`, adds 43 regions, all drawn, 19 grapes (among them Pinotage, Semillon, Grüner Veltliner, Blaufränkisch, Zweigelt, Chasselas, Petite Arvine, Malvazija Istarska, Plavac Mali, Graševina) and 165 wine-list names (DAC levels and Ortsweine, Swiss Grand Crus, Dingač, Australian subregions, New Zealand GIs within a region). Grapes are matched to the catalogue by name and alias, never added twice: Welschriesling becomes an alias of Graševina, Austria's Blaufränkisch merges with Croatia's.
  - **Boundaries:** Australia from Wine Australia's own GI polygons (CC BY 4.0). New Zealand from Stats NZ territorial authorities and meshblocks (CC BY 4.0), exact for Central Otago, Hawke's Bay, Wairarapa and Gisborne, and approximating the registered GI for Marlborough (0.4% off), Nelson (0.5%) and North Canterbury (1.5%); IPONZ's registered polygons are not licensed for publication and were used only to measure the difference. Croatia (Pravilnik o vinogradarstvu NN 81/2022, Annex I), Switzerland (cantonal AOC rules) and Austria (Weingesetz 2009 § 21 and the DAC Verordnungen) from the municipalities their texts list, on Eurostat LAU. Graubünden is drawn as its official wine region, the Bündner Rheintal, not the whole canton its AOC covers. South Africa from the SAWIS/VinPro Wine of Origin layer, which matches the official list of districts and wards exactly but states **no licence**: permission from SAWIS/VinPro is still to be asked.
  - **Style:** only claims two independent sources support; every source in each country's `style.json`. Few regions got red-wine scales or pairings, since few had two agreeing sources.
  - Checked on a fresh scratch stack: every content file from the first seed to this one loads in order (79 regions, 71 drawn, 50 grapes, 208 names, 291 links), and renders on the real globe for the Alps and Croatia, New Zealand and the Cape. Then **loaded into production 2026-11-20**: before, 36 regions, 31 grapes (to gr_0031), 43 names (to wa_0043), nothing for the six countries; after, 79 regions (71 drawn; all 43 new ones drawn), 50 grapes, 208 names, 291 links; anon reads Wachau and cannot insert a name (401); ledger unchanged at 166/166 (content only). Seen in the simulator: the new regions over Europe, and "Stellenbosch" flying to the Cape with its neighbours drawn. Known detail: neighbouring regions are smoothed separately, so thin slivers show where shared borders overlap at close zoom (Paarl, Stellenbosch, Franschhoek).

### Fixed
- **Slivers between neighbouring wine regions** (product owner, 2026-11-20: "Fix the slivers where neighbouring wine regions overlap at close zoom"). Each region was simplified on its own, so neighbours overlapped along shared borders in thin bands (33 pairs, up to 62 km², e.g. Marlborough and North Canterbury, Paarl and Stellenbosch) that painted darker at close zoom. `scripts/build_wine_region_outlines.py` now removes each overlap from the later region, so neighbours meet edge to edge; a region more than half inside another (Vijlen in Mergelland, Valle de Uco in Mendoza, Lavaux in Vaud) is nesting and stays. What remains is under 1 km² per pair, from rounding coordinates to ~100 m. **Applied to production 2026-11-20**: all 71 outlines rewritten; production then matched `outlines.json` coordinate for coordinate, and its largest non-nested overlap was 0.77 km². Seen in the simulator: Paarl, Stellenbosch and Franschhoek meet along single lines.
- **Each outline's stored source named Eurostat LAU even where the boundary came from elsewhere.** `outline_source` now names the dataset the region's units actually come from: TTB, the US Census Bureau, Wine Australia, Stats NZ, IGN Argentina, BCN Chile, SAWIS/VinPro, PDOK, or Eurostat LAU. Near-miss: the note was written once for the European case and never revisited when other datasets joined.
- **Train and ship pages made visual** (product owner, 2026-11-20, looking at the Belmond Andean Explorer page: "can you do some visualisations ... for the train and ship page"; on the mockups, https://claude.ai/artifact/5zs3EfaBjditJgs62dzuR1: "if we do the route visualization then we do need to have the route, not just show a line"; then "build ... figures, globe with the real routes drawn, cabins. Routes without stops stay as text"). Three additions to `JourneyDetailScreen`, each drawn only from what the journey states:
  - **Figures:** a quiet row of serif numbers under the summary (routes, nights of a single route, cabins or suites, guests, countries), at most three, and none when fewer than two are known.
  - **Where it runs / sails:** the app's own globe (`GlobePainter`, the bundled Natural Earth outlines) in a static panel, the journey's countries lit. Where the route's stops are on record (`journey_route_stops`, now read by `JourneyRepository.getRouteStops`, one query per page), the route is drawn stop to stop along great circles, its start and end named, other routes faint behind it. Tapping a route in the list shows it on the globe and scrolls the globe back into view. Without stops the globe frames the countries: an archipelago whole, a country without its overseas territories. Routes without stops stay as text, with no marker.
  - **On board:** one window per cabin on a train, one porthole per cabin on a ship, grouped by cabin type where the text names them, only when the cabins text states its numbers (`parseCabins`); a text without numbers stays text.
  Tests: `test/journey_visuals_test.dart` (parsing every cabins text in production, the figures rules, drawable routes, globe framing, the route path, the cabin marks). Checked in the simulator on the Andean Explorer, the Orient Express (8 routes, tapping between them), the Royal Scotsman (drawn and text-only routes side by side) and Amandira (a ship with no routes).
- **Route stops for trains and ships, loaded into production 2026-11-20** (product owner, looking at the journey page mockups: "if we do the route visualization then we do need to have the route, not just show a line"; then "Yes, apply the countries prerequisite and the route stops to production"). 132 ordered stops with coordinates on 25 of the 38 routes, in the existing `journey_route_stops` table (public read was already in place; no schema change). Stops come only from each operator's own itinerary, coordinates from the named station or, where the operator names none, the town; every row's source URL, coordinate source and note is in `supabase/data/enrichment/journeys/journey_route_stops_20261120.csv`, loaded by `journey_route_stops_seed_20261120.sql`, which matches on `route_code` and refuses to run if a code does not resolve or a route already has stops. The app does not read the stops yet; drawing them on the journey page is the next step.
- **Migration `20261101610000_add_ro_bg_ba_countries.sql`, applied to production 2026-11-20.** Adds Romania, Bulgaria and Bosnia and Herzegovina to `countries`, which stops in Bucharest, Sinaia, Brașov, Sofia, Plovdiv, Sarajevo and Mostar need. No function created. Dry run listed only this migration; ledger 167/167 afterwards; the three rows read back.

- **Near-misses held back, not drawn** (`supabase/data/enrichment/journeys/journey_route_stops_HELD_BACK.md`). 13 routes have no stops because the operator's own pages disagree with each other or with our route row: the Orient Express Portofino and Amalfi Coast trains end at Santa Margherita Ligure and Pompeii; four Royal Scotsman and three Britannic Explorer routes have maps and day texts naming different stations; Tiger Express never names where the train ends; Napoléon's pages skip and repeat days. The Corinthian's Marseille to Rome route matches no voyage on sale (the only one sailed in July 2026), so that route row itself looks stale; logged, not changed. The stops file was first written against a `countries` table that lacked RO, BG and BA, which the scratch run caught as a foreign key failure before anything reached production.
- **Lines between stops are straight.** The stops are real, the track geometry is not stored, so a two-stop route (most Venice Simplon-Orient-Express routes, Mizukaze) can only ever draw as one arc.

---

## v1.7.0 (37) — 2026-11-20

Merged into main on 2026-11-20 from `claude/wine-regions` (the wine-regions globe, its outlines and content, the 1,000x zoom, the vineyard staging file) and `claude/welcome-flow-c0a99f` (the new first-launch welcome flow). One conflict, in this changelog only: both branches added entries under Unreleased; both kept. The database changes this build reads (`20261101580000`, `20261101590000`, `20261101600000` and the wine content) were applied to production before the build. `flutter analyze` clean and `flutter test` 3,020 passing on the merged tree. Schema diff at the bump (2026-11-20, per `NEW_MACHINE_SETUP.md` §4): all 166 migrations replay cleanly on a fresh scratch stack; ledger 166/166. The `db dump` diff is the same single line as at 1.6.1, `EXTRACT(day …)` against `EXTRACT("day" …)` in `wishlist_planned_month_check`, a pg_dump quoting difference, not drift. Buckets, `storage`/`auth` policies, the `auth.users` trigger and storage RLS hash identical; production again has only the three platform triggers on `storage.buckets` from the newer hosted storage service.

### Added
- **Wine regions on the globe** (product owner, 2026-11-20: "a wine variant of the globe... tap a region and see what grapes grow there and what taste that gives"; on the canvas https://claude.ai/artifact/DHKUpxQhmfhfu5bhAz61vp: "just build it and fine-tune"). My Map gets a "My places | Wine regions" toggle. It shows only on your own map, and only once published regions exist.
  - **Globe:** in wine mode it turns to Europe and draws each region as a soft claret patch around a point, with its name when zoomed in, never as a border. A ring marks regions you have logged a wine from (through the estate the wine is linked to; free-text producers are never matched by name).
  - **Region sheet:** tapping a region opens what it is, its grapes and what they become there, a red from here on a 1–5 body/acidity/tannin scale, what it goes with, the names a wine list uses for it, how its labels rank quality, and how many of your wines come from it.
  - **Grape page:** what you taste, how it feels, where it grows and what that changes, and "Like this? Try ...".
  - **Wine-list search:** "On the wine list? Search a region or grape" matches regions, list names (Meursault, Barolo) and grapes, including aliases such as Bourgogne and Spätburgunder, on stored names only.
  - Where else to reach this (Cellar, Explore) is left for later, by decision.
- **Migration `20261101580000_add_wine_regions.sql`, applied to production 2026-11-20.** Adds `wine_regions`, `grapes`, `wine_region_grapes` and `wine_appellations` as editorial reference content: RLS, world-readable once `publication_status = 'published'`, no client write, select-only grants. Also adds a nullable `vineyards.wine_region_id`. No function is created. Replayed with all earlier migrations on a scratch stack: it applies cleanly, and anon can read the tables but not write them. On production: the dry run listed only this migration, the four tables were empty before content was loaded, and the ledger reads 164/164 afterwards. Anon can read and cannot insert, an authenticated user cannot update, and RLS is on for all four tables (four policies).
- **First content, draft, loaded into production 2026-11-20** (product owner: "I'll fine-tune the texts in the app"): `supabase/data/enrichment/wine_regions/wine_regions_seed_v1.sql`, with 11 regions, 17 grapes, 23 region–grape links and 33 wine-list names. It is our own editorial text from general wine knowledge, with approximate region centres. Every row needs checking against a reference and a `source_url` before publishing. Loaded cleanly on the scratch stack after one fix (`similar` is a reserved word); production counts match (11/17/23/33, 6 similar-grape links). There is no in-app editor for these texts yet: changes go through SQL or the dashboard.
- **Wine regions drawn as their real shape** (product owner, 2026-11-20: "Can we draw the wine regions instead of having these red dots? ... more zoom on the globe too"; then "Build the outlines from each region's official list of communes, merged and simplified, with the source stored per region"). Each region is the union of the municipalities in its official specification (INAO for France; the MAPA pliegos for Rioja and Ribera del Duero; the EU technical file for the Douro; the Rhineland-Palatinate specification for the Mosel; the MASAF disciplinari for Piedmont and Tuscany), on Eurostat GISCO LAU 2024 boundaries, simplified to about 1 km by `scripts/build_wine_region_outlines.py`. Nothing traced by hand. 3,374 municipalities across the eleven regions, 25 KB of outlines in all. Sources, counts and every judgement call: `supabase/data/enrichment/wine_regions/outlines/README.md` and the per-region notes.
  - A municipality only partly in a zone is drawn whole and marked partial. One that a specification includes only as an enclave, a single village or a few named estates is left out (Miranda de Ebro, Burgo de Osma, four Douro freguesias). Two Piedmont names that match no comune are held back, not guessed.
  - **Globe:** a region with an outline is drawn as its claret shape with a fine edge once it is 8 px across, as the patch below that. Its name sits on its point. Taps hit the shape. Tapping a region, or choosing one in the wine-list search, flies in until the whole region fills the view (up to 40×).
  - **Migration `20261101590000_add_wine_region_outlines.sql`, applied to production 2026-11-20, with all eleven outlines:** nullable `outline` (jsonb polygons), `outline_source` and `outline_source_url` on `wine_regions`, with checks that an outline is an array and always carries its source. Covered by the existing RLS and select grant. No function. Replayed with every earlier migration on a scratch stack: applies cleanly, all eleven outlines load (28 KB), both checks refuse bad rows, anon reads them and cannot write (401). The app reads `outline` and, until the migration is applied, falls back to loading without it (42703), so nothing breaks in between. On production: the dry run listed only this migration; the columns existed and were empty before loading; afterwards all eleven regions carry an outline and a source, both checks are in place, the ledger reads 165/165, and anon reads an outline but cannot write it (401). Seen in the simulator: all eleven shapes over Europe, and Tuscany filling the view after a tap. The outlines are more detailed than the globe's own Natural Earth 1:50m coastline, so small islands the globe doesn't draw (Elba and the Tuscan islands) show as claret on open sea.
- **The nine Dutch wine regions** (product owner, 2026-11-20: "can we add the Dutch wine regions?"; then "All 9 separately"). From each BOB product dossier on RVO's official list: `supabase/data/enrichment/wine_regions/wine_regions_seed_nl_v1.sql` adds the regions (summaries keep to what the dossier says about soil, climate and style; no pairing or red-wine scale, which the dossiers don't give) and ten grapes they grow (Solaris, Johanniter, Souvignier Gris, Regent, Auxerrois, Müller-Thurgau, Pinot Gris, Cabernet Cortis, Pinotin, Cabernet Blanc; their texts are our draft), each region linked only to grapes its dossier permits. Six are drawn: Achterhoek-Winterswijk, Twente and Schouwen-Duiveland exactly; Mergelland, Vijlen and Oolde from official units finer than a municipality where the text called for it (BAG woonplaats, CBS buurt and wijken, PDOK open data), still somewhat larger than the zone. Maasvallei Limburg, Rivierenland and Voerendaalse Bergen are published with a point only: no official unit draws them without misstating them 3–7x. Checked on a scratch stack, then **loaded into production 2026-11-20**: before, production had 11 regions, 17 grapes and no Dutch rows; after, 20 regions (17 with an outline), 27 grapes (9 with a "like this? try" link), every Dutch region with its grapes, anon reads all nine and cannot insert a grape (401), and the migration ledger unchanged at 165/165 (content only, no migration). Seen in the simulator: the Mergelland page with its grapes, then Mergelland filling the view with Vijlen inside it and Voerendaalse Bergen and Maasvallei Limburg as patches. A patch now shrinks to 5 pt (was 14) so the small Dutch regions don't merge into one blur at the Europe view; taps keep their 44 pt target.
  - **The globe zooms to 1,000×** (was 60×), so a region a few km across can be seen: Vijlen's 3 km is about 80 pt wide at full zoom. A cluster of the member's own places still separates at the old 60× (`globePlacesMaxZoom`), so My places behaves as before. Smaller regions are painted, and hit, on top of larger ones (Vijlen inside Mergelland). The globe's own 1:50m country borders read coarse at that zoom.
- **Wine regions of the USA, Argentina and Chile** (product owner, 2026-11-20: "I want to add the wine regions in North and South-America"; first batch "USA" and "Argentina + Chile"). `supabase/data/enrichment/wine_regions/wine_regions_seed_americas_v1.sql` adds eleven regions, all drawn from official areas: Napa Valley, Willamette Valley, Paso Robles and the Finger Lakes from TTB's own AVA polygons (27 CFR part 9); Sonoma County as the county, since a county is a legal US appellation and no AVA matches it; Mendoza (the whole province, as its IG), Valle de Uco and Cafayate (labelled Valle de Cafayate) from INV's indications by departamento; Valle del Maipo (the whole Metropolitan Region, by decree), Colchagua and Casablanca from Chile's Decreto 464 by comuna. IG Valles Calchaquíes is held back: no official text gives it a boundary. Also four grapes (Zinfandel, Malbec, Carménère, Torrontés) and ten wine-list names (Oakville, Russian River Valley, Luján de Cuyo and others). The official texts say nothing about style, so summaries, grape notes, pairings and names are our draft. Checked on a scratch stack, then **loaded into production 2026-11-20**: before, 20 regions, 27 grapes, 33 names and nothing for the three countries; after, 31 regions (28 drawn), 31 grapes, 43 names, 107 region-grape links; anon reads Oakville and cannot delete a region (401); migration ledger unchanged at 165/165 (content only). Seen in the simulator: searching "Oakville" finds Napa Valley and flies across the globe to it, Sonoma County alongside. The wine-list search card now separates colour and note with a dot ("Red · Cabernet: rich, polished"), not a second colon.
- **Wine style text checked against sources** (product owner, 2026-11-20: "can you search online for style? Use multiple source"). Every drafted style claim in the atlas was checked against at least two sources from different organisations (regional wine bodies such as Inter Rhône, InterLoire, the Rioja and Ribera consejos, Napa Valley Vintners, Wines of Chile, Wines of Argentina; references such as Wine Folly, The Wine Society, Wine Spectator; VIVC and Deutsches Weininstitut for the disease-resistant grapes): 218 European region fields, 139 Americas region fields and 237 grape fields. 150 change, in `supabase/data/enrichment/wine_regions/style_review/wine_style_update_v1.sql`, generated by `build_style_update.py` from the four reviews beside it (the .md files carry every field, verdict and source). Among them: the Spanish ageing terms now follow the official rules; five wine-list "aliases" that are really separate appellations are removed (Chianti, Graves, Haut-Médoc, Mâcon, Barbera d'Asti); grape order follows plantings (Merlot before Cabernet in Bordeaux, Chardonnay first in Burgundy, Pinot Noir first in Champagne, Cabernet first in Colchagua); Tempranillo goes from 3/3/3 to 4/4/4; Pinotin's DNA points to Cabernet Sauvignon x Regent, not Pinot Noir; Regent has firm tannins, not soft. Claims no two sources supported were rewritten or dropped. The nine Dutch region summaries come from their dossiers and were not part of this check. Checked on a scratch stack, then **applied to production 2026-11-20**: Tempranillo reads 4/4/4 and Regent tannin 4, Bordeaux leads with Merlot and Colchagua with Cabernet, the five aliases are gone; region-grape links 107 to 110 (3 added, 1 removed).
- **Wine regions of Morocco and Ethiopia** (product owner, 2026-11-20). `wine_regions_seed_africa_v1.sql` adds five regions, all as points: no official text defines a Moroccan appellation by units that can be mapped, and Ethiopia has no wine appellation. Morocco: Guerrouane, Beni M'Tir, Les Coteaux de l'Atlas (its grapes from the official text) and Zenata, from the 1977 and 1998 arrêtés (ONSSA). Ethiopia: the Rift Valley vineyard near Ziway (Castel). The research corrected the brief: Ethiopia has two grape-wine producers, not one, and neither vineyard is about an hour from Addis (Ziway is ~160 km, ~2.5 h; Awash makes its wine in Addis from a farm in Arsi 115–180 km away, held back as unsourced). No pairings: no two sources gave one. Needs the new migration `20261101600000_add_et_country.sql` (Ethiopia in `countries`; data only, no function). Research in `wine_regions/africa_research/`. Checked on a scratch stack, then **applied to production 2026-11-20**: the dry run listed only `20261101600000_add_et_country.sql`; Ethiopia was absent from `countries` before and present after; then 36 regions (5 new, as points), 121 region-grape links; ledger 166/166. Seen in the simulator: searching "Ziway" opens the Rift Valley page with its four grapes. The simulator was shared with the welcome-flow session, whose build had replaced this one; this build was reinstalled to show it.
- **Vineyards: an editorial staging file** (product owner, 2026-11-20: "start with a database whilst we think how vineyards come back in the app"; "Staging file first"). `supabase/data/enrichment/vineyards_editorial/` holds verified estates outside The World's 50 Best, not in production, since any row in `vineyards` shows at once in search, + Add and wine logging. Five estates, every field sourced, address points from BAG via PDOK: De Apostelhoeve (Maastricht), then the product owner's four picks from the evidence shortlist ("let's add those 4"): Wijnhoeve De Kleine Schorre (Dreischor), Wijngoed Thorn (Thorn; no coordinates, its published shop address is not in BAG), Domein De Wijngaardsberg (Ulestraten; takes no visitors, address likely partly a home) and Wijngaard St. Martinus (Vijlen; no BOB stated anywhere). Two claims from the shortlist were opened and corrected: the Oxford Companion quote on Kleine Schorre is real but from 2015, and Thorn's 2020 Kassa win was not a blind tasting.
- **Near-miss: the globe was zero wide in wine mode on the device**, though widget tests passed. The empty overlay in wine mode was a `SizedBox.shrink()` as a non-positioned child of the globe's `Stack`, which sized the whole Stack, and the globe with it, to zero width. Now `SizedBox.expand()`. Any non-positioned child of that Stack decides its size; keep it filling. Also: region names show only from zoom 2.5 and never overlap each other or another region's dot, and wine mode opens at zoom 5 on Europe. The notes in the region and grape cards ("Chinon: a light, fragrant red") now sit under the name instead of right-aligned beside it, where they wrapped into a ragged column with one word hanging alone.

- **A new first-launch welcome flow** (product owner, 2026-11-20: "Ik wil dat als je de app opent voor het eerst echt denk van wow dit is gaaf en dat je tegelijkertijd snapt wat je allemaal met de app kan doen"; direction agreed on the "First-launch welcome flow" canvas, https://claude.ai/artifact/Dy38PFjN4rKraqHpwS3fBv). Six pages instead of four text-only ones, each pointing at a real part of the app:
  1. **Arrival**: My Map's own globe, turning slowly, with the Benelux lit.
  2. **Events**: the event line drawings cross-fading (gala, dinner, festival) under the shape of an event card with "Friends going".
  3. **Explore**: three tilted cards (wine estate, Key hotel, three-star restaurant) naming MICHELIN, The World's 50 Best, Gault&Millau and our own Selection.
  4. **Wishlist and Trips**: a dotted route over the train drawing, "Saved to Wishlist" and a trip day.
  5. **Passport**: the Passport opened on a stamp page with three of its real stamp designs (round seal, oval, double frame) drawn by the Passport's own painters, and a small turning globe for My Map. Replaced a plain ivory page with drawn seals after the first simulator pass (product owner: "I don't really like that white passport page").
  6. **Your Passport**: the member's own leather cover with their member number, "Your Passport is ready, {first name}", and Begin.
  - Every picture is the app's own (`GlobePainter`, `CsHeaderDrawing`, `StarRow`/`KeyRow`, `stampPainterFor`, `PassportCoverFace`); no venue, person or date is invented. The sample stamps print a city, a kind of visit and today's date, never a venue's name. Gold only where it already is: stars, the Key and the cover's foil.
  - No dashes in any copy (product owner: "this is really AI like"); a test guards it. Page 6's line is the product owner's own: "Start exploring your culinary journey. Find new spots, enjoy new experiences, and remember them forever."
  - Motion stops when the system asks for reduced motion. The cross-fade runs only while its page is on screen; the stamp presses in once.
  - `OnboardingGate` fetches the first name (first word of `display_name`) and `member_number` through the new `ProfileRepository.getWelcomeGreeting`, only once the flow is known to be needed. Best effort: on failure page 6 says "Your Passport is ready" and the cover keeps its own "NO. —". No database change.
- **A calmer Wishlist, with wine estates, trains and ships** (product owner, 2026-11-20, from the "Wishlist, calmer" canvas, https://claude.ai/artifact/9Z5VnN2hMZ44UfNXm7QzZC: "Build A, with B (Everything, by place) as the first item in the selector").
  - The chip row and the large "YOUR WISHLIST" title are gone; the Wishlist tab above already says where you are. One line, "Restaurants 18 ▾", opens a sheet listing each kind with its count: Everything by place, Restaurants, Hotels, Events, Wine estates, Trains, Ships. A kind with nothing saved stays out of the sheet. The + sits on the same line.
  - **Everything, by place** (the default): one card per region (else town), within its country, listing everything saved there with a kind icon. Places with the most saved come first. Trains and ships close the list together as "On the move", since they cross borders. Grouping uses the stored region, town and country only; nothing is matched by name.
  - The per-kind lists keep their cards, including the planned month on restaurants. Wine estates use `VineyardCard`; trains and ships use `JourneyCard`, now split by kind instead of one "Journeys" list.
  - **+ Add** gains Wine estate, Train and Ship chips. These small catalogues are read once and searched on the device.
  - **Wine estates can be saved** from the estate page (a heart in `VineyardDetailHero`, like the journey hero) and from + Add. Wishlist rows use the new `entity_type = 'vineyard'`.
- **Estate visits in the Passport.** "I visited this estate" on the estate page, and a Wine estate chip on the Passport's "Where did you go?", open a short sheet: the date (never in the future), what you did (tasting, cellar tour, lunch, walk in the vines, stayed the night), a note and friends visibility. Saving presses a stamp with "WINE ESTATE" where an award would be. The World's 50 Best Vineyards rank is never drawn on a stamp, so gold stays MICHELIN-only. The estate page lists your visits under In your Passport, and the Passport's browse-by-type has a Wine estates filter.
  - Wines tasted at the estate are not part of this change: `visit_wines.visit_id` points at `visits`, and shipped builds read an estate's `visit_wines` rows expecting a visit id. Linking them is a separate change.
  - `JourneyKindAward` is renamed `KindLabelAward`, since estates use it too.
- **Wine estates move from Explore into Collections**, as Vineyards under The World's 50 Best, after Hotels (product owner, 2026-11-20). Every estate in the catalogue comes from that list. The Explore row and its `hasAny()` check are gone. Vineyards is always listed in Collections, since the estates are live in production. Explore search still finds estates.
- **Hero drawings sit above the title** (product owner, 2026-11-20: "the drawing in the large hero sometimes sits relatively low"). In the restaurant, hotel, private chef, event, wine estate and journey heroes the scene filled everything below the toolbar, so its subject (the pass, the table, the house on the hill) fell behind the name and awards. `CsHeaderDrawing` takes a `bottomInset`, and the heroes pass `heroTextBand` (120 pt). The scene is then fitted into the band between the toolbar and the text, and its ground may run 30% of the way under the title. Fitted narrower than the hero, it is painted in its own layer with its sides and foot faded into the background, so its planes don't end in a hard box. Cards and thumbnails are unchanged. Checked in the simulator on Venta Moncalvillo: the pass and its dishes now sit above the stars.
- **Polish after the simulator check** (product owner, 2026-11-20).
  - Estates and journeys in Explore search are now the same ivory cards as restaurant and hotel results (`VineyardTile`, `JourneyTile`), not green picker rows.
  - Estates show "🇪🇸  Laguardia, Spain" instead of "Laguardia · ES", with their 50 Best Vineyards rank in claret, never gold. The add sheets' estate rows use the same label (`Vineyard.cardPlaceLabel`).
  - On "Everything, by place", a place known only from an event now shows its country name ("Lech am Arlberg · Austria"), looked up once from `countries`. Events carry only a code.
  - Checked in the simulator.
- **Explore search filters for Wine estates, Trains and Ships**, after Events in the chip row. "All" now also returns matching estates and journeys. Estates match on name, region and town ("Bordeaux" finds the Bordeaux estates). Trains and ships match on name, operator and where they run. The country filter for these kinds lists the catalogue's own countries.
- **Migration `20261101570000_add_vineyard_wishlist_and_visits.sql`, applied to production on 2026-11-20** (product owner: "first the polish and then the database change"). Before the push, `supabase migration list --linked` showed 162/162 in agreement and the dry run listed only this file. After it, the ledger is 163/163. Checked on production: anon has no SELECT on `vineyard_visits`, RLS is on with four policies, and the wishlist check lists `'vineyard'`. No rows were written to test it. It adds `'vineyard'` to `wishlist.entity_type` and creates `vineyard_visits`: RLS on, owner writes, an accepted friend reads a `friends` row, anon nothing; no function, so no grant to revoke.
  - **Why `vineyard_visits` is its own table and not a third `visits.entity_type`:** every shipped build reads `visits` as hotel-else-restaurant (`visited_repository.dart`), so a vineyard row would be misread as a restaurant by 1.6.0 and 1.6.1. That is the call trains and ships made with `journey_travels`.
  - Shipped builds read the wishlist filtered by `entity_type`, so they ignore vineyard rows.

### Checked
- `flutter analyze` is clean and `flutter test` passes all 3,010 tests, with new tests for the search, grapes per region, top-level regions and the region sheet.

- Welcome flow: `flutter analyze` is clean and `flutter test` passes all 3,008 tests on the welcome-flow branch. New tests cover all six pages, Next, Skip and Begin, the name and number on page 6 and their absence, the no-dash rule, motion on, four phone sizes from 320×640 to 440×956 without overflow, and the gate's greeting fetch (same user, failure, never fetched when already seen). Checked in the iPhone 17 simulator through a throwaway preview entry point with sample values, not signed in; the real gate path with a fresh account was not run.
- `flutter analyze` is clean and `flutter test` passes all 2,997 tests. New tests cover the selector and by-place grouping, the add sheet's estate, train and ship chips, estate visit rows and stamps, and the Explore filters.
- The migration was replayed with all 162 earlier ones on a scratch `supabase start` stack, and applied cleanly. On that stack: anon has no SELECT on `vineyard_visits`, RLS is on with its four policies, the wishlist check lists `'vineyard'`, and an unknown activity is refused (23514).
- `test/wishlist_default_venue_type_test.dart` is removed, with the default-kind rule it tested: the Wishlist now opens on Everything. The shell test now mirrors the selector line.
- **Not checked on a device or in the simulator.**

---

## v1.6.1 (36) — 2026-11-20

Merged into main on 2026-11-20 from `claude/trip-map-positions`, `claude/booking-windows` (log only) and `claude/release-next` (log only), on top of the sold-out/expected labels, the new typefaces, the stamp rework, the wine-on-stays change, vineyards and the missing-photo drawings already in main. No merge conflicts. `flutter analyze` clean, `flutter test` 2,981 passing on the merged tree. The migrations this build reads (`20261101510000_add_event_announcement_status`, the vineyards migrations) were already applied to production before the build. Schema diff at the bump (2026-11-20, per `NEW_MACHINE_SETUP.md` §4): all 162 migrations replay cleanly on a scratch stack; ledger 162/162. The `db dump` diff is one line, `EXTRACT(day …)` against `EXTRACT("day" …)` in `wishlist_planned_month_check`, which is a pg_dump quoting difference, not drift. Buckets, `storage`/`auth` policies and storage RLS hash identical. Production has three extra platform triggers on `storage.buckets` (`protect_active_lifecycle_states`, `wake_lifecycle_on_policy_write`, `wake_lifecycle_on_versioning_enable`), which come from the newer hosted storage service, not from a migration.

### Added
- **Line drawings for wine estates, trains and ships** (product owner, 2026-11-20: "I don't have drawings for vineyards and we have just added those"; from the header-drawings canvas, "use all three wine-estate drawings, alternating, plus the train and the ship").
  - **Five new `CsHeaderDrawing` scenes:**
    - Wine estates: rows over the hills (the original estate header), the house on the ridge, the cellar. `HeaderDrawing.vineyard(id)` alternates between them by id.
    - `HeaderDrawing.journey(id, kind)`: a carriage on a viaduct for a train, a small ship at sea for a ship.
    - The id also lights a few carriage and saloon windows, as it does on the hotel façade.
  - **Where:** `VineyardDetailHero` and `JourneyDetailHero` keep their own widgets (settled: the heroes stay separate). Each now draws its scene behind the text, under the same vignette as the restaurant and hotel heroes, and is at least 300 pt tall below the status bar, with the name at the bottom.
    - `VineyardCard` gets a 64 pt drawing beside the name.
    - `JourneyCard` gets a 16:9 drawing above the eyebrow.
    - Before this, all four were text-only, with no image slot.
  - Neither table has a photo column yet, so for now every estate, train and ship shows its drawing.
  - **Fixed in passing:** `_onePerScene` in `test/cs_header_drawing_test.dart` loops until it has found every scene. With five scenes no constructor in it produced, `flutter test` hung instead of failing. It now builds estates and journeys too.
  - Checked: `flutter analyze` clean; `flutter test` all 2,977 pass, with new tests for the estate pool and the journey kinds. All five scenes were rendered to an image and compared with the canvas.
    - In the simulator against production: the Wine Estates list (Schloss Johannisberg, Bodegas Ysios, Montes and others alternating), the Montes page, the Trains & Ships list (Belmond Andean Explorer) and the Amandira page.
    - Seen there: Amandira is a sailing yacht (a phinisi), but the ship drawing had a funnel.
  - **Sailing yachts get their own scene** (product owner, 2026-11-20, after that check): two masts, gaff sails and a jib, on the same sea as the ship. `HeaderDrawing.journey` takes the `ship_type`; only `sailing_yacht` gets sails, and every other ship type keeps the motor ship.
    - **Near-miss:** the yacht has three cabin windows, but the lit-window count could be up to four. Picking distinct windows would then never finish, and `flutter test` hung on it. The count is now capped at the number of windows a scene has.
    - Checked: `flutter test` all 2,978 pass, including a test for the ship-type mapping. In the simulator, Amandira shows the yacht and the other ships keep the motor ship.
- **Line drawings in place of a missing photo** (product owner, 2026-11-20, after the vineyard estate header: similar drawings for restaurants, hotels and events without photos; on the design canvas, "of willen we gewoon alle verschillende tekeningen gebruiken en dat het gewoon wisselt, anders wordt het ook zo eentonig"). Canvas: https://claude.ai/artifact/891UF37f9npbsWwYFzrXE5.
  - **What:** `CsHeaderDrawing` (`lib/core/widgets/cs_header_drawing.dart`), one `CustomPainter` with fifteen scenes in the vineyard's style: two deep-green planes, ivory line at low opacity, one faint round light. No gold, no text, nothing that reads as a fact about the place. Restaurants rotate through a table setting, the pass and an arched dining room; hotels through a façade, a garden allée and a front door (no key, which would read as a MICHELIN Key); private chefs through a board and knife and a home table. Events are drawn by type: Dinner also draws from the three restaurant scenes, and Market, Experience and untyped events draw from all seven event scenes.
  - **Seeded by id:** the venue's or event's id picks the scene, mirroring (only where the mirror image is still right, so not the table setting or the knife), where the light sits and, on the façade, which windows are lit. FNV-1a plus the MurmurHash3 finaliser, never `String.hashCode`, so one place looks the same on every screen, device and release. The hash is pinned in a test.
  - **Where:** the no-photo and failed-load states of `VenueDetailHero` (Restaurant/Hotel), `PrivateChefHero` and the event detail hero, plus the event cards, Explore discovery cards and event tile, Community events preview, Passport event card, event wishlist card, chef discovery card, and `VenueThumbnail` on the Explore tiles, Guides, Rankings, Passport and Wishlist cards. The three heroes stay separate widgets; they share only the painter. Loading still shows the plain gradient, and a broken photo inside a gallery still falls back to it. Lists that don't pass a drawing (friend activity, trips, pickers) keep the monogram, as do the empty states.
  - **Scaling:** cover-fitted and centre-cropped like a photo, with lines kept at 1.2 logical px at every size. Closed venues get a grey version.
  - `path_parsing` (already resolved through `flutter_svg` at 1.1.0) is now a direct dependency for parsing the path data.
  - **In the detail-page heroes the scene starts below the status bar and toolbar** (`CsHeaderDrawing.belowToolbar`). The hero runs up behind both, so the first simulator check showed Rosewood Hong Kong's moon behind the back button and Kadeau's pendant lamp under the camera cutout. The scene is now top-aligned under that band, any crop falls on the ground under the vignette, and cords and chains run up to the top edge, so a lamp never hangs from nothing. Cards are unchanged.
  - Checked: `flutter analyze` clean; `flutter test` all 2,957 pass, including new tests for pools, determinism, mirroring and the cleared toolbar band, and painting all fifteen scenes at hero, card and thumbnail size. Six tests that expected the monogram now expect the drawing. All scenes were rendered to an image and compared with the canvas. In the simulator against production: Explore's event, restaurant and hotel cards, and the Rosewood Hong Kong, Kadeau and Pair'd Margaret River pages, before and after the toolbar fix. Not checked: a private chef without a photo (the only one live has a photo), and the greyed version on a closed venue.
- **Vineyards (wine estates), starting with The World's 50 Best Vineyards** (product owner, 2026-11-20, after reviewing the design canvas "Wijngaarden in Mantelier": vineyards get their own table; start with the 50 Best Vineyards; wines already logged stay as they are; no gold for wine; a stamp only from a confirmed visit or event, never from a bottle). Branch `claude/vineyards`.
  - **Migration `20261101550000_add_vineyards.sql`, applied to production on 2026-11-20** (product owner's go-ahead that day). It adds:
    - `vineyards`, its own table and not a kind of venue: generated `id`, `vineyard_code` (`vine_0001`…, unique), name, country, region, city, address, a nullable `location` that is never geocoded, `google_place_id`, `website_url` and `status`. It has no description or photo column, because those come from the estate after review.
    - `worlds_50_best_vineyards`, one row per estate per edition, shaped like `worlds_50_best_hotels`. The rank is not stored in `award_history`: that table holds MICHELIN stars and Keys, which sort the other way (DATABASE_ARCHITECTURE.md §3.6).
    - The `vineyards_full` view (security_invoker). Current rank means the latest edition, so an estate that left the list shows no rank.
    - A nullable `visit_wines.vineyard_id` (`on delete set null`), with no backfill. Existing wines stay unlinked and nothing is ever matched by name.
    - `event_vineyards`, with the same shape as the other event links. A check keeps `is_host` and `is_venue` false, so an estate is only ever a participant for now.
    - RLS on every new table, with public read and no client write; grants are narrowed to `select`. The event links follow the visibility of the other event links, and admins can also read draft-event links. No function is created, so no `revoke execute` is needed.
  - **App:**
    - Explore gains a "Wine Estates" row, which opens the collection in rank order. The row shows only when estates exist.
    - Each estate has its own page. `VineyardDetailHero` is a separate hero, per the settled rule. The page shows the rank in claret, the member's own wines from that estate ("In your Passport"), the events it pours at, the location and the website. The About section stays empty until the estate supplies text.
    - Logging a wine: typing a Producer suggests matching estates, with "Keep '…' as written" always offered. Picking an estate links the wine. Editing the producer away from the estate name, or tapping Unlink, removes the link.
    - The Passport has a new Cellar tab, between Passport and Wishlist. It shows wines, estates and regions, groups wines by region and estate, and keeps unlinked wines apart, exactly as they were written.
    - An event page lists its wine estates.
    - `AppColors.claret` is new, a muted accent for light surfaces only.
  - **Rollout:** this build works against a database without the migration.
    - Wine reads ask for the estate link and fall back to the old columns.
    - An unlinked wine never sends `vineyard_id`.
    - Estate lookups on events and in the wine sheet fail quietly to empty.
    - The Explore row appears only once at least one estate can be read, so before the migration and the reviewed data are applied it simply isn't there.
  - **Applied to production on 2026-11-20:**
    - The product owner agreed to apply all three pending migrations with one `db push`: `20261101510000` (announcement status, below), `20261101550000` and `20261101560000_add_lb_uy_countries.sql`. The last adds Lebanon and Uruguay, needed for Château Kefraya and Bodega Garzón.
    - The estates were then loaded with `prepared_worlds_50_best_vineyards_2026.sql`: 44 estates (22 verified, 22 partial) and their 44 ranks for 2026. The 6 held-back rows stay out. 23 estates have a location, and none was geocoded.
    - Read back afterwards: 44 vineyards, 44 ranks for 2026, no held-back code present, and the ledger shows 162/162 with local and remote in agreement.
    - Over the real API with the anon key: `vineyards_full` reads, and a write to `vineyards` is refused (401). The `visit_wines → vineyards(…, countries(name))` and `visits(visited_on)` embed resolves: anon gets 42501 (permission), while a made-up relationship gets PGRST200.
  - **Data:** `supabase/data/enrichment/worlds_50_best_vineyards/`. The 2026 edition (announced 18 November 2026) comes from the official list. worldsbestvineyards.com now redirects to the50.com/vineyards, which is where the data was read.
    - Every row has its source URLs. There are 22 verified rows, 22 partial and 6 held back; ranks 51–100 sit in a separate file and are unverified.
    - Location comes only from the estates' own sites, and nothing was geocoded.
    - Open issues are logged as QA-520..QA-529 in `qa_issues.csv`. Four estates sit behind age gates that were not clicked through, one gives no location, one prints conflicting street numbers, and several give no coordinates or street address.
    - The names and regions for ranks 1–50 were re-checked against the official list page after staging.
  - **Checked:**
    - `flutter analyze` is clean, and all 2,966 tests in `flutter test` pass. New tests are in `test/vineyards_test.dart`; the Passport shell test now covers five tabs at 320–430 px.
    - The migration was replayed on a scratch PostgreSQL 17 on top of a minimal prelude (countries, profiles, visits, events, `is_admin`/`is_friend` stubs) and `20261101330000`. PostGIS was not available there, so `location` was stubbed as `point`. Fifteen checks passed:
      - the current rank comes only from the latest edition;
      - the code format and duplicate rank/code are refused;
      - the host flag is refused;
      - anon can read but cannot write, and sees only published-event links;
      - an admin sees draft links;
      - a member can link their own wine;
      - removing an estate leaves the wine unlinked;
      - no function is created.
  - **Not checked:** the full Supabase stack replay (no Docker on this machine), the geography column itself, PostgREST's embed of `vineyards(…, countries(name))` against a real API, and the screens in the simulator.
- **The regional 50 Best lists and Guía Repsol as guides, app and hidden site** (product owner, 2026-11-17: "die nieuwe repsol guide ... en die 50 best van verschillende werelddelen. Die wil ik ook op de nieuwe website kunnen vinden en in de app"). Until now these showed only as a line on a restaurant's page; there was no way to browse a list.
  - **App:** Guides gains Asia, Latin America and North America under The World's 50 Best, and a Guía Repsol family with Restaurants. One new screen, `SharedGuideRestaurantScreen`, reads any guide from the shared tables (`guide_awards_current`, `guides.tier_labels`, `guide_coverage`) by `guide_code`, with the same search and country filter as the other guide lists. Ranked lists sort by rank, Repsol by Soles then name; each card reads "#1 · 2026" or "3 Soles · 2026". The coverage note shows above the list, so a partial list never reads as the whole guide.
  - **Hidden site:** `/guides/asia-50-best`, `/guides/latin-america-50-best`, `/guides/north-america-50-best` and `/guides/guia-repsol`, with the edition year in the title and the coverage note under the intro. The guides index lists all eight.
  - Guía Repsol's coverage note is stored per country (ES), the regional notes guide-wide; both the app and the site now take the guide-wide note first, else the single country note. Before, the site only read guide-wide notes, so Repsol's would never have shown.
  - **Repsol's coverage note shortened in production, 2026-11-17** (product owner: "haal die laatste zin bij Repsol: Restaurants with 1 sol follow maar weg"): one row in `guide_coverage` updated by `supabase/data/enrichment/guia_repsol_2026/prepared_guia_repsol_2026_coverage_note.sql`, which refuses unless exactly the old text matches. Read back after: the note ends at "113 of 173 with two."
  - Checked: `flutter analyze` clean, `flutter test` all 2,895 pass (new tests for the ordering and for a restaurant missing from the resolved rows); the site builds with 159 / 51 / 28 / 32 restaurants on the four pages, matching production. Seen in the simulator against production: Guía Repsol opens on the 3 Soles, Asia on The Chairman #1. Not checked: the site pages at phone width.
- **"Sold out" and "Expected" labels on events** (product owner, 2026-11-05):
  - **Where they show:** event cards (Events, the Explore result tile, the
    Explore discovery card, the Community preview) and the event detail page.
    One shared definition lives in `event_status_badges.dart`. A cancelled
    event shows only CANCELLED.
  - **Sold out** reads the existing `events.availability_status`
    (`sold_out`), which no build had shown until now. It needs no migration.
  - **Expected** reads the new `events.announcement_status`: an event known
    from a secondary source that the venue has not announced yet.
  - **Migration `20261101510000_add_event_announcement_status.sql`**,
    applied to production on 2026-11-20 in the same `db push` as the
    vineyards migration, on the product owner's go-ahead (first prepared on
    2026-11-05 as `20261101320000`; renamed on 2026-11-19 to follow the
    highest migration):
    - adds `announcement_status` (`official`/`expected`, default `official`)
      and `expected_source_url`, with a check that an expected event has a
      source;
    - extends the host-edit column lock to both columns.

    It was tested on scratch PostgreSQL 16 against a minimal `events` table,
    not the full stack.
  - **Rollout:** this build reads both columns safely when they are absent.
    A build without this change shows an expected event with no label, so
    no event may be set to `expected` until this build has shipped.
  - Brought onto main on 2026-11-19 from `claude/event-expected-soldout`:
    `flutter analyze` clean, `flutter test` all 2,909 pass. Not re-checked
    on a device. The migration is still not applied.

### Changed
- **New typefaces: Spectral and Hanken Grotesk** (product owner,
  2026-11-19, choosing direction A "Salon" from the type study: "oke ik ben
  het ook wel eens met het veranderen van de fonts naar Salon dus die optie
  A"). Spectral replaces Cormorant Garamond and Playfair Display for
  titles, names, numbers and long reading text; Hanken Grotesk replaces
  Inter for interface text. The goals were legibility and a more refined
  look; gold is untouched and still only marks MICHELIN stars and Keys.
  - **Bundled, not fetched.** Seven font files (Spectral 300/400/400
    italic/500, Hanken Grotesk 400/500/600, 688 KB) live in `assets/fonts/`
    with their SIL Open Font License texts, registered with
    `LicenseRegistry` in `main.dart`. They are byte for byte the files
    google_fonts would have downloaded (sha256 checked against its
    manifest). `google_fonts` is removed: until now the app downloaded
    about 2.6 MB of fonts at runtime and showed a system font until they
    arrived, or for good when offline.
  - **One place for families and weights:** `lib/core/theme/cs_fonts.dart`.
    `CsTypography` and `AppTypography` read from it, and all 214 direct
    `GoogleFonts` calls (passport stamps included) now go through
    `CsFonts.serif`/`CsFonts.sans`. Requested weights snap to the nearest
    bundled one, so nothing renders as a synthesized bold. A style without
    a line height gets 1.21, the line box the layouts were built for;
    Spectral's own is 1.52 and would have made every serif line ~25%
    taller.
  - **Sizes were converted, not copied.** Spectral is ~12% wider per point
    than Cormorant, so serif sizes went down by ~9% (a card title from 22
    to 20, the venue hero from 30 to 27.5) and still read larger: its
    x-height is 45% of the size against 38.6%. Hanken Grotesk is ~6%
    narrower than Inter but with a smaller x-height, so interface sizes
    from 11 to 15 went up half a point and anything below 11 now starts at
    11. The passport booklet pages and stamps keep their small print, since
    it is part of a fixed book layout, and get only the half point.
    Letter-spacing written as a multiple of the old size follows the new
    one.
  - **Reading text is serif.** A new `CsTypography.reading` role (Spectral
    16.5/26) sets venue and event "About" texts and news article bodies.
  - Obsolete: the `lnum` lining-figure workarounds for Cormorant on the
    passport pages and in the add-a-visit flow (Spectral's figures are
    lining by default). The passport's machine-readable line moved from
    Roboto Mono to the system monospace (Menlo on iOS).
- **Passport stamps: the wave stamp is gone, four new designs, four
  stamps per page** (product owner, 2026-11-19: "die met die 3 golven ...
  moet weg", "makkelijk 4 stempels op 1 pagina zonder dat ze overlappen",
  "nog 4 stempeldesigns bovenop die 4 die blijven"):
  - **Designs:** the postmark (a circle with three wavy cancellation
    lines) is removed. Four new ones join round seal, double frame, oval
    and octagon: a cartouche with concave corners, a round-topped arch,
    a heater shield with a ruled chief, and a lozenge crossed by a
    banderole. They were shown as renders of the real painters first and
    approved by the product owner before they went in. Gold ink is
    unchanged, which the product owner chose for now.
  - **Which stamp gets which design:** nothing stores it. It is
    `hash(visit id) % number of designs`, so going from five designs to
    eight re-deals every stamp once, deterministically. No stamp can land
    on the removed design. The product owner chose this one-time re-deal
    over pinning existing stamps to their old design.
  - **Four per page, never overlapping:** the free placement (a greedy
    8-direction search plus pairwise relaxation) is replaced by a 2×2
    grid. Each stamp owns one cell and is scaled down, uniformly, until
    its rotated footprint fits the cell; the jitter only uses the room
    that is left over. The bottom-left cell stops short of the year
    corner. Tests check every design, the verified stamp and the
    next-stamp placeholder at every rotation and jitter, on screens from
    262 to 562 pt wide (320 pt included), plus a rendered 320 pt page.
    On the smallest phones the stamps are drawn at about half their
    design size.
  - **Built on the new typefaces:** the four new painters set their text
    in Spectral and Hanken Grotesk through `CsFonts`. Their serif name
    sizes went down about 9%, as the type change did for the others: the
    cartouche from 24/19/15 to 22/17/14, for example.
  - **Checked on a device:** `flutter analyze` clean and `flutter test`
    all 2,948 pass. Checked in the iOS simulator (iPhone 18 Pro Max,
    2026-11-20) on a real account with four stamps. Page 2 shows all four
    in their own cells with no overlap: oval, octagon, arch and shield, the
    shield in green ink for a train. The year corner is clear. Page 3
    holds only the next-stamp placeholder, in the top-left cell. Not
    checked on a device: the stamp ceremony, because it would need logging
    a real visit on that account; any screen under 440 pt wide, since no
    simulator at 320 pt exists, so that width is covered by tests and a
    rendered page only; and the cartouche and lozenge, which this account
    has no stamp drawn in. Those two were checked in renders of the real
    painters.
- **No wine on a hotel stay** (product owner, 2026-11-19: "dat je wijn kan
  toevoegen bij hotel review ... dat is gek"). "What we drank" is now
  restaurant-only, like the Wine rating already was: the add-a-stay form no
  longer shows it, wines staged before switching the form from Restaurant to
  Hotel are not saved onto the stay, and the stay detail page no longer
  shows the section. Production had no wine on any hotel stay (checked
  2026-11-19: the one logged wine is on a restaurant visit), so nothing
  already saved is hidden by this. The `visit_wines` table is unchanged.
  `flutter analyze` clean and `flutter test` all 2,909 pass; there is no
  widget test for the add-a-stay form, and it was not checked on a device.

### Fixed
- **Trip map: places at one address hid each other.** Reported
  2026-11-20 as restaurants and hotels not always appearing in the right
  place. The pins themselves were placed correctly (latitude/longitude
  order, centre anchor and tile size all checked), but production holds
  119 pairs of venues within 10 m of each other, mostly a restaurant inside
  its hotel. A planned place never folded into a cluster, so it was drawn
  straight over the hotel it sits in and hid it at every zoom; two
  unplanned ones became a "2" that tapping zoomed into forever without
  ever splitting. Places within 15 m now always share one marker, ivory
  when one of them is planned or an event, and tapping it — or any
  cluster at the closest zoom — opens a short list to pick from. The
  other half of the report is data, not code: the earliest catalogue rows
  carry coordinates hundreds of metres to 3 km from their own address.
  Those were verified and 101 of them corrected in production the same
  day, recorded in the Michelin_Database changelog (QA-530); 18 are held
  back.
- **Tests measured text in a font no user sees.** `flutter test` sets
  every family in its own "FlutterTest" font, where each glyph is one em
  wide, and the runtime-fetched fonts never loaded in tests. So every width
  and overflow check in the suite measured text about 1.6× too wide. The
  new `test/flutter_test_config.dart` loads the real bundled fonts before
  each test file. It reads them with `dart:ui`, because initialising a test
  binding there would stub all HTTP and break the live-view tests that
  query production on purpose. Measuring the real fonts caught three real
  layout problems in this change, all fixed:
  - the Explore restaurant and hotel rails overflowed at 1.6× and 2.0×
    text, so their text-scaled height grew by 4;
  - the score header's stacked-fallback test had only ever stacked
    because the test font was so wide. Its `width` set the reported screen
    size, not the layout width, so it now boxes the header to 320 pt at
    2.0× text;
  - the passport data page masthead overflowed until the booklet pages
    were exempted from the 11 pt minimum.
  - A new `test/typography_narrow_phone_test.dart` renders the event card,
    restaurant and hotel tiles and the Explore rails at 320 pt (the
    narrowest iPhone on iOS 15) at 1.0×, 1.35× and 2.0× text, with the
    longest real event, restaurant and hotel names in the catalogue.
- The Explore section titles ("WORTH THE JOURNEY", "MANTELIER'S
  LATEST", "STAY A LITTLE LONGER") now scale down to fit instead of
  ending in "…". At 320 pt the longest needs 295 pt of the 280 available.
  Two of the three were already cut off there with Cormorant.
- Checked for the type change: `flutter analyze` clean, `flutter test`
  all 2,919 pass with the real fonts loaded. Seen in the simulator, signed
  in (iPhone 17, iOS 27): Explore, an event page, a restaurant page with
  three stars and one without, the Passport cover, data page and a stamp
  page, and a news interview. Not checked: Dynamic Type sizes on a
  device, and a 320 pt phone other than in widget tests. Nine sizes set from a variable
  were left as they are (the stamp painters fit their own text, the
  passport field and avatar initials were adjusted by hand), and 102
  one-line and 31 two-line text spots were not each looked at.
- **A stamp placement crash at 320 pt, caught before it shipped:** when
  a stamp's scale is set by one axis, the room left on that axis is zero
  only up to rounding, and a value like `-7e-15` made `clamp()` throw.
  Every page on a 320 pt screen rendered as an error box in the preview.
  The leftover is now floored at zero, and the 320 pt page test covers it.

---

## v1.6.0 (35) — 2026-11-17

Archived from the main checkout on 2026-11-17 (`flutter build ipa`, archive 1.6.0 / 35, `FLUTTER_TARGET=lib/main.dart`, `MAPTILER_KEY` present in its `.env`) and uploaded to App Store Connect by the product owner the same day.

A new version, not another 1.5.7 build: it brings Trains & Ships, the wishlist month with booking-window reminders, the regional 50 Best lists and Guía Repsol in the app, and the database-side hardening of four app-only rules. Merged into main on 2026-11-17 from `claude/w50b-2026`, `claude/compassionate-diffie-ce76ef`, `claude/guide-inventory`, `claude/booking-windows` and `claude/trains-and-ships`; the one code conflict, in `wishlist_screen.dart`, joins both sides (planned months and journeys load side by side, each failing on its own). `flutter analyze` clean, `flutter test` 2,891 passing on the merged tree.

**Ledger: 159, local and remote in agreement.** Before the merge, production held 8 migrations main didn't have (`20261101390000` to `20261101500000`), all applied from their own branches; the merge closes that. Schema diff before the push, on all 159 migrations replayed on a scratch stack (own project id and ports, so the other sessions' local stacks were untouched): the replay came up clean, and the dumps differ in one line only, `EXTRACT(day …)` against `EXTRACT("day" …)` in `wishlist_planned_month_check`, the same expression quoted differently by two Postgres versions. Storage and auth: the buckets, the `storage`/`auth` policies and RLS hash identical; production has three triggers on `storage.buckets` the replay doesn't (`protect_active_lifecycle_states`, `wake_lifecycle_on_policy_write`, `wake_lifecycle_on_versioning_enable`), which come from the platform's newer storage service, not from a migration, like `enforce_versioning_status_transition` before them.

### Changed

- **Plainer copy on the hidden site** (product owner, 2026-11-16: "de teksten die jij hebt geschreven minder AI achtig maakt, zoals die \"-\" verwijderen"). Page titles now use "|" instead of an em dash. The em dash is gone from the one notification sentence that used it. Intros, descriptions and the Off the beaten track prototype now say plainly what is there, without phrases like "worth travelling for", "behind the pass" or "seen from the kitchen and from the table". Date ranges, flight routes and the "—" shown for an empty score keep their dashes; there they are typography, not style. Only copy we wrote changed: article bodies, venue text and guide data are untouched. Checked by a full build and by reading the titles and the planner page in the output.

### Added
- **Off the beaten track on the hidden site** (product owner, 2026-11-16: "kunnen we op de nieuwe website al wel die off the beaten track clickable maken en dan wat we net gemaakt hebben al laten zien"). The footer compass now links to `/off-the-beaten-track`, the clickable prototype of the trip planner: a five-step intake and an example Peru proposal with a real map (Natural Earth 1:50m outlines, embedded), animated route legs, an altitude profile, flights, a booking checklist, "what's in this proposal", saving and editing, adding places not in Mantelier, and sharing by WhatsApp or email. No AI and no booking: it is advice-only by decision, tested with friends and family first, and a candidate Pro feature. The hotels (MICHELIN Keys) and restaurants (World's 50 Best 2026) are real catalogue rows; the six restaurants link to their site pages, resolved at build time by `restaurant_code`, never by name. Its styles are scoped under `.otbt` so they can't touch the rest of the site. Saved trips and ticks stay in the visitor's browser (`localStorage`) until it becomes part of Trips in the app. Travel-advice colours on it are illustrations, said on the page. Checked locally: the compass link, the whole intake-to-proposal flow, the six restaurant links, no script errors, no sideways scroll at phone width. Nothing in the database changed.
- **The 50 Best Restaurants 2026 in the data, complete** (product owner, 2026-11-16: "voeg eerst de 8 ontbrekende restaurants toe, zodat 2026 compleet is", then approved the apply). Migration `20261101390000_add_w50b_2026_cities` (city Kasauli) applied to production, ledger 152/152 local and remote; the catalogue data (8 new restaurants, the 100 ranks for 2026, Maido as hall of fame, 2025's missing No. 94 Meet the Bund) went in as one prepared transaction, `supabase/data/enrichment/worlds_50_best_2026/`. No app or site code changed: `restaurants_full.worlds_50_best_rank` follows the newest ranked year, so 2026 is current in the app as of the apply, and the hidden site's "2025" and its "Not in our data yet" row for 94 go on its next build. Data detail and evidence are in the Michelin_Database changelog.
  - **Near-miss:** `supabase db push` was first run through `timeout`, which doesn't exist on macOS; the command failed before the CLI started. Production was checked (no city row, no ledger row) before the push was run again, rather than assuming either outcome.
- **Shared tables for every further guide, and the three regional 50 Best lists, applied to production 2026-11-16** (product owner, 2026-11-16: "begin met de drie regionale 50 Best-lijsten en de gedeelde tabellen"). `20261101410000_add_shared_guide_tables.sql` adds `guides`, `guide_awards` (rank, score and tier as separate typed columns, since they sort in opposite directions), `guide_venue_links` (each match with its evidence, reused every edition), `guide_coverage` (the note the site shows about what we hold) and the view `guide_awards_current`; public read, no client write, no functions. `award_history`, `worlds_50_best` and `gault_millau_awards` are untouched. The data file holds Asia's 50 Best 2026 (51 of 100 in our catalogue), North America's 50 Best 2026 (32 of 50) and Latin America's 50 Best 2025 (28 of 100; 2026 follows on 1 December). Inventory and design: `docs/Architecture/GUIDE_INVENTORY.md`; import: `supabase/data/enrichment/regional_50_best/`.
  - **Why not in `worlds_50_best`:** its unique `(restaurant_id, year)` and `(year, rank)` would collide with the global list, and `restaurants_full` reads the maximum ranked year as the current rank, so regional rows would replace the global rank in installed builds.
  - **Held back, not guessed:** three Asian entries whose address disagrees with, or cannot be checked against, the catalogue (QA-490); eight matched restaurants whose catalogue address looks out of date (QA-491).
  - Checked on a local stack replaying every migration: the import commits, a second run is refused, the rows read back equal the staging CSV, and `anon` can read but not write. Applied the same day at the product owner's request; production then held 51 / 32 / 28 rows, identical to the CSV, ledger 154/154.
- **Regional 50 Best rankings on restaurant pages, app and hidden site** (product owner, 2026-11-16: "toon de regionale rankings op de restaurantpagina's van de app en de verborgen site, met de coverage-noot"). The app's Restaurant Detail shows a secondary hero badge per current ranking ("Asia's 50 Best Restaurants · #1"), read from `guide_awards_current` (`GuideAwardRepository`, `GuideAward`); Award History gets one section per guide with every edition and that guide's coverage note, and its "Award history" action now also appears for a restaurant whose only history is a regional list. On the hidden site, "Every guide" lists each current regional ranking under the four guides with its coverage note, and "Over the years" a column per guide. Ivory, never gold; a failed lookup hides the badge rather than showing "no award". Installed builds don't read the new tables and are unaffected.
  - **Guía Repsol 2026, 2 and 3 Soles, in the same tables** (product owner, 2026-11-16: "pas Guía Repsol 2 en 3 Soles toe op productie"): 159 restaurants (all 46 with three Soles, 113 of 173 with two), shown in the guide's own words ("Guía Repsol · 3 Soles") through `guides.tier_labels`; no migration. 1 Sol follows. `supabase/data/enrichment/guia_repsol_2026/`.
  - Checked: `flutter analyze` clean, new model tests pass; the site builds (3,758 pages) with the ranking on exactly the 111 restaurants that hold one, seen on The Chairman at desktop width and 375 px, no sideways scroll. **Not seen:** the app screens running on a device or simulator.
- **Trains & Ships: luxury trains and small ships as a new kind of place** (product owner, 2026-11-16: "Akkoord met het plan en de 4 beslispunten zoals aanbevolen. Begin met de aanbevolen set voor de eerste slice."). Plan and the four decisions in `docs/Architecture/JOURNEYS_PLAN.md`: one `journeys` table with `kind` train or ship; never gold, and not in the Mantelier Selection (the plan's decision 2 proposed the Selection label; the product owner reversed it the same day: "die treinen en ships zijn niet mantelier selection", so the label, `journey_selections` and the seed's selection rows were taken out before anything was applied); a fourth, separate hero (`JourneyDetailHero`), the other three untouched; no photos until operators supply them, so the cards and hero are typographic.
  - **Database, applied to production 2026-11-16** (product owner in chat: "Yes, apply the journeys migration and seed to production."): `20261101500000_add_journeys.sql` adds `journey_operators`, `journeys`, `journey_routes`, `journey_route_stops`, `journey_restaurants` (dining partners, by restaurant id) and `journey_travels`, the view `journeys_full`, and `'journey'` as a fourth `wishlist.entity_type`. Catalogue tables are select-only for anon and authenticated and hide drafts; `journey_travels` follows `event_confirmed_attendance` (own rows, friends see `friends` rows, anon nothing). No function, so nothing to revoke. A travel's route must be one of its own journey's routes (a composite foreign key). Shipped builds filter every wishlist read on `entity_type`, so they ignore journey rows.
  - **Seed, applied to production 2026-11-16, right after the migration:** `supabase/data/enrichment/journeys/journeys_seed_first_slice.sql`, the approved 9 trains and 11 ships, 38 routes with a published start and end, and 5 dining-partner links by restaurant code plus country (it refuses to finish if one doesn't match). Each value comes from the staged candidate lists, which give an operator source per row.
  - **App:** a "Trains & Ships" row in Explore opens the collection (All / Trains / Ships). A journey's page has its routes, what is on board, dining and dining partners (opening the restaurant), the wishlist heart and "I travelled on this". Confirming a travel is the only way a journey enters the Passport: one stamp per travel, its kind ("TRAIN", "SHIP") in the award row, then the usual stamp ceremony. Passport and Wishlist each get a Journeys filter.
  - **Near-misses, held back rather than guessed:** Jean Imbert is named on the Venice Simplon-Orient-Express but not linked, because `rest_0972` is now "La Grande Table du Plaza Athénée" in production and it wasn't checked whether he still cooks there. Golden Eagle gives its lengths in days, so they are stored as published (`duration_text`, "8 days") and never converted into nights. The Corinthian's Lisbon–Barbados crossing and Aqua Mekong's country are left out, because BB and KH are not in `countries`. The ships' MICHELIN claims for their chefs are the operators' own words, so no stars appear in any dining text.
  - **Fixed before release, found in the simulator run:** the route picker in "I travelled on this" opened on Material's default pink-white menu instead of the sheet's ivory (`dropdownColor` was never set; the one other `DropdownButton`, in the venue event form, doesn't set it either and was left alone). And a wishlist holding only trains and ships opened on an empty Restaurants tab, because `defaultWishlistVenueType` only knew three tabs; it now falls through to Journeys after Events, with tests for both orders.
  - Checked: every migration replayed from scratch on a local stack, then the seed. `supabase/tests/journeys_rls_test.sql` passes all 16 checks (drafts hidden, no anon access or writes, own travels only, friends see only `friends` rows, no travel on a draft, the route must belong to the journey, dates in order). `test/journeys_test.dart` is new; the full suite passes (2,865 tests). Run in the iOS Simulator against the local stack, not production.
  - Checked in production after the apply: 10 operators, 20 journeys (9 trains, 11 ships), 38 routes, 5 dining partners (each code resolving to the restaurant the seed names), 20 rows in `journeys_full`; RLS on every journey table, no anon write grant and no anon-executable journey function; over REST with the public key, anon reads the 20 journeys, is refused on `journey_travels` and gets 401 on an insert. Beforehand: every country the seed uses exists, the five restaurant codes sit in the expected countries, and `wishlist_entity_type_check` was still the three-type check the migration replaces.
  - **Near-miss, the push:** `supabase db push --linked` from this branch refused, because production already held seven migrations from other branches (`20261101390000` to `20261101450000`) that this branch does not have. The CLI's own suggestion, `migration repair --status reverted` on those seven, would have marked applied migrations as never run. Instead the push ran from a scratch copy of `supabase/` with those seven files taken verbatim from their own commits; the dry run listed only `20261101500000`. None of the seven touches the journey objects or `wishlist_entity_type_check` (`20261101400000` adds `wishlist.planned_month` with its own check and column grants, all of which the journey wishlist calls stay inside). With that copy, `supabase migration list --linked` shows local and remote in agreement, 159 of 159; from this branch alone the seven show as remote-only until it is merged with theirs.
- **The new public site, step 1 of 4: its foundation, hidden** (product owner, 2026-11-16: "begin met stap 1, het fundament van de nieuwe site in een eigen map, op een verborgen testadres"). `site-next/` is an Astro 7.4.4 project that builds to plain static HTML, so every page is readable by search engines without a script. This step has the house style (ivory, forest green, the display serif; gold kept for stars and Keys), the navigation (News, Guides, Behind the pass, Events, Trends), the homepage laid out as agreed, one page per section, a 404, and a footer with the off-the-beaten-track compass: no link and no explanation until that part exists. Every block whose content comes later is a dashed placeholder naming its step, so it can't be mistaken for finished content. "In the app" buttons are one component that reads `APP_STORE_URL` in `src/config.ts`: while that is null they are a label, never a dead link. Nothing reads Supabase yet, and nothing in the database changed.
  - **Hidden:** deployed with `npx wrangler@3 pages deploy dist --project-name mantelier --branch next` to the `next` preview of the existing Pages project, at https://next.mantelier.pages.dev. Every response carries `X-Robots-Tag: noindex, nofollow` (`public/_headers`), every page has a `noindex` meta (`HIDDEN` in `src/config.ts`), and `robots.txt` disallows everything; all three were checked on the live preview. mantelier.app was checked afterwards and still serves `site/`, which is untouched.
  - **Not done, on purpose:** footer links to Privacy, Terms, Support and For hosts point at the live `site/` pages; they move over at launch, together with `auth/` and `.well-known/`, when the three noindex switches go off. The preview has no password; that is Cloudflare Access, set in the dashboard.
- **The new public site, step 2 of 4: news and interviews from Supabase** (product owner, 2026-11-16, "begin met stap 2, nieuws en interviews uit Supabase op de verborgen site"). Every published article gets its own page at `/news/<card title as a slug>` (`/news/fine-dining-wherever-you-are`, `/news/why-i-built-mantelier`), read at build time with the public anon key through RLS, so only what the app can show is shown. The body follows the app's own rules (`lib/models/news_article.dart`): paragraphs on blank lines, "Q: " a question with its short green rule, "> " a pull quote, photos placed after paragraph n with a place past the end moving to the end, small photos as a row of squares. The chefs, restaurants and hotels an article links to sit under it with a "Follow … in the app" or "Add to wishlist in the app" button. The homepage leads with the newest interview, `/news` lists every article, `/behind-the-pass` the interviews. Guide news and Trends stay a dashed placeholder that says no article exists yet, rather than an example.
  - **Photos never come from Supabase for a reader:** each is fetched once at build time and served from the site as resized WebP (for example the portrait, 214 kB stored, 25–53 kB served), cropped around its stored focus point. Photo egress is this project's main cost risk; a reader's visit adds none.
  - **A build is a snapshot.** A new or changed article appears only after the next build and deploy; a failed Supabase read fails the build rather than publishing a site with articles missing. Two articles whose card titles give the same address also fail the build. Changing a card title changes the article's address.
  - Checked on the deployed preview: every page answers 200 with `X-Robots-Tag: noindex, nofollow`, all photos load, no page scrolls sideways at 375 px; mantelier.app still serves `site/`.
- **The new public site, step 3 of 4: every restaurant, every guide** (product owner, 2026-11-16, "begin met stap 3, restaurantpagina's met alle gidsen op de verborgen site"). All 3,629 restaurants in `restaurants_full` (none expired) get a page at `/restaurants/<name>-<city>`, with the restaurant code appended only when two would share an address. Each page sets MICHELIN, The World's 50 Best, Gault&Millau and the Mantelier Selection side by side, then each guide's years (`award_history`, `worlds_50_best`, the latest `gault_millau_awards` edition as `latestGaultMillauAwardPerRestaurant` does), the articles that mention it, the verified address and the guides' own pages. `/guides` lists the four guides and "Where the guides agree", every open restaurant three or more of them recognise; each guide has its own list, MICHELIN split into one page per country. The homepage's "One restaurant, every guide" shows the open restaurant the most guides recognise (today Plénitude, Paris), chosen by rule rather than by hand. Article pages now link a mentioned restaurant to its page. Gold stays on MICHELIN stars only. Nothing in the database changed.
  - **Only data we hold, said plainly.** A guide with no row for a restaurant shows a dash. Gault&Millau says "Not in our data" rather than "Not listed", since 259 scores cover only some markets, and its list says so. `michelin_stars = 0` shows as "No star" in the MICHELIN cell, never as no award: the other guides sit beside it. Placeholder or malformed guide URLs are never linked, as `GaultMillauAward.profileUrl` in the app.
  - **Near-miss, logged rather than fixed: the 2025 World's 50 Best list has no rank 94 in production.** `worlds_50_best` holds 100 rows for 2025, 99 ranked plus one Hall of Fame, so `restaurants_full` has 99 ranks. The list page first read "1 to 100" over 99 rows; it now shows 94 as its own row, "Not in our data yet", rather than closing the gap. Which restaurant is 94 is a data question for the Michelin_Database log, not this page. The 2026 list (announced 2026-11-05) isn't in the data either, so the site says "2025".
  - **The first build took 3 minutes:** every restaurant page re-read the news links from Supabase, 3,629 identical requests. Cached once per build like the rest, it takes about 3 seconds.
  - Checked on the deployed preview: every guide page, a restaurant with and without a star, and an article answer 200 with `X-Robots-Tag: noindex, nofollow`; no page scrolls sideways at 375 px; mantelier.app still serves `site/`.
- **The new public site, step 4 of 4: events** (product owner, 2026-11-16, "begin met stap 4, het evenementenblok en de Events-pagina op de verborgen site"). `/events` lists every published event that hasn't ended, by month; each event has a page at `/events/<name>-<start date>` with when, where, admission, its own description, tickets and website, and the restaurants and hotels at it as host, venue or "taking part". The homepage's green band now lists the next four events, and a restaurant's page lists the events coming up there. 57 events at the time of the build. Nothing in the database changed.
  - **Dates follow the app exactly** (`formatEventDateAndTime`, `moderation_status = 'published'`, the one-day widened window of `eventBrowseWindowBounds`): the event's own calendar dates and local clock times, never the reader's; a time that isn't known isn't shown and isn't labelled as missing. Where a time is shown, the page says it's local to the event's city. Checked against a date-only event, a start-only event and one running from 19:00 to 00:00 the next day ("24–25 Dec 2026 · 19:00–00:00", as the app shows it).
  - **A build no longer goes stale on dates:** each listed event carries its end date and timezone, and a small inline script hides it once that date has passed where the event takes place; a month left empty disappears with it. Without script the page shows what the build saw. Seen working on the day itself: a festival in Saint-Barthélemy that ended on 15 November was in the build and hidden on the page.
  - **Not yet:** hotels at an event are named without a link, since hotels have no pages yet; private chefs linked to events (`event_chefs`, empty today) aren't read.
  - Checked on the deployed preview: the pages above answer 200 with `X-Robots-Tag: noindex, nofollow`; no page scrolls sideways at 375 px; mantelier.app still serves `site/`.
- **The hidden site rebuilds itself** (product owner, 2026-11-16, "zorg dat de verborgen site automatisch opnieuw gebouwd wordt, zodat nieuwe artikelen en evenementen vanzelf verschijnen"). `.github/workflows/site-next.yml` builds `site-next/` from live Supabase data every three hours, on a manual run and on every push that touches it, and deploys to the `next` preview only, never `main`. A run whose output is byte-identical to the last deployed one skips the deploy, so the Pages history (500 deploys a month on the free plan) only grows when something changed; every three hours is at most 240 a month. Resized photos are cached between runs, so a photo is fetched from Supabase storage once.
  - **Not working yet, on purpose:** it needs a `CLOUDFLARE_API_TOKEN` repository secret, a Cloudflare API token limited to Pages edit, which only the product owner can create; until then a run builds as a check and says so. Schedules and manual runs need the workflow on `main` (GitHub runs those only from the default branch), so they start once the site branch is merged.
  - Checked: the first run (on the push to the branch) built all 3,746 pages in 15 seconds on GitHub's runner and skipped the deploy with the "no token" notice. The product owner then added the secret (2026-11-16, an account token with only Pages Write, valid one year, no IP filter since GitHub's runners change address); a re-run deployed to https://next.mantelier.pages.dev, and a second re-run of the same output skipped the deploy with "Output unchanged". mantelier.app still served `site/` afterwards. The token can deploy any Pages project in the account, mantelier.app included; Cloudflare has no narrower permission, so the workflow's `--branch next` is what keeps it on the preview.
- **The hidden site in layout B, and no more empty ivory** (product owner, 2026-11-16, after seeing the site: "heel veel beige vlakken en links en rechts is een heel groot beige vlak met niks"; chose option B of three, and said the tops of News, Guides and Behind the pass looked odd). The homepage now opens on the lead story as a green panel beside its photo, which runs to the right edge of the screen; below it, the next five events beside the latest stories, then "One restaurant, every guide". The navigation and footer are deep green on every page. News, Behind the pass, Guides, each guide list, Events and Trends open on a full-width green band with the page's name, and a section's newest article is a full-width feature, photo beside text, instead of one narrow card. The page width went from 1,120 to 1,320 px; long lists (the guides, a MICHELIN country, the World's 50 Best) read down two columns on wide screens. The dashed "not written yet" placeholders are gone: a block with nothing to show is left out, and Trends says the first stories are being written.
  - **Near-miss:** the first version of the feature block let the photo decide its height, so a portrait made the lead 930 px tall with empty space beside the text. The photo now fills its half without setting the height.
  - Checked locally at 1,440 and 375 px: no page scrolls sideways, photos fill their halves. The hidden site picks it up through the automatic build on the push.
- **Signing in on the hidden site, with the app's own accounts** (product owner, 2026-11-16: "Akkoord met het plan: inloggen incl. tweestaps, Wishlist en Mijn evenementen. Wachtwoord vergeten via de app."). `/account/sign-in` takes the email and password of a Mantelier app account and then, for an account with two-step sign-in on, the authenticator code, trying each linked authenticator as `TwoStepRepository.verifySignIn` does; until the code is right nothing personal is shown, as `AuthGate` does. An unconfirmed email gets the app's "send a new confirmation link", landing on the existing `/auth/confirmed`. No sign-up and no password reset on the site, by decision: accounts are made in the app, and a reset link only works on the device that asked for it, so the site points to the app's "Forgot password?". The header shows "Sign in" beside "Get the app", and the member's name once signed in (on a phone, its first letter in a circle, so the app button still fits).
  - **Two features behind it.** *Wishlist* (`/account/wishlist`): restaurants, hotels and events, newest first, each removable; restaurant and event pages get a real "Add to wishlist" button for a signed-in reader. *Your events* (`/account/events`): upcoming events marked Interested or Going; event pages get the Interested and Going buttons, tapping the chosen one again removes it (`resolveIntentTap`). Same tables, columns and writes as `WishlistRepository` and `EventAttendanceRepository` (visibility `friends` for both, as `visibilityForIntent`), always filtered on the member's own `user_id`; only published events, and Interested/Going only while the event hasn't ended (`eventHasEnded`: the exact end when known, else the end of its last local day) and isn't cancelled. Confirming attendance, and so every Passport stamp, stays in the app. Nothing in the database changed: no new policy, RPC or migration.
  - **Nothing personal is ever in the HTML.** Every page stays static; the signed-in parts run in the browser with the public anon key the app already ships, and RLS decides every read and write. `/account` pages are `noindex` even after launch. supabase-js (about 55 kB compressed) loads only on `/account` and when a stored session is found; other pages read the stored session without it. The session is kept where supabase-js keeps it (localStorage, key `mantelier-auth`).
  - **Near-miss: signing out would have signed the member out of the app too.** supabase-js signs out every session of the account by default, the phone's included; the Flutter client's default is this device only. The site signs out with `scope: 'local'`. Checked: with a second session open for the same member, signing out on the site left that one in `auth.sessions`.
  - **Names of saved things come from the build**, in 16 small files by the id's first digit (`/account/catalogue/<0-f>.json`, about 17–19 kB compressed each), so a name links to the page this build made; anything newer than the build is read live by id. All of it in one file was 263 kB compressed.
  - Checked on a local Supabase stack (`supabase start` from a scratch copy, with two test members made by `site-next/scripts/local-sign-in-test.mjs` and three events copied from production's public read): wrong password, sign-in, two-step with a wrong and a right code, the account pages refusing an aal1 session, Going then switching to Interested (the update path), wishlist add and remove for a restaurant and an event, and the listing and removal of a hotel (added in the local database by hand, since hotels have no page to add one from), sign-out, at 1,440 and 375 px with no sideways scroll. **Not checked against production**: no production account was used. Hidden: the noindex switches are unchanged.
- **The hidden site shows the member's Passport, globe and visits, read-only** (product owner, 2026-11-16: "Akkoord met de indeling. Begin met fase 1: Passport, wereldbol en bezoeken, alleen bekijken."; earlier: "het paspoort en de wereldbol alleen als visualisatie … nieuwe stempels … alleen als je in de app venues als bezocht bestempeld"). Three pages behind sign-in, linked from `/account`; nothing on them writes.
  - **`/account/passport`:** the app's booklet on the green of the app: the leather cover with the member number, the data page (initials, holder, member number, valid from the first year, entries, countries and stars as two-digit counts, the countries as boxed codes, the machine-readable line, the diagonal guilloché), then the stamp pages: ivory with the concentric guilloché, "ENTRIES · VISAS" and the page number, the year of entry in the corner, three stamps a page and every year on a fresh page, placed by the same eight-anchor search as `_StampField` so they overlap as they do in the app. Pages sit side by side on a wide screen and are swiped on a phone. The stamps are built as `buildPassportVolumes` does: one stamp per visit, stay and confirmed event attendance (never per venue, never from Interested/Going), the last five calendar years, published events only. The five stamp designs (round seal, double frame, oval, octagon, postmark) and three inks are drawn as SVG from `passport_stamp_painters.dart`, and each stamp's design, ink, angle and offset come from the same FNV-1a hash of its row id as `passport_stamp_style.dart`, so a visit looks the same on the site as on the phone. Not ported: the verified-venue stamp and venue stamp artwork; such a visit gets an ordinary stamp. A stamp opens its visit; an event stamp opens the event's page when the build has one.
  - **`/account/visit?id=…`:** one visit or stay: the date, the award then, the overall and per-aspect ratings, menu, price paid, notes, wines and photos, the member's own only (`user_id` filter beside RLS). Photos come from the private `visit-photos` bucket as one-hour signed URLs, the 1600 px originals, as the app does while member-photo transforms are off. Editing, deleting, adding photos and changing who sees a visit stay in the app.
  - **`/account/globe`:** My Map's globe on a canvas, ported from `lib/features/map/globe/`: the app's own `assets/globe/countries.bin` (served at build time from that file, not a copy), the same projection, colours, horizon clipping, fit-to-places camera and pin clustering. It opens on the whole globe, large (up to 86% of the screen's height; square on a phone), turned towards the member's places, with a slow spin until touched (none with reduced motion); zoom in, zoom out and "Whole globe" buttons sit beside it. Drag to spin, scroll or pinch to zoom. A pin flies in and opens the place's visits; pins that never separate open together. Below it, every place as a list. A first version opened zoomed in on the places as the app does, which on a wide screen showed a flat crop of Europe rather than a globe (product owner: "is die nu ook mooi en groot te zien?").
  - **Data:** the build's per-id catalogue files now also carry each restaurant's and hotel's country, city and verified coordinates (about 22–25 kB compressed per file); anything newer than the build, or no longer listed, is read live by id. No new table, policy or RPC.
  - **Found on the way, not fixed here:** several rules the app enforces only in Dart aren't enforced by the database, so any client with a member session could break them, the web's own code doesn't: an event stamp for an event that hasn't ended, a venue manager's about text saved as already approved, a hotel or chef claim inserted with any status. Proposed separately as migrations for approval; "read-only on the web" is a property of the web code, not of the database.
  - **Near-miss: the first version looked nothing like the app** (product owner, 2026-11-16: "het paspoort met de stempels lijkt heel lelijk gevisualiseerd"): small stamps in a strip on a flat card, with an SVG noise filter that ate so much ink the stamps looked faded and dotted. Rebuilt against the app's own lookbook screenshots (`site/lookbook/09_passport.jpg`, `10_passport_page.jpg`, `15_stamps.jpg`): the booklet pages above, stamps at their own size, crisp ink at 90% multiplied into the paper, no noise filter, the stamp fonts at the app's weight 600.
  - Checked locally against a `supabase start` stack with a test member given four restaurant visits, a hotel stay, a confirmed event, wines and a photo (`site-next/scripts/local-passport-test.mjs`), at 1,440 and 375 px with no sideways scroll; the stars total (10) and countries (4) match the stamps. **Not checked:** a member with no stamps (the empty states), a stamp more than five years old, a production account.
- **The hidden site: following, friends and notifications behind sign-in** (product owner, 2026-11-16, phase 2 of the agreed list: "ja doe maar"). Same tables, RPCs and rules as the app; nothing in the database changed.
  - **Following:** a "Follow" button beside "Add to wishlist" on every restaurant page for a signed-in reader, and `/account/following` with the restaurants, hotels and private chefs the member follows, each to unfollow (`follows_restaurants`/`_hotels`/`_private_chefs`, own rows, as `FollowRepository`).
  - **Friends** (`/account/friends`): friends, requests received (accept, decline) and sent (cancel), finding members by name or username, and the people blocked (unblock). Every change goes through the app's RPCs (`send_friend_request`, `accept_`/`decline_friend_request`, `block_user`, `unblock_user`, `search_profiles`, `get_friends` and the rest), which hold the rules on discoverability, blocking and re-requests; the one direct write is the owner-only `friendships` delete the app also uses to cancel or end a friendship. Member photos are signed through `get_member_avatar_paths`, else initials.
  - **A member's page** (`/account/friend?id=…`): photo or initials, @username, member number, where the two of you stand (add, accept, cancel, remove friend, block, each with the app's wording), and for a friend what they share: stamps, countries, stars and average score over the visits they made visible to friends, those visits, the events they're Going to and their wishlist. RLS returns only what's shared: checked with a friend's private visit, which doesn't appear and doesn't count. "Suggest going together" stays in the app.
  - **Notifications** (`/account/notifications`): the app's list through `get_notifications_v5` (falling back as the app does), fifty at a time, the app's wording per type, a friend request accepted or declined in place, all marked read on opening as the app does; venue and trip invitations say to answer in the app. Below it the two phone-push settings (`notification_preferences`, defaults on as in the app). `/account` shows the unread count.
  - Checked locally with three more test members made through the app's RPCs (`site-next/scripts/local-friends-test.mjs`): accepting a request from the list, sending one from search, a friend's page with a shared and a private visit, follow and unfollow on Koan's page, the push setting saved, at 1,440 and 375 px with no sideways scroll. Following needs the restaurant to exist locally (`follows_restaurants` has a foreign key), so the script copies Koan and its city from production's public read. **Not checked:** blocking and unblocking end to end, a member photo (none of the test members has one), venue, trip or event notifications (none in the local data).

### Security
- **Four migrations that move app-only rules into the database, applied to production 2026-11-16** (from the 2026-11-16 audit for web sign-in: with the public anon key and a member's session, anyone can do what RLS allows, not just what the app does). Product owner, 2026-11-16: "Akkoord: pas alle vier migraties toe op productie (20261101420000 t/m 20261101450000)." Pushed with `supabase db push --linked` from a scratch copy that also held 20261101390000–410000 (applied earlier from `claude/guide-inventory` and `claude/booking-windows`, not on this branch), so the dry run listed exactly these four. Verified afterwards in production: the six insert policies read as written, `authenticated` can update only `rating`, `comment`, `visibility` and `would_recommend` on `event_confirmed_attendance`, the visits trigger exists, `anon` cannot execute its function, and `supabase migration list --linked` shows local and remote in agreement through 20261101450000. Each migration is independent:
  - `20261101420000_force_pending_on_venue_submissions` — an about text or photo submission can only be created `pending`, with no reviewer, review time or review note. Before, an active manager could insert `approved` and `venue_about_current` showed the text without review.
  - `20261101430000_harden_claims_hotels_and_chefs_insert` — hotel and private-chef claims get the restaurant-claim rule from `20260928120000`; `review_note is null` is added to all three. A self-approved claim granted no edit rights (that is `venue_managers_*`), but it sent no admin email, escaped the one-pending-per-venue index and showed "my venue" in the app.
  - `20261101440000_enforce_event_attendance_eligibility` (*needs a product decision*) — a confirmed attendance, the only source of an event stamp, can only be inserted for a published, uncancelled event that has ended, by the app's own `eventEndReferenceInstant`; editing stays allowed after a later cancellation, as the app does. Update is narrowed to the four columns the app edits, so an attendance can't be moved to another event.
  - `20261101450000_freeze_visit_award_and_date` (*needs a product decision*) — a trigger sets `stars_at_visit`/`keys_at_visit` from the venue's current award on insert, exactly what the app sends, and keeps them on update; a visit can't move to another venue or be dated after today anywhere on earth (Pacific/Kiritimati, so a visit logged at 00:30 in Amsterdam still counts as today).
  - Production checked read-only first: zero about/photo submissions, zero hotel claims, one private-chef claim (approved, reviewed), zero confirmed attendances, 37 visits none of which would have been changed. Every shipped build sends only what the new rules allow; the visit trigger overwrites instead of rejecting so no build breaks.
  - **Near-miss:** requiring `duplicate_of_submission_id is null` on photo submissions, as the team-submission policy does for its own columns, would have rejected every duplicate the `BEFORE INSERT` trigger flags, since `WITH CHECK` sees the row after that trigger. Left out, and tested.
  - Tested on a local stack (all migrations replayed from scratch plus these four): 42 cases as `authenticated` with a member's claims, covering each app payload, each forged value, the edit paths and `has_function_privilege('anon', …)` on the new trigger function, all as expected. **Not tested:** the app itself against the local stack, and production.
  - **Not covered:** `secure_password_change` on the hosted project could not be read (the dashboard needs the owner's sign-in); `supabase/config.toml` has it `false`, which only affects local stacks.

- **When do you want to go, and a reminder the day before bookings open** (product owner, 2026-11-16: the restaurants people dream of open their books months ahead and fill at once). A restaurant on the wishlist may carry the month and year someone would like to go: asked once, right after the heart, always skippable ("Not sure yet"), and set, changed or cleared later from its wishlist card. When the restaurant's booking window is known, the card says when that month opens ("Bookings for May open 2 March at 10:00 (Paris time). We'll remind you the day before.") or that it is already open, and at 10:00 in the member's own time on the day before, they get an in-app notification and a push. A claimed restaurant's manager sets the window under Venue → Booking window. Migration `20261101400000_add_wishlist_month_and_booking_windows.sql`; `send-push` gains the type. **Live on production 2026-11-16** (product owner, in chat: "first deploy send-push, then apply migration 20261101400000 to production, and check the revokes and the cron job"): `send-push` deployed first (it still answers its own `Unauthorized` without the webhook secret, so `verify_jwt = false` held), then the migration with `supabase db push --linked` after a dry run showed it as the only pending one. Checked on production: none of the 16 new or renamed functions is executable by `anon`, and `booking_reminders_enabled`, `member_timezone`, `send_booking_window_reminders` and `get_notifications_v6_rows` not by `authenticated` either; `booking-window-reminders` is scheduled `5 * * * *` and active; one manual run returned 0 (no months or windows exist yet); `authenticated` can select `wishlist.entity_id` but not `planned_month`; the ledger agrees. The hidden site's wishlist reads and writes (`site-next/src/lib/account/data.ts`) name their columns, so the column grants leave it working. Members need the next build to set a month; installed builds see nothing new. **First researched windows on production 2026-11-17** (product owner, in chat: "Yes, apply import_booking_windows_20261117.sql to production and confirm the result"): 37 restaurants (4 NL, 15 World's 50 Best 2026, 18 three-star) whose own site or booking page states the rule, every one re-fetched and matched word for word, written as `source_kind = 'research'` by the prepared, single-transaction `supabase/data/enrichment/booking_windows/import_booking_windows_20261117.sql` (aborts unless each code + country resolves to exactly one restaurant; skips any restaurant with a manager or an existing window). Production afterwards: 37 windows, all research, all with a source URL, plus Mirazur's 3 dated releases; spot-checked openings for May 2027 match the stated rules (DiverXO 31 Jan 00:00, Odille 1 Feb 10:00, Mirazur 4 Jan 09:00, Eleven Madison Park 1 Apr). Research, coverage and the rows held back: `supabase/data/enrichment/booking_windows/RUN_LOG.md`.
  - **Decided by the product owner, 2026-11-16:** a manager's window goes live at once, like opening hours; the month is private to the member (friends read the rest of the wishlist, not this); 10:00 member time, from their home country's timezone, else Amsterdam; a known date with no known time still reminds, naming no time.
  - **Never an estimate.** Four shapes: rolling (day X opens X + N days or months, at a local time), monthly (on day D, the month M ahead opens), seasonal (one-off releases) and unknown. Unknown, or no row, means no reminder and no status line. An unknown time stays NULL. The timezone must be one of the restaurant's country's. Every restaurant has no window today: collecting them for the top restaurants is planned in `supabase/data/enrichment/booking_windows/README.md`, nothing researched or imported.
  - **One implementation of the dates.** `booking_window_opening`, `booking_window_status` and `booking_reminder_due` are pure SQL functions used by both the hourly pg_cron job (`booking-window-reminders`) and the app's `get_my_wishlist_plans()`, so the card and the push cannot disagree. 73 checks in `supabase/tests/booking_window_test.sql` (rolling, monthly, seasonal, month already open, unknown, day 31 in short months, leap years, Tokyo/New York/Amsterdam, both European DST changes, an opening in the skipped hour) plus an end-to-end run: privacy, manager permission, the job never reminding twice, the switch-off. Run on a local stack; all pass. `send-push` copy: 6 new Deno tests, 25 pass.
  - **Later a Pro feature:** `booking_reminders_enabled(user)` is the one server-side switch the job and the app ask; today it is true for everyone. A member can turn the push off under Notifications → Booking reminders; the in-app notification stays.
  - **Privacy by column, not row.** RLS cannot hide a column, so `authenticated` lost table-level SELECT/INSERT/UPDATE on `wishlist` and got them back per column, without `planned_month`. Every reader in the app names its columns and the SECURITY DEFINER reports run as the owner; a test as a friend gets `permission denied` on the month and still reads the row.
  - **Installed builds:** the type follows the v-pattern: this build reads `get_notifications_v6`; v5 and the older unread counts leave `booking_window_opening` out.
  - **Near-miss:** the month sheet overflowed in the 800×600 test window and its four year chips overflowed narrow phones; it now scrolls and wraps. Caught by its own widget test before any device. In the simulator the wrapped year chips then each stretched across the whole sheet (a centred container fills whatever width a Wrap offers); they now fit their label, held by a test that fails without the fix.
  - Not done here: the add-to-wishlist sheet on the Wishlist screen saves without asking the month (it stays open for several saves; the month is set from the card). Hotels get no month. A push tap opens Notifications, where the row opens the restaurant.
---

## v1.5.7 (34) — 2026-11-06

(33) is already in App Store Connect. This build adds the new look of interview questions; no backend change since (33).

**Ledger: 151, local and remote in agreement.** Schema diff before the push, on all 151 migrations replayed on a scratch stack: the dumps (18,013 lines production, 18,019 local) differ only in 6 blank lines; storage and auth compared directly, identical apart from the three Supabase platform storage triggers already noted under (30).

### Changed
- **Interview questions stand apart from the answers** (product owner, 2026-11-06, option C of three): a question now has more room above it, a short green rule and a larger size (21 instead of 19), so it no longer reads as one more paragraph. Every interview at once; needs the next build. A test holds that each question, and no answer, has its rule.

---

## v1.5.7 (33) — 2026-11-06

(32) is already in App Store Connect. This build adds the short card title on news articles and "In the news" on a private chef's page; their migration, `20261101380000`, and Lucas de Jager's interview went live the same day, before this build.

**Ledger: 151, local and remote in agreement.** Schema diff before the push, on all 151 migrations replayed on a scratch stack: the dumps (18,013 lines production, 18,019 local) differ only in 6 blank lines; storage and auth compared directly, identical apart from the three Supabase platform storage triggers already noted under (30).

### Added
- **A lookbook for conversations with venues** (product owner, 2026-11-04): `site/lookbook.html`, real app screens filled with invented venues, events and members on a local stack (`scripts/seed_lookbook.py`, never for production) and Unsplash photos, so a venue can see the app as it will look once venues have added their own content. Reachable by link only: not linked from the site, `noindex`. Says at the top and in the footer that everything on it is fictional. Sources in `docs/Design/LOOKBOOK.md`.
- **A weekly email about sign-ups that look automated** (product owner, 2026-11-04): `20261101360000_add_signup_watch.sql` and the `notify-signup-watch` Edge Function. Mondays at 07:00 UTC, also in a quiet week, so that no mail means the watch itself is broken. Flags many sign-ups, a burst in one hour, many unconfirmed accounts, an uncommon domain with 3 or more accounts, and 3 or more accounts on one mailbox. Reports only: blocks nothing, stores nothing, and carries counts and at most an uncommon domain, never an address or user id. It can't see a patient bot on different real mailboxes.
- Migration `20261101370000_add_eg_2026_country_and_cities.sql`: country EG and
  7 towns (data only) for MICHELIN's 13 Key hotels in Egypt. Applied to
  production on 2026-11-04 from `claude/michelin-eg-2026` with plain
  `supabase db push --linked`. The ledger went from 149 to 150, and local and
  remote agree. The catalogue data is in
  `supabase/data/enrichment/michelin_eg_2026/`.
- **A short card title for news articles, and "In the news" on a private chef's page** (product owner, 2026-11-06, for the first real interview): migration `20261101380000_add_news_card_title.sql` adds an optional `news_articles.card_title`. The News tab's cards, the band an article's photo shrinks to and the chef's page show it; the article itself still opens with the full title, and without one everything shows the title as before. A private chef's page now lists, after Events, the published articles linked to the chef in `news_article_chefs`, the reverse of the article's own "In this interview". This build reads `card_title`, so the migration has to be on production before it ships, or the News tab and the chef's news list fail to load. Applied 2026-11-06 from `claude/lucas-interview` with plain `supabase db push --linked`; the column is there. **Ledger: 151, local and remote in agreement.**
- **The first real interview, and the placeholders gone** (product owner, 2026-11-06): "Fine Dining, Wherever You Are: A Conversation with Private Chef Lucas de Jager", card title "Fine Dining, Wherever You Are", published on production by `supabase/data/news/lucas_de_jager/` (`APPLY.md`): five photos in `news-images/lucas-de-jager/`, the article with four of them in the text, and its link to the chef. The same transaction deleted the three "Example …" articles (`cccccccc-…-0001` to `…0003`), and with them, by cascade, their 4 photo rows and 20 opens. Checked after the run: each photo URL answers 200 with the uploaded bytes, the stored body's md5 matches the prepared file, and the anon key sees exactly two articles, the interview's four photos and the chef link. Builds before this one show the full title on the card, cut short; the chef page's "In the news" needs this build.

### Changed
- **New text for "Why I Built Mantelier"** (product owner, 2026-11-06): body and title (capital B, as in the new heading) replaced on production with `supabase/data/news/prepared_why_i_built_mantelier_body_20261106.sql`, the previous body kept in `why_i_built_mantelier_body_before_20261106.txt`. Data only, live in every build. Checked after the run: the stored body's md5 matches the prepared file, the anon key reads the new title and body, and the header, the four small photos and both venue links are unchanged.

### Fixed
- **Links in sign-up and password-reset mails now use our own domain** (product owner, 2026-11-04): `auth.mantelier.app` is active as a Supabase custom domain, with a CNAME and a TXT record in Cloudflare (DNS only). The mails came from mantelier.app while their button pointed to `wcmxugunvwsrulcpeyrc.supabase.co`. Resend warned about that mismatch, and on 2026-11-02 a company mail server refused a confirmation mail as "Blocked due to content"; the mismatch is the likely cause, not a proven one, since that mail also still had Supabase's bare default text. No code or build needed: the old address keeps working, so installed builds, the site and Studio are unchanged. Checked on 2026-11-04 with a real mail: the link starts with `auth.mantelier.app`, the mail has the Mantelier style and the step completes. Not yet checked: delivery to a strict company mail server, the only test that shows the refusal itself is gone.

---

## v1.5.7 (32) — 2026-11-04

The build meant for App Review; (31) went to TestFlight first.

### Changed
- **Deleting a trip takes your own plans with it** (product owner, 2026-11-04, reversing the original "detach, never delete" from `20260810120000`): left behind they read as plans nobody made. Others' plans on a shared trip stay with them, through the column's ON DELETE SET NULL, and leaving a trip still keeps yours. No migration. The 14 standalone plans already on production are not touched: there is no way to tell leftovers from plans made without a trip.
- **A visible button on planned visits**: edit, cancel and delete were behind a long press nobody could find.

### Fixed
- Near-miss while changing trip deletion: RLS refuses a delete by returning no rows, not an error, so a refused trip would still have lost its plans. The plans now go only after the delete returns the trip's row.

---

## v1.5.7 (31) — 2026-11-04

The build meant for App Review, with these changes on top of (30). The fixes for the status bar, back arrows, Explore cards and Hottest Places were seen in the screenshots for the venue lookbook.

### Changed
- **A calmer map everywhere** (product owner, 2026-11-04): MapTiler's `basic-v2` instead of `streets-v2`, which drew its own restaurants, hotels and cafés beside our pins, where they read as places Mantelier recommends. One setting, so every MapTiler map changes with it.
- **The trip map says what is where** (product owner, 2026-11-04): a 13-pixel dot, square and diamond with no legend became 28-pixel pins with the icons of the visited map: cutlery, a key, a calendar, a check for what is on the trip. Zoomed in, a pin shows its name, places on the trip and events from zoom 12, the rest from zoom 14. A name moves to the left of its pin when the right is taken and stays hidden when neither side is free (`pickTripMapLabels`).
- **iPhone only** (`TARGETED_DEVICE_FAMILY = 1`), decided by the product owner 2026-11-04: the app had declared iPad support without ever being looked at on an iPad, which would also ask for iPad screenshots. iPhone apps still run on an iPad in compatibility mode.

### Added
- **That Mantelier is independent, at the foot of Profile**, in the same words as `site/terms.html`, which a test holds them to. Until now it was only on the website, while the app shows MICHELIN stars and Keys throughout.

### Fixed
- **The time and battery were dark on green and photo app bars**: the venue, event, chef and news heroes and the Events screen took the theme's dark status bar, which is meant for its ivory app bars. They now set it light themselves.
- **The back arrow on Events was nearly invisible**: `foregroundColor` loses to the theme's dark `iconTheme`, so the arrow was dark on dark green.
- **Explore's cards had a blank third**: the rails were a fixed 340 and 176 points, sized for 1.6x text. They are now worked out from the text scale, and a test holds a two-line name at 1x to 2x. Near-miss caught by the tests: the "Mantelier Selection" line is taller than a row of stars, so the first height was a few points short.
- **The back arrow disappeared on light photos**: on venue, event and chef heroes it was a bare ivory glyph, while the wishlist button beside it had a dark circle. It now has the same circle over a photo (`EditorialBackButton.onPhoto`), and stays bare on flat canvases.
- **Hottest Places showed a letter instead of the venue's photo**: its thumbnail was hard-coded to none, and the query never asked for one.
- Near-miss on the map names, seen in the simulator: `Text` inherited the theme's letter spacing while `TextPainter` measured without it, so names came out wider than their marker and were cut short ("Canal T…"). The style now sets its spacing outright.

---

## v1.5.7 (30) — 2026-11-04

Build 29 was made from `014b73f`. This build carries the wines on a visit,
the computed overall with Atmosphere and the overall alone on venue and
visit pages, and the first map on the trip screens since build 24: their
backend was already live. Schema diff against production run before this
bump: the dumps differ by blank lines only, and storage and auth match apart
from the Supabase platform triggers under Fixed.

### Added
- **Atmosphere, and overall as the average of the scores given** (product owner, 2026-11-04): hand-picked whole numbers tied at the top of every ranking. A new Atmosphere score on restaurants; `visits.rating` is now computed by the database from the scores filled in, blanks left out, so food alone makes the overall that food score. The overall control is gone from the form, which shows the result as you score. Everywhere an overall appears it shows one decimal. Migration `20261101340000_add_atmosphere_and_computed_overall.sql`, applied 2026-11-04; it recomputed the 18 existing rated visits, 7 of which moved by half a point or more, overwriting what members picked by hand. An export of the scores from before it was taken first and kept outside the repository. The app side comes with the next build. Shipped builds keep working: what they send as overall is ignored when any score is present, and they show 8.7 as 8 until they are gone.
- **The overall alone on venue and visit pages** (product owner, 2026-11-04): one number, with what it is made of opening beneath it on a tap, highest first and blanks left out. `VenueOverallScore` replaces the row of rings, which at six on a restaurant read as a dashboard and cut "Atmosphere" short.
- **"What members score you on" in Studio's Pro tab** (product owner, 2026-11-04): per restaurant and hotel, the average per score and how often it is filled in or left blank. Each member once, on their latest visit. Shown from 5 members, and when filled in or blank is under 5 both are hidden, since they add up to the total and the small one could be worked out by subtraction. Live on 2026-11-04: the privacy policy in `site/privacy.html` first, then migration `20261101350000_add_studio_venue_scores.sql`, then `studio/`. **Ledger: 148, local and remote in agreement.** `20261101320000` on `claude/event-expected-soldout` is still unapplied and must be renamed past these before it is.
- **Wines on a visit or stay** (product owner, 2026-11-04): an optional "What we drank" in the review and on the visit page, reading like a wine list. Producer, wine, year or "No year", and size (Glass, Half, Bottle, Magnum, Other), each optional. Suggestions come from the member's own earlier wines. A wine is exactly as visible as its visit. Live on 2026-11-04: the privacy policy first, then migration `20261101330000_add_visit_wines.sql`; the app side comes with the next build. **Ledger: 146, local and remote in agreement.** The unapplied `20261101320000` on `claude/event-expected-soldout` now sorts before an applied migration, so it needs renaming to follow the highest before it is applied.

### Fixed
- The trip map and the event location picker said "The map can't be shown right now" in builds 25 to 29: the main checkout's gitignored `.env`, which archives are made from, had no `MAPTILER_KEY`, and `MapTilerConfig.key` returns null silently. Added 2026-11-04; the key names in that file are now checked at every version bump.
- Near-miss in this build's schema diff: production's `storage.buckets` has three triggers the replay does not (`protect_active_lifecycle_states`, `wake_lifecycle_on_policy_write`, `wake_lifecycle_on_versioning_enable`). Not drift: Supabase's own storage migrations added them on 2026-11-04 at 07:51 UTC (`lifecycle-writer-coordination` and neighbours in `storage.migrations`), and their functions belong to `supabase_storage_admin`. The storage half of the diff will show them until the CLI's local storage image catches up.
- Near-miss on the new scores report: hiding only the small one of filled in and left blank would still have given it away, because the two add up to the members total shown beside them. Both are hidden when either is under 5.
- Near-miss on the new wines, seen in the simulator: `.order()` in `supabase_flutter` defaults to descending, so wines showed last-first until `ascending: true`. Would recur on any new ordered list; tests with a fake repository don't catch it.

### Added
- **67 events in production** (data, no migration, no build), 2026-11-04: world event batch 1, 30 to 97 events, 80 venue links, no photos, no pushes (the hosts had no followers). `docs/Architecture/Events/WORLD_EVENT_BATCH_1_PRODUCTION_APPLY.md`.
- Migration `20261101310000_add_bh_ky_mu_countries.sql` applied 2026-11-04 (BH, KY, MU), then Cayman Cookout 2027: 98 events. **Ledger: 145, local and remote in agreement** on the branch carrying the migration; not on main yet.
- Migration `20261101290000_add_gr_cities.sql`: 20 Greek towns (data only,
  `cities` rows) for the MICHELIN Greece pass. Applied to production on
  2026-11-04 from `claude/michelin-gr-2026` with plain
  `supabase db push --linked`. The ledger went from 142 to 143, and local
  and remote agree. The catalogue data that goes with it is in
  `supabase/data/enrichment/michelin_gr/`.
- Migration `20261101300000_add_europe9_2026_countries_and_cities.sql`:
  countries CZ, EE, LT and LV and 35 towns (data only) for the MICHELIN pass
  over nine European countries. Applied to production on 2026-11-04 from
  `claude/michelin-europe9-2026` with plain `supabase db push --linked`. The
  ledger went from 143 to 144, and local and remote agree. The catalogue data
  that goes with it is in `supabase/data/enrichment/michelin_europe9_2026/`.
- Contact data on production, 2026-11-05: Greece (QA-431) and the 41-country
  world round, by `APPLY_2026-11-05.md`. 386 Place IDs, 465 phones and 327
  websites, written only into empty fields. Data SQL, no migration, so the
  ledger is unchanged. Details in the Michelin_Database changelog.

### Fixed
- `prepared_gr_2027.sql` was tested only on scratch PostgreSQL with
  PostGIS stubbed, because Docker isn't installed on this machine. Its
  first real run was production. Its opening checks and the row-by-row
  comparison afterwards found no difference. The risk recurs on any
  machine without Docker.
- `prepared_europe9_2026.sql` was also tested only on scratch PostgreSQL
  with PostGIS stubbed, so its first real run was production too. The row-by-
  row comparison afterwards found no difference.
- The first run of that pass's `test_scratch.sh` printed "ok" on every guard
  while the server wasn't running: it counted any failed `psql` call as a
  correct abort, and Postgres won't start on this Mac without `LC_ALL`. The
  script now requires a real SQL error and stops if the server or the seed
  fails. A test that treats failure as success recurs wherever a guard is
  only ever expected to fail.

---

## v1.5.7 (29) — 2026-11-02

Build 28 went to TestFlight from `1364bb2`. This build carries the News
work that came after it: the tab in three parts, the photo band, photos
inside articles (large and small), interviews with questions and pull
quotes, and the light status bar on the green tabs. Their backend —
migrations `20261101270000` and `20261101280000`, the example articles
and the new photos for "Why I built Mantelier" — went live the same day,
before this build.

**Ledger: 142, local and remote in agreement.** Schema diff before the
push, on all 142 migrations replayed on a scratch stack: the dumps
(17,680 lines production, 17,686 local) differ only in the 6 known blank
lines; storage and auth compared directly, 30 rows each, identical.

### Added
- **Small photos in articles** — `news_article_photos.size` ('large',
  the default, or 'small'; migration
  `20261101280000_add_news_photo_size.sql`). Small
  photos at one place sit as a row of squares, four across, that open
  full size on a tap, with their captions said once under the row.
  Asked for by the product owner for the credits at the foot of "Why I
  built Mantelier". Applied 2026-11-02. **Ledger: 142, local and remote
  in agreement.**
  The same day, on the product owner's request, that article got new
  photos in production: five files under `news-images/why-mantelier/`,
  the team photo as its header (focus 0.5/0.2, replacing
  `news-images/moments-barcelona.jpg` at 0.5/0.1, which stays in the
  bucket) and four dishes as small photos at its foot, credited "Photos
  from my internship, by chef Raul Balam Ruscalleda." The header shows
  in every build at once; the small row needs the next one.
- **News in three parts, and richer articles** (product owner,
  2026-11-02, options B and 3):
  - the News tab opens with a quiet "Why Mantelier" card, then a row of
    Interviews with portrait photos, then Stories as before;
  - an article's photo now stays on screen: as you scroll it shrinks to
    a band under the status bar with the title in it, instead of
    scrolling away;
  - photos inside the text: one shows full width with its caption, two
    or more at the same place as a gallery to swipe through;
  - interviews read "Q: " paragraphs as questions and "> " as a pull
    quote, open with a larger introduction, and list their venues as
    "In this interview".
  Migration `20261101270000_add_news_sections_and_photos.sql`
  (`news_articles.section`, `news_article_photos`, the current article
  set to "about" by id). Applied 2026-11-02. **Ledger: 141, local and
  remote in agreement.**
  On the product owner's request, three clearly marked placeholder
  articles went to production the same day, to fill the new sections
  until real interviews exist: two "Example interview: …" and one
  "Example story: …", ids `cccccccc-0000-0000-0000-000000000001` to
  `…003`, photos from picsum.photos. They are visible to every build,
  including the App Store one. To remove them:
  `delete from news_articles where id in ('cccccccc-0000-0000-0000-000000000001', 'cccccccc-0000-0000-0000-000000000002', 'cccccccc-0000-0000-0000-000000000003');`
  (their photos go with them).

### Fixed
- **The status bar's time and battery were dark on the green tabs.**
  Explore, News, Passport, Community and Profile open on deep green, but
  the tab shell set no status bar style, so it took the theme's dark
  default and the icons were nearly invisible. The shell now sets the
  light style, the same AnnotatedRegion the green pushed screens already
  used. Would recur on any new green screen without its own AppBar.

---

## v1.5.7 (28) — 2026-11-02

A new version number because 1.5.6 is already live in the App Store.
Build 27 (1.5.6) went to TestFlight from `aa9e0e3`. This build carries the app
side of the venue insight tracking below: the open sources, ticket and
website taps, Explore's search and filter signals, cards seen in lists
and gallery photos seen. Its backend — migrations `20261101250000` and
`20261101260000`, `send-push`, Studio and the privacy policy — went live
the same day, before this build.

**Ledger: 140, local and remote in agreement.** Schema diff before the
push, on all 140 migrations replayed on a scratch stack: the dumps
(17,624 lines production, 17,630 local) differ only in the 6 known blank
lines; storage and auth compared directly, 30 rows each, identical.

### Added
- **Venue insight tracking** — nine data points for Studio's Basic and
  Pro tiers, asked for by the product owner on 2026-11-02 (plan §5,
  analytics contract §5 "Venue insights"):
  - event Tickets and website taps;
  - where a venue or event page was opened from (`AnalyticsOpenSource`,
    passed explicitly at every route into a detail page), and for a venue
    opened from a news article or an event, which one;
  - what Explore searches named (cuisine family, country, city, venue —
    never the text) and which filters were chosen;
  - cards shown in lists (`ImpressionBuffer`, `record_impressions()`);
  - push delivery of new-event notices (`notifications.push_sent_at`,
    set by `send-push`);
  - searches that found nothing;
  - every Interested/Going change, including taking it back, and whether
    a friend had already marked the event (server-side trigger);
  - gallery photos looked at.
  Live on 2026-11-02, in this order: the updated privacy policy
  (`site/privacy.html`) first, since the Interested/Going trigger records
  from the moment the migration applies; then migration
  `20261101250000_add_venue_insight_tracking.sql`; then `send-push`;
  then Studio, whose Basic and Pro tabs show all of it (the two panels
  that were examples now read real data). The app side ships with the
  next build. **Ledger: 139, local and remote in agreement.**

- **Usage retention** — raw usage rows are now kept 24 months, cards
  seen in lists 13 months; then only anonymous monthly totals remain
  (`usage_monthly_totals`, rows and distinct members, no user id),
  written by a monthly pg_cron job, `prune_usage_records()`, just before
  it deletes the raw rows. On production the oldest usage row is from
  2026-09-19, so nothing is deleted before October 2028. Live on
  2026-11-02: the privacy policy's "How long we keep it" first, then
  migration `20261101260000_add_usage_retention.sql`. **Ledger: 140,
  local and remote in agreement.**

### Fixed
- Near-miss, caught on a replay before anything shipped: a CHECK that a
  ticket or website tap names its event would have refused **deleting
  the event**, because `app_usage_events.event_id` is `on delete set
  null`. The rule stays in the app instead. Would recur for any shape
  CHECK on a column a foreign key nulls.
- Near-miss: the first impression buffer flushed on a 20-second
  `Timer`, which failed every widget test that built a tracked card
  ("A Timer is still pending"). It now flushes on the next card after
  20 seconds, at 200 waiting, and when the app goes to the background —
  no timer, so no test needs a workaround.

---

## v1.5.6 (27) — 2026-11-02

Build 26 went to TestFlight from `6773d37`. This build carries what came
after it:
- the admin-only Studio row in Profile (`claude/admin-studio-link`);
- the always-location purpose string that Apple's scan of 26 asked for
  (`claude/location-purpose`).

Everything else below is backend, website or Studio, and went live on
its own the same day:
- admins need two-step sign-in;
- Studio, with its Basic and Pro tabs;
- the new auth email templates.

**Ledger: 138, local and remote in agreement.** Three migrations went to
production after 26:
- `20261101220000_admins_require_two_step`;
- `20261101230000_add_admin_studio_report`;
- `20261101240000_add_studio_tier_reports`.

Builds 26 and older already work with all three. 26 asks for the code at
sign-in. The other two serve only Studio.

**Schema diff (2026-11-02, before the push): clean.** All 138
migrations were replayed on a scratch stack.
- `db dump --linked` against `--local`: 16,917 and 16,923 lines, which
  differ only by the 6 known blank lines (pg_net's filtered grants).
- Storage and auth, compared directly: 30 rows each side, identical.

### Added
- **A Studio row in Profile, for admins only** (`claude/admin-studio-link`,
  2026-11-02). It sits under Review and Insights and opens
  `studio.mantelier.app` in Safari. Like the other external rows
  (Website, Privacy policy), it never opens an in-app webview. It shows
  only when `is_admin()` is true, which needs the code since
  `20261101220000`. Studio keeps its own sign-in with the code; the
  app's session doesn't carry over. Seen in the simulator against a
  local replay. There, and only there, `is_admin()` was relaxed so the
  preview could sign in by password; that database was deleted
  afterwards. There is no widget test, as for Review and Insights:
  `ProfileScreen` reads Supabase directly, with no seam for the
  admin check. Goes out with the next build.
- **Plan: "Multiple venues and groups"** (plan §7, open). An account can
  already manage several venues. A chain needs a group above venues,
  roles in it, a decision on who pays, and suppression that survives
  adding venues up. What it is worth is for the phase 3 pilot to find
  out.

- **Studio: Basic and Pro tabs** (`claude/studio-tiers`, migration
  `20261101240000_add_studio_tier_reports`, written, applied and
  deployed 2026-11-02; ledger 138, local and remote in agreement).
  Checked on production after the push: anon can't execute any of the
  four functions. `studio.mantelier.app` serves the three tabs with no
  console errors. Not signed in there: that's the product owner's
  account. They show what one venue would see on each
  subscription, for conversations with venues about the future state
  (plan §4). Nothing here is visible to venues yet.
  - **Basic** (one venue):
    - visitors, followers, wishlist saves, members who recorded a
      visit, members who tapped through, and the rating;
    - visitors, new followers and saves per month over 12 months;
    - taps by kind;
    - the venue's own events: viewed, Interested, Going, attended.
  - **Pro**, everything in Basic plus:
    - the audience by home country and by age group;
    - "Venues like yours": you next to the median and the top quarter
      of the same city, or else the same country and stars, from 5
      peers;
    - members planning a trip to the venue's city, by month;
    - the market across all of Mantelier: popular cuisines; event kinds
      and tags; who looks where (member country × restaurant country);
      cuisines by member country; trip destinations; event interest by
      country.
  - **Numbers as a venue would see them.** Every count of people under
    5 is null, shown as "fewer than 5" (a hairline in charts). The
    rating shows from 3 raters, as Rankings does. Peers are only ever a
    median, never another venue's own number. Months, not days.
  - **Example venue.** A fictional venue with example data, under a
    banner saying so, is the default in both tabs. In a conversation
    with one venue, no other real venue's numbers are on screen; a
    searched real venue carries "Show them to this venue only".
  - **Not measured yet**, shown with an "Example" badge for every venue:
    how members found the venue, and what they search for (as matched
    cuisines, cities and venues — decision 1). Both wait for the
    tracking in plan §5, with its privacy policy update.
  - Three admin-only RPCs: `admin_studio_find_venues`,
    `admin_studio_venue_report`, `admin_studio_market_report`, plus the
    helper `studio_suppress`. All go through `is_admin()` (aal2), and
    execute is revoked from public and anon in the same migration.
  - Tested on a local replay of all 138 migrations with fictional
    venues and 80 members:
    - anon can't execute any of the three; a member and a code-less
      admin get `not_admin`; an unknown venue raises "venue not found";
    - a real venue's report shows suppressed months as null and the
      rating from 3 raters;
    - in the browser: Basic and Pro with example data and with a
      searched real venue;
    - phone width: the market tables first stretched the page to 518px
      (grid children default to `min-width: auto`). Fixed in the CSS,
      and now 375px with the tables scrolling inside their panels.
  - Fixed before release: an upcoming event's Attended showed "fewer
    than 5"; it now shows "–".

- **Mantelier Studio, the admin dashboard on the website** (phase 1 of
  `docs/Architecture/VENUE_INSIGHTS_AND_SUBSCRIPTIONS_PLAN.md`, written,
  applied and deployed 2026-11-02; ledger 137, local and remote in
  agreement). A separate static site in `studio/`, in its own
  Cloudflare Pages project `mantelier-studio`. It is live at
  `mantelier-studio.pages.dev`, and `studio.mantelier.app` follows once
  the product owner adds it as a custom domain.
  - Sign-in uses the app account. Before the code, `is_admin()` is false
    for everyone (`20261101220000`), so the studio asks
    `admin_two_step_pending()`, new in this migration, whether this is
    an admin still owing a code. A member who isn't an admin sees "No
    access" and is never asked to set up an authenticator. An admin then sets up two-step sign-in
    (TOTP) the first time, and enters a code every time after. The
    session lives in the tab only (`sessionStorage`).
  - Migration `20261101230000_add_admin_studio_report` (renumbered from
    `20261101220000` before ever being applied, since
    `20261101220000_admins_require_two_step` took that number on main):
    `admin_studio_report(p_days)` returns one jsonb document with
    headline numbers, weekly members and active members, screens,
    Explore searches and filters (never the text), top venues with taps
    and new followers, events with opens, Interested, Going and
    attended, and upcoming trips by destination country. It refuses
    unless the caller is an admin **and** the session passed two-step
    sign-in (`aal2`); it checks the code first, so a password-only
    session gets `mfa_required`, not `not_admin`. Execute is revoked from public and anon in the
    same migration. Members by country and age come from the existing
    `admin_get_member_insights()`.
  - Counts only, never a person. Admin numbers are not hidden below 5;
    that rule is for what leaves Mantelier, which is phase 2.
  - Charts are plain SVG and all text goes in with `textContent`.
    `_headers` sets noindex, a strict Content-Security-Policy, and
    blocks framing.
  - `supabase/config.toml` turns TOTP on for local stacks, so a local
    replay can sign in to the studio the way production will.
  - Tested again after `20261101220000`, on a local replay of all 137
    migrations, in the browser:
    - an admin without an authenticator is sent to set one up, and the
      code opens the dashboard;
    - signing in again asks for the code;
    - a member gets "No access" with no set-up step.

    Checked on production after the push: anon can't execute either
    function. The live page sends noindex, the CSP and `DENY` for
    framing, and loads with no console errors.
  - First tested on a local replay of all 136 migrations with seeded
    fictional venues and members: anon has no execute; an admin
    without two-step is refused (`mfa_required`); a member with
    two-step is refused (`not_admin`); an admin with two-step gets the
    report; `p_days` is clamped to 1–365. In the browser: first sign-in
    sets up the code and opens the dashboard, a wrong code shows an
    error, signing in again asks for the code, a non-admin lands on "No
    access", and phone width has no sideways scroll.
  - Production's TOTP setting was confirmed on by the product owner in
    the Supabase dashboard. Not tested: signing in on production (the
    product owner's account, the product owner's to do), and the studio
    on `studio.mantelier.app`, which doesn't exist yet.
### Changed
- **Admins need two-step sign-in** (`claude/admin-two-step`, migration
  `20261101220000_admins_require_two_step`, written and applied
  2026-11-02, after build 26; ledger 136, local and remote in
  agreement). Checked on production after the push: `is_admin()`
  requires `aal2`, anon has no execute, and the one admin has a
  verified authenticator. `is_admin()` is now true only when the session's token
  says `aal2`, so a stolen admin password opens nothing admin. It stays
  the single source of that permission, and every admin path goes
  through it, evaluated as the caller, so this one change covers them
  all:
  - `get_review_queue` and the 16 `admin_*` RPCs;
  - the admin read policies on `events`, `event_restaurants`,
    `event_hotels`, `event_chefs`, and on storage for
    venue-photo-submissions;
  - `publish-venue-photo`'s admin path;
  - the app's Review and Insights rows.

  That list was taken from production with a query over `pg_proc` and
  `pg_policies`, not from memory. The service_role dashboard fallback
  never calls `is_admin()` and is unaffected. No app change: build 26
  asks for the code at sign-in, and the only admin is on 26 with an
  authenticator. An admin on an older build, or without an
  authenticator, is no longer an admin, which is the point. CLAUDE.md
  records the rule under "Venue permissions".
  - Tested on a local replay of all 136 migrations:
    - admin, password only (`aal1`): `is_admin()` false; a submitted
      event is hidden by `events_admin_read`; `get_review_queue` raises
      "Not an admin".
    - admin with no `aal` claim at all: false.
    - admin with `aal2`: true; the event shows, the queue returns its
      row, and member insights return.
    - member with `aal2`: false.
    - anon still has no execute.
  - **Studio:** its own branch (`claude/venue-insights-plan`) also had a
    migration named `20261101220000`. It becomes `20261101230000` there,
    and its sign-in check changes with it: `is_admin()` is false before
    the code, so Studio can no longer use it to pick the screen before
    two-step.

### Fixed

- **Studio's tabs slid sideways when switching to Basic or Pro**: hiding
  the Period selector narrowed the right of the bar. It is now made
  invisible but keeps its space.

- **Studio's Basic and Pro tabs did nothing when clicked** (2026-11-02,
  right after they went live). A browser that had loaded Studio earlier
  kept the old `studio.js` for up to four hours, next to the new
  `index.html`. The new tab buttons were there, but no script handled
  them.
  - First fix, not enough: `studio/_headers` sends `Cache-Control:
    no-cache` for `studio.js`, `studio.css` and `config.js`. That works
    on `mantelier-studio.pages.dev`, but on `studio.mantelier.app` the
    header still read `max-age=14400`. The mantelier.app zone's Browser
    Cache TTL (4 hours) overrides it on the custom domain; checked by
    comparing both hosts.
  - Real fix: `index.html` names its assets with a version
    (`/studio.js?v=<commit>`), so each deploy is a new URL that no
    browser holds yet. `scripts/deploy-studio.sh` stamps the commit in
    and deploys; that is now the way to deploy Studio. `index.html`
    itself is served with `max-age=0`, so it always names the current
    version. The `_headers` rule stays for the `pages.dev` host.
  - Alternative left to the product owner: setting the zone's Browser
    Cache TTL to "Respect Existing Headers" in Cloudflare would also
    make the header work on mantelier.app.
  - A hard reload (⌘⇧R) fixes an affected browser at once.
- **A sign-up confirmation was refused as suspicious content**
  (2026-11-02). Resend showed it as "Blocked due to content" by the new
  member's company mail server. The mail was Supabase's bare default:
  one line and a link to `wcmxugunvwsrulcpeyrc.supabase.co`, sent from
  `hello@mantelier.app`. A sender domain that differs from the link's
  domain, in a mail with almost no text, is what phishing looks like to
  a company filter.
  - That member's email was confirmed by hand (`email_confirmed_at`,
    run by the product owner in the SQL Editor), after they reported
    the missing mail themselves.
  - New templates are in `supabase/templates/`: `confirmation.html`
    (sign-up, and new links) and `recovery.html` (forgot password).
    They say who sends the mail and why, what Mantelier is, and what to
    do if it wasn't you. They use plain tables and inline styles, with
    no images or web fonts. They take effect once pasted into the
    dashboard (Authentication → Email Templates); `config.toml` points
    local stacks at the same files.
  - Not fixed by this: the link still points to the supabase.co domain.
    A Supabase custom domain (`auth.mantelier.app`) would make the link
    match the sender. That's a paid add-on and changes the URL the app
    signs in against, so it is a decision, not part of this fix.

- **App Store Connect warned ITMS-90683 on 1.5.6 (26)**: "Missing
  purpose string" for `NSLocationAlwaysAndWhenInUseUsageDescription`.
  Delivery still succeeded. `geolocator_apple` contains a
  `requestAlwaysAuthorization` call, and Apple's static scan flags any
  app that links it. It never runs here: `PermissionHandler.m` asks
  when-in-use whenever `NSLocationWhenInUseUsageDescription` is present,
  which it is. Compiling that call out (`BYPASS_PERMISSION_LOCATION_
  ALWAYS`) only works through a CocoaPods Podfile, and this project uses
  Swift Package Manager. So `Info.plist` now carries the missing key,
  with honest text ("only while you use the app … never in the
  background"). It is never shown, because the app never asks for
  always. Checked in a release build's `Info.plist`; Apple's own scan
  of the next upload is the real confirmation.

---

## v1.5.6 (26) — 2026-11-02

Build 25 was archived at 14:18 from `2a84104`. This build adds two-step
sign-in (`claude/app-two-step`). It is optional and never part of
creating an account: a member turns it on from inside the account, and
only then does sign-in ask for a code (product owner, 2026-11-02).

**Ledger: 135, local and remote in agreement.** No migration since 25.

**Schema diff (2026-11-02, before the push): clean.** All 135
migrations were replayed on a scratch stack.
- `db dump --linked` against `--local`: 16,190 and 16,196 lines, which
  differ only by the 6 known blank lines (pg_net's filtered grants).
- Storage and auth, compared directly: 30 rows each side, identical.

### Added
- **Two-step sign-in with an authenticator app** (`claude/app-two-step`,
  2026-11-02). Authenticator app only: no SMS and no email, by decision.
  It's free, stores nothing extra about the member, and on iPhone the
  Passwords app fills the code in. Uses Supabase Auth MFA (TOTP), which
  is enabled on production. No migration.
  - **Profile → Privacy → Two-step sign-in**
    (`TwoStepSettingsScreen`):
    - Off: what it is, and Turn on.
    - On: each linked authenticator with its date, Add a backup
      authenticator, and Remove.
    - Setting one up opens the `otpauth://` link in the authenticator
      app (Passwords on iPhone), with the key shown to copy or type as a
      fallback. The first code confirms it.
    - Removing one asks for a code from any linked authenticator.
      Removing the last turns two-step sign-in off.
    - Supabase wants a different name per factor, so they are
      "Authenticator", "Authenticator 2", and so on.
  - **The code step after the password** (`TwoStepSignInScreen`).
    `AuthGate` shows it while the session is `aal1` and the account has a
    verified authenticator; it reads this from the session itself
    (`sessionNeedsTwoStep`). A right code raises the session to `aal2`,
    and the gate moves on from the `mfaChallengeVerified` event. A code
    from any linked authenticator works. The screen also offers Sign out
    and points a member who lost their phone to hello@mantelier.app.
  - Code fields take digits only, six at most, and continue on the sixth
    digit, which suits iOS filling the code in. `CsTextField` gained an
    optional `inputFormatters` for this.
  - `docs/Engineering/VENUE_CLAIM_OPERATIONS.md` has the procedure for a
    member who lost their only authenticator: check it's them, then
    remove their factors in the dashboard.
  - `site/privacy.html` (deployed with this build's merge) says the authenticator key is
    stored by Supabase Auth and no phone number is, and lists two-step
    sign-in under "Your choices".
  - **Not yet enforced on the server.** A password-only (`aal1`) token
    still reads the member's own data through the API, as before. The
    app hides everything behind the code step, and production's "Limit
    duration of AAL1 sessions" ends such sessions after 15 minutes for
    accounts with an authenticator. Next steps, in order:
    1. Admin review RPCs require `aal2`, once the product owner's phone
       runs this build.
    2. Studio goes live.
  - Tested on a local replay with TOTP on, in the simulator:
    - turning it on through the `otpauth://` link (Passwords opens) and
      a confirming code;
    - a fresh password sign-in shows the code step, where a wrong code
      shows an error and the right one signs in on the sixth digit;
    - turning it off with a code removes the factor from
      `auth.mfa_factors`;
    - a backup is added as "Authenticator 2", and signing in with the
      backup's code works.

    Plus 18 widget and unit tests.
  - **Not tested before release:** iOS filling a code in from Passwords
    on a real iPhone, since the simulator's Passwords app is locked
    without a passcode. Confirmed afterwards by the product owner on
    their own iPhone with build 26, where they also turned two-step
    sign-in on for the admin account.

### Fixed
- The first code field in the simulator took eight digits after a
  partial delete ("00372453"), and sending it could only fail. Seen
  while testing before release, and fixed with the six-digit limit
  above.

---

## v1.5.6 (25) — 2026-11-02

Build 24 went onto the product owner's own phone from `c2981a1`, so this
build carries what came after it:
- team portraits, the sommelier and Instagram for venues
  (`claude/venue-team-photos`);
- opening hours and closed days for restaurants
  (`claude/venue-opening-hours`);
- venues keeping their own website and phone, and a review queue
  grouped by topic that now takes in member reports and missing
  listings (`claude/venue-contact-and-review-tabs`);
- an optional birthday and sign-up country, a birthday greeting, and
  member insights for admins (`claude/birthday-and-insights`).

The last three were merged before 25 was archived. The mantelier.app copy
change and the privacy page's "Your choices" section below went live on
their own the same day.

**Ledger: 135, local and remote in agreement.** Five migrations went to
production after 24, all applied before this build:
- `20261101170000_add_venue_team_photos_and_instagram`;
- `20261101180000_add_restaurant_opening_hours`;
- `20261101190000_add_venue_contact_edits_and_review_inbox`;
- `20261101200000_add_cuisine_dutch_search_terms` (Dutch cuisine words in
  search; no app change, so 24 and older pick it up too);
- `20261101210000_add_birthdays_signup_country_and_insights` (also
  enables pg_cron for the daily greeting; `send-push` was redeployed
  first, so it accepts the `birthday` type).

**Schema diff (2026-11-02, before the push): clean.** Run again after
`20261101210000`: all 135 migrations were replayed on a scratch stack.
(The first run, on 134, was also clean: 15,944 and 15,950 lines.)
- `db dump --linked` against `--local`: 16,190 and 16,196 lines, which
  differ only by the 6 known blank lines (pg_net's filtered grants).
- Storage and auth, compared directly: 30 rows each side, identical.

### Added

- **Birthday, sign-up country and member insights**
  (`claude/birthday-and-insights`, migration
  `20261101210000_add_birthdays_signup_country_and_insights`, written
  and applied 2026-11-02).
  - Sign-up has an optional Country field. `handle_new_user` keeps it
    only when the code is in `countries`, so a bad value can never make
    sign-up fail.
  - Edit profile has an optional Birthday with a Birthday greeting
    switch. It lives in the new `profile_private` table, which only the
    member can read (own-only RLS); friends and admins can't see it. A
    trigger refuses ages under 16.
  - On the day, `send_birthday_greetings()` sends one `birthday`
    notification and a push saying "Happy birthday from all of us at
    Mantelier." It is scheduled daily at 07:00 UTC with pg_cron (the
    migration enables the extension), runs on Amsterdam's date, at most
    once a year. A 29 February birthday is greeted on 28 February in
    other years. There is no email, by decision.
  - Admins have an Insights screen under Profile, backed by
    `admin_get_member_insights()` (checks `is_admin()`). It shows
    members and new-in-30-days by country and by age group. Any group
    under 5 shows "fewer than 5" instead of a number; only the total is
    always shown.
  - The privacy policy now explains why we collect the birthday and the
    country, that both are optional, and that they are removed with the
    account.
  - New notification versions are `get_notifications_v5` and
    `get_unread_notification_count_v5`. v4 and older exclude `birthday`,
    so builds that don't know the type never receive it.
  - Every new `SECURITY DEFINER` function revokes execute from public
    and anon in the same migration. `send_birthday_greetings` also
    revokes it from authenticated.
  - Tested on a local replay: the country is kept or dropped; under-16
    is refused; RLS keeps other members out; the greeting goes out once
    and a second run sends nothing; v5 shows the greeting, while v4,
    v3 and the old counts don't; with the switch off nothing is sent; a
    non-admin is refused; small groups are withheld; anon has no
    execute; the cron job exists.

- **A venue keeps its own website and phone number.** Decided by the
  product owner on 2026-11-02: they change during the year, and keeping
  them current by hand would be a lot of work. A "Website and phone" row
  on a venue's landing page ("Website" for a private chef, who has no
  phone column) opens `VenueContactScreen`. Save puts them on the page at
  once, with no review, and a blank field takes one off. The screen
  checks first with the same rules as the database (a full `http(s)://`
  address; digits, spaces and `+ ( ) . / -` with at least six digits).
  Each change puts a "Website or phone changed" item in the admin review
  queue with the old and new value, to mark as seen.
  - **Revises an older rule in the code, not a settled decision:**
    `VenueManagementScreen`'s doc comment and two tests (from
    `56a37e8`, 2026-09-29) listed phone and website as verified
    catalogue data a manager must never overwrite. CLAUDE.md's settled
    list of verified data (stars, Keys, World's 50 Best, Gault&Millau,
    the verified location fields) never included them. The comment and
    tests now record the change, and the previous value stays on each
    edit row.
- **The review queue is grouped by topic, with one filter**: Claims,
  Profiles (about texts, team, Instagram), Photos, Events (new and
  changed), Contact (website and phone changes), Reports. Each topic is
  a heading with its count, so no topic disappears under a long list of
  another. One compact "All topics · 12 ▾" control narrows the list to a
  single topic. Its sheet shows per topic whether anything is waiting:
  a green dot and "2 waiting", or a muted "Nothing waiting".
  - A tab per topic was tried first, but six tabs didn't fit on a phone
    (the product owner saw "Contact" and "Reports" cut off), so it
    became the filter.
  - The filter's seven-row sheet then overflowed the default sheet
    height; the widget test caught that, and the sheet now grows with
    its content and scrolls.
- **Everything that needs an admin is now in the review queue.** Two
  things weren't:
  - **member reports** (a photo, rating, profile or event) reached
    admins only by email (`notify-content-report`) and the dashboard;
  - **missing-listing reports** from Explore reached them only through
    the dashboard, with no email at all.

  Both now sit under Reports. A report is marked resolved, with an
  event or profile one tap away. A missing listing shows the reporter's
  details if they work there, and is marked handled; one already added
  to the catalogue leaves the queue by itself. The emails stay as a
  heads-up. Production had none of either on 2026-11-02.
- **Migration `20261101190000_add_venue_contact_edits_and_review_inbox.sql`:**
  - `venue_contact_edits`, with no client access;
  - `set_venue_contact` (`is_active_venue_manager` only, validates,
    writes only what changed, logs each changed field with old and new
    value);
  - `admin_mark_venue_contact_edit_seen`;
  - `resolved_at`/`resolved_by` on `content_reports` with
    `admin_resolve_content_report`;
  - `handled_at`/`handled_by` on `missing_listing_reports` with
    `admin_mark_missing_listing_handled`;
  - `get_review_queue` gains the three kinds and their columns at the
    end. Installed builds skip kinds they don't know.

  Every new SECURITY DEFINER function revokes `public, anon`. Replayed
  from scratch locally and exercised:
  - a manager's website change is logged with old and new value, and
    clearing the phone is logged too;
  - an unchanged save logs nothing;
  - another user is refused, as are `www.` without a scheme,
    `javascript:` and a five-digit or worded phone number;
  - a manager can't read the edit log;
  - the admin sees all three kinds in the queue and clears each, and a
    non-admin can't;
  - anon has execute on none of the functions.

  **Applied 2026-11-02**, before this build. Production then showed RLS
  on `venue_contact_edits` with no `authenticated` read, the new
  columns on both report tables, and no anon execute on any of the five
  functions. **Ledger: 133, local and remote in agreement.** The queue
  was checked in the simulator as an admin against production, before
  the migration (nothing waiting in any topic).

- **Opening hours and closed days on a restaurant's page, kept by the
  restaurant.** A claimed restaurant adds and changes them itself, live
  at once with no admin review. Decided by the product owner on 2026-11-02: hours are
  practical facts a venue changes often, and waiting for review would
  leave the page wrong in the meantime.
  - **On the page:** "OPENING HOURS" under Directions · Website · Call,
    one line per run of days with the same hours ("Tue – Fri
    12:00–14:00 · 19:00–22:00"). Closed days are included so the week
    reads whole. Times are the restaurant's own, never converted to the
    viewer's clock. Under the week, up to three closed days still to come
    ("Closed 25 – 26 Dec 2026"). Nothing at all without either.
  - **For managers:** an "Opening hours" row on a restaurant's landing
    page opens `VenueOpeningHoursScreen`: per day open or closed, one or
    two times (24-hour picker). Opening a day copies the nearest earlier
    open day. Save is checked first with the same rules as the database,
    and a "Remove opening hours from page" action is there too.
    Restaurants only: a hotel's own hours say little. Below the week,
    "Closed days" (asked for by the product owner on 2026-11-02 for
    Christmas, New Year's Day and the like): a date range picker adds a
    single day or a run of days, a cross removes one, each live at once,
    and the list shows those not yet passed.
  - **Migration `20261101180000_add_restaurant_opening_hours.sql`:** the
    `restaurant_opening_hours` table (weekday 1–7, slot 1–2, `time`
    opens/closes, a range closing before it opens runs past midnight,
    plus `updated_at`/`updated_by`). It's world-readable, without
    `updated_by`, and has no client write. `set_restaurant_opening_hours`
    (SECURITY DEFINER, `is_active_venue_manager` only, `revoke ... from
    public, anon`) validates and replaces the whole week in one go.
    - Replayed from scratch locally and exercised: a manager's week is
      stored in slot order; someone else is refused; an overlap, three
      ranges, an overnight range that isn't last, weekday 8, equal
      times and a non-time are each refused, and leave the week
      unchanged; direct inserts and deletes are refused; anon reads the
      hours but neither `updated_by` nor the function; an empty week
      clears it.
    - The first local run caught a wrong column reference in the
      function (`h.opens_at` for `t.opens_at`), fixed before anything
      was applied.
    - Closed days, in the same migration since it hadn't been applied:
      `restaurant_closures` (`starts_on`/`ends_on`, dates only, at most
      a year), world-readable without `created_by`, no client write;
      `add_restaurant_closure` (not wholly in the past) and
      `remove_restaurant_closure`, both `is_active_venue_manager` only
      with `revoke ... from public, anon`. Exercised locally: a manager
      adds and removes; another user can't do either; past, reversed and
      over-a-year ranges are refused; anon reads the dates only and has
      no execute on any of the three functions.

    **Applied 2026-11-02**, before this build. Production then showed
    RLS on both tables, no anon insert and no anon read of
    `created_by`, and the three functions executable by `authenticated`
    only. **Ledger: 132, local and remote in agreement.**
  - Checked in the simulator with a throwaway preview entry point and
    made-up hours, not committed: the page section, the editor and its
    24-hour picker. Also walked end to end on an in-memory week, from an
    empty page through the editor, setting Tuesday's times, switching
    Wednesday to Saturday on and saving, to a page reading "Tue – Sat
    12:00–14:00 · 18:00–22:00". Then closed days: added 25–26 December
    with the date range picker, and the page read "Closed 25 – 26 Dec
    2026" under the week.

- **The team gets portraits and a sommelier, and venues get Instagram.**
  Decided by the product owner on 2026-11-02, after mock-ups.
  - **On the page:** "THE TEAM" is now one row of up to three portraits
    (chef, manager, sommelier, in that order), each with its role and
    name. Tapping one opens a sheet with the full text (option B, chosen
    over a separate Team tab, so a venue with all three doesn't get a
    longer page). Without a photo, a calm panel of initials. Roles not
    filled in leave no slot, and no one at all leaves no section.
    Instagram is a fourth action in the Directions · Website · Call row
    (a drawn mark, no brand colours), shown only with an approved
    account. On a private chef's page, an approved account takes over
    from the catalogue's own `instagram_url`.
  - **For managers:** Team gains the sommelier and an optional portrait
    per person (picked with `photo_manager`, checked and EXIF-stripped
    like a venue photo, uploaded to the private bucket). The text limit
    goes from 280 to 600 characters. Profile gains an Instagram field
    that accepts `@name`, a name or a profile link. Everything is
    reviewed before it shows. Taking a person or the account off happens
    at once. "Preview my page" shows a waiting portrait.
  - **Review:** a team item shows its new photo and is approved through
    `publish-venue-photo` (new `team_submission_id` body: copy to
    `catalogue-media/<type>/<id>/team/`, verify, then
    `approve_venue_team_photo`). One without a photo still uses
    `admin_approve_venue_team`, which now refuses one with a photo. An
    Instagram item opens the profile to check before approving.
  - **Migration `20261101170000_add_venue_team_photos_and_instagram.sql`:**
    - sommelier role; `photo_path`/`remove_photo`/`photo_url` on
      `venue_team_submissions`; the insert policy keeps a photo in the
      submitter's own folder;
    - `venue_team_current` gains `photo_url`; a text-only resubmission
      keeps the current photo;
    - `venue_instagram_submissions` with RLS, the
      `venue_instagram_current` view, `remove_venue_instagram`, and the
      admin approve/reject functions;
    - `get_review_queue` gains three trailing columns and the
      `venue_instagram` kind.

    Every new SECURITY DEFINER function revokes `public, anon`, and
    `approve_venue_team_photo` is service-role only. Replayed from scratch
    locally and exercised as manager, admin and anon:
    - a photo outside the manager's own folder is refused, and setting
      `photo_url` directly is refused;
    - a photo submission can't be approved without publishing;
    - a photo is kept on a text-only resubmission and dropped on a
      removal;
    - a pending Instagram is invisible to anon, and visible once
      approved;
    - anon can't read upload paths or execute any of the new functions.

    **Applied 2026-11-02**, after `publish-venue-photo` was deployed with
    the team path. Production then showed the sommelier role check,
    `photo_url` on the view, RLS on the Instagram table, no anon execute
    on any new function, and `approve_venue_team_photo` closed to
    `authenticated` too. Production has no team rows yet.
    **Ledger: 131, local and remote in agreement.**
    - **Checked in the simulator** with a throwaway preview entry point
      and made-up data, not committed: the strip, the sheet, initials
      without a photo, the Instagram action and the Team screen. This
      account manages no venue, and no venue has team rows, so it could
      not be seen on a real page yet.
  - Not here: an email to the admins on a new team or Instagram
    submission (`notify-venue-submission` doesn't know these kinds yet,
    as with team texts before).

### Changed

- **mantelier.app/privacy has a "Your choices" section** (`#choices`,
  2026-11-02, live on its own). It lists where a member changes each
  thing we hold, by its in-app label: being found, birthday and country,
  who sees a visit, friends and blocks, push, location, and deleting the
  account. It is the page behind App Store Connect's User Privacy
  Choices URL. Checked against the code before going live: blocking
  happens on a member's own profile, while Privacy → Blocked users only
  unblocks; an early draft said both happen under Privacy. There is no
  in-app switch for sharing Interested/Going, so the page promises none.

- `bounded_lists_test.dart` now expects `get_notifications_v5` as the
  newest version, and v2 as the fallback once v5 to v3 are missing.

- **mantelier.app home page copy** (product owner, 2026-11-02): "A wine
  cellar opening its doors for one night"; "tells you in time to book a
  table, catch a flight, and inform your friends"; and the list heading
  is now "Events we are watching".

### Fixed

- The Birthday greeting switch was invisible when on: Edit profile is a
  green sheet, and the switch used the app's usual forest-green track,
  the same colour as the sheet. Seen in the simulator before release. On
  this sheet the switch is now inverted: an ivory track when on, an
  outline when off. The other switches sit on light screens and keep
  the forest-green track.

- **Searching "Frans" found nothing; only "French" worked.** The product
  owner found this on 2026-11-02 while preparing 1.5.6 (25) for testers.
  Free search matched only MICHELIN's English cuisine labels.
  - **Migration `20261101200000_add_cuisine_dutch_search_terms.sql`**
    adds `search_terms` to `cuisine_families` (a Dutch name for each of
    the 25: Frans, Japans, Italiaans…) and to `cuisines` (44 whose Dutch
    differs from their family's: Duits, Grieks, Thais, Baskisch…, so
    "Duits" finds German and not all of Central Europe). It also
    redefines `restaurants_full` with those terms added to
    `cuisine_search` alone; every other column is unchanged and in
    order. What's shown stays MICHELIN's English label.
  - **No app change:** installed builds, 25 included, pick it up as soon
    as it's applied.
  - **Checks:** the 44 cuisine names were checked against production
    first (all matched). They aren't asserted in the migration, because
    the cuisines are loaded as data and a fresh replay has none. Replayed
    locally: a restaurant labelled Alsatian searched as "Alsatian
    Elzassisch French Frans" and was found by "frans", "elzassisch" and
    "french", but not by "japans".
  - **Applied 2026-11-02**, before 25 was archived: production then had
    25 families and 44 cuisines with terms, "frans" found 396
    restaurants (exactly as many as "french"), "japans" 298 and "duits"
    2, and `restaurants_full` still held all 3555 rows. **Ledger: 134,
    local and remote in agreement.**

- **"Add a second time" after a range closing at 22:00 proposed
  22:00–22:00**, which saving then refused. Found walking the editor in
  the simulator. `suggestSecondRange` now proposes dinner after lunch
  (four hours on, until 22:00), or else a two-hour range from an hour
  after the first closes, past midnight if need be. It never proposes an
  empty range, and a test checks that each suggestion passes the week's
  own validation. The time picker also opens on the clock dial rather
  than typed entry, which proved clumsy.
- **A failed opening-hours load on the landing page could surface as an
  unhandled error** when a reload replaced the pending future. The
  future is now marked handled, and the row's summary just stays blank.
  The landing tests also inject a fake repository instead of reaching a
  real server.

---

## v1.5.6 (24) — 2026-11-02

1.5.5 (23) was archived at 19:57 on 2026-11-01 from `6a762f7` and is
with the testers, so this build carries what came after it:
- the host welcome (`claude/venue-host-welcome`);
- the MICHELIN Poland + Türkiye pass (`claude/michelin-pl-tr-2026`);
- Passport as the centre tab (`claude/passport-center-tab`);
- the hosts link on mantelier.app (`claude/site-hosts-link`);
- the trip map (`claude/trip-map`);
- restaurant cuisines (`claude/restaurant-cuisines`), merged in
  `release/1.5.6`.

**Ledger: 130, local and remote in agreement.** Four migrations went to
production after 23, all applied before this build:
- `20261031180000` (Poland/Türkiye towns, data only);
- `20261031190000` (the host welcome email trigger);
- `20261101150000` and `20261101160000` (restaurant cuisines).

**Schema diff (2026-11-02, before the push): clean.** All 130
migrations were replayed on a scratch stack and compared with
production.
- `db dump --linked` against `--local`: 15,108 and 15,114 lines, which
  differ only by the 6 known blank lines (pg_net's filtered grants).
- Storage and auth, compared directly (buckets, `storage`/`auth`
  policies, triggers on `auth.users`/`storage.objects`/
  `storage.buckets`, RLS on the storage tables): 30 rows each side,
  identical.
- The local-only `enforce_versioning_status_transition` trigger seen
  in the last diff did not appear this time.

### Changed

- **Passport is the centre tab.** The order is now Explore · News ·
  Passport · Community · Profile, so Passport sits in the middle of the
  bar as the heart of the app; Explore stays the start tab. It has its
  own drawn icon, `PassportBookletIcon`: a passport booklet with a globe
  emblem in place of Material's book. It is an outline when idle; when
  selected it fills ivory with the emblem cut out in the bar's green.
  No gold. Chosen by the product owner on 2026-11-02 from five options
  (option B). `FloatingNavDestination` takes an `iconBuilder` for it.
  Nothing else addressed tabs by position, and analytics tracks screens,
  not positions, so both are unaffected.
- **mantelier.app links to the hosts page.** Every page's footer now
  ends with "For hosts" (/hosts). Before this, the page was reachable
  only from the welcome email. Deployed 2026-11-02.

### Added

- **A map inside every trip.** A map button on the trip page opens
  `TripMapScreen`, built on tester feedback that travellers want to see
  where Mantelier's places are. It shows every restaurant and Key hotel
  in a leg's place (its city, or the whole country for a country leg),
  the trip's events in that leg, and what's already planned, on the
  existing MapTiler street map.
  - **Markers:** a dot for a restaurant, a square for a hotel, a diamond
    for an event, and an ivory disc with a check for anything already on
    the trip. Nearby dots fold into numbered clusters until you zoom in
    (`clusterTripMapItems`, a screen-space grid). Planned places and
    events never fold.
  - **Tapping a marker** opens a card with stars or Keys (no gold on the
    map itself), "Add to trip" (planned on that leg's dates) and "View
    venue". A trip with several destinations switches leg from chips.
  - **No migration:** `MapRepository.loadVenuesInPlaces` reads the
    existing `latitude`/`longitude` columns of `restaurants_full`/
    `hotels_full`, scoped by city id or country code, never by name.
    Expired pop-ups and permanently closed venues are left out.
  - **Checked in the simulator** on a real Andorra → Australia trip:
    hotels, a planned stay, the card and switching legs. Not tried
    there: "Add to trip" (it would have written to that trip; the widget
    tests cover it) and clustering in a dense city (the unit tests cover
    it).

- **Restaurant cuisines.** Up to two cuisines per
  restaurant, per source, grouped into 25 families for search and
  filtering. `20261101150000_add_restaurant_cuisines.sql` adds
  `cuisine_families` (seeded), `cuisines.slug` (generated) and
  `family_id`, `restaurant_cuisines` (restaurant, cuisine, position 1–2,
  source `michelin`/`worlds_50_best`/`legacy`, source URL and raw label as
  evidence), the view `restaurant_cuisines_effective` (MICHELIN, else
  50 Best, else legacy) and four columns appended to `restaurants_full`
  (`cuisine_names`, `cuisine_slugs`, `cuisine_family_slugs`,
  `cuisine_search`). All catalogue: world-readable, no client write.
  `restaurants.cuisine_id` stays and a trigger keeps it equal to the
  effective position-1 cuisine; no shipped build reads it, but it is on
  `restaurants_full`, so it goes only under the three-step rule. The data
  load, `supabase/data/enrichment/restaurant_cuisines_2026/prepared_restaurant_cuisines.sql`,
  replaces the mixed Dutch/English/self-written vocabulary (159 rows)
  with MICHELIN's own 148 English labels and links 3501 of 3555
  restaurants (was 720). `20261101160000_cuisines_slug_unique.sql` goes
  after it. Replayed from scratch and tested end to end locally on a
  copy of production's restaurant ids and cuisine ids (QA-420–QA-426).
  **Applied to production 2026-11-02**, in that order: 5053 links, 0
  restaurants with `cuisine_id` out of step, unique slug index in place.
  **Ledger: 130, local and remote in agreement.**
- **Cuisine in the app.** Explore's Restaurants search gets a second
  compact control beside the country one, "All cuisines ▾", opening a
  sheet of cuisine families to tick (any number); the control itself is
  the active-filter summary ("Japanese +1"), so there is no new chip row.
  It offers only families some restaurant has (`getCuisineFamilies`) and
  filters with an overlap on `cuisine_family_slugs`. Free search also
  matches `cuisine_search`, so "sushi" or "japanese" finds restaurants the
  way a city does; each word may still match a different field ("sushi
  tokyo"). The restaurant page shows the cuisine as MICHELIN names it
  ("Japanese · Sushi") under the city line, and nothing when none is
  known. `restaurantFullColumns` now selects `cuisine_names` and
  `cuisine_family_slugs`, which are live since 2026-11-02, so this build
  has no ordering hazard. Tests: `test/restaurant_cuisines_test.dart`
  (13), the live view-columns test, and the full suite (2745) pass.

- **A welcome for venue hosts**, in three places that share one text:
  Mantelier is international, so write in English; events are
  evenings that happen once (a special tasting, a collaboration with
  another kitchen, an exceptional setting); why that helps the
  community and the venue; and the Passport stamp a venue will design
  with us (coming soon).
  - In the app: `VenueHostWelcomeScreen`. It opens on a host's first
    visit to their venue's management page (once per user per device,
    `VenueHostWelcomeSeen`, SharedPreferences). Its button leads
    straight to Events. Tapping the claim-approved notification opens
    it too, and "Hosting on Mantelier" on the management page opens it
    any time.
  - By email: `notify-venue-claim` now also takes `event: 'approved'`
    and sends the welcome to the claim's business email. Migration
    `20261031190000_add_venue_host_welcome_email.sql` adds the update
    trigger on the three claims tables (pending → approved only). It
    reuses the existing webhook secret and has its own exception
    handler, so it can never block an approval. The function went out
    first (v14, 2026-11-02), because the old one would have read the
    approved envelope as a new claim and emailed the admins. **Applied
    2026-11-02.** Production then showed 3 triggers, no anon execute,
    and the vault secret present. **Ledger: 128, local and remote in
    agreement**, counting `20261031180000` (Poland/Türkiye towns,
    applied from `claude/michelin-pl-tr-2026`, not yet on main).
    - Tested first on a scratch local stack with every migration
      replayed. Approving a claim queued exactly one request. A later
      update of the approved claim and a rejection queued none.
    - Near-miss: that local test's pg_net requests went to the
      production function URL hard-coded in the trigger. Its fake
      secret meant production refused both with 401, so nothing was
      sent, but a replay with the real secret would email real
      addresses. Use a test-only secret, or stub `net.http_post`, when
      testing these triggers locally.
  - On the site: `site/hosts.html`, live at mantelier.app/hosts since
    2026-11-02, deployed with wrangler and linked from the email.

- Migration `20261031180000_add_pl_tr_2026_cities.sql`: 14 Polish and
  Turkish towns (data only, `cities` rows) for the MICHELIN Poland +
  Türkiye 2026 pass. Applied to production on 2026-11-01 from
  `claude/michelin-pl-tr-2026` with plain `supabase db push --linked`.
  The ledger went from 126 to 127, and local and remote agree. The
  catalogue data that goes with it is in
  `supabase/data/enrichment/michelin_pl_tr_2026/`.

### Fixed
- **The trip map came up empty after switching destination.** One
  `MapController` was shared by the map of each leg, but a controller
  belongs to one map. The widget test for switching legs caught it
  before it shipped. Each leg now gets its own controller, like its own
  map.

- The first push attempt never reached the database: `timeout` does not
  exist on macOS, and the retry was blocked by the permission check until
  the product owner allowed it. Before retrying, the ledger and the PL/TR
  city counts (8/2) were re-read to confirm nothing had been applied, so
  the migration was not pushed twice. A push wrapped in a command that
  fails before the CLI starts looks the same as one that hangs. Check the
  real state first, as CLAUDE.md says.

---

## v1.5.5 (23) — 2026-11-01

1.5.4 (22) was archived at 17:03 on 2026-10-31 from `a557eeb` and sent
to Apple, so this build carries what came after it:
`claude/edit-visits`, fast-forwarded into `release/1.5.5`, and the 2026
MICHELIN Key refresh (`claude/epic-lumiere-18d5b4`, catalogue data plus
one migration, applied to production before this build).

**Ledger: 126, local and remote in agreement.** Three migrations went
to production after 22, all data-only (`cities` rows):
`20261031150000` (Key-refresh towns, applied from
`claude/epic-lumiere-18d5b4`), and `20261031160000` / `20261031170000`
(Portugal towns, applied 2026-11-01 by runbook
`supabase/data/enrichment/APPLY_2026-11-01.md` from
`claude/lucid-rubin-us4we5`). Before this build, main also took
`claude/lucid-rubin-us4we5` (the 2026-11-01 catalogue apply and the
Aloë decision, QA-363/QA-401), `claude/gault-millau-benelux` (PR #8,
Gault&Millau Benelux batch 1, already in production, QA-377–QA-382) and
`claude/michelin-coverage-gaps` (the per-country coverage report). The
only conflicts were in `qa_issues.csv` and the Michelin_Database
CHANGELOG; both sides kept, QA-370–QA-403 in order.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), 2026-11-01, after all three migrations: a
fresh full-stack replay of all 126 migrations; `supabase db dump`
identical to production apart from blank lines; storage and auth
identical apart from the expected local-only
`enforce_versioning_status_transition` trigger.
`flutter analyze` clean and all 2,728 tests pass on this tree.

### Added
- **Portugal, and Place IDs across Europe, in the catalogue** (applied to
  production 2026-11-01 by runbook
  `supabase/data/enrichment/APPLY_2026-11-01.md`, product owner's
  request). Two migrations: `20261031160000_add_pt_2026_star_cities.sql`
  (24 towns) and `20261031170000_add_pt_key_hotel_cities.sql` (25 towns),
  plain `supabase db push --linked`; ledger 124 → 126, local and remote in
  agreement. Then, by `supabase db query --linked --file`, in order: 69
  Portuguese Key hotels, 52 Portuguese starred restaurants, the CH/AT/
  Nordics Place ID fill, 27 Europe gap-fill files and the location
  corrections — none aborted. Details and QA-392–QA-403 in the
  Michelin_Database CHANGELOG. No app change needed. The data-only
  migrations add `cities` rows; this build's schema diff (above) covers
  them.

- 2026-10-31 — Catalogue: MICHELIN Key hotels 2026 for Italy, Spain,
  Germany, Belgium, the Netherlands and Luxembourg, applied to production
  after 1.5.4 (22). No app change needed: the Michelin Hotels guide
  already lists only hotels with a current Key (`keysOnly`), and Explore's
  search already includes hotels without one. Details are in the
  Michelin_Database CHANGELOG.
  - **Migration:** `20261031150000_add_it_es_de_benelux_key_hotel_cities.sql`
    (27 towns), plain `supabase db push --linked`.
  - **Ledger:** 123 → 124/124, local and remote in agreement.
  - **Data:** `michelin_keys_it_es_de_benelux_2026/prepared_keys_it_es_de_benelux_2026.sql`,
    one guarded transaction: 109 Key hotels added, 17 Key changes, 15 Key
    import errors corrected, 18 lost Keys kept as history. Every country now
    equals MICHELIN's 2026 Key list.
  - **Schema diff:** none run here — this is a data-only migration (city
    rows); the next version bump's diff covers it.

- **Edit a visit or stay** (tester feedback, 2026-10-31). A saved visit
  could only be deleted and logged again. Visit Detail and Stay Detail
  now have "Edit visit" / "Edit stay" in their menu, opening the same
  stamp screen as logging one (`showAddVisitFlow(existingVisit: …)`),
  filled in with the date, scores, menu, visibility and note, headed
  "EDIT YOUR VISIT"/"EDIT YOUR STAY" and saved with "Save changes" via
  new `VisitedRepository.updateVisitDetails` (owner-scoped like every
  write there; RLS `visits_update` is the boundary). The venue and the
  award frozen at the visit never change; a new date is checked against
  another visit on that day. Photos stay where they're managed, on the
  detail page, so the edit sheet has no picker. Leaving an edited
  detail screen returns `true`, as a delete does, so the visit list
  behind it refreshes. Checked in the simulator on a real visit: the
  sheet opens filled in; cancelled without saving.

### Changed
- **A hotel that loses its MICHELIN Key stays in the catalogue** (product
  owner, 2026-10-31, QA-387), the same as a restaurant that loses its
  stars: `michelin_keys` NULL, a current `award_history` row with NULL,
  the earlier Key kept as history, so members keep their stays. Hotel-scope
  rule 1 in `CLAUDE.md` revised to match.

- **Notes placeholder: "Add a note about your experience…"** (was "A
  note for your passport…"; the tester's "Add a note about your
  evening…" was the old venue-page sheet, removed in 1.5.2 (20)).

### Fixed
- **Near-miss:** the runbook's `supabase db query --linked --file
  <relative path>` from `supabase/data/enrichment/` fails with
  "failed to read SQL file: NotFound": the CLI resolves the path against
  the project root, not the shell's directory. Nothing ran; the files
  were then given by absolute path. Run these from the repository root,
  or with absolute paths.

- **Near-miss:** the shared QA-id note was stale (it said QA-377 was free;
  QA-377–382 were already taken), and MICHELIN overwrote its Spanish and
  Benelux 2025 Key articles with the 2026 list. A first build relabelled a
  Spanish hotel's launch row to 2024 for want of a 2025 list; that fallback
  was removed and the 2025 list recovered from MICHELIN's own archived
  page. Without that, launch rows would have been labelled with an edition
  they didn't hold.

---

## v1.5.4 (22) — 2026-10-31

1.5.3 (21) was archived at 11:44 on 2026-10-31 from `307afb2`, so this
build carries what came after it: `claude/wishlist-polish`, fast-forwarded
into `release/1.5.4`, then `claude/follow-and-trips` (follow state, Plan visit's trip list,
the globe button) `claude/guide-chip-contrast` (the guides' filter
chips) and `claude/notifications-tidy` (the notifications list), each
fast-forwarded into main before 22 was archived. App code only — no migration, Edge Function or site change
since 21; ledger still 123, local and remote in agreement,
so the schema diff run for 21 (full replay of all 123 migrations,
identical to production) still stands. `flutter analyze` clean and all
2,728 tests pass on this tree.

### Changed

- **Notifications: one row shape, lined up** (product owner, 2026-10-31:
  "messy, not quite in one line"). Rows drifted by a few points each —
  `IdentityRow` adds 4pt of padding only when tappable, the invite and
  trip descriptions were indented a fixed 56pt against a 60pt name,
  icon-only rows used a bare 20pt icon — and friend requests put their
  status beside the name while invites put it below. Every type now uses
  one `_NotificationTile`: a fixed unread-dot column, a 44pt avatar or
  an icon in the same 44pt circle, then name / what happened / status
  or Decline–Accept, always from the same x; hairlines between rows
  start at the text. Friend requests say what they are ("Sent you a
  friend request", "Accepted your friend request") and answer with the
  same buttons as invites. @usernames are dropped from this list (the
  profile shows them). `IdentityAvatar` is the shared 44pt avatar. No
  behaviour changed: same actions, same taps. This screen has no test
  harness (it builds its own repositories); checked in the simulator
  against the real notifications on one account, before and after.

- **The Passport's map button is a globe.** It opens the spinning globe
  of your places (My Map), so `Icons.map_outlined` became
  `Icons.public_outlined`, the globe the stats panel already uses. The
  tooltip stays "My Map", the screen's own title (product owner,
  2026-10-31).

- **Plan visit only offers trips that fit the venue** (tester feedback,
  2026-10-31). It listed every trip: a Dutch restaurant could go into a
  trip abroad, and every trip that had ended was there too. New
  `tripsForPlanning` keeps trips with a destination in the venue's
  country (the trip's own country or any leg), still to come or under
  way, soonest first — plus only the most recently ended one there,
  marked "Ended", for adding to a trip just after it. The trip a plan is
  already in always stays. When trips exist but none fits: "No upcoming
  trip in this country". Four unit tests. Checked in the simulator on De
  Librije: of four trips (NL ended, two GB, AD) only "Maastricht · Ended"
  shows. Adding a venue to a trip already lived in Plan visit; nothing
  else about it changed.

- **Wishlist → "+": rows open the place, events can be saved too.**
  Tester feedback on the new add sheet, 2026-10-31:
  - Tapping a result toggled the heart, so there was no way through to
    the restaurant or hotel. A row now opens its page (Restaurant, Hotel
    or Event Detail); the heart is its own button ("Save to wishlist" /
    "Remove from wishlist" for VoiceOver).
  - Events couldn't be found. An Event chip searches upcoming and
    running events (`loadEvents(query, from: now)` — a first try without
    `from` also listed September's and October's past dinners). The "+"
    now shows on the Events tab as well, and opens on events there.
  - The tap highlight hugged the thumbnail and looked cut off at its
    left edge. Picker rows (`PickerRow`, used by Passport → + as well)
    now have a rounded highlight with 10pt of room on each side, and
    `PickerRowList` lets that room bleed past the column so thumbnails
    still line up with the search field.
  Two new tests (events; opening on the Events tab); 2,724 pass.
  Checked in the simulator: the Event chip, upcoming-only results, and
  a row opening Event Detail; nothing saved.

### Fixed

- **Near-miss: `cuisines.slug` could not be unique in one step.**
  Production's legacy labels contain two pairs that slugify alike
  ("French / Asian" and "French-Asian", "French / Classic" and "French
  Classic"), so a unique index in the same migration as the column would
  have failed on production while passing a fresh replay. The index is a
  second migration that runs after the data load merges them; tested
  that it refuses on uncleaned data.
- **Near-miss: MICHELIN's JSON-LD drops the second cuisine.**
  `servesCuisine` holds only the first; the page's "Cuisine:" label holds
  both (1498 of 3234 restaurants have two). Earlier passes' caches were
  not reused for that reason. Also, 111 stored MICHELIN URLs use a Dutch
  or French locale, whose pages give translated labels ("Eigentijds");
  pages are now fetched under `/en/` (QA-422, QA-423).
- **Near-miss: production moved between export and apply.** The
  PL/TR pass added 23 restaurants after the 2026-11-01 export, so the
  load's row-count guard would have refused. Re-exported on 2026-11-02,
  fetched the 23 new restaurants and the 5 whose `michelin_url` had
  changed, and rebuilt before applying.

- **The selected star or Key filter vanished in the MICHELIN guides**
  (tester, 2026-10-31: "when something's off it's gone entirely"). The
  guides' body is ivory, but their filter chips used `CsFilterChip`'s
  dark-canvas default, so the selected chip was ivory on ivory and the
  unselected ones were solid green — the reverse of what reads as
  selected. Both guide screens now pass `surface: CsSurface.light`
  (selected: deep green; unselected: light with a hairline). Checked in
  the simulator with ★ selected. The same report about unrated score
  bars was looked at too; the product owner judged those fine as they
  are.
- **Follow (and the wishlist heart) could show the wrong state on a
  venue page** (tester: "I follow a restaurant, go back, and I'm not
  following it any more"). Follows were saved — three new ones in
  production that day — so the page's reading of them was at fault, in
  two ways that both fit: Restaurant and Hotel Detail awaited visits,
  wishlist and follow as one unit, so any one failing left all three at
  "not yet"; and a tap made before that load returned was overwritten by
  its stale answer. Each value now loads on its own, and a tap on Follow
  or the heart wins over a load that started before it. Private Chef
  Detail gets the same follow handling. Not reproduced on a device — the
  normal follow, leave, return path showed Following correctly before
  and after; this closes the two ways it can go wrong.

---

## v1.5.3 (21) — 2026-10-31

Built from `main` after merging `claude/launch-readiness` into
`release/1.5.3`, then `claude/launch-hardening` (the two items the audit
left open) and `claude/wishlist-add` (adding to the Wishlist from the
Wishlist), both fast-forwarded into main before 21 was archived. The work of a pre-launch audit, 2026-10-31: three
read-only checks — security (production catalogs and the repo), App
Store Review risks and links, and the privacy policy against what the
app and backend actually do.

Two migrations went to production after 1.5.2 (20) and before this
build, both 2026-10-31: `20261031130000_tighten_photo_ownership.sql` and
`20261031140000_block_client_writes_on_spatial_ref_sys.sql`. The
`delete-account` Edge Function was redeployed (version 14). Ledger at
the build: 123 migrations, local and remote in agreement.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), 2026-10-31, after the apply:
- **Replay:** all 122 migrations applied cleanly from scratch on a fresh
  full stack.
- **`supabase db dump`:** identical on both sides apart from blank
  lines.
- **Storage and auth, compared directly:** buckets, `storage.objects`
  policies, triggers and RLS on both storage tables are identical, apart
  from the expected local-only `enforce_versioning_status_transition`
  trigger.
- **Before the build:** `flutter analyze` was clean and all 2,718 tests
  passed on the merged tree.
- **Again after `20261031140000` and the last two branches:** a fresh
  replay of all 123 migrations, `supabase db dump` identical to
  production, storage/auth identical apart from the same local-only
  trigger; `flutter analyze` clean, all 2,722 tests pass.

**Outside the app, done 2026-10-31:** `site/` deployed with `npx
wrangler@3 pages deploy site --project-name mantelier --branch main`;
`/privacy` (dated 31 October 2026), `/terms` and `/support` checked live
with their own titles, and `/`, `/journey`, `/auth/confirm` and
`/auth/confirmed` still served.

### Added
- **Add to Wishlist from the Wishlist itself.** A tester asked where to
  quickly save restaurants and hotels. Passport → Wishlist now has a
  "+" beside YOUR WISHLIST (labelled "Add to wishlist" for VoiceOver;
  Restaurants and Hotels tabs; events are
  saved from the events). It opens the same green picker as Passport → +
  — Restaurant/Hotel chips, one search field, the same result rows — with
  a heart at the end of each row: tap to save, tap again to remove, the
  sheet staying open for several. Optimistic, flipping back with a
  message if the write fails; the list reloads on Done when anything
  changed. The row and chip moved out of `add_visit_flow.dart` into
  `venue_picker_parts.dart` (`VenuePickerRow`, `VenueTypeChip`) so both
  sheets share them. New `test/add_to_wishlist_sheet_test.dart`; checked
  in the simulator (2026-10-31) by searching without saving.

- **Terms and Support pages** (`site/terms.html`, `site/support.html`).
  `/terms` and `/support` returned 200 but were the home page served as a
  fallback. Terms carries the "no tolerance for objectionable content or
  abusive users" clause App Review asks for under 1.2, the 24-hour report
  promise the report sheet already makes, and a line that Mantelier is
  not affiliated with Michelin, The World's 50 Best or Gault&Millau.
  Support gives the contact address and how to delete an account. All
  three site pages and the home page footer link to each other.
- **Sign-up states the agreement:** "By creating an account you agree to
  the Terms and the Privacy Policy", both linked, above Create account.
  Profile gains Terms and Support rows beside Privacy policy.
- **Migration `20261031130000_tighten_photo_ownership.sql` — applied to
  production 2026-10-31**, after it was checked: both constraints exist
  and are validated, and `photos_update` carries the visit check. `photos_update` checked only the owner, so a member
  could repoint their own photo at someone else's visit or attendance,
  or at someone else's storage object, and have it served to that
  person's friends; the update check now matches `photos_insert`.
  `photos.storage_path` and `profiles.avatar_path` must sit in the
  owner's own folder, closing the same trick for avatars through
  `can_view_member_avatar_object`. Production has 0 rows that break
  either rule (checked read-only), so both constraints are VALID. Tested
  on a full local replay of all 122 migrations. A revoke of anon writes
  on PostGIS's `spatial_ref_sys` was in the first draft and taken out:
  on the replay anon kept INSERT, because those grants come from another
  grantor — moving PostGIS out of `public` is its own change.

### Changed

- **Privacy policy rewritten to match what the app does** (dated 31
  October 2026). It now covers: username, member number and member
  search (on by default); what friends see (friends-visible visits with
  ratings, notes and photos; Interested/Going shared by default; the
  wishlist, which has no toggle); profile photos for friends, pending
  requests and members who find you (`20261031120000`); trips; venue
  invites; push notifications and tokens; every usage record
  (page opens, website/booking/phone/directions taps, screens, that a
  search or filter happened — never the query); private ratings counting
  anonymously towards Rankings above three members; venue team names
  being public; claim notification emails; Resend, MapTiler, Apple push
  and Google Fonts in the app as processors; and an honest account of
  what deletion removes and what stays. The stale "until the app
  launches" waiting-list retention is gone.
- **Dining Together hidden for launch.** Its page is a "Possible future
  concepts… Coming soon" placeholder, which App Review can reject as
  incomplete (2.1/2.2). Behind `showDiningTogether` (false); the screen
  itself is untouched.

### Removed

- `lib/data/mock/mock_user.dart`, an unused mock carrying the product
  owner's real name and an old email address. Imported nowhere.

### Fixed
- **Deleting an account left its venue photo submissions in Storage.**
  `delete-account` purged the `{user_id}/` prefix in `visit-photos` and
  `profile-photos`, but `venue-photo-submissions` keeps objects at
  `{venue_type}/{venue_id}/{user_id}/…`, which no prefix purge reaches.
  The function now reads the caller's `venue_photo_submissions` paths
  and removes those objects before `deleteUser` (whose cascade deletes
  the rows that hold the paths), under the same hard-precondition rule
  as the other buckets: any failure leaves the account intact. Approved
  photos already copied to `catalogue-media` stay, as the privacy policy
  says. Four new Deno tests (19 pass, run in `denoland/deno:2.1.4`).
  The real client is passed through a cast in `Deno.serve`: matching it
  structurally against the new `from().select().eq()` chain hit TS2589.
  **Deployed 2026-10-31** as version 14 (ACTIVE, verify_jwt on). Checked
  live without deleting anything: no Authorization header → 401, the
  anon key as bearer → 401 "Invalid or expired session". A real account
  deletion end to end has not been run.
- **Clients could write PostGIS's `spatial_ref_sys`.** Migration
  `20261031140000_block_client_writes_on_spatial_ref_sys.sql` adds
  statement-level triggers that refuse INSERT/UPDATE/DELETE/TRUNCATE
  from anon and authenticated; a REVOKE can't work because supabase_admin
  owns the table and made the grants. Tested on a full local replay of
  all 123 migrations: both roles are refused, reads and geography
  distance still work, postgres still writes. **Applied 2026-10-31**
  (ledger 123/123): both triggers exist on production, anon can't
  execute the trigger function, SRID 4326 is intact, and through the
  public REST API with the anon key a DELETE matching nothing is refused
  with 42501 "spatial_ref_sys is read-only for clients" while a read
  still returns 200.

---

## v1.5.2 (20) — 2026-10-31

1.5.1 (19) was archived at 16:25 on 2026-10-30 from `a00d3e8`
("Prepare 1.5.1 (19)", committed three minutes earlier) and is live.
Everything after it ships here. Built from `main`, after merging six
branches into `release/1.5.1` on 2026-10-31:
- `claude/neutral-username-hint`: a neutral username example on sign-up;
- `claude/friend-avatars`: friends' profile photos;
- `claude/passport-search-contrast`: a readable Passport search,
  swipeable scores, and one visit/stay screen from every entry point;
- `claude/visit-venue-link`: from a visit or stay to its venue;
- `claude/stranger-profile`: the profile of someone who isn't a friend
  yet;
- `claude/nl-venue-contacts`: the record of the NL websites and phones
  apply (QA-375, QA-376; the data itself was written to production on
  2026-10-31 and needs no build).
Main had also gained the website journey page (PRs #6, #7, #9, #10);
those site-only entries are listed here because they reached main before
this build, though they ship with the site, not the app.

One migration went to production after 1.5.1 (19) and before this
build: `20261031120000_share_member_avatars.sql` (2026-10-31). Ledger at
the version bump: 121 migrations, local and remote in agreement.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), 2026-10-31, after `20261031120000` was
applied:
- **Replay:** all 121 migrations applied cleanly from scratch on a
  fresh full stack.
- **`supabase db dump`:** identical on both sides apart from blank
  lines.
- **Storage and auth, compared directly:** buckets, `storage.objects`
  policies (including the new `profile_photos_read_visible_members`),
  triggers and RLS on both storage tables are identical, apart from the
  expected local-only `enforce_versioning_status_transition` trigger.
- **`anon` execute:** false on production (and for PUBLIC), true for
  `authenticated`, on `can_view_member_avatar`,
  `get_member_avatar_paths` and `can_view_member_avatar_object`,
  checked with `has_function_privilege`.
- **Re-checked after the last four branches merged:** none adds a
  migration, and a fresh production dump plus the storage/auth query
  are identical to the ones that matched the replay.
- **Before the build:** `flutter analyze` was clean and all 2,719 tests
  passed on the merged tree.

**Near-miss, 2026-10-31.** This work was first folded into the 1.5.1
(19) section, on the assumption that 19 had not been archived yet. It
had: the archive in `~/Library/Developer/Xcode/Archives` is dated
2026-10-30 16:25, and 19 is live. Build 19 can't be reused, and its
changelog section must say only what it carried, so everything after
`a00d3e8` moved here and the 1.5.1 (19) section is back to that
commit's own text. Check the archive list before treating a version as
still open. Along the way main was once pushed at `d65f4fb`, one commit
before its changelog text was written: a failed text replacement
stopped the commit but not the push chained after it with `;`. The code
was complete and tested there. Chain a push to the commit it depends on
with `&&`.

### Added
- **A journey page on the website.** `site/journey.html`, served at
  `https://mantelier.app/journey`: a scroll story in which a fictional
  traveller crosses a slowly spinning globe from Amsterdam to San
  Sebastián, Florence and Tokyo, a friend joins at each stop, and a stamp
  lands in a leather passport that turns its page along the way. It ends
  on "Start your own journey." with the home page's waitlist form (same
  `waitlist` table, same 409 handling), since the iPhone app isn't in the
  App Store yet. The globe is a plain canvas drawing of the app's own
  Natural Earth outlines (`assets/globe/countries.bin`, simplified to
  ~5,400 points and inlined), so the page loads no library and fetches
  no data. With `prefers-reduced-motion` it shows one still frame: the
  whole route, every stamp, and the story as a plain list. The four
  venues (Ciel Bleu ★★, Arzak ★★★, Four Seasons Firenze, 3 Keys,
  Sézanne ★★★) were checked against production on 2026-10-31, not
  only the 24 August export; the people and their dates are fictional
  and the page says so.
- **A way to the journey page from the home page.** A card under the
  waitlist form, "Explore your journey with us", links to `/journey`
  with a small drawn globe whose route slowly runs (still under
  `prefers-reduced-motion`). It is the home page's only link out, so it
  sits above "Nights we're watching" rather than in the footer, in place
  of the curved divider that stood there.
- **From a visit or stay to its venue** (2026-10-31, product owner). On
  Visit Detail and Stay Detail, opened from Friends' Activity, a friend's
  verdicts or Passport, the venue name is now tappable, with a quiet taupe
  chevron and no button chrome. A tap opens the real
  `RestaurantDetailScreen` / `HotelDetailScreen` for the restaurant or
  hotel the screen already holds, which was resolved by id from
  `restaurants_full` / `hotels_full`, never by name. The link is turned
  off (`linkToVenue: false`) when the visit was opened from that venue's
  own page ("Your visits" / "Your stays"), so a tap never stacks the same
  page twice. Event rows in Friends' Activity already open Event Detail
  directly, so they needed nothing. No migration.
  Checked in the simulator: Friends' Activity → "Test visited Flore" →
  "Flore ›" → Flore's restaurant page. There is no widget test, because
  both detail screens read the Supabase session at build time, as before.
  Analyze and all 2,710 tests pass.
- **Friends' profile photos** (2026-10-31, product owner). Until now
  only your own photo ever showed: every other member was initials,
  because the `profile-photos` bucket was owner-only on purpose
  (20260825170000, PROFILE_AVATAR_V1.md "Storage read visibility"), and
  the identity RPCs only return the never-populated `avatar_url`. Real
  photos, with initials as fallback, now show in the friends list, Your
  Circle, friend requests (incoming and sent), Find friends search
  (photo, name and @username, as `IdentityRow` already lays out),
  notifications, Friends' Activity, a friend's profile header, trip
  members, friends going/interested on events, and "friends who've
  been". Blocked users keep initials.

  How it works: the new `MemberAvatarRepository` asks
  `get_member_avatar_paths` which of the listed members have a photo you
  may see, signs those paths (with the same size transform as your own
  photo), and caches the URLs for 50 minutes. `FriendshipRepository`,
  `NotificationsRepository` and `loadTripMembers` merge them in;
  `Friendship`, `FriendRequest` and `ProfileIdentity` gained
  `withAvatar`. None of the existing RPCs changed, so build 1.5.0/1.5.1
  are untouched.

  **Migration `20261031120000_share_member_avatars.sql` — applied to
  production 2026-10-31**, before this build (its header still reads
  "NOT YET APPLIED": it was written before the apply, and an applied
  migration is not edited). The photo rule is the identity rule
  `search_profiles` already uses: you can see a member's photo when
  there is no block between you AND (they are discoverable, OR you are
  friends, OR a request is pending either way). A non-discoverable
  member's photo stays hidden from strangers. The migration adds
  `can_view_member_avatar(uuid)`, `get_member_avatar_paths(uuid[])` and
  `can_view_member_avatar_object(text)` (all SECURITY DEFINER, each with
  `revoke execute ... from public, anon` and a grant to `authenticated`),
  plus an extra storage SELECT policy on `profile-photos` covering
  exactly a visible member's current photo. The owner-only policy stays.
  The visibility rule's SQL ran read-only against production without
  error before the apply. After it: `has_function_privilege` is false
  for `anon` and PUBLIC and true for `authenticated` on all three
  functions, and `profile_photos_read_visible_members` sits beside the
  three owner policies. Before the apply the app was checked in the
  simulator with the RPC missing: Community → Friends, the feed and the
  lists all load as before, with initials. The photos themselves have
  not been seen on a device yet — only one member in production has a
  profile photo.
  Analyze and all 2,710 tests pass (new model tests; the paged
  notifications test now asserts only on the notifications call, since
  the photo lookup follows it).

### Changed
- **Profile of someone who isn't a friend yet, redesigned** (2026-10-31,
  approved by the product owner from a simulator screenshot). It is
  reached from Find friends, a request or a notification. The old screen
  was half green and half ivory, with the identity sitting high and
  left. It is now one deep-green page with everything centred (new
  `NonFriendProfile`): the member's photo or initial in a hairline ring,
  the name in the editorial serif, @USERNAME in small caps, a short rule,
  an italic invitation line, one sentence on what friends share, and one
  calm action.
  - No relationship yet: "Start enjoying the Mantelier journey
    together." and Add friend.
  - Request sent: "Your invitation is on its way." and a quiet "✓ Request
    sent".
  - Request received: "{First name} would like to share the journey with
    you." with Accept, and a quieter Decline beneath it.
  - Your own profile: no invitation and no action.

  Report and Block stay in the "⋯" menu. Only the minimal identity a
  non-friend could already see is shown (photo, name, username); the
  copy describes what friends share in general, never this member's
  activity. The old `_NonFriendBody`/`_Hero`/`_RelationshipAction` are
  removed. A new widget test covers the states and 320 pt; the navigation
  test now expects `@KYLAN` and the invitation line. Analyze and all
  2,715 tests pass.
- **One screen to log a visit or stay, wherever you start.** Restaurant
  and Hotel Detail's "Add your first visit" / "Add a stay" opened their
  own older white sheets (`add_visit_sheet.dart`, `add_stay_sheet.dart`),
  which looked nothing like Passport → + and, on their white card, left
  an unrated score meter's segments invisible. Both pages now open the
  Passport flow (`showAddVisitFlow(initialVenue: …)`) straight at its
  stamp step, with "Cancel" and "LOG YOUR VISIT"/"LOG YOUR STAY" instead
  of "‹ Back" and "STEP 2 OF 2". Nothing was dropped: the flow gained
  what only the old sheets had — menu type (restaurants), "Visible to
  friends" (off by default, as before) and photos (uploaded after the
  visit saves, a failure reported and never undoing the visit) — so the
  Passport route now records those too. It now returns a `SavedVisit`.
  The two old sheets are removed; `MenuTypeSelector` moved to its own
  file. The notes field is unfilled, like the search field, so it sits
  between its hairlines instead of in a white box. Checked in the
  simulator from De Librije (2026-10-31), cancelled without saving.
- **Scores can be swiped.** Every 1–10 score in the visit and stay
  sheets (`RatingMeter`: overall, food, service, wine, value, room,
  experience) took a tap per segment only. A horizontal drag now works
  too: start on the "—" pill or anywhere on the meter, the score follows
  the finger, and dragging back over the pill returns to "Not rated",
  with a light selection haptic per step. Tapping is unchanged. New
  `test/rating_meter_swipe_test.dart` covers the position-to-score
  mapping, a swipe out and back, and that a tap still scores. Checked in
  the simulator (2026-10-31): a swipe from "—" gave 8/10.

### Fixed
- **The journey page's passport ran off the right edge at medium
  widths.** Between the phone layout (≤860px) and roughly 1180px the
  side column is narrower than the full-size open booklet (2 × 196px),
  so its right page was cut off, as seen on mantelier.app/journey right
  after it went live on 2026-10-31. Pages, stamps and cover lettering
  now scale with the viewport in that range; checked at 900px and
  1100px.
- **The Arzak stamp's city line ran outside its oval.** "SAN
  SEBASTIÁN · ES" was set at 6.6 units with wide letter-spacing near the
  top of the inner ellipse, where the oval is narrowest, so it crossed
  the rings. It is now smaller, tighter and lower, with the stars,
  name and date moved down to match; measured inside the inner ring.
- **Passport → + → "Where did you go?": what you typed was nearly
  invisible.** The search field sits on the green step with ivory text,
  but the app theme fills every `TextField` with ivory, so the text was
  ivory on an ivory box. The field now sets `filled: false` and reads as
  the underline on green it was designed as. Checked in the simulator
  (2026-10-31); no widget test covers this sheet.
- **Create your account showed the product owner's own username as the
  example.** The Username field's placeholder was `kylan.s`, a real
  person's handle, left in from development. It is now `jane.doe`,
  matching the Name field's `Jane Doe`. Nothing else in the shipped app
  carries a real name: the only other hit, `lib/data/mock/mock_user.dart`,
  is imported nowhere in `lib/`, and the test fixtures never ship.

---

## v1.5.1 (19) — 2026-10-30

Built from `main`, after merging three branches into `release/1.5.1`:
- `claude/venue-follow-team`: the Follow pill, one wishlist heart, one
  notification flow after a follow, and the venue team;
- `claude/friends-activity-globe`: Friends' Activity, a friend's globe,
  friends who've been on venue pages, unclipped friend-profile avatars,
  and Community Rankings for restaurants, hotels and events with one
  Filters button;
- `claude/venue-guide-links`: the guide pages moved out of the venue
  action row.

Numbered 1.5.1 at the product owner's request, though it carries new
features. Three migrations went to production on 2026-10-30, after
1.5.0 (18) and before this build: `20261030160000`, `20261030170000` and
`20261030180000`. Ledger at the version bump: 120 migrations, local and
remote in agreement.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), production against a fresh full-stack replay
of all 120 migrations, 2026-10-30:
- **Replay:** all 120 migrations applied cleanly from scratch, so the
  `20261030170000` rename (it was first written to sort before
  `20261030160000`, see its own entry) replays in the same order
  production ran.
- **`supabase db dump`:** identical on both sides apart from blank
  lines.
- **Storage and auth, compared directly:** buckets, `storage.objects`
  policies, triggers and RLS on both storage tables are identical, apart
  from the expected local-only `enforce_versioning_status_transition`
  trigger.
- **`anon` execute:** false on production for all three new
  `SECURITY DEFINER` functions (`remove_venue_team_member`,
  `admin_approve_venue_team`, `admin_reject_venue_team`), checked with
  `has_function_privilege`.
- **Before the build:** `flutter analyze` was clean and all 2,707 tests
  passed on the merged tree.

No manual steps outside the repo for this build.

### Added
- **The team on a venue's page.** A restaurant or hotel can show its
  chef and its manager ("Restaurant manager" / "Hotel manager"), each a
  name and an optional short text (80 / 280 characters), under "THE
  TEAM" below the about text. A manager edits them in Manage venue →
  Team (`VenueTeamScreen`); like an about text, a new name or text waits
  for an admin before it shows (decided 2026-10-30: it is new
  descriptive copy from the venue, not presentation of something already
  reviewed), and the outcome, with a rejection's note, shows on the Team
  screen. Taking someone off the page needs no review and happens at
  once; it also withdraws anything still waiting for that role, so it
  cannot reappear on approval. Admins review it in the existing queue
  (new kind `venue_team`, heading TEAM), with Preview page. Private
  chefs have no Team row: their page is the chef. "Preview my page"
  shows pending team changes through a new `teamOverride` on
  `RestaurantDetailScreen`/`HotelDetailScreen`, same as the about text.
- **Migration `20261030170000_add_venue_team.sql` — applied to
  production 2026-10-30.** `venue_team_submissions` (RLS on; insert only by an active
  venue manager via `is_active_venue_manager()`, only as pending — the
  insert grant covers the content columns alone; no client update or
  delete; `anon` may read only the columns the view needs, never who
  submitted), the `venue_team_current` view, `remove_venue_team_member`,
  `admin_approve_venue_team` / `admin_reject_venue_team`, and
  `get_review_queue()` recreated with the `venue_team` kind and
  `team_role`/`team_name`/`team_bio` appended (installed builds skip
  kinds they don't know). Every new `SECURITY DEFINER` function has its
  own `revoke execute ... from public, anon`. Checked 2026-10-30 on a
  fresh full-stack replay of all 118 migrations: `anon` has no execute
  on any of the four functions (`has_function_privilege`), a manager can
  insert pending but not approved rows and cannot update, a non-manager
  cannot insert or remove, a non-admin cannot approve or read the queue,
  approve/reject/remove behave as described, and `anon` sees only
  approved, not removed rows and cannot read `user_id`. Not in this
  migration, on purpose: a notification to the venue on approval or
  rejection (new notification types need a new `get_notifications_vN`
  pair), and the admin email on a new submission (`notify-venue-
  submission` rejects submission types it doesn't know, so it needs a
  function change and deploy first).
  Written as `20261030150000`; renamed to `20261030170000` before the
  apply because `20261030160000_add_hotel_and_event_rankings.sql`
  (branch `claude/friends-activity-globe`) reached production first,
  and a migration is named after the highest one. The two touch no
  shared object, so replay order cannot change the result. Verified on
  production after `db push`: table with RLS on, view present, `anon`
  has no execute on the four functions and no select on `user_id`,
  `authenticated` has execute, `get_review_queue()` returns the team
  columns, zero rows. `supabase migration list --linked` showed 119/119
  in agreement with `20261030160000` present locally; on this branch
  alone that file is missing until `claude/friends-activity-globe`
  lands, so the list shows it remote-only until then.
- **Friends' Activity on Community → Friends** (2026-10-30). The section
  was a placeholder line; it now shows what friends have shared, merged
  across friends and newest first: a visit or stay (each one a Passport
  stamp, with its 1–10 score when given), Interested or Going for an
  event that hasn't ended and isn't cancelled, and confirmed attendance
  ("collected a Passport stamp at"). Milestones sit on the visit that
  reached them, in small caps: first venue in a new country (not the
  very first stamp), the 10th/25th/50th/100th/… distinct MICHELIN-starred
  restaurant (stars at the visit, repeat visits don't count), and the
  first three-star restaurant. Five items preview, "All activity" opens
  the full list. Rows open the friend's visit, or the event. Visit dates
  are calendar dates and render as dates only; event dates use
  `formatEventDateRange`, in the event's own timezone.

  **No migration, no new visibility.** `FriendActivityRepository` reads
  `visits`, `event_attendance` and `event_confirmed_attendance` directly,
  filtered to the caller's friends, so the existing RLS decides what
  comes back: only rows the friend marked `friends`, nothing after an
  unfriend or a block. Milestones are counted over those same visible
  visits only, so a private visit can't surface as "10th starred". Five
  queries in all, regardless of how many friends
  (`VisitedRepository.loadPassportVenuesForUsers` is the batched
  version of `loadPassportVenues`). Personal community-ranking scores
  (`venue_ratings`) are deliberately left out: they are owner-only by
  design (`20260828120000`), and showing them would reverse that
  decision.
- **A friend's globe** (2026-10-30). Friend Profile → Overview has a
  "N countries on {Name}'s globe · Map →" line that opens the same
  `VisitedMapScreen` as My Map, given the friend's `userId`: their
  friends-visible visits, stays and confirmed event attendance. Titles
  and empty states name the friend, and it records no `screenOpened`
  (that event stays "my map").

- **Friends who've been, on Restaurant and Hotel Detail** (2026-10-30).
  Under the city line, a few overlapping friend faces and one line ("Anna
  & Bas have been here", "Anna, Bas & 2 other friends have been here").
  **No scores, by product-owner decision:** the venue page stays calm,
  and a friend's verdict is one tap further, on their profile. One friend
  opens their profile directly; several open a short list first. Only
  visits a friend marked `friends` count. The query reads `user_id` alone
  (`FriendActivityRepository.loadFriendsWhoVisited`), with no migration.
  The row renders nothing until at least one friend has been, and is left
  out of a manager's "Preview my page" because it is personal state.

### Changed
- **Restaurant and Hotel Detail: guide pages moved out of the action
  row.** On a venue with every recognition (De Librije, 2026-10-30) the
  `VenueUtilityActions` row had grown to six icons side by side —
  Directions, Website, Call, Michelin, 50 Best and Gault&Millau — with
  the last label shrunk to fit. The row is now only the practical
  Directions · Website · Call; the venue's own MICHELIN Guide, World's
  50 Best and Gault&Millau pages are quiet text links (new
  `VenueGuideLinks`, north-east arrow for "leaves the app") directly
  under Award history, with the awards they describe. Each still appears
  only when its URL is real. No link was removed and no tracking
  changed (guide-page taps were never tracked; Website and Call still
  are).
- **Follow is a labelled pill.** The hero's Follow control was a
  person-add glyph that only went from outline to filled, which on a
  photo did not read as a change, so people couldn't tell whether they
  followed a venue. It is now "+ Follow" (translucent, ivory outline) or
  "✓ Following" (solid ivory, forest green), on Restaurant, Hotel and
  Private Chef pages. Following is optimistic: the pill flips on tap and
  flips back, with an error snackbar, if the write fails. The success
  snackbars ("Following X" / "Unfollowed X") are gone — the pill is the
  feedback — and so is `followSnackMessage`.
- **One wishlist heart everywhere.** The wishlist and Passport cards
  showed a bookmark to remove (or add) what the Detail pages add with a
  heart. `PassportCardBookmark` now draws the same heart: filled means on
  the wishlist, a tap takes it off. Event Interested keeps its bookmark.
- **Notifications after a follow: one sheet, in sync with Settings.**
  The first follow on a device where iOS has never been asked now shows
  one sheet ("You follow X — want a notification when they announce an
  event?") instead of a snackbar plus a sheet. Saying yes there, and
  then yes to iOS, also switches on "Events from venues you follow" in
  Notification settings (and "Friend requests" for the friends prompt),
  so the two can't disagree. In Notification settings the switches now
  show what actually reaches the phone (off until iOS allows it), and
  turning one on before iOS was asked is what asks iOS — the separate
  "Turn on notifications" button above already-on-looking toggles is
  gone. A no in iOS saves nothing.
- **Community Rankings redesigned: restaurants, hotels and events,
  beyond stars** (2026-10-30, product owner). The screen (Community → "See
  full ranking") was restaurants-only, filtered by star count, in the old
  dark-and-gold style. It now has one row of kinds (Restaurants · Hotels ·
  Events) and, for restaurants and hotels, one quiet recognition row: All,
  ★/★★/★★★ (Keys for hotels) or World's 50 Best. Each row is the ivory
  `RankingEditorialCard` with the venue's card photo, the stars or Keys
  (the only gold), a "50 Best #n" when it has one, the community score in
  forest green, and "· N members". Hotel rows open Hotel Detail and event
  rows open Event Detail. Decided by the product owner: the score is the
  overall score members give a visit, stay or confirmed event, each
  member's latest per venue, and a venue appears from 3 members (the
  rule `restaurant_rankings` already used). The separate, unused
  `venue_ratings` system is untouched.

  **Migration `20261030160000_add_hotel_and_event_rankings.sql`, applied
  to production on 2026-10-30 at the product owner's request.** It
  appends `worlds_50_best_rank` and the card-photo columns to
  `restaurant_rankings`, leaving its rows and order the same. Build 1.5.0
  (18) selects named columns from that view, so appending is invisible
  to it. It also adds `hotel_rankings` and `event_rankings` with the same
  shape and threshold: owner-privileged views that return aggregates
  only, never a user id. Until a build with this screen ships, nothing
  reads the new views.
  - **Before the apply:** there was no Docker for a local replay. The
    three view SELECTs ran read-only against production without error
    (0 rows each: no venue clears 3 members yet), and the ledger showed
    117/117 with only this file pending.
  - **After the apply:** checked directly. `restaurant_rankings` keeps
    its anon + authenticated select and now has 13 columns.
    `hotel_rankings` (13) and `event_rankings` (9) are selectable by
    `authenticated` and not by `anon`. `supabase migration list --linked`
    shows 118/118, local and remote in agreement.
  - **Ordering:** `claude/venue-follow-team` renamed its unapplied
    `20261030150000_add_venue_team.sql` to `20261030170000` (content
    unchanged) so that it sorts after this one, and applied it. The
    production ledger is now 119/119. This migration's header still
    says it was "named after 20261030150000_add_venue_team.sql". That
    file no longer exists, and the header stays as it is, because an
    applied migration is not edited.

  Until a build with this screen ships, the app falls back on its own if
  a view is missing, so it is safe in either order. Analyze and all 2,699
  tests pass. In the simulator only the chips and empty state are
  checked, because no venue clears the threshold yet.

- **Community Rankings, layout B: one Filters button** (2026-10-30,
  chosen by the product owner from four visual options). This replaces
  the earlier two permanent chip rows, following CLAUDE.md's UI
  principle. The page now has one quiet "Filters" pill ("Filters · 2"
  when something narrows the list) and a one-line summary beside it
  ("Restaurants · Italy · ★★"). The list itself is calm editorial rows
  with hairlines between them: a serif rank, a small framed photo, the
  name, the city with stars or Keys (the only gold), any World's 50 Best
  rank, and the score over "N members". The ivory sheet holds TYPE,
  COUNTRY (only countries the list actually contains), RECOGNITION
  (stars, Keys or World's 50 Best; not shown for events), Reset, and a
  full-width "Show N places". Closing the sheet changes nothing. Each
  type's list loads once and is filtered in the app
  (`applyCommunityFilters`), because it only holds venues with 3+
  members. A failed load offers Retry.

  **Migration `20261030180000_add_country_to_rankings.sql`, applied to
  production on 2026-10-30 at the product owner's request.** It appends
  `country_code` to `restaurant_rankings` and `hotel_rankings`
  (`event_rankings` already had it). Rows, order and grants are
  unchanged. A period filter (last 12 months) is left out on purpose: it
  needs an RPC rather than a view.
  - **Before the apply:** both view SELECTs ran read-only against
    production without error (0 rows: nothing clears 3 members yet).
    Production already had `20261030170000` (venue team), which this
    branch doesn't carry. Its file was copied unchanged from
    `claude/venue-follow-team` for the push only, then removed; it is not
    committed here.
  - **After the apply:** checked directly. `restaurant_rankings` (14
    columns) is selectable by anon and authenticated, as before.
    `hotel_rankings` (14) and `event_rankings` (9) are selectable by
    authenticated only. All three have `country_code`. `supabase
    migration list --linked` shows 120/120, local and remote in
    agreement.

  Checked in the simulator with temporary demo rows (not committed),
  because no venue in production clears the threshold yet.
  Analyze and all 2,700 tests pass.

- **Friend verdicts and visit/stay detail in the green-and-ivory design**
  (2026-10-30, at the product owner's request).
  - Friend Profile → "{NAME}'S VERDICTS" (and its "All →" list) were a
    dark tile with a gold border and a 40pt score. They are now the same
    ivory `RankingEditorialCard` that My Rankings uses, without a rank.
    Each card shows the photo, name, stars or Keys, city, then "8/10 ·
    Visited 23 Sep" (the year only when it isn't this year). An unrated
    visit shows no score. `RankingEditorialCard` now takes an optional
    `rank` and an optional `scoreText` for this; every existing caller
    passes both, so nothing else changes.
  - Visit Detail and Stay Detail (reached from a verdict, Passport and
    the activity feed) used ten-segment gold bars and a gold "8/10". They
    are now ivory with the forest-green score rings the venue page
    already shows (`VenueScoreStrip`). The headings are taupe eyebrows,
    the title uses the editorial serif, and the spinner and snackbar are
    no longer gold. These are the viewer's own visits too, so their
    Passport detail changes the same way. `RatingDisplayRow`, the
    gold-bar widget, had no other users and is removed.

### Fixed
- **Friend Profile avatars were clipped.** The box holding the two
  overlapping avatars was 54pt high, but each avatar sits in a 3pt ring,
  so the Stack cut 3pt off the bottom and right of both circles at every
  screen size. The box now includes the ring, and the Stack no longer
  clips. A widget test checks both avatars sit inside it at 320, 390 and
  1024pt wide; it fails against the old header.

---

## v1.5.0 (18) — 2026-10-30

Built from `main`, after merging six branches into `release/1.5.0`:
- `claude/usage-tracking`: usage tracking;
- `claude/push-notifications` (PR #5): push notifications;
- `claude/fix-signup-confirmation`: the sign-up confirmation fix;
- `claude/passport-stamp-ceremony-e750d7` (PR #4): the Passport stamp
  ceremony;
- `claude/launch-egress`: the download-traffic work;
- `claude/jolly-engelbart-47d9a4`: the Yi Long Court data fix.

A minor version bump, because push notifications and the stamp ceremony
are visible new features. Three migrations went to production on
2026-10-30, after 1.4.0 (17) and before this build: `20261023200000`,
`20261030130000` and `20261030140000`, plus the Yi Long Court
correction. Ledger at the version bump: 117 migrations, local and remote
in agreement.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), production against a fresh full-stack replay of
all 117 migrations, 2026-10-30:
- **Before the apply:** the only difference was the pending
  `20261030140000`: `get_visit_cover_photos`, its grants and the new
  `photos` index.
- **After the apply:** `supabase db dump` is identical on both sides
  apart from the same 6 blank lines.
- **Storage and auth, compared directly:** buckets, `storage.objects`
  policies, triggers and RLS on both storage tables are identical, apart
  from the expected local-only `enforce_versioning_status_transition`
  trigger.
- **Before the build:** `flutter analyze` was clean and all 2,681 tests
  passed on the merged tree.

**Manual steps outside the repo, already done:**
- the Supabase Auth Site URL and redirect URLs, and the mantelier.app
  site deploy, for sign-up;
- the APNs key "Mantelier Push" (team-scoped, Sandbox & Production);
- Push Notifications enabled on the `app.mantelier` App ID;
- the five `send-push` secrets.

### Added
- **Usage tracking for venue actions and feature use** (2026-10-30;
  migration applied to production the same day, at the product owner's
  request, ahead of the build that sends the new events). Migration
  `20261023200000_add_venue_action_and_app_usage_tracking.sql`:
  `venue_link_clicks` accepts `phone` and `directions` destinations and a
  `private_chef_detail` source screen; new `venue_page_opens` (with
  internal and k≥5 shareable stats views) and `app_usage_events` (an
  allowlist of `screen_opened`, `explore_search_performed`,
  `explore_filter_applied`, `event_opened`, with an internal stats
  view). Same ownership model as `venue_link_clicks`: insert-only for the
  user themself, never readable by any client role. App side:
  - new events `venuePhoneTapped`, `venueDirectionsOpened`,
    `venueDetailOpened`, `screenOpened`, `exploreSearchPerformed` and
    `exploreFilterApplied`;
  - Restaurant, Hotel and Private Chef Detail record page opens, Call and
    Directions; Private Chef Detail now also records website taps;
  - Event Detail records `eventOpened` on landing, so opens from any
    surface count (EventsScreen's own feed-tap call stays Noop, so
    nothing is counted twice);
  - the tab bar and the Events, Guides, Map, Friends, Friend profile,
    Notifications and Trip screens record `screenOpened`;
  - Explore counts one search for each query typed into an empty field,
    and each filter change. The query text and filter values are never
    stored.

  Replayed from scratch on a local stack (all 115 migrations), with RLS
  and CHECKs exercised there: own-user insert accepted, another user's
  id, unknown destination/event and screen-shape violations rejected,
  authenticated reads return 0 rows, both views denied, anon insert
  denied. After the apply, production was checked directly: both tables
  with RLS on and only their insert policy, all three views present and
  not selectable by `authenticated`, no anon insert, the widened CHECKs
  in place, the 3 existing click rows intact, and `supabase migration
  list --linked` at 115/115 local = remote.

- 2026-10-30 — Push notifications (iOS, APNs directly, no Firebase), with
  per-type toggles. Two kinds push: a friend request received, and a new
  event from a restaurant, hotel or private chef the person follows.
  **Applied to production 2026-10-30**, after build 1.4.0 (17), so the
  server side is live but no shipped build registers devices or shows the
  settings yet. That needs the next build.
  - **Secrets:** the five function secrets (`APNS_KEY_P8`, `APNS_KEY_ID`,
    `APNS_TEAM_ID`, `APNS_BUNDLE_ID`, `SEND_PUSH_WEBHOOK_SECRET`) and the
    vault secret `send_push_webhook_secret` were set by the product owner.
    The key is team-scoped, Sandbox & Production.
  - **Deploy:** `send-push` deployed. A probe without the secret returns 401,
    and a GET returns 405, so `verify_jwt = false` took effect.
  - **Apply:** one plain `supabase db push --linked`, which applied only
    `20261030130000`. The ledger now has 116 rows, local and remote in
    agreement.
  - **Ledger note:** production already had `20261023200000` (from
    `claude/usage-tracking`, applied but not merged), and `db push`
    refuses to run while a remote migration has no local file. That file
    was copied into this branch byte for byte from its own branch first;
    it changed nothing in production.
  - **Checked on production:** RLS is on both new tables, and all five
    triggers exist. `has_function_privilege('anon', …)` is false for all
    eight new functions. `authenticated` can't call the fan-out but can
    register. The vault secret is present. v1–v4 and the unread counts all
    execute.
  - **Migration `20261030130000_add_push_notifications.sql`:**
    - `push_devices` (APNs tokens): RLS lets the owner read and delete
      only. Writes go only through `register_push_device` /
      `unregister_push_device`, because a device signing in to another
      account has to take over a token row that RLS would never let it
      touch.
    - `notification_preferences`: one row per person, owner-only RLS. No
      row means both toggles on (iOS's own prompt is the real opt-in).
      The toggles affect push only, never the in-app list.
    - A new notification type, `followed_venue_event`. Deferred constraint
      triggers on `events` and the three link tables call
      `fan_out_followed_venue_event` at commit, so the host link always
      exists by then:
      - recipients are the followers of the event's **host** venue
        (decided 2026-10-30), through approved host links only;
      - the host's own active managers and past or cancelled events are
        skipped;
      - a partial unique index stops a republished event from notifying
        anyone twice;
      - the 28 already-published events never fire.
    - `notifications_push_on_insert`, a statement-level trigger, hands
      push-worthy ids to `send-push` through pg_net, 500 per call. It is
      best-effort, the same as `notify-venue-claim`, and reads its webhook
      secret from vault (`send_push_webhook_secret`, set out of band).
    - `get_notifications_v4` / `get_unread_notification_count_v4` return
      the new type. v4 is v3's body copied verbatim (diffed). v3, v2, v1
      and their counts now filter the type out, so 1.4.0 and older never
      see a row they can't render or count.
    - Every new `SECURITY DEFINER` function has its own
      `revoke execute … from public, anon`. The fan-out is revoked from
      `authenticated` too.
  - **Edge Function `send-push`** (`verify_jwt = false`, x-webhook-secret):
    - reads the notifications, preferences and tokens with service_role;
    - signs its own ES256 APNs token from the `.p8` key;
    - deletes tokens APNs reports as gone, and retries a BadDeviceToken
      once on the other APNs environment, correcting the stored one.
  - **App:**
    - `PushNotificationsPlugin` in `AppDelegate.swift` (no push SDK);
    - the `aps-environment` entitlement;
    - `PushService`, which registers the token whenever iOS allows it and
      unregisters it before sign-out;
    - a pre-prompt sheet shown once, after the first venue follow or
      friend request sent or accepted. iOS's prompt only follows
      "Turn on", and "Not now" is remembered (`shared_preferences`, now a
      direct dependency);
    - Profile → Notification settings with the two toggles;
    - a tapped push opens the event or the Notifications list;
    - the in-app list shows the new type.
  - **Tested:**
    - 18 Deno tests for `send-push`, including signing a JWT and verifying
      it.
    - New Flutter tests for `PushService`, the settings screen and the
      model. The full suite passes: 2,613 tests.
    - Sections 1–5 of the migration ran against a scratch Postgres 17 with
      stub tables: 29 scenario checks pass (fan-out paths, dedupe,
      managers, past and cancelled events, pending host links, missing
      secret, token takeover, RLS, `has_function_privilege('anon', …)`
      false for all six new functions).
  - **Not tested:**
    - a full-stack replay (Docker was not running);
    - section 6 with a signed-in user (it executes on production with none);
    - a real APNs delivery, including whether the Edge runtime's fetch
      speaks HTTP/2 to APNs. That is the first thing to check after the
      deploy.

- **A confirmation landing page and a way back from an expired link.**
  `site/auth/confirm.html`, served at `https://mantelier.app/auth/confirm`
  and (through `site/_redirects`) at `/auth/confirmed`, in the same branded
  style as `reset-password.html`. It says the account is confirmed when the
  link worked. When the link has expired or was already used, it says so
  and tells the person what to do next. `/auth/confirm` is now a Universal
  Link (AASA, and the Android intent filter), so with the app installed the
  link opens Mantelier, which signs the person in with the PKCE code and
  shows the welcome flow. `/auth/confirmed` is deliberately web-only (see
  Fixed).

- **A `mantelier://` URL scheme** (iOS `CFBundleURLTypes`, Android intent
  filter on host `auth`). The "Open Mantelier" buttons on
  `/auth/confirm` and `/auth/reset-password` now use it. On
  `/auth/confirm` the button links to `mantelier://auth/confirm?code=…`.
  On `/auth/reset-password` it links to the same path, query and fragment
  on the new scheme. supabase_flutter's PKCE handling reads `?code=`
  whatever the scheme. Checked in the iOS simulator: `simctl openurl
  "mantelier://auth/confirm?code=…"` asks "Open in Mantelier?" and
  brings the app to the front with no crash. The probe code was bogus
  and the simulator was already signed in, so this showed the scheme
  works, not a sign-in through it. Builds up to 1.4.0 (17) don't
  register the scheme, so on those Safari reports an invalid address.

- **"Send a new confirmation link" on sign-in.** When sign-in is refused
  with `email_not_confirmed`, LoginScreen offers to resend the confirmation
  (`AuthRepository.resendSignupConfirmation`).

- **Stamp ceremony.** When a member earns a new Passport stamp, their own
  Passport opens full screen over the screen they are on. The real cover
  swings open, and the book turns one page to where the stamp lands. A
  small wooden rubber stamp appears over an ink pad beside the book. It
  dips into the pad, and its rubber face takes on the stamp's own ink
  colour. It then lifts, arcs over the page and presses down. On contact,
  the real impression appears at full strength, one medium haptic fires,
  and the ink settles to 90%. The stamper lifts away, the book closes, and
  the member is back where they were. The whole ceremony takes about
  3.1s, and a tap skips it. Under reduce motion there is no flip and no page turn: the
  open book fades in already on the right page, and the stamp fades in.
  - It is one entry point, `celebrateNewStamp`
    (`lib/features/passport/stamp_ceremony.dart`), called from all five
    places a stamp is earned:
    - Log visit on the restaurant page;
    - Log stay on the hotel page;
    - the Passport's "Add your next stamp" flow;
    - the event page's attendance confirmation (both "Yes" and "Add to
      Passport");
    - the Events feed's post-event prompt.
  - For events it runs after the confirmation, before the optional rating
    sheet.
  - It runs on the real booklet (`PassportFlipBook`, cover, pages and
    stamp painters), not a replica. The stamp being pressed hands its
    entrance to a `StampCeremonyScope`, and it reports its position and
    ink to the stamper through that scope. The stamper and pad
    (`stamp_ceremony_stamper.dart`) are the only new artwork. They are
    decoration around the impression; the impression itself is still the
    stamp's own painter.
  - Trigger rules:
    - An `EarnedStamp` can only be built from a saved `Visit` or a saved
      `EventConfirmedAttendance`, so Interested/Going and failed saves
      have nothing to pass.
    - The stamp must be in the freshly loaded booklet, so a back-dated
      visit outside the 5-year window gets no ceremony.
    - It shows once per stamp per app session.
    - It never throws, because the stamp is already saved by the time it
      runs.
  - The Passport tab no longer replays its own "just stamped" entrance for
    a stamp the ceremony already pressed.
  - The two Add sheets and the Passport add flow now return the saved row
    (`SavedVisit`, `Visit?`) instead of a bare outcome or bool.
  - `loadOwnPassport` (`own_passport_loader.dart`) is the Passport tab's
    load, moved out of `PassportCollectionBody` so the ceremony and the
    tab read exactly the same booklet.
  - No schema or Supabase changes.

### Changed
- `SupabaseAnalyticsService.ofInstance()` resolves the Supabase client
  only inside each insert's own try, so a screen can track from
  `initState` where Supabase isn't initialised (widget tests) without
  failing. Every insert now reads the signed-in user inside that try
  too.

- 2026-10-30 — **Download traffic cut before the App Store launch.**
  Supabase bills egress, and it is the binding cost at launch. The
  database itself has room for thousands of daily users. Measured figures
  come from read-only requests against production on 2026-10-30; the
  others are estimates.

  | | Before | After |
  |---|---|---|
  | Explore, each mount (measured) | 985 KB gzipped (all 3,480 restaurants + 1,830 hotels) | ~5 KB (9 + 9 rows) |
  | Venue photo on a card (one 1536x2048 original, measured) | 1.6 MB | 69 KB at 512, 274 KB at 1024 |
  | Visit-photo tile (estimated) | the 1600 px upload, ~300–400 KB | unchanged until the switch below is on, then a 512 px copy, ~40–70 KB |
  | Own avatar (measured, one avatar) | 285 KB | unchanged until the switch is on, then a 384 px copy, 33 KB |
  | Flore's card photo / a news card (measured in the simulator) | 353 KB / 279 KB | 28 KB at 512 / 168 KB at 1536 |
  | The same photo seen again | downloaded again (new signed URL each time) | from disk, for 30 days |
  | Notifications | whole history | 50 per page |

  Rough per active user per day: about 1 MB of catalogue per app start
  plus several MB of photos before, against tens of KB of catalogue and a
  few hundred KB of photos, mostly first views, after. That should be
  about an order of magnitude more users per GB. It is an estimate, not a
  measurement of real sessions.
  - **Explore** fetches only the rows its sections can show. The server
    sorts on stars or Keys, then World's 50 Best rank. It returns the whole
    tie group when that group runs past eighth place, so the existing
    selectors still choose by name, and what Explore shows is unchanged.
    Fresh Finds reads only reported rows. `getAll()` is gone from both
    repositories.
  - **Every image goes through `AppNetworkImage`**
    (`lib/core/widgets/app_network_image.dart`) instead of `Image.network`.
    A public Storage photo comes from the render endpoint, sized to its slot
    times the pixel ratio and framing zoom, in six shared sizes. It is
    contain-fit: width alone keeps the original height and distorts the
    photo, measured on production. Focus-point framing still crops on the
    device. The full-screen viewers, the framing editors and admin review
    keep the original. The project is on Pro (the product owner confirmed
    it on 2026-10-30), which the render endpoint needs.
  - **Member photos are not transformed yet.** Visit, stay and attendance
    photos and avatars have signed transformed copies built and tested,
    but they are behind `memberPhotoTransformsEnabled`, which is off. The
    product owner hasn't decided, and the comparison below argues against
    it. While the switch is off, those photos show the cached original,
    exactly as before.
  - **Cost comparison for member photos** (Pro pricing from Supabase's
    docs, 2026-10-30): transformations are $5 per 1,000 distinct origin
    images per billing cycle after 100. Storage is $0.0213 per GB after
    100 GB, and egress is $0.09 per GB after 250 GB. The usage figures are
    assumptions, not data: each active member logs 3 visits a month with
    4 photos each, and views about 30 distinct member photos a month.
    Each tile view saves about 300 KB once per device, since caching
    covers repeats.

    | 5,000 monthly members | Transforms | Small copy uploaded alongside |
    |---|---|---|
    | Running cost | ~150,000 origin images: **~$750/month** | +0.6 MB storage per member a month (3 GB/month in all), inside the 100 GB quota: **~$0** |
    | Egress saved | ~75 GB/month, ~$7 | the same ~75 GB, ~$7 |
    | Build work | none (built, behind the switch) | resize at upload, a second object per photo, delete both together, older photos fall back to the original |

    At 1,000 members, transforms cost about $150 a month. Either way the
    egress saved is a few dollars, because caching already removes the
    repeat views. Transforms would cost about 100 times what they save. A
    small copy costs almost nothing, but it is real work for little gain.
    For avatars, setting the picker's existing `maxWidth` from 1024 to
    512 gets most of the saving with no new mechanism. Venue photos stay
    on transforms: they are a catalogue, not per member (6 today; 5,000 of
    them would be about $25 a month).
  - **Disk cache** (`cached_network_image`). A signed URL is keyed on its
    bucket and path, plus the `transformations` claim of its token, so a
    thumbnail never stands in for an original. Storage answers
    `private, no-cache`, which would have made every view revalidate. Its
    paths are never reused, so cached entries stay valid for 30 days.
  - **Notifications** load 50 at a time, newest first, and the rest as the
    list reaches its end. The ordering and range are applied to the
    existing RPC result, so no server change is needed. The unread badge
    still comes from its own count.
  - **Friend Profile** loads covers for the three verdicts it shows, and
    All visits loads 20 rows' covers at a time as they appear.
  - **Profile** derives its Journey Stats from the Passport load it already
    makes, instead of downloading the visits and restaurants twice.
  - **Checked in the iOS simulator against production, read-only**
    (2026-10-30, signed in by the product owner):
    - Worth the Journey and Stay a Little Longer show three-star
      restaurants and three-Key hotels in World's 50 Best rank order.
    - Search, a restaurant detail page and Profile (4 places, 4 countries,
      2 friends) load.
    - Flore's card photo renders from the 512 variant.
    - The image cache's index stored a real signed avatar under
      `…/render/image/sign/profile-photos/…#height:384,width:384,resize:undefined`,
      which confirms the token claim the key reads.
    - After a relaunch, the avatar (re-signed with a new token) and the
      news image came from disk: the same cached files were touched, and
      nothing was downloaded again.
    - Not exercised: Notifications (opening it marks everything read, a
      write), Friend Profile's All visits, and venue photo upload (a
      write).
  - **Not paged, on purpose:** Passport venues and events, friends, and
    event attendance. Their totals and the "friends going" logic need every
    row.

- `20261030140000_add_get_visit_cover_photos.sql` (written as `20261030120000`, renamed before it was applied, see Fixed): one cover per visit
  (`DISTINCT ON`, `SECURITY INVOKER` so `photos_read` RLS still applies,
  `revoke ... from public, anon`), plus an index on
  `photos (visit_id, taken_at desc nulls last)`, which `photos` had none
  of. It was written and checked against a scratch PG 17. It picks the
  same cover as the old query, which postgrest-dart sends as
  `taken_at.desc.nullslast`, not Postgres' own DESC default, and anon
  cannot execute it. **Applied to production 2026-10-30**, with this build's version bump,
  at the product owner's request; the client still falls back to the old
  query on PGRST202 for any server without it.

### Fixed
- A manager's "Preview my page" no longer records a website tap on
  Restaurant/Hotel Detail. It previously did, since `isPreview` only
  gated personal state, so a manager could inflate their own venue's
  click counts.

- 2026-10-30 — Near-miss: the migration was first named `20261023210000`,
  after `claude/usage-tracking`'s `20261023200000` as briefed. A check of
  every remote branch found `claude/launch-egress` already at
  `20261030120000`, so it was renamed `20261030130000` before any commit.
  "The highest migration" has to be checked across all branches, not taken
  from a brief.

- **mantelier.app's "Nights we're watching" list is current again.** The
  three hard-coded events, from August and September 2026, were replaced
  on 2026-10-30 with the next three published, uncancelled events in
  production, read with the anon key: 9 Nov (Amsterdam), 22 Nov (Schoorl)
  and 24–25 Dec (Eijsden). The 1 Nov dinner in Aalten was left out
  because it was two days away. Names, dates and cities are exactly as
  stored. The list is still static, so it goes stale again after 9 Nov.
  On screens narrower than 480px the date now sits above the name, since
  the real names wrapped to five lines beside it.

- **New users saw "server not available" after tapping the confirmation
  link, although the account had been created and confirmed.**
  `AuthRepository.signUp()` passed no `emailRedirectTo`, so GoTrue sent the
  user to the project's Site URL after confirming. In production that was
  still Supabase's default `http://localhost:3000`. This was verified on
  2026-10-30 with a read-only probe: a GET to production's
  `/auth/v1/verify` with an invalid token returns a `303` to
  `http://localhost:3000#error=…`. The same probe with
  `redirect_to=https://mantelier.app/auth/reset-password`, which is on the
  allow-list, returns a `303` to that URL. GoTrue confirms the email
  *before* it redirects, so the account was always fine. The phone was
  sent to `localhost`, where nothing answers. `signUp()` now passes
  `https://mantelier.app/auth/confirm`. This needed the production Auth
  changes and site deploy below, both done on 2026-10-30.
  - **Near-miss:** gotrue-dart's `resend()` sends no PKCE code challenge,
    so a resent confirmation comes back with implicit-flow tokens. In PKCE
    mode, supabase_flutter ignores those tokens. Sent to the Universal
    Link, the resent link would have opened the app to a silent sign-in
    screen. Resends therefore go to the web-only `/auth/confirmed`.
  - **Near-miss:** the "Open Mantelier" buttons on the confirm and
    reset-password pages did nothing. The product owner found this while
    testing on 2026-10-30. Both linked to the page's own https URL, and
    iOS never hands a Universal Link to the app when it is tapped on its
    own domain, so the tap only reloaded the page. `reset-password.html`
    has done this since 2026-09-24, where its comment claimed the
    opposite. Both buttons now use `mantelier://` (see Added).
  - **Near-miss:** supabase_flutter reports a failed link only as an error
    on `onAuthStateChange`. AuthGate's subscription had no `onError`, so
    an expired link left a silent sign-in screen. AuthGate now shows a
    notice for the two link failures it can identify (`otp_expired`, and a
    missing PKCE verifier or flow state). It deliberately ignores every
    other stream error, such as a failed session refresh, because the
    same stream carries errors that have nothing to do with a link.
  - **Production Auth settings, for the product owner** (Dashboard →
    Authentication → URL Configuration): set **Site URL** to
    `https://mantelier.app/auth/confirm`, which also fixes 1.4.0 (17) and
    older builds because they send no redirect. Add
    `https://mantelier.app/auth/confirm` and
    `https://mantelier.app/auth/confirmed` to **Redirect URLs**. Then
    deploy `site/` (`auth/confirm.html`, `_redirects` and the updated
    `.well-known/apple-app-site-association`) to mantelier.app.
    `supabase/config.toml` lists the same redirect URLs for the local
    stack only.
  - **Done, 2026-10-30.** The product owner changed both dashboard
    settings. The `/verify` probe now redirects to
    `https://mantelier.app/auth/confirm`, and accepts `/auth/confirmed`.
    `site/` was deployed with `wrangler pages deploy … --project-name
    mantelier --branch main`. mantelier.app serves `/auth/confirm`,
    `/auth/confirmed` (through the rewrite) and the new AASA, and Apple's
    AASA CDN already has the `/auth/confirm` entry. A full sign-up on a
    device has not been run yet.

- **Near-miss: the ceremony route rendered every booklet label with
  Flutter's yellow-underlined debug text style.** A pushed route has no
  Scaffold, and therefore no `Material`, above it. The Passport tab
  inherits one, so the shared booklet widgets had never needed their own.
  The widget tests passed; it was the simulator that showed it. The
  overlay now provides its own `Material`, and a test checks the
  inherited text style. That test fails without the fix. This would recur
  for any booklet widget shown from a new route.

- **Near-miss: the stamper drew nothing on the device.** Its `CustomPaint`
  was given the Stack's own `Size` object, which trips Flutter's "size
  assigned inappropriately" layout assertion. Nothing painted, while the
  impression underneath still landed on time, so it looked like a timing
  problem. `Positioned.fill` already sizes the layer, and the argument is
  gone. A test now checks that the stamper is on screen during its run.

- 2026-10-30 — **A PNG venue photo was stored as `.jpg` with
  `image/jpeg`, and could exceed the 5 MiB limit.** The pipeline
  re-encoded every photo at full resolution, so a file that passed the
  5 MiB check could come out larger. That limit is also the bucket's own.
  `prepareVenuePhoto` now returns the bytes together with their real
  extension and content type. It caps the long edge at 2560 px and steps
  down 15% at a time while the file is still too big, never below the
  1200 px short side. Only a PNG that cannot fit even then becomes a JPEG,
  and it is labelled as one. `publish-venue-photo` copies the object, so
  the published photo keeps the right type.

- 2026-10-30 — **Near-miss: two migrations reached production out of
  filename order.** `20261030130000` (push notifications) was named after
  launch-egress's `20261030120000` but was applied first, from its own
  branch. Applied as named, a fresh replay would have run them in the
  opposite order from production. They touch no common object, but
  filename order is replay order, so the unapplied one was renamed
  `20261030140000` before it went anywhere. The push migration's header,
  already applied, still says it was named after `20261030120000`; it is
  left as it is.

- 2026-10-30 — **Merging launch-egress's notification paging with push
  notifications' `get_notifications_v4`.** Each branch rewrote
  `NotificationsRepository.getNotifications`, and git could not combine
  them. The merged version pages the result and asks for v4 first, then
  falls back through v3, v2 and v1. Two paging tests still expected v3
  first and were updated.

- 2026-10-30 — **Near-miss: Yi Long Court's website and phone were
  confirmed after the China import was applied**, so merging the data
  branch alone would never have reached production. Written as its own
  guarded correction and applied with this build (Michelin_Database
  CHANGELOG, QA-299).

### Known limits
- "Once per stamp" is per app session. Re-confirming an event that was
  already confirmed in an earlier session would show the ceremony again,
  because `confirmAttendance` returns the existing row. Neither event
  surface offers confirmation once attendance exists, so this was not
  guarded against further.
- The five call sites were not pumped in widget tests: they build their
  repositories against `Supabase.instance.client`, the same limitation as
  `add_visit_sheet_shell_test.dart`. They were checked by reading. The
  simulator check used a throwaway preview with fixture stamps rather
  than a real save, so nothing was written to production.

---

## v1.4.0 (17) — 2026-10-30

Built from `main`, after merging `claude/passport-globe` into
`release/1.4.0`. The app change is the 3D globe for My Map, plus MapTiler
tiles for the event location picker. A minor version bump, because the
globe is a visible new feature. The five MICHELIN imports below were
applied to production before this build. Ledger at the version bump: 114
migrations, local and remote in agreement.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), production against a fresh full-stack replay of
all 114 migrations, 2026-10-30:
- **The replay:** all 114 files applied with no error, giving 114 ledger
  rows.
- **`supabase db dump`, both sides:** identical apart from the same 6 blank
  lines (platform statements the CLI filters out).
- **Storage and auth, compared directly:** all 5 buckets, 13
  `storage.objects` policies, triggers and RLS on both storage tables are
  identical.
- **Expected noise:** the only extra row is the local-only
  `enforce_versioning_status_transition` trigger.
- **Before the build:**
  - `flutter analyze` was clean and all 2,595 tests passed on the merged
    tree.
  - My Map was checked in the iOS simulator against production: the globe
    spins with inertia, the visited countries are highlighted, and pins
    cluster.
  - The build's `.env` carries `MAPTILER_KEY`.

### Added
- 2026-10-30 — Catalogue: five MICHELIN imports, applied to production.
  None needs an app change; build 1.3.0 (16) pages past PostgREST's
  1000-row cap, so it shows them in full. Details are in the
  Michelin_Database CHANGELOG.
  - **Migrations:** `20261023150000` (CN), `20261023160000` (US/CA/MX,
    adds the `countries` row for Canada), `20261023170000` (HK/MO/TW),
    `20261023180000` (CH/AT/Nordics, adds the `countries` row for Iceland)
    and `20261023190000` (FR Key hotel towns). All five went in one plain
    `supabase db push --linked`, in filename order.
  - **Ledger:** 109 → 114/114, local and remote in agreement.
  - **Data:** one guarded file per import, applied in the same order, then
    Monaco's Key hotel file. None aborted.
  - **Totals:** the catalogue now holds 3,439 starred restaurants, 1,830
    hotels and 317 hotel links.
  - **Not filled:** none of the new rows has a Google Place ID (QA-289,
    QA-300, QA-350 and the CH/AT/Nordic equivalent).
  - **Schema diff:** covered by this release's version-bump diff above.

### Changed
- **My Map is now a 3D globe.** The map behind Passport's top-right corner
  was a flat `flutter_map` view. It is now a globe drawn in Flutter
  (`lib/features/map/globe/`). It shows the same places as before (visited
  restaurants, hotel stays, events with confirmed attendance) with the same
  All / Restaurants / Hotels / Events filters, and a pin tap still opens
  the preview sheet that leads to the venue or event detail.
  - Drag spins it with inertia, and pinch zooms from the whole world down
    to about 250 km across.
  - It turns slowly while idle. Any touch stops it, and it starts again
    after 12 seconds untouched, but only when zoomed out. Reduced motion
    turns it off.
  - Tapping a pin flies the globe to it, then opens the preview sheet.
  - Pins within a finger's width of each other merge into a numbered
    marker. Tapping it flies in until they separate. When zooming can't
    separate them (one address, or one city at maximum zoom), it opens a
    short list of those places, and each one opens its preview sheet.
  - Countries with at least one pin under the current filter are drawn in
    full ivory and the rest are muted. This keys on the stored
    `country_code`, never on the coordinate. All 59 codes in production
    `countries` exist in the outline data (checked 2026-10-30).
  - The first view shows the whole globe turned towards the user's places.
    Choosing a filter flies in to frame them.
- **No map tiles, no API key, works offline.** The outlines are Natural
  Earth 1:50m countries (public domain, v5.1.2), simplified and bundled as
  `assets/globe/countries.bin` (212 KB) by
  `scripts/build_globe_outlines.py`. My Map no longer requests tiles from
  `tile.openstreetmap.org`. OpenStreetMap's tile usage policy doesn't allow
  a published app to load its tiles directly at volume, so this also
  removes a compliance risk. `flutter_map` stays as a dependency because
  the event location picker still uses it.
- **The event location picker now uses MapTiler tiles.** It was the last
  screen loading tiles straight from `tile.openstreetmap.org`, and it showed
  none of the credit those tiles require. It keeps `flutter_map` and works
  exactly as before (tap to drop the pin, "Use this location"), now with
  MapTiler's Streets map (`streets-v2`, sharp tiles on high-density
  screens) and the required "© MapTiler © OpenStreetMap contributors"
  credit, each name linking to its copyright page.
  - The key is a MapTiler client key, read from `MAPTILER_KEY` in `.env`
    (`MapTilerConfig`, `lib/core/maps/`). It is public by design, like the
    anon key. On MapTiler's free plan a copied key can only use up the
    monthly allowance, after which tiles stop: there is no bill.
  - With no key, the picker says the map can't be shown and offers no pin.
    It never falls back to OpenStreetMap's servers. **`MAPTILER_KEY` must
    be in the `.env` of whatever build ships this**, or managers can't set
    an event location on the map.
  - The key is restricted on MapTiler's side to the user-agent the picker
    sends, `flutter_map (app.mantelier)` (set by `userAgentPackageName`),
    with no HTTP origins listed, since a native app sends none. This is a
    deterrent, not real security: the header is easy to copy. Checked
    2026-10-30: a tile request with that user-agent returns 200, the same
    request as `curl` returns 403.
  - Checked in the iOS simulator through a throwaway entry point that opens
    the picker directly, since the test account manages no venue: street
    tiles of Amsterdam load sharp, with the credit visible.

### Fixed
- **Near-miss: a merge script committed conflict markers.** While merging
  the import branches, a helper script checked that each branch only
  appended rows to `qa_issues.csv`. When that check failed for one branch
  it raised, but the shell carried on, staged the file with conflict
  markers still in it, and committed the merge. It was caught before
  anything was pushed, and the file was rebuilt from the branch's own
  appended rows.
  - **Why it would recur:** a script that raises doesn't stop the commands
    after it unless the shell is told to, so any merge helper should stop
    on its first error.
  - **Also found:** the CH/AT/Nordic branch cited QA-360–374 in its README
    but had not added those rows to `qa_issues.csv`. That branch added them
    afterwards (b566df8), and they are carried here.

---

## v1.3.0 (16) — 2026-10-29

Built from `main`, after merging `release/1.3.0`, `data/de-it-2026`, and the
two data branches `claude/kind-rubin-d65c44` (Key hotel contacts) and
`claude/stoic-austin-e5e924` (UK and Ireland). This is 1.3.0 (15) plus two
app changes: the 1000-row catalogue fix and "Invite friends" on Trip Detail.

It goes out alongside three catalogue imports, all applied to production
before this build:
- MICHELIN Germany and Italy 2026;
- MICHELIN UK and Ireland 2026;
- the contact fields for Key hotels in ten countries.

They added two migrations (`20261023130000`, `20261023140000`), so the
ledger at the version bump is 109 migrations, local and remote in
agreement. The data is live on 14 and 15 too, but only this build shows
past the first 1000 places, and the catalogue now holds 2,611 starred
restaurants.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), production against a fresh full-stack replay of
all 109 migrations, 2026-10-29, after the UK and Ireland migration was
applied:
- **The replay:** all 109 files applied with no error, giving 109 ledger
  rows.
- **`supabase db dump`, both sides:** identical apart from the same 6 blank
  lines (platform statements the CLI filters out).
- **Storage and auth, compared directly:** all 5 buckets, 13
  `storage.objects` policies, triggers and RLS on both storage tables are
  identical.
- **Expected noise:** the only extra row is the local-only
  `enforce_versioning_status_transition` trigger.
- **Earlier run:** the same diff on 108 migrations, before the UK and
  Ireland migration, was equally clean.
- **Before the build:** `flutter analyze` was clean and all 2,572 tests
  passed on the merged tree.

### Added
- 2026-10-29 — Catalogue: MICHELIN United Kingdom and Ireland 2026.
  - **Migration:** `20261023140000_add_gb_ie_2026_star_and_key_cities`
    adds the `countries` row for Ireland (`IE`, `{Europe/Dublin}`), then
    132 GB and 24 IE towns. Applied with plain `supabase db push --linked`.
  - **Ledger:** 108 → 109/109, local and remote in agreement.
  - **Data:** then `michelin_gb_ie_2026/prepared_gb_ie_stars_2026.sql`.
    It adds 214 restaurants and 139 Key hotels, with 39 hotel links.
  - **Not filled:** the new rows have no Google Place IDs yet (QA-280).
  - **Details:** in the Michelin_Database CHANGELOG.
- 2026-10-29 — Catalogue: phone, website and MICHELIN link for Key hotels
  in ES, IT, DE, JP, AT, CH, BE, HU, PL and HR.
  - **Files:** ten fill-only data files in `michelin_key_hotel_contacts/`.
    No migration.
  - **Result:** all 646 Key hotels in those countries now have a MICHELIN
    link; 29 phones and 20 websites are still blank.
- 2026-10-29 — Catalogue: MICHELIN Germany 2026 and Italy 2026.
  - **Migration:** `20261023130000_add_de_it_2026_star_cities` (330 DE/IT
    towns), applied with plain `supabase db push --linked`.
  - **Ledger:** 107 → 108/108, local and remote in agreement.
  - **Data:** then `michelin_de_it/prepared_de_it_stars_2026.sql` and
    `prepared_aqua_closure.sql`. Details are in the Michelin_Database
    CHANGELOG.
  - **No app change** is needed to show the new rows. However, the
    catalogue now holds 2,397 starred restaurants, so builds without the
    row-cap fix below (14 and 15) still show only the first 1000 in Guides.

### Changed
- Trip Detail: a trip with nobody else on it or invited now shows
  "Invite friends" (with an add-person icon) where it said "Just you so
  far", and the ⋯ menu item reads "Invite friends" until someone else is
  on the trip. On a real phone the old line didn't read as the way to
  invite, so the feature went unfound.

### Fixed
- **Guides' MICHELIN catalogue said "1000 places" while production holds
  1,797 starred restaurants.**
  - **Cause:** PostgREST returns at most `max_rows` (1000) rows per
    request and says nothing when it truncates. `RestaurantRepository.search`
    read the whole catalogue in one request, so it stopped at row 1000
    once the Spain and Belgium imports took the catalogue past 1000.
  - **Fix:** every unbounded catalogue read now pages through
    `fetchAllRows`, 1000 at a time, with `id` as a unique last sort key so
    pages can't skip or repeat rows. That covers `search`, `getAll`,
    `searchInPlaces` and `getCountries` on both repositories.
  - **Hidden side effect:** the country pickers had the same bug. They
    read one `country_code` per row, so any country whose rows fell
    after row 1000 dropped out of the picker.
  - **Hotels:** 811 rows, under the cap for now. They are paged the same
    way before Germany and Italy push them closer.
  - **Verified:** on the simulator against production, the catalogue shows
    "1797 places". `test/fetch_all_rows_test.dart` runs against a fake
    server that caps at 1000 like PostgREST; its country test fails
    without the fix. Analyze clean, 2,572 tests pass.
  - **Why it would recur:** any new query over the catalogue that skips
    `fetchAllRows` works in testing and breaks silently once the table
    passes 1000 rows.

---

## v1.3.0 (15) — 2026-10-29

Built from `release/1.3.0`: 1.3.0 (14) plus one app fix. No database change;
the ledger is still 107 migrations, local and remote in agreement. No
migration was added since (14)'s schema diff, so that diff still stands.

### Fixed
- **Splitting a trip into destinations could be refused with "Each
  destination's dates must fall within the trip".** Create Trip's default
  dates kept the current time of day (`now + 30 days`), and the
  destination check compared full timestamps. A destination lining up with
  a default trip date therefore counted as outside the trip. Dates in the
  sheet are now calendar days and compared by day. If a destination really
  is outside the trip, the message names it and both date ranges. A
  database refusal shows the database's own text. Reported on 1.3.0 (14)
  with a 10 Nov – 1 Dec trip split in two. Those exact steps weren't
  reproduced; the failing path is covered in
  `test/create_trip_leg_dates_test.dart`. (Cherry-picked from
  `feature/trips-redesign`, `8ae87c5`.)

---

## v1.3.0 (14) — 2026-10-29

Built from `release/1.3.0`. Every database change below was applied to
production before this build, so the build only adds the screens that use
them. Installed 1.2.0 (13) builds keep working against the same database:
the trips migration keeps `planned_trips.country_code`/`city` in step for
them, and the Selection and 50 Best columns are additions they don't read.
Ledger at the version bump: 107 migrations, local and remote in agreement.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), production against a fresh full-stack replay of
all 107 migrations, 2026-10-29:
- **The replay:** all 107 files applied with no error, giving 107 ledger
  rows.
- **`supabase db dump`, both sides:** identical apart from 6 blank lines,
  the platform statements the CLI filters out.
- **Storage and auth, compared directly:** all 5 buckets, 13
  `storage.objects` policies, 8 triggers and RLS on both storage tables
  are identical.
- **Expected noise:** the one extra local trigger,
  `enforce_versioning_status_transition`, comes from the newer local
  storage service, not from drift.
- **Before the bump:** `flutter analyze` was clean and all 2,560 tests
  passed, on `main` after merging `feature/trips-redesign` and
  `feature/editorial-selection`.

**In this release, for testers:**
- **Trips, restyled and multi-destination.**
  - **Destinations:** a trip can cover several countries and cities, each
    leg with its own stays, dining and events.
  - **Shared trips:** invite friends onto a trip.
  - **Pickers:** "Add stay" and "Add restaurant" offer only venues in that
    leg's destination.
- **Mantelier Selection.** Our own picks, as "Mantelier's latest" on
  Explore and a Selection guide on Guides. Tacite and Petit Péché are the
  first two.
- **Guide links.**
  - **World's 50 Best:** a "50 Best" link to the venue's own page.
  - **Gault&Millau:** the restaurant's awards and a link to its page.
  - **Award History:** shows MICHELIN, World's 50 Best and Gault&Millau
    side by side.
- **Catalogue:**
  - MICHELIN Spain 2026 (296 starred), Belgium & Luxembourg 2026 and
    Monaco;
  - more World's 50 Best history, including 51–100 ranks;
  - QA fixes: Kjolle's location, the Plaza Athénée rename and Peru hotel
    phones.

### Added

- 2026-10-28 — The editorial Selection ("Mantelier Selection"), a fourth
  way into the catalogue next to a MICHELIN star, World's 50 Best and the
  hall of fame, decided by the product owner so restaurants we choose
  ourselves can be listed without an award. **Applied to production
  2026-10-28**, with Tacite (`rest_1840`) and Petit Péché (`rest_1841`),
  Amsterdam, as its first two entries.
  - Verified in production after the apply: ledger row present; the check
    constraint lists all six values; RLS on `editorial_selections`; `anon`
    can read but not write, `authenticated` can't write. Both restaurants
    inserted in one statement (`prepared_insert.sql` step 1), and
    `restaurants_full` returns both: Amsterdam, NL, `michelin_stars` NULL,
    `open`. Google Place IDs left NULL until found.
  - Checked on the simulator against production: "Mantelier's latest"
    below What's On with both restaurants; "Mantelier Selection" first on
    Guides, opening a two-restaurant catalogue; Tacite's detail page with
    no empty star row. The Explore "Collections" line now names the
    Selection first.
  - **`20261023120000_add_editorial_selection.sql`:** widens
    `restaurants.inclusion_reason` with `editorial_selection`, and adds
    `public.editorial_selections` (one row per entry, `removed_on` instead
    of deleting, at most one current entry per restaurant). Public read,
    select-only grant to `anon`/`authenticated`, no client write. Replayed
    on a throwaway local Postgres 17 against a stub `restaurants` table:
    the constraint, the one-current-entry index, the date check and the
    grants behave as intended; not replayed on the full Supabase stack.
  - First two entries prepared in
    `supabase/data/enrichment/editorial_selection/`: Tacite and Petit
    Péché, Amsterdam. Google Place IDs still to be found before apply.
  - Scope rule updated in `DATABASE_ARCHITECTURE.md`, `START_HERE.md` and
    `CLAUDE.md`. The product owner then dropped the restriction outright
    (2026-10-28: the catalogue is no longer limited to MICHELIN, World's 50
    Best and Gault&Millau restaurants); `CLAUDE.md` now says so.
  - Renumbered to `20261023120000` before apply: `20261019140000`,
    `20261019150000`, `20261021120000` and `20261022120000` were applied in
    between. Re-tested on a full local replay of production's exact
    migration set, seeded with restaurants carrying every
    `inclusion_reason` value in use: the constraint accepts every existing
    row, the prepared insert gives `rest_1840` Tacite and `rest_1841`
    Petit Péché, and `restaurants_full` shows both.
  - **App:** "Mantelier's latest" on Explore, directly below What's On (the
    eight newest Selection restaurants), and a "Mantelier Selection" family
    on Guides above MICHELIN, opening a catalogue of every Selection
    restaurant with on-device search and a country filter. The label is
    forest green, never gold; a starred Selection restaurant still shows
    its stars. Reads `editorial_selections` (`removed_on is null`), never
    `inclusion_reason`, and leaves the Selection out when the table doesn't
    exist yet.
- 2026-10-28 — Catalogue: MICHELIN Spain 2026 and Belgium & Luxembourg 2026.
  - **Migrations:** `20261019140000_add_es_2026_star_cities` (123 ES towns)
    and `20261019150000_add_be_2026_star_cities` (7 BE cities).
  - **Applied 2026-10-28,** after the v1.2.0 (13) build, so they are
    recorded here rather than in that section. Both went out in one
    `supabase db push --linked`, Spain sorting first; the ledger went from
    102 to 104/104, with local and remote in agreement. The data files
    (`michelin_es_stars/`, `michelin_be_lu_stars_2026/` and the Belgian
    Place IDs) were then run. Details are in the Michelin_Database CHANGELOG.
  - **No app change:** installed builds read the new rows as they are.

- Restaurant Detail shows the latest Gault&Millau award as a hero badge
  and links to the restaurant's own Gault&Millau page from the utility
  row. Award History gains a Gault&Millau section beside MICHELIN and
  World's 50 Best. App only, no schema change. A plan for World's 50 Best
  page links (no URL is stored yet) is in
  `docs/Architecture/GUIDE_SOURCE_LINKS_PLAN.md`.
- 2026-10-28 — World's 50 Best links. Restaurant and Hotel Detail get a
  "50 Best" action that opens the venue's own the50.com page.
  - **Migration:** `20261021120000_add_worlds_50_best_urls` adds
    `worlds_50_best_url` to `restaurants`/`hotels` and appends it to both
    `_full` views.
  - **Applied 2026-10-28,** after the v1.2.0 (13) build. Ledger 104 → 105,
    local and remote in agreement. Then
    `guide_source_links/apply_guide_source_links.sql` filled 113
    restaurant and 123 hotel URLs, plus the Gault&Millau fixes below.
  - **Order matters:** a build carrying the new column lists must not ship
    to a database without the migration. The migration is live, so any
    build from here on is safe.
  - **Not replay-tested:** no Docker on this machine. The view columns
    were checked against production instead.
- **Multi-destination trips.** Create/Edit Trip holds a list of destinations:
  a catalogue country, optionally narrowed to a catalogue city (new city
  picker, by `cities.id`), with Arrive/Leave dates required once there's more
  than one. Saved atomically through `save_trip_destinations`.
- **Trip Detail by leg.** A multi-destination trip shows one section per
  leg with its own stays and dining, and an "Elsewhere" section for plans
  outside every destination. A leg's "Add stay"/"Add" pickers are scoped to
  that leg (city id or country code), and new plans default to its dates.
- **Events per leg** (decision 2). Events are fetched for every destination
  country and matched on each leg's own dates and country, in Trip Detail,
  on the featured trip card and in discovery ranking's trip signal, which now
  names the matching leg's city.
- **Shared trips.** A "Travelling with" row and sheet on Trip Detail.
  Any member invites their own friends; the owner removes anyone; whoever
  sent a pending invite can withdraw it; members can leave. Other members'
  plans show read-only with "Added by …". Open invitations appear at the top
  of Trips and in Notifications (Join trip / Decline), read through
  `get_notifications_v3`.
- Catalogue venues now carry `city_id` (`Restaurant.cityId`/`Hotel.cityId`).
  The scoped `searchInPlaces` sorts A→Z.
- **Works before the migration too.** Against a server without
  20261022120000, Trips behaves exactly as the single-
  destination, owner-only build: the repository falls back on PostgREST's
  "not found" errors and hides destinations and sharing. Verified against
  production on the simulator.
- Verified end to end on the simulator against a local stack with the
  migration (`docs/Engineering/checks/trips_local_fixtures.sql`: local-only
  test accounts and fake venues). Checked: accept an invitation, create a
  two-leg trip with a city, legs, Elsewhere, per-leg events (an Italian
  event during the French dates correctly excluded), the leg-scoped picker,
  another member's read-only plan, the members sheet, and Edit pre-fill.

### Changed

- **Trips restyled** (Passport → Trips, Trip Detail, Create/Edit Trip, the
  venue pickers). The sections follow Explore's header pattern, and planned
  stays and visits are now the same ivory photo cards Passport uses
  (`CsPlaceCard` with the venue's card photo). Trip Detail gets a display-scale
  header with the destination and a pull-quote for notes. Dialogs, action
  sheets and snackbars are shared across Trips (`trip_chrome.dart`). Gold
  appears only on stars and Keys: removed from the Add/Change actions, the
  focus underline, spinners and the forest-green snackbars.
- **Pickers scoped to the trip's destination.** "Add stay"/"Add restaurant"
  offer only venues in the trip's own country, filtered server-side on
  `country_code` (never a name, never `property_name`). In Create Trip they
  stay disabled until a destination is chosen, and changing the destination
  drops picks from another country.
- A stay's date eyebrow uses the shortest unambiguous range
  ("27–30 Nov 2026") so it fits on one line; Trip Detail's start label
  ("IN 30 DAYS") is uppercase like the other eyebrows.
- `CsPlaceCard` gains an optional `onLongPress` (null by default, so
  existing cards are unchanged).

### Database

- **Applied 2026-10-28: `20261022120000_add_trip_destinations_and_members.sql`.**
  Several destinations per trip (`planned_trip_destinations`: a catalogue
  country plus an optional catalogue city, with leg dates required once
  there's more than one) and shared trips (`planned_trip_members`, plus
  invite/respond/leave/remove RPCs). Any member can invite their own
  friends. Unfriending or blocking removes the other person from your trips
  that haven't ended yet; past trips are untouched.
  Installed 1.2.0 builds keep working: `planned_trips.country_code`/`city`
  stay in step with the first destination, and they never see shared trips
  or the new notification types (`get_notifications_v3`/`_count_v3` are the
  only readers that include them).
  A plan can now only be attached to a trip you're on; before, any trip id
  was accepted.
  Verified in production after the apply:
  - ledger row present; both tables exist with RLS on;
  - all 5 existing trips have a first destination; the 16 planned venues are untouched;
  - anon can execute none of the 16 new functions;
  - the 8 client RPCs are callable by `authenticated`, the internal helpers are not;
  - all 7 triggers are present.
  `supabase migration list --linked` agrees, 106/106. That's measured with
  main and `feature/guide-sources`' applied `20261021120000`; this branch
  alone lacks those three files until it's merged.
  Checks: `docs/Engineering/checks/trip_destinations_and_members_checks.sql`,
  44/44 on a fresh replay of production's exact migration set, and again on
  a replay seeded with five pre-existing trips.
  Plan: `docs/Architecture/TRIPS_MULTI_DESTINATION_AND_SHARING_PLAN.md`.

### Fixed

- 2026-10-28 — Near-miss, caught before anything was applied. The
  Belgian update had picked `rest_1405`–`1417` for its new restaurants
  while France 2026 took the same codes on production. Its Place ID file
  checked only that each code existed, so it would have written Belgian
  Google records onto 13 French starred restaurants (Paul Bocuse among
  them).
  - **Renumbering:** Belgium was renumbered to `rest_1827`–`1839`.
  - **New guard:** every prepared Place ID file, and the Spanish file,
    now stops unless each code is the restaurant it was researched for,
    identified by its MICHELIN page.
  - **Why it would recur:** codes are picked as "the next free one" on a
    branch, while other branches pick from the same range. Only an
    identity check at apply time catches a code that someone else has
    taken since.
  - **Checked after the apply:** `rest_1405`–`1417` are still 13 French
    rows.

- Near-miss: 8 `gault_millau_awards.gault_millau_url` values in production
  are the import's `"not found"` placeholder text, not NULL. Linking the
  column directly would have opened a broken URL. The app now links only
  absolute http(s) values (`GaultMillauAward.profileUrl`). The data was
  then corrected on 2026-10-28 (QA-244): placeholders to NULL, 7 real
  pages filled.

- **"Change hotel" deleted every stay on the trip.** Trip Detail assumed one
  hotel per trip, but `planned_venues` allows several, and a second stay
  planned from the venue's own Plan sheet was silently removed. "Add stay"
  now only adds; each stay is removed on its own.
- **Countries listed Z→A in Create Trip, and the pickers listed venues Z→A.**
  postgrest-dart's `.order()` defaults to descending: `loadAllCountries`
  now passes `ascending: true`, and the pickers sort by name. The shared
  `RestaurantRepository.search`/`HotelRepository.search` still order
  `name` descending for every other caller (left alone here, logged as a
  follow-up), the same trap their own comment already warns about.

- **Migration filename collision, caught before apply.** This migration was
  written as `20261021120000`, but `feature/guide-sources` independently took
  the same version (`add_worlds_50_best_urls`) and applied it first; the
  ledger keys on the version alone. Renamed to `20261022120000` before it
  ever ran. It would recur whenever two branches pick "the next" timestamp
  without checking the remote ledger and every branch first.
- **First production apply failed and rolled back; no data or schema
  changed.** The backfill (one destination per existing trip) ran before
  the RLS section, so each inserted row queued a deferred date-check trigger,
  and Postgres refuses `ALTER TABLE … enable row level security` on a table
  with pending trigger events (SQLSTATE 55006). Local replays had passed
  because they had no trips to backfill; production had 5.
  Rollback verified in production: no new tables, functions or triggers;
  no ledger row; the `planned_trips` policy unchanged. Fixed by moving the
  backfill to the end of the migration, then re-tested on a replay seeded
  with five trips before re-applying. The lesson: a local replay with empty
  user tables doesn't exercise a migration's backfill path. Seed
  representative rows before applying anything that backfills.

---

## v1.2.0 (13) — 2026-10-28

Built from `release/1.2.0`. Every database change below was applied to
production before this build, so the build only adds the screens that use
them; installed 1.1.0 (12) builds keep working against the same database.
Ledger at the version bump: 102 migrations, local and remote in agreement.

**Schema diff at the version bump** (CLAUDE.md; method in
`NEW_MACHINE_SETUP.md` §4), production against a fresh full-stack replay of
all 102 migrations, 2026-10-28:
- `supabase db dump`, both sides: identical apart from 6 blank lines, the
  platform statements the CLI filters out.
- Storage and auth, compared directly: all 5 buckets, 13 `storage.objects`
  policies, 8 triggers and RLS on both storage tables identical. The one
  extra local trigger, `enforce_versioning_status_transition`, comes from
  the newer local storage service: expected noise, not drift.

**In this release, for testers:**
- **Venue events.** A venue's managers create, edit and cancel their own
  events from My venues → a venue → Events. New events are reviewed first;
  edits to a live event go live straight away and are recorded for the
  admins.
- **A landing page per managed venue** with Profile, Photos and Events.
- **In-app review for admins**: claims, about texts, photos, events and
  changes to live events, with a real preview.
- **Photo framing and a separate card photo** for venue managers.
- **Friend requests** have their own Requests tab.
- **Catalogue:** MICHELIN Netherlands 2026, France 2026 (652 starred),
  Peru's 15 Key hotels, the completed World's 50 Best lists, phone numbers
  and Google Place IDs.
- **Minimum iOS raised to 15.0.**

### Added

- 2026-10-28 — MICHELIN France 2026 and Peru catalogue data, with two
  migrations. Data details and QA ids are in the Michelin_Database
  CHANGELOG.
  - **Migrations:** `20261019120000_add_fr_2026_star_cities` (82 FR
    cities) and `20261019130000_add_pe_key_hotel_cities` (5 PE cities),
    only `public.cities` rows. Ledger 100 → 102.
  - **Data files** (`supabase/data/enrichment/APPLY_FR_PE_2026.md`):
    - France: 14 star corrections, 410 MICHELIN URLs, 173 new starred
      restaurants and 533 phones. France is now 652 starred: 30 / 80 / 542.
    - Peru: 14 Key hotels (Peru now 15: 1 / 4 / 10), Palacio Nazarenas'
      Key row, and Central and Mil's World's 50 Best history.
  - **Checked before and after:** every pre-write check was rerun read-only
    against production with the files' own data first; afterwards the
    counts, award rows and `_full` views were verified on production.
  - **Applied 2026-10-28.** No app code changed.

- 2026-10-28 — Venue events, phase 3: the app. It reads only the
  `20261018130000` RPCs; none of it works until that migration is
  applied.
  - **Events screen** (My venues → a venue → Events): every event the
    venue hosts, from `get_venue_events`, so every active manager sees
    the same list.
    - It groups them as awaiting review, not approved (with the
      reviewer's note), live, past and cancelled.
    - "Create an event" opens the form, and tapping an event edits it.
    - The landing page's summary counts upcoming, awaiting review and
      not approved.
  - **The event form** (`VenueEventFormScreen`):
    - name, description, one of the 7 V1 types, and tags from
      `event_tags`;
    - a date, an optional end date, an optional start time, and an end
      time only once there is a start. A time left out is sent as
      nothing and shown as "not given", never guessed;
    - "At {venue}", where the server copies the venue's verified
      location, or a place, city, country and a map pin
      (`PickEventLocationScreen`, OpenStreetMap);
    - the timezone comes from the country, and a country with several
      zones is asked;
    - ticket link, admission type and admission note.

    The form checks the server's own rules first: the window up to one
    year ahead, with "today" in the event's timezone; an end before the
    start on one day; https only. A refusal from the server is shown in
    its own words. A live event says "changes go live straight away", and
    a rejected one shows the note and "Save and resubmit". Cancelling
    asks for confirmation first.
  - **Review:** the queue gains EVENTS and CHANGES TO LIVE EVENTS, listed
    by event name. `ReviewEventScreen` handles both:
    - **a submitted event** shows its details as entered and "Preview
      the event page", which opens the real `EventDetailScreen`. The
      admin chooses Approve and publish, or Reject with a note;
    - **a change to a live event** shows each changed field, old → new,
      with a value left empty shown as "not given". The admin chooses
      Mark as seen, or Take offline with a note.
  - **Notifications:**
    - `event_approved` opens the event's page, and `event_rejected` shows
      the note;
    - the list and the unread count read the `_v2` functions, falling
      back to the old ones while a server doesn't have `_v2` yet;
    - **a type this build doesn't know is skipped** (`tryFromRow`), no
      longer a reason the whole list fails to load. The next new type
      can't empty the screen again.
  - **Event times:** venues may submit date-only or start-only events.
    This was decided by the product owner on 2026-10-28, over the time
    audit's earlier rule that host events need both times. The audit's
    "Host-Created Events" section is marked superseded in place, and
    `satisfiesHostCreatedEventTimeRequirement` stays unused with a note
    saying why.
  - **Tests:** 20 new; the existing venue tests now run against the new
    repository. 2,511 tests pass and analyze is clean.

    **Not tried on the simulator:** the screens need the phase 3
    migrations, which aren't on production yet.

- 2026-10-28 — Venue events, phase 3 of
  `docs/Architecture/VENUE_EVENTS_AND_ADMIN_REVIEW_PLAN.md`: the database
  half. The design and the six decisions taken are in
  `docs/Architecture/VENUE_EVENTS_PHASE_3_DESIGN.md`. There are two
  migrations; no app code changes yet.
  - **`20261018120000_add_country_timezones`:**
    - adds `countries.timezones`, every IANA zone for each country
      (tzdata 2025b `zone.tab`; QA-226, see the Michelin_Database
      CHANGELOG);
    - with one zone, the event form uses it as the default; with
      several, the form asks.
  - **`20261018130000_add_venue_event_submission`, what a venue calls:**
    - venues write events only through `submit_venue_event`,
      `update_venue_event` and `cancel_venue_event`, and read their own
      with `get_venue_events`;
    - the rights are those of any active manager of a host venue, not
      "whoever submitted it";
    - submitting creates the event as `submitted`, with its host link and
      tags, in one transaction;
    - editing a rejected event resubmits it;
    - editing a live event keeps it live and records the change in
      `event_edits`; an unchanged save records nothing;
    - "held at the venue" copies the venue's own verified location.
  - **Same migration, the rules:** one validation function serves both
    submit and update:
    - the 7 V1 types, and only tags that exist;
    - start and end dates from today up to one year ahead, with "today"
      in the event's own timezone;
    - an end time only with a start time, and on a single day the end
      after the start (00:00 means the end of that day);
    - coordinates, and a timezone from the event country's own list;
    - `start_at`/`end_at` are set only from a known time, never invented.
  - **Same migration, what an admin calls:**
    - `admin_approve_event`, and `admin_reject_event`, which needs a note
      and also takes a live event offline;
    - `admin_mark_event_edit_seen`;
    - each sends `event_approved`/`event_rejected` to the submitter;
    - `get_review_queue()` gains the kinds `venue_event` and
      `venue_event_edit`; installed builds skip kinds they don't know;
    - admins can read events that aren't published yet, for the review
      preview;
    - `events` gains `submitted_at`, `reviewed_at`, `reviewed_by` and
      `review_note`.
  - **Same migration, policies dropped:** the loose write policies on
    `events` and its link tables, all keyed on `submitted_by`. They were
    an open insert and update with no window or field checks, plus the
    unused participant-link policies. Nothing wrote through them:
    production's 28 events have no `submitted_by`, and every app query on
    these tables is a read (checked 2026-10-28).
  - **Notifications for the new build:** `get_notifications_v2()` and
    `get_unread_notification_count_v2()` include the event types (see
    Fixed for why the old functions hide them).
  - **Proof:** on a local stack, all 100 migrations replayed from empty,
    and a 53-check scenario passes:
    - permissions: non-managers, revoked managers, members and anon are
      refused;
    - each form rule, including a timezone edge (Auckland's "today");
    - unknown times stay null;
    - "held at the venue" ignores the location the app sent;
    - resubmit, edit history and cancel;
    - admin approve and reject with their notifications, and both new
      queue kinds;
    - direct table writes are refused, even for an admin.

    Every new `SECURITY DEFINER` function is closed to anon and PUBLIC,
    checked with `has_function_privilege`. The internal helpers are
    closed to `authenticated` too. The old `get_notifications()` result
    type is identical to production's.
  - **`notify-venue-submission` understands `events`.** The submitter
    comes from `submitted_by`, and the host venue is looked up like any
    other submission. The email gives the name, type, date, location,
    ticket link and the description verbatim. It shows only the times the
    venue gave: "Sat, 14 Nov 2026 (no time given)", "from 19:30", or a
    range, plus the event's timezone. The calendar date is never shifted.
    A previously reviewed event is marked "Event resubmitted". 9 new
    tests; all 29 pass.
  - **Applied and deployed 2026-10-28**, from `feature/venue-events`:
    - **Checked first** (read-only): production still had the 58
      countries the migration covers, all 6 tag ids, and 28 events with
      none written from the app.
    - **Migrations:** plain `supabase db push --linked`, ledger 98 →
      100/100, local and remote in agreement.
    - **Verified on production** (read-only):
      - every country has its zones (44 with one);
      - still 6 tags and 28 published events, and no `event_edits`;
      - no write policy left on `events` or its link tables, and the
        four admin read policies are in place;
      - no new function is executable by anon or PUBLIC, and the
        internal helpers aren't executable by `authenticated`;
      - `get_notifications()`'s result type is unchanged.
    - **Compared with a fresh local replay:** 39 objects identical. That
      covers every new or changed function with its grants, the new
      table and columns, the countries' zones and the tags, the three
      constraints, and every policy on the events tables.
    - **Edge Function:** `notify-venue-submission` deployed (version 4 →
      5, `verify_jwt` still off). A missing or wrong secret gets 401, so
      the smoke test sent no email.
    - The phase 3 build is on the same branch and not yet released.
    - **Tried on the simulator** against production, signed in as the
      test manager `@test` (Flore):
      - the landing page shows "1 upcoming";
      - Events lists Flore's events, grouped as live and past;
      - "Create an event" loads the 6 tags and "Times are in
        Europe/Amsterdam.";
      - a date-only event, "TEST please ignore", was submitted at Flore.
        Production stored it as `submitted`, with `start_at`/`end_at`
        and `start_time` null, Flore's own address and coordinates, and
        a host link with `is_venue`. The admin email call returned 200;
      - the event showed under Awaiting review, and reopened in the
        form with nothing guessed;
      - cancelling it asked for confirmation first; it is now
        `cancelled` and no longer in the review queue.

      The test event stays in `events` as a cancelled row.
    - **Admin side, signed in as `@kylan`:**
      - a second test event, "TEST review please ignore", was submitted
        as `@test`;
      - Review showed it under EVENTS · 1;
      - the review screen showed its details;
      - "Preview the event page" opened the real event page of the
        unpublished event;
      - Reject with a note stored `rejected`, the note, `@kylan` as
        reviewer, and an `event_rejected` notification to `@test`.

      This found the two bugs under Fixed.
    - **Back as `@test`, with the fixes in:**
      - Explore doesn't show the rejected event;
      - the Notifications badge counted 1 (through `_v2`);
      - the list showed '"TEST review please ignore" at Flore was not
        approved.' with the note, alongside every older notification;
      - Flore's landing page read "1 upcoming · 1 not approved";
      - Events listed it under NOT APPROVED with the note;
      - the form opened with "Saving your changes sends it back for
        review." (closed without saving).

      Still not tried: approving, a live edit, and the map pin.

- 2026-10-28 — A landing page per managed venue, phase 2 of
  `docs/Architecture/VENUE_EVENTS_AND_ADMIN_REVIEW_PLAN.md`. My Venues
  used to open one long screen with the about text and every photo
  control on it. Now:
  - **The landing page** (`VenueManagementScreen`) shows the venue's
    name with its card photo (card crop), then three rows, each with a
    one-line summary: **Profile** ("Published", "Awaiting review", "Not
    approved", "Nothing published yet"), **Photos** ("3 photos · 1
    awaiting review") and **Events** ("2 upcoming"). Preview my page and
    the contact line stay here. Coming back from any section reloads all
    three summaries. A failed lookup only blanks its own summary; the row
    still opens.
  - **Profile** (`VenueProfileScreen`) and **Photos**
    (`VenuePhotosScreen`) are the two halves of the old screen, moved
    unchanged. Nothing was removed.
  - **Events** (`VenueEventsScreen`) is new and read-only for now: the
    upcoming events the venue hosts, the same list its public page shows
    (`loadHostedEventsFor*`). Creating and editing events is phase 3, and
    deliberately has no placeholder button here.
  - Private chefs get the same page.
  - **App only:** no migration, nothing new read from the database.
  - **Tests:** the existing tests now run against the screen each one
    covers. New tests cover the landing page (summaries, card photo,
    failure isolation, navigation, reload on return, private chefs, no
    verified-data fields) and the Events screen.

- 2026-10-28 — In-app review for admins, phase 1 of
  `docs/Architecture/VENUE_EVENTS_AND_ADMIN_REVIEW_PLAN.md`. Reviewing a
  venue claim, an about text or a photo meant finding the row in the
  Supabase dashboard and running SQL by hand, or `curl` with a secret for
  a photo, with no way to see what the submission would look like. Now:
  - **Profile → Review**, shown only to admins, with the number waiting.
    The queue groups everything by kind, oldest first. Each item opens
    with what's needed to decide:
    - **claim:** the claimant's details;
    - **about text:** the text, plus "Preview the venue page", which
      opens the real detail screen with it in place;
    - **photo:** the photo in its real header and card frames with its
      framing, plus the same page preview.
    Approve, or reject with a note the venue receives through the
    notifications that already existed.
  - **`20261017120000_add_in_app_review.sql`:**
    - `public.admins` (RLS on, no client policy and no grant — admins are
      added by hand in the dashboard) and `is_admin()`;
    - `get_review_queue()`;
    - admin-only wrappers that call the existing dashboard functions with
      `auth.uid()` as the reviewer — the originals keep their
      dashboard-only ACL as the fallback;
    - an admin read policy on the private `venue-photo-submissions`
      bucket, for the preview.
    Every new SECURITY DEFINER function carries its `revoke … from
    public, anon`.
  - **`publish-venue-photo`** also accepts an admin's own login. On that
    path the reviewer is always the caller (a `reviewed_by` in the body is
    ignored); the secret path is unchanged. 22 deno tests pass (5 new).
  - **Settled decision revised, on purpose.** CLAUDE.md said "There is no
    in-app admin identity and none is planned"; the product owner decided
    on 2026-10-28 to review in the app, and that an admin may approve
    their own submissions. The rule now names `is_admin()` as the single
    source of review permission. `VENUE_CLAIM_OPERATIONS.md` keeps its
    snippets, marked as the fallback, and says how to add an admin.
  - **Proven locally only.** On a replay of the 97 existing migrations
    with an admin, a manager and a member, then this one: `is_admin()` is
    true only for the admin; the queue showed a claim, an about text and a
    photo with venue, city and submitter, and refused the other two; every
    admin action refused a non-admin; approving the about text made it
    current, the claim approval granted the manager permission, the photo
    rejection stored its note, and each recorded the admin as reviewer;
    the venue got all four notifications; a second approval of the same
    item was refused; nobody could insert into `admins` from the app;
    anon and PUBLIC hold no EXECUTE on any new function. A fresh replay
    of all 98 files gave identical definitions. Analyzer clean; 2,476
    tests pass (9 new). Not yet seen on the simulator: it needs this
    applied, an admin row and the function deployed.
  - **Rollout order:** the migration, then the admin row, then deploy
    `publish-venue-photo`, then the build. Installed builds are
    unaffected — they don't call any of this.
  - **Applied 2026-10-28**, in that order:
    - **Migration:** plain `supabase db push --linked` (ledger 97 → 98/98).
      The 9 objects (7 functions, `admins`, the storage policy) are
      identical to the fresh replay's, and only `authenticated` holds
      EXECUTE on the new functions (not anon, not PUBLIC); the dashboard
      originals remain uncallable from the app.
    - **Admin row:** the product owner's account (`@kylan`) added by hand,
      the only admin.
    - **Edge Function:** `publish-venue-photo` deployed (version 4 → 5,
      `verify_jwt` still off). Smoke-tested without side effects: no
      login, and the anon key as a bearer, are both refused with 401.
    - **App:** on the simulator, signed in as the non-admin `@test`, the
      Review row correctly stays hidden. Signed in as `@kylan`, Review
      shows with a badge of 2; the queue loads production's pending Flore
      about text and photo, and the photo item shows the private
      submission (signed URL, so the admin storage policy works) in both
      the header and card frames. The product owner then approved both
      from the app (photo 15:59:28, about text 15:59:57 UTC), each
      recorded with `@kylan` as reviewer — the first production run of
      the admin wrappers and of the Edge Function's admin-JWT publish.
    - **Coordination:** a parallel session's branch
      (`feature/editorial-selection`) builds on this commit and carries
      `20261017130000`. It was confirmed unapplied before this push, so
      only this migration went out.

- Project documentation
- Database organisation
- Architecture documentation
- 2026-10-28 — Hotel phone numbers, from user feedback asking for a phone
  on every World's 50 Best venue. `20261016130000_add_hotel_phone.sql`
  adds `hotels.phone` and appends it to `hotels_full` (the follow-up
  `20260819120000_add_restaurant_phone.sql` named); `Hotel.phone`,
  `hotelFullColumns` and a Call action on `HotelDetailScreen`, wired exactly
  like the restaurant one (hidden when closed or no usable number).
  `20261016120000_add_worlds_50_best_countries_and_cities.sql` adds the
  countries/cities the missing World's 50 Best venues need. Same day:
  `20261016140000_add_nl_2026_star_cities.sql` adds the five NL cities the
  MICHELIN Gids Nederland 2026 update needs
  (`supabase/data/enrichment/michelin_nl_stars_2026/`). **Applied to
  production 2026-10-28**, all three with plain `supabase db push --linked`
  following `supabase/data/enrichment/APPLY_2026-10-28.md` (ledger 94 →
  97/97, no hang). Checked afterwards: 3 countries and 16 + 5 cities
  present, `hotels.phone` and `hotels_full.phone` present, `hotels_full`'s
  grants unchanged. The seven catalogue files from the same guide then ran
  in order, none aborting; their results, measured against production, are
  in the Michelin_Database CHANGELOG (World's 50 Best completion, NL 2026
  stars at 1/20/98, phones for 318 restaurants and 103 hotels, Place IDs,
  QA-209/216/218). `live_view_full_columns_test` now passes against
  production, so a build carrying the new `hotelFullColumns` can ship.
  Compiled and tested on the branch afterwards: analyzer clean, full suite
  passes (2,467). Not yet seen in the app: a hotel's and an Amsterdam
  restaurant's Call button, Azurite's page, De Librije's award history.
- 2026-10-02/03 — Admin email on every new content report, generic over
  `content_type`: `20261010120000_add_content_report_admin_email_
  notification.sql` (trigger `content_reports_notify_admin_on_insert` →
  pg_net → new `notify-content-report` Edge Function → Resend, its own
  `notify_content_report_webhook_secret`, warn-never-block like every
  other `notify_admin_of_pending_*`). `content_reports` had carried
  reports since September with no admin notification at all. A reported
  photo's venue is resolved by name in the email (`c0ae732`), since
  `content_id` alone doesn't say which of three photo tables it's in.
  Applied after the 1.1.0+12 build, so it sits here. Its commit
  (`9f81977`) says "not yet applied"; it was applied later, on a date
  nothing recorded — this entry was missing until 2026-10-27, when the
  state below was read back from production.
  **Verified 2026-10-27, read-only:** remote ledger holds the migration
  (88/88, no mismatch); trigger exists and is enabled; `anon` cannot
  execute `notify_admin_of_pending_content_report()`; function deployed
  (version 2, 2026-10-03 11:05, one minute after `c0ae732` — so very
  likely that version, inferred from timing, not from comparing
  source); `NOTIFY_CONTENT_REPORT_WEBHOOK_SECRET` and `RESEND_API_KEY`
  set as function secrets, and the vault entry's value matches the
  function secret (SHA-256 compared, no value read out); all 18 of the
  function's deno tests pass.
  **Not proven end to end.** Exactly one real report exists (a photo,
  2026-10-11 01:31 UTC). pg_net no longer retains its response, and the
  one response it does retain (200, 2026-10-13) can't be tied to it, so
  whether that email reached `claimedvenues@mantelier.app` is unknown —
  the inbox is the only remaining evidence.
- 2026-10-27 — `20260820125000_events_v2_timezone_backfill.sql`: writes
  the `events.timezone` backfill into migration history, so a
  from-scratch replay can get past `20260820130000`'s NOT NULL. The
  production backfill (4 events, Europe/Amsterdam) was a separately
  approved out-of-band UPDATE and never in history, so a fresh build's
  only migration-inserted event ('t Preuvenemint, NL) reached NOT NULL
  with timezone NULL and failed. Matches `timezone is null and
  country_code = 'NL'` only — no stable event code exists and name
  matching is forbidden; any other NULL still fails loudly. Timestamp
  deliberately sits between the two timezone migrations under
  CLAUDE.md's new in-between-backfill exception. **Applied to production
  2026-10-27** with `supabase db push --include-all`, after a dry run
  listed only this file. Beforehand, a read-only check found 0 of 28
  events it would match (`timezone` already NOT NULL, no NULLs) and
  only row-level triggers on `events`, so nothing could fire. Push
  returned normally. Afterwards, verified directly: ledger 89/89 with no
  mismatch, the version present, events unchanged (28, no NULL
  timezones).
- 2026-10-28 — Venue managers can frame their own photos and choose the
  cover. Until now every venue photo was a plain centred crop:
  `focus_x`/`focus_y` had existed on the published photo tables since
  20260828130000, but nothing wrote or read them, and there was no zoom.
  - **Framing.** A focus point plus a zoom factor (1–4) per photo, set in
    a drag/pinch editor that shows the real header frame with the card
    frame updating beneath it. At upload it replaces the old read-only
    `VenuePhotoFramePreview` (removed) and travels on the submission;
    on a published photo, My Venues' new "Adjust framing" saves it
    straight away through `set_venue_photo_framing`, with no re-review.
    Applied by one shared `FramedImage` in the detail heroes and every
    card (Explore, search, Passport, Wishlist, Rankings, Guides, private
    chefs), using news_articles' existing focus semantics (cover
    alignment, zoomed around the same point). Private chef photos nobody
    has framed keep exactly their old hero (−0.8) and card (−0.3)
    placements.
  - **Cover.** The first photo is labelled "Cover", with a line saying
    it's the one on cards in Explore, search and Passport; "Make cover"
    on any other photo moves it to the front through the existing
    `reorder_venue_photos`.
  - **`20261014120000_add_venue_photo_framing.sql`:**
    - adds `zoom` to the three photo tables and `focus_x`/`focus_y`/`zoom`
      to `venue_photo_submissions`; existing rows default to centred, 1x,
      so nothing that shows today changes;
    - adds `set_venue_photo_framing()` (SECURITY DEFINER,
      `is_active_venue_manager()` as the only permission source,
      `revoke … from public, anon`);
    - extends the column-lock trigger to `zoom`, so direct client writes
      to the image, alt text, focus or zoom are still refused;
    - makes `approve_venue_photo` carry the submission's framing across
      (same signature, so its dashboard-only ACL is kept);
    - adds `cover_focus_x`/`cover_focus_y`/`cover_zoom` to
      `restaurants_full`/`hotels_full` (derived from 20261006120000's
      definitions, new columns appended).
  - **Settled decision revised, on purpose.** CLAUDE.md said a manager
    may change only `display_order` on published photos; the product
    owner decided on 2026-10-28 that framing should be adjustable without
    review, since it presents the same verified photo rather than adding
    content. The rule now reads "order and framing, never the image or
    its alt text", both through their RPCs only; CLAUDE.md also records
    that the cover is simply the lowest-`display_order` photo.
  - **Proven locally only.** On a replay of the existing 92 migrations,
    with a manager, a restaurant and two published photos, then the
    migration applied: existing photos stayed 0.5/0.5/1; the manager's
    RPC call worked; another user, out-of-range values and direct UPDATEs
    were refused; reordering still worked and the view's cover columns
    followed the cover; a submission framed 0.7/0.25/2.5 published with
    exactly those values; anon and PUBLIC hold no EXECUTE on the new
    RPC. A fresh replay of all 93 files gave identical definitions for
    the functions, views, columns and checks (39 objects). Analyzer
    clean; 2,449 tests pass, including new ones for the model, the
    framed image, the editor's drag maths on a real image (and that the
    page scroll can't take a drag inside the frame), the Adjust screen,
    and Cover/Make cover. The 2 failing are `live_view_full_columns_test`
    against production, which lacks the new view columns until this is
    applied — exactly what that guard is for.
  - **Rollout order: migration first.** The new build selects the new
    columns by name, so against a database without them photos would
    fail to load; installed builds select their own lists and are
    unaffected.
  - **Applied to production 2026-10-28** with plain `supabase db push
    --linked` (ledger 93/93). A read-only snapshot before and after shows
    the photo tables, submissions and both full views unchanged (5
    restaurant, 0 hotel, 1 private chef photo, 6 submissions, 1,363
    restaurants, 775 hotels); every existing photo is at 0.5/0.5/1, the
    one cover is centred, and venues without a cover have null cover
    framing. All 39 definitions and their ACLs (functions, views,
    columns, checks) are identical to the fresh replay's;
    `set_venue_photo_framing` is SECURITY DEFINER and executable by
    `authenticated` only (not anon, not PUBLIC); `approve_venue_photo`
    stays dashboard-only. `live_view_full_columns_test` now passes
    against production, and the full suite is green (2,451). The app
    change ships with the next build.
  - **Not covered:** the feature hasn't been seen signed in on a device
    (the simulator build talks to production); friend tiles fed by the
    friend RPCs (visits, wishlist, profile overview) still show covers
    centred, since those RPCs don't return framing.
- 2026-10-28 — A venue's card photo: which of its approved photos shows
  on the small cards, with its own crop, separate from the cover that
  leads the detail page. Asked for by the product owner (a restaurant may
  want a different photo, or a different crop, for the small picture).
  - **My Venues.** A Card photo section sits between the photo list and
    "Awaiting or not approved": the card photo at card size with its card
    crop, "Same as your cover" or "Your chosen photo", and Change into a
    new CardPhotoScreen — pick from the approved photos (cover labelled),
    frame it in an editable 1:1 card (4:5 for private chefs) with
    Explore's 4:3 card previewed beneath, Save live with no review;
    "Follow my cover" clears the choice. "Make cover" is gone from the
    photo rows (the top photo says Cover; the arrows reorder), and the
    header editor (Adjust framing, upload) now shows only the header —
    its card preview had shown a crop the card no longer uses.
  - **Every card** (Explore, search, Passport, Wishlist, Rankings,
    Guides, the chef card, the friend tiles) now shows the card photo
    and card crop; only the detail hero uses the cover. With no choice,
    or against a server without the columns, the card is the cover.
  - **`20261015120000_add_venue_card_photo.sql`:**
    - adds `is_card` (at most one per venue, partial unique index) and
      `card_focus_x`/`card_focus_y`/`card_zoom` to the three photo
      tables — a card crop on every photo, so even the cover can be
      cropped differently for the card; defaults keep today's cards;
    - adds `set_venue_card_photo()` (SECURITY DEFINER,
      `is_active_venue_manager()`, `revoke … from public, anon`); a null
      photo means "follow the cover";
    - extends the column-lock trigger to the four new columns;
    - makes `approve_venue_photo` keep a replaced card photo the card
      photo (its crop reset for the new image);
    - adds `card_photo_url`/`card_focus_x`/`card_focus_y`/`card_zoom` to
      `restaurants_full`/`hotels_full` (flagged first, then lowest
      position), leaving `cover_photo_url` unchanged so installed builds
      keep showing the cover on cards until they update.
  - **CLAUDE.md:** the photo rule now reads "order, framing and which
    approved photo is the card photo, never the image or its alt text",
    with header and card crops, the three RPCs and both migrations named.
  - **Proven locally only.** On a replay of the 93 existing migrations
    with a manager, a restaurant and two published photos, then this
    one: no choice gives the cover; choosing another photo with a crop
    works; re-choosing keeps one flag; follow-the-cover clears it;
    another user, a foreign photo, out-of-range values and direct
    UPDATEs were refused; an approved replacement of the card photo kept
    the flag; anon and PUBLIC hold no EXECUTE. A fresh replay of all 94
    files gave identical definitions (74 objects). Analyzer clean; 2,465
    tests pass, including new ones for CardPhotoScreen, the card fields,
    the editor's header and card modes, and the section's place on My
    Venues. The 2 failing are `live_view_full_columns_test` against
    production, which lacks the new view columns until this is applied.
  - **Rollout order: migration first** — the new build selects the card
    columns by name.
  - **Applied to production 2026-10-28** with plain `supabase db push
    --linked` (ledger 94/94). A read-only snapshot before and after shows
    the photo tables, submissions and both full views unchanged; every
    photo is at the defaults (no card chosen, centred card crop) and
    every venue's card equals its cover. All 74 definitions and ACLs are
    identical to the fresh replay's; `set_venue_card_photo` is SECURITY
    DEFINER, executable by `authenticated` only (not anon, not PUBLIC);
    `approve_venue_photo` stays dashboard-only. `live_view_full_columns_
    test` passes against production and the full suite is green (2,467).
    Not yet seen on the simulator; the app change ships with the next
    build.

### Changed

- 2026-10-27 — Minimum iOS raised from 13.0 to 15.0
  (`IPHONEOS_DEPLOYMENT_TARGET`, all three Runner build configurations in
  `ios/Runner.xcodeproj/project.pbxproj`). Forced by the toolchain, not
  chosen: Xcode 27.1 on the new machine rejects anything below 15.0
  ("supported deployment target versions is 15.0 to 27.1.x"), so
  `flutter build ios --no-codesign --simulator` failed outright until it
  moved; the old machine's Xcode 26.6 still accepted 13.0, which is why
  1.1.0+12 shipped on it. Would recur on any machine with a newer Xcode.
  The next build drops iOS 13 and 14 devices; nothing in the repo
  recorded why 13.0 was originally chosen. Simulator build verified
  after the change; a signed device build and `flutter build ipa` have
  not been run yet.

### Fixed

- 2026-10-28 — Two bugs found trying the phase 3 review side on the
  simulator as the admin `@kylan`, both fixed on `feature/venue-events`:
  - **Unpublished events showed in an admin's discovery lists.** After
    `@kylan` rejected the test event "TEST review please ignore", it
    still appeared in Explore's What's On. Every events list query
    (Explore, What's On, a country's events, hosted events, wishlists,
    friends' and past attendance) relied on RLS alone. Since
    `20261018130000`, RLS also lets admins (`events_admin_read`) and an
    event's own submitter (`events_own_submission_read`) read submitted,
    rejected and archived rows. A submitter would have seen their own
    unapproved event in Explore the same way.
    - Every list now filters `moderation_status = 'published'` itself
      (`publishedEventsOnly`), so admins and submitters see exactly what
      everyone else sees. Regular users and anon were never affected.
    - Only `loadEventById` stays unfiltered, so the review preview can
      open an event before it's published.
    - **Production:** no change needed, because the policies are
      correct. The shipped build has the same unfiltered queries, but
      until today no unpublished event existed for anyone to see.
    - **Test:** `events_published_only_test.dart` records the real REST
      requests and checks each one.
    - **Would recur** whenever a new read policy widens access to
      events. Lists must say what they list rather than inherit RLS.
  - **The review queue never reloaded** after a decision or a pull to
    refresh, in debug builds. `setState(() => _future = next)` returns
    the Future, which Flutter rejects in debug mode, so the state never
    changed. The decision itself saved; only the list stayed stale.
    - Fixed there, in the Profile review badge (`_reviewCountFuture`),
      and in `EventsScreen._reload`, which had the same shape.
    - Release builds skip that check, so shipped builds were unaffected.
      It is the same mistake that broke `VenueEventsScreen` during phase
      3 and was caught by its tests.

- 2026-10-28 — Two gaps found while drafting phase 3, both closed in
  `20261018130000`:
  - **The six event tags existed only in production.** They were
    inserted 2026-08-22 outside any migration, so a fresh replay had none
    and tags could never be assigned there. The migration seeds
    production's exact rows, ids included, with `on conflict do nothing`;
    on production that is a no-op, since all six ids are present
    (checked). Tag validation reads `event_tags` instead of a hardcoded
    list, so a missing tag is an error rather than being silently
    dropped. Would recur whenever reference data is entered by hand in
    the dashboard.
  - **Installed builds throw on a notification type they don't know**
    (`AppNotificationType.fromWire`). One `event_approved` row would have
    made the whole Notifications screen fail to load on every current
    build. `get_notifications()` and `get_unread_notification_count()`
    now return only the types those builds know, and the phase 3 build
    reads the `_v2` functions. `_v2` was built from production's live
    definition, which has one more column (`friendship_status`) than the
    migration first read for it. The phase 3 build should also make the
    parser skip unknown types, so the next new type can't cause this
    again.

- 2026-10-02 — `claims_*.review_note` was written by `reject_venue_claim`
  but `get_notifications()` never surfaced it: a claimant whose venue
  claim was rejected saw "not approved" with no reason anywhere in the
  app. Carried through the same way `venue_about_submissions`/
  `venue_photo_submissions`' own rejection notes already were. Applied
  after the 1.1.0+12 build, so it sits here rather than in that
  release's own section, per CLAUDE.md's migration-naming/changelog rule.
- 2026-10-27 — `20260925120000_add_profiles_member_number.sql`'s
  `setval(seq, coalesce(max(member_number), 0))` raised "value 0 is out
  of bounds" on an empty `profiles` table, since the sequence's minimum
  is 1. Production had profiles when it ran, so only a fresh build hit
  it, and every from-scratch replay died there. Edited in place to the
  three-argument `setval(seq, coalesce(max, 1), max is not null)`, with
  the original statement quoted in the file — the first use of
  CLAUDE.md's new correct-an-applied-migration exception. Proven by
  running both forms side by side in a throwaway Postgres 17: empty
  table, the original errors and the new form gives 1; non-empty (max
  7), identical sequence state (`last_value=7, is_called=true`) and the
  same next value, 8. So no member number, and nothing printed on a
  passport, changed. Nothing to apply: production never re-runs it.
  Would recur in any migration that seeds a sequence from `max()` of a
  table that can be empty.
- 2026-10-27 — Fresh replay proof, the one `NEW_MACHINE_SETUP.md` §4
  had owed since 2026-10-02, run locally via `supabase start` (full
  stack). A bare `supabase/postgres` container can't do it: it has no
  `storage.*` tables (the storage service creates them) and no pg_net,
  so it fails at migration 4. The full stack found the two gaps above,
  one after the other, beyond the known countries one. With both fixes,
  all 89 files apply cleanly (55 countries, the one event on
  Europe/Amsterdam, member sequence at 1 unused, 5 buckets). Without the
  countries seed, replay fails exactly where §4 predicted. Nothing
  touched production.
- 2026-10-28 — `visit-photos` behaved differently in production from a
  database rebuilt from migration history. The bucket was first made by
  hand in the dashboard on 2026-07-27 (15 MiB, jpeg/png/webp/heic plus
  `image/heif`) along with four owner-only "Users can … own stored visit
  photos" policies on `storage.objects`, one of them UPDATE.
  `20260807120000` then inserted the bucket with `on conflict do
  nothing`, so production kept the dashboard settings and the migration's
  own (10 MiB, no heif, no update policy) never took effect there. Found
  by the 2026-10-28 schema diff, which matched everything else migrations
  create. `20261011120000_converge_visit_photos_storage_to_migrations.sql`
  moves production toward history rather than the reverse: no update
  policy is the documented design (`20260825170000`'s header), the other
  three policies duplicate `visit_photos_read`/`_insert`/`_delete`, the
  app never sends heif, never upserts or moves an object (none of it in
  git history either), and compresses every pick well under 10 MiB.
  It drops the four policies (`if exists`) and resets the bucket limits.
  Proven locally only: with production's state recreated (hashes of all
  17 `storage.objects` policies and the bucket matched production's), it
  converges exactly to a fresh replay's state; re-running it changes
  nothing; a fresh replay of all 90 files applies cleanly and is
  identical. Through the storage API afterwards, overwrite, `image/heif`
  and an 11 MiB upload are refused, normal uploads, reads and deletes
  work, and an 11 MiB object stored beforehand stays readable. **Applied
  to production 2026-10-28** with plain `supabase db push --linked`
  (ledger 90/90). Afterwards production's `visit-photos` bucket and all
  12 `storage.objects` policies hash-identical to a fresh replay's, and
  all 11 existing objects are still there. Beforehand, a read-only check of production's 11 existing
  `visit-photos` objects (2026-10-28) found none over 10 MiB and none of
  type heif — largest 912,712 bytes, only `image/jpeg` recorded — so the
  looser dashboard limits were never actually used. Two of the 11 carry
  no metadata at all (no size, no mimetype, no version, no `photos` row,
  both created at the identical instant 2026-08-13 06:39:01 UTC, two path
  segments deep rather than the app's three); where they came from is
  unknown, nothing in the repo inserts into `storage.objects`, and the
  bucket limits can't affect them either way. Would recur with any
  bucket or policy created in the dashboard rather than in a migration.
- 2026-10-28 — An incoming friend request could be impossible to find.
  Profile's Friends row counts `get_incoming_friend_requests` ("1
  request") and opened the Friends screen, but Notifications V1 had
  moved incoming requests off that screen entirely — its tabs were
  Friends and Sent, and Sent lists only requests you sent. The request
  lived only in Notifications, which marks everything read on open, so
  after one look nothing pointed to it any more. Reported by the
  developer's own account (request of 2026-10-08, its notification
  present and already read). Incoming requests are back on Friends as a
  Requests tab between Friends and Sent, with the same Accept/Decline
  RPCs as Notifications (which keeps its own row), reading the same RPC
  as Profile's count so the two can't disagree; Profile's row opens
  straight onto Requests when it shows a count. Analyzer clean, full
  suite passes (2,420), simulator build launches; not exercised signed
  in, since the simulator build talks to production. Found alongside,
  not fixed: 4 pending requests from 2026-09-23 have no notification at
  all (the trigger arrived 2026-09-24 with no backfill) — the new tab
  shows them, Notifications never will; an answered request's
  notification keeps its Accept/Decline, and tapping it then fails, now
  more reachable with two places to answer; and the Accept/Decline pair
  overflows at 320px width combined with 1.6x text, on both screens.
  Would recur whenever an action moves between screens while a count
  elsewhere still points at the old one.
- 2026-10-28 — Two of the gaps found alongside the entry above. **(1)** A
  friend request's notification kept Accept/Decline after the request was
  accepted, declined, cancelled or removed; tapping either made the RPC
  raise "no longer available", which NotificationsScreen never caught, so
  nothing visible happened. `20261012120000_add_friendship_status_to_
  notifications.sql` recreates `get_notifications()` with one more
  column, `friendship_status` (from the `friendships` join it already
  had; NULL once the row is gone), the same pattern as `invite_status`.
  The row now offers Accept/Decline only while pending, then "You
  accepted"/"You declined", nothing for blocked or gone; `_accept`/
  `_decline` catch the error, say so and reload (invites too).
  `AppNotification` tells a missing column from a NULL value, so a server
  without the column keeps the old always-offer behaviour and build and
  migration can ship in either order; builds already out ignore the extra
  column. **(2)** The 4 pending requests from 2026-09-23, sent before the
  notification trigger existed, had no notification at all.
  `20261013120000_backfill_pre_trigger_friend_request_notifications.sql`
  inserts one for every pending friendship without one, dated with the
  friendship's own `created_at` and unread; it matches 0 rows on a fresh
  replay. Proven locally only: with production's situation recreated
  (pending, accepted, declined, sender-cancelled, and two pre-trigger
  requests in both directions), the backfill inserted exactly the two
  missing notifications to the right recipients at their original dates,
  re-running either migration changed nothing, `get_notifications()`
  returned the right status per row as each user, only `authenticated`/
  `service_role` hold EXECUTE (not anon or PUBLIC), and a fresh replay of
  all 92 files gives an identical function definition and ACL. Analyzer
  clean, full suite passes (2,424). Not exercised: the app against the
  new function end to end, and the row's three states in the simulator.
  **Applied to production 2026-10-28** with plain `supabase db push
  --linked` (ledger 92/92). A read-only count just before still found
  exactly 4 pending requests without a notification, all 2026-09-23.
  Afterwards: 0 left; notifications went from 8 to 12, the 4 new ones
  each dated with its friendship's own `created_at`, unread, addressed to
  the request's recipient (3 distinct people); `get_notifications()`'s
  definition hash and ACL identical to the fresh replay's, with no
  EXECUTE for anon or PUBLIC. The app change ships with the next build;
  until then, installed builds ignore the new column. The
  320px-plus-1.6x overflow stays open. Would recur with
  any trigger added to a table that already has rows it should have
  fired for.
- 2026-10-28 — The incoming friend request's Decline/Accept pair
  overflowed by 75px at 320px width with 1.6x text, on both FriendsScreen
  and NotificationsScreen. IdentityRow gives its trailing widget
  unbounded width, so nothing ever made the pair give way. Both rows now
  use one shared `FriendRequestRow`
  (`lib/features/friends/widgets/friend_request_row.dart`): it measures
  its own width, caps the actions at what's left after the avatar, gaps
  and a 56px minimum for the name, and lets a `Wrap` stack Decline above
  Accept, right-aligned, only when they don't fit (the `Wrap` then shrinks
  to the wider button, so the name gets the space back). Thresholds
  measured with the real Inter files google_fonts had cached in the
  simulator, since tests render in a square-glyph font that makes
  "Decline" 122px against 74px: no overflow at 320/375/390/402px across
  1.0/1.3/1.6/2.0x; inline at 1.0x on every width (320px included, as
  before), at 1.3–1.6x from 375px up, stacked otherwise. Tests now pump
  the real row on both screens' suites, plus its own (stacking, 2.0x with
  a long name, the name's minimum); full suite passes (2,431), analyzer
  clean, simulator build installs. Not looked at signed in on a device.
  Would recur with any IdentityRow trailing wider than one short label.
- 2026-10-28 — Three problems found trying photo framing on the simulator
  with the developer's test venue, each fixed:
  - **Every venue photo list was sorted backwards.** postgrest-dart's
    `order()` defaults to `ascending: false`, so the five
    `.order('display_order')` photo queries (`RestaurantRepository`/
    `HotelRepository.getPhotos`, `PrivateChefRepository.getChefPhotos`/
    `getCoverPhotos`, `VenuePhotoSubmissionRepository.loadPublishedPhotos`)
    returned the highest position first, while the cards'
    `restaurants_full`/`hotels_full` cover takes the lowest. My Venues'
    "first photo" (now "Cover") was therefore never the photo on the
    cards, the detail gallery opened on the last photo, and each reorder
    from My Venues wrote the reverse of what the screen showed. Now
    `ascending: true` on all five. Not fixed, same class: every other
    unqualified `.order('name')` and the chef history/education
    `display_order` lists also sort descending. Would recur with any new
    `order()` call that leaves `ascending` out.
  - **The framing editor's header frame didn't match the real hero.**
    VenueDetailHero/PrivateChefHero are SliverAppBars, so on a device the
    header is the full screen width by expandedHeight (300/320) plus the
    status bar, with the status bar and toolbar drawn over its top. The
    editor showed a fixed 300px frame at page width — a different shape —
    so a face framed there landed higher, half under the status bar, on
    the detail page. The frame now has the hero's exact proportions,
    scaled to the page, with that covered strip shaded. The status bar
    comes from `View.of(context).padding`, not MediaQuery: the editor sits
    under an AppBar, which zeroes MediaQuery's top padding (the first
    attempt read 0 there — caught on the simulator, now covered by a
    test that runs it under an AppBar).
  - **My Venues jumped to the top after every reorder.** Each reload
    swapped the photo list for a spinner, collapsing the page; the
    spinner now shows only on the first load, and a reload keeps the
    previous list on screen. This is how two of the test taps landed on
    the wrong row and briefly reordered the test venue's photos; the
    original order and framing were restored through the app and
    verified against production.
  Analyzer clean, full suite passes (2,453), including a test that fails
  without the reload fix (checked by reverting it). Seen on the
  simulator: My Venues, the gallery and the search card now agree on the
  cover; the editor frame measures 326pt on a 402pt phone, (300 + 62) ×
  0.9, with a 106pt strip.

---

## v1.1.0 — 2026-10-02

### Added

- Venue claim request flow: a manager/owner/chef picks their venue,
  submits role/business email/phone, with duplicate-claim protection and
  a domain-mismatch flag surfaced on the admin notification
- Venue manager permission model (`venue_managers_restaurants`/`_hotels`/
  `_private_chefs`), replacing the claim-based `has_approved_venue_claim()`
  check across every policy that gated on it
- My venues screen, where a manager finds and opens what they manage
- Six venue approval RPCs — approve/reject for both about-text and photo
  submissions
- `publish-venue-photo` Edge Function, the documented normal path for
  photo approval
- Photo publishing end to end: a manager's submitted photo moves through
  review to the live catalogue without a manual storage copy
- Swipeable photo galleries on the Restaurant/Hotel and Private Chef
  Detail hero screens
- Owner preview: a venue manager can see their page rendered with their
  own pending text and photos, in the same screen a visitor sees, before
  submitting
- Review notifications: a manager is notified in-app when an about-text
  or photo submission is approved or rejected, with the reviewer's own
  note carried on a rejection
- A contact line on the venue management screen
- Passport stamp designs rebuilt with larger, size-aware footprints
- Database foundation for venues and organisers eventually hosting their
  own events: `cancelled_at` as the maintained cancellation signal (with
  a compatibility shim keeping the old `status` column in sync for any
  app build still reading it), an owner `UPDATE` policy plus a
  column-restriction trigger so a host can edit everything about their
  own event except the moderation machinery, and a per-link approval
  marker on the three participant join tables so crediting a
  co-participant doesn't require republishing the whole event. Backend
  only — no new screen yet; the one user-visible effect this build ships
  is the Fixed item below.

### Fixed

- A hero's photo gallery swipe was silently swallowed on three separate
  hero widgets (Restaurant/Hotel, Private Chef, Event Detail): each
  stretched its bottom text overlay full-size via `StackFit.expand`, and
  `Scrollable` defaults to an opaque hit test regardless of
  `NeverScrollableScrollPhysics` — combined with `Stack` stopping at the
  first hit (topmost first), the overlay absorbed every pointer-down over
  the photo before the gallery underneath ever saw it. One of the three
  had previously been "fixed" by reordering z-order instead, which
  masked the symptom without touching the actual hit-test behaviour. All
  three now set `hitTestBehavior: HitTestBehavior.translucent` on the
  overlay instead.
- Restaurant and Hotel Detail never fetched a venue's full photo set at
  all — only ever a single cover image — invisible as a gap until the
  first venue with more than one photo actually existed to expose it.
- Two pre-existing bugs in `PrivateChefDetailScreen._load()`, both
  surfaced only once the owner-preview refactor made the screen directly
  testable: a secondary fetch left unawaited after an earlier one failed
  (an unhandled-rejection risk), and any one secondary fetch failing
  could flip the whole screen into its generic error state even though
  the chef's own data had already resolved successfully.
- The owner-preview "PREVIEW" marker inherited `MaterialApp`'s own
  placeholder error text style (a double yellow underline) because its
  text sat outside any `Material` ancestor in the widget tree.
- A Private Chef's page could show two "about" sections — the chef's own
  catalogue biography and a separately-submitted "from the team" text —
  at once. The venue's own submitted text now always takes precedence;
  the biography shows only as a fallback until one exists.
- A manager replacing a photo already occupying the same display slot
  could lose track of which photo was which; replacement is now indexed
  explicitly, with a message when this happens.
- Owner preview re-fetches the venue fresh rather than reusing a stale
  copy, and discloses to the manager when that refetch itself fails.
- No migration ever seeded `public.countries`, so a database built from
  the migration set alone (a disaster-recovery replay, a fresh preview
  branch) failed at the first insert carrying a real `country_code` —
  invisible until something actually needed to rebuild from scratch.
  Seeded now from the live table, in migration history, so the gap
  doesn't resurface on the next rebuild.
- A hotel or private chef claim generated no admin email at all — only
  `claims_restaurants` was ever wired to send one. Generalised into one
  function across all three claim types rather than duplicated, and the
  matching one-pending-claim-per-venue protection `claims_restaurants`
  already had is now on `claims_hotels`/`claims_private_chefs` too, so a
  second person can no longer hold a simultaneous pending claim on a
  venue someone else already claimed.
- Event cancellation now reads a real, maintained `cancelled_at` column
  instead of a `status` value nothing was keeping correct — the database
  already stored it and a trigger kept it in sync, but the app never read
  it, which is what made the drift invisible. `EventStatus` is removed
  from the Dart model entirely: `upcoming`/`completed` were never read
  anywhere beyond making this one field possible (confirmed by direct
  search before removing it). `status` itself stays in the database,
  kept correct by the same trigger, for any app build still reading it.

---

## v0.1.0

### Added

- Flutter project
- Supabase integration
- Restaurant database
- Authentication
- Restaurant overview
- My Stamps

### Improved

- Project structure
