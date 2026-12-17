# The member's account on the website

Written 2026-12-16. Status: phase 1 (lists) built and merged the same day (live); phase 2 (profile and settings) built and merged the same day (live); phase 3 (the Passport written from the website) built and merged the same day (live); phase 4 (plans) built and merged 2026-12-17 (live); phase 5 (together) built and merged 2026-12-17 (live); phase 6 (more to discover) built 2026-12-17 on `claude/web-member-discover`, not merged yet.

## The request

Product owner, 2026-12-16: "ik wil dat het persoonlijke account op de
website beter wordt, meer functionaliteiten zoals in de app en ik wil dat
je op de website ook eigen lijsten kan maken met restaurants. Maar ook
andere dingen die in de app kunnen wil ik ook op de website kunnen".

So: what a signed-in member can do in the app, they can do on
mantelier.app, starting with their own lists. Venue management is done
(WEB_VENUE_TOOLS_PLAN.md, phases 1 to 4 and the invite link, all live).
Admin review stays in the app.

## Where the website stands

From an inventory of `lib/features/` against `site-next/src/pages/account/`
on 2026-12-16, checked in the code:

| Area | Website today |
|---|---|
| Passport booklet, visited places, visit detail | Read only. No visit can be logged, edited or deleted, no photos added |
| Wishlist | View and remove; add from restaurant and event pages. No planned month |
| Own lists | None in the account. Only the public `/l/<token>` page |
| Friends, requests, search, block | Complete |
| Friend profile | Identity, shared visits, events, wishlist. No about, travel plans, together |
| Following venues | Complete for restaurants |
| Events | Your events; Interested and Going on event pages. No confirmed attendance, no friends going |
| Notifications | List, and 2 of the app's 4 settings |
| Profile | Name, username and home at sign-up only. Nothing to edit afterwards |
| Settings | None: privacy, password, two-step, delete account |
| Trips, plans, journeys, groups, challenges, activity feed, rankings, wine atlas, My Map editing | None |
| Hotel, private chef, estate and journey pages | None (public pages) |

## The backend needs nothing new for the first phases

As with the venue tools: every member action in the app is an RLS-checked
table write or an RPC that checks `auth.uid()` itself, and the site uses
the same anon key and the member's own session. Lists, for example, are
`member_lists` / `member_list_items` / `member_list_follows` with
`get_my_member_lists`, `get_member_list`, `reorder_member_list_items`,
`reset_member_list_link`, `follow_member_list`, `copy_member_list`
(20261102100000). Where a phase below might need a migration it says so;
none is written as a side effect.

## What the browser does differently

- **Sharing**: the app's share sheet becomes the browser's own where there
  is one (phones, Safari), else Copy link. As on the invite link page.
- **Photos**: the same compression in the browser before upload as the
  venue photos (`venue-photos.ts`): no original ever uploaded.
- **Maps**: Leaflet, as on the event editor.
- **Push notifications**: not on the website. The settings still apply to
  the app.
- **Location ("near me")**: the browser asks; never needed for a feature
  to work.

## Phases

Each phase ends merged and live, tested on a local replay first, as the
venue tools were.

### 1. Lists (asked for first)

- `/account/lists`: my lists and the lists I follow, with New list.
- `/account/list?id=`: title, description, who sees it (private, friends,
  anyone with the link), the places in order with a note each (280),
  add a place by search, reorder, remove, share (link and Copy), reset
  the link, delete the list.
- **Add to a list** on every restaurant page and in the Selection lists,
  next to Save and Follow; choose a list or make one there.
- On a shared list page (`/l/<token>`), for a signed-in member: Follow
  and Save a copy.
- Restaurants now; hotels when hotels have pages on the website (phase 6).

*Built (2026-12-16):* `/account/lists`, `/account/list?id=` (and
`?token=` for a link holder), Add to a list beside Save and Follow on
restaurant pages (a new list can be made there, private like the app's),
and on `/l/<token>` a signed-in member is sent to Follow or Save a copy.
Hotels can be added to a list through the list's own search already. Two
steps differ from the app on purpose: reordering uses arrows (as the
photos do), and Add to a list is on restaurant pages only, not yet on the
Selection's list rows.

### 2. Profile and settings

- Edit profile: everything the app's profile screen holds (name,
  username, photo, home, nationality, occupation, interests, favourites,
  cuisines, Instagram and the other links).
- Privacy (share my Cellar), all four notification settings, blocked
  members, change password, two-step sign-in, delete account (the
  `delete-account` Edge Function, as the app).

*Built (2026-12-16):* `/account/profile` (photo, name and username,
about you, where you're from, birthday, cuisines you love, favourites,
channels; each card saves on its own, as the app's sheets) and
`/account/settings` (privacy, change password, two-step sign-in with
authenticators and a backup, delete account), all four notification
settings on `/account/notifications`, and Profile and Settings tiles on
the account home. Blocked members stay on the Friends page's Blocked tab.
Not on the website: linking Apple to an email account ("Ways to sign
in"), which in the app needs an iPhone too.

### 3. The Passport, written from the website

- Log a visit or a stay: the app's flow (venue, date, ratings, menu,
  price, notes, who sees it, photos), with the same stamp the app makes.
- Edit and delete a visit, its photos, wines, mood and companions.
- Confirm attendance of an event (details and photos). A stamp still
  comes only from confirmed attendance, as everywhere.

*Built (2026-12-16):* `/account/log-visit` (where you went, by search or
from your wishlist; date, scores, menu, Visible to friends, who you were
with, notes, wines, photos, under the stamp preview; Press the stamp;
the evening question after a new restaurant visit; `?edit=` for editing),
owner actions on the visit page (Edit, Make private or visible, Delete,
photos and wines in place), and `/account/attended` (Did you make it? for
30 days after an event you were Going to, else Add to Passport; rating,
would you recommend, notes, up to 6 photos, Remove from Passport). Log a
visit is on the Passport and every restaurant page, Add to Passport on an
ended event's page. Wine estates and undated visits stay in the app, as
does editing a wine after adding it (remove and add it again).

### 4. Plans

- The month you would like to go, on a wishlist place.
- Planned trips: destinations, dates, members, the places, the trip map,
  show on profile, tips.
- Plan a visit outside a trip.

*Built (2026-12-17):* `/account/trips` (invitations, upcoming trips, planned
visits with edit, cancel and delete), `/account/trip-edit` (name, dates,
destinations with an optional city and their own dates, notes),
`/account/trip` (who is travelling with invite, remove and leave; stay and
dining per destination with the app's pickers; elsewhere; tips from
friends; notes; Show on my profile; a Leaflet map per destination with Add
to trip; edit and delete), `/account/plan` (a visit or stay, on a trip in
that country or on its own), the month on a wishlist restaurant, the
Travel plans switch in Edit profile, trip invitations answered in
Notifications, and Plan on every restaurant page. Not on the website yet:
inviting with a link, What's on during a trip, adding a hotel or
restaurants while creating a trip (added on the trip right after), and
suggesting a place for a friend's trip (phase 5, with the friend profile).

### 5. Together

- Friends' activity, the friend profile's missing parts (about, travel
  plans, their friends, together, suggest going together).
- Groups (feed, lists, challenges), challenges and standings, invite
  links for members.

*Built (2026-12-17):* the friend profile's about sections, friends and
friends in common (`/account/member-friends`), travel plans with Suggest a
place, Together and Suggest going together; friends' activity (on Friends
and `/account/activity`); invite links (share, open links, enter a code,
and accepting on `/i/` when signed in); groups (`/account/groups`,
`/account/group`, `/account/group-list`, and `/account/share` from a
restaurant, an event or a visit); `/account/challenges`; notifications on
`get_notifications_v13` with every kind the app shows. The app has no
group invite links: members join a group only by a friend's invitation.
Not on the website yet: Chapeau, activity milestones, sharing a wine, and
trip or visit invite links.

### 6. More to discover

- Public pages for hotels, private chefs, estates and journeys (also
  makes hotels possible in lists and the wishlist on the web).
- For you, My Rankings, the wine atlas, adding places on My Map,
  reporting content or a missing listing.

*Built (2026-12-17):* public pages in the restaurant page's frame (open
question 2 taken as yes): `/hotels` and every hotel, `/estates` and every
wine estate, `/chefs`, `/journeys`, and the wine atlas (`/wine`, a page per
region and per grape), with a Beyond restaurants row on Guides and links
from events and from a restaurant to its hotel. The save controls per kind
as the app (hotels also on lists, plans and Log a stay); estates and
journeys on Wishlist and Following. `/account/for-you`,
`/account/rankings`, `/account/add-places` (places without a date, then
Add the date), `/account/missing`, and Report on a member's profile and a
friend's rated visit. Not on the website: the community rankings, the
journey "I travelled on this", logging a visit to a wine estate, and the
wine atlas on the member's globe (the atlas is public pages instead).

## Open questions for the product owner

1. **Order after lists.** Proposed: profile and settings, then logging
   visits, then plans, together, discovery. Logging visits could come
   second instead: it is the Passport's heart, and the biggest piece.
2. **Phase 6's public pages** (hotels, chefs, estates, journeys) are new
   public content as much as account work. Same magazine style as the
   restaurant pages?

## Not in this plan

- Venue tools (done) and admin review (stays in the app).
- Push notifications in the browser.
- Android.
