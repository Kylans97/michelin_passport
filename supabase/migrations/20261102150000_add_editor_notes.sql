-- Editor's notes. Written 2026-11-30, asked for by the product owner the
-- same day: "kunnen we nog een Editors note toevoegen? Die is alleen
-- zichtbaar als die gemaakt is door mij? In de toekomst wil ik werken met
-- een paar editors maar nu is dat nog niet."
--
-- An editor's note is our own editorial voice on a venue page. It is not
-- the venue's about text: venue_about_current resolves the venue's own
-- approved text (or our starting bio, which the venue's text replaces),
-- and nothing here reads or writes that. The two never mix.
--
-- One note per venue (restaurant, hotel, private chef, vineyard). A note
-- is a draft until published; only a published note is world readable,
-- and only its text and dates are: author_id is kept for the record and
-- is never granted to a client.
--
-- Who may write: can_write_editor_notes(), the single source of that
-- permission. Today it is exactly is_admin() (aal2, CLAUDE.md "Venue
-- permissions"). When editors arrive, an editors table and a check on it
-- join here, and nothing else changes: every write goes through the
-- SECURITY DEFINER functions below, which ask can_write_editor_notes().
-- There is no client policy for insert, update or delete.
--
-- Hottest places. Product owner, the same day: "Als een restaurant wordt
-- gekenmerkt als hottest place dan wil ik altijd een editors note geven,
-- dus als dit niet gevuld is dan mag dit als taak voor mij als admin
-- komen." No such mark existed (only Community's computed hero, the
-- number one of restaurant_rankings). Asked and answered 2026-11-30: our
-- own editorial pick, set by admins, shaped like editorial_selections
-- (current while removed_on is null), and Community's Hottest Places hero
-- shows these picks instead of the computed number one. Editorial
-- judgement, not an award: never gold.
--
-- Shipped builds (1.11.0 and earlier) read the hero from
-- restaurant_rankings. That view is not touched here, so they keep
-- showing the computed number one; new builds read
-- hottest_places_current and fall back to the computed number one while
-- there are no picks. Nothing an old build reads changes shape or meaning.
--
-- get_editor_note_tasks() lists every current hottest place without a
-- published editor's note, for Review.
--
-- Every function created here has its revoke from public and anon in this
-- same migration (CLAUDE.md "Security and infrastructure").

begin;

create table public.editor_notes (
  id            uuid primary key default gen_random_uuid(),
  venue_type    text not null
    check (venue_type in ('restaurant', 'hotel', 'private_chef', 'vineyard')),
  venue_id      uuid not null,
  body          text not null
    check (char_length(btrim(body)) between 1 and 1200),
  published_at  timestamptz,
  author_id     uuid references public.profiles(id) on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  updated_by    uuid references public.profiles(id) on delete set null,
  constraint editor_notes_one_per_venue unique (venue_type, venue_id)
);

comment on table public.editor_notes is
  'Our own editorial note on a venue page, one per venue. Not the venue''s '
  'about text (venue_about_current) and never mixed with it. Published '
  'when published_at is set; drafts are readable only through '
  'get_editor_note_draft(). Written only through save_editor_note() and '
  'delete_editor_note(), which check can_write_editor_notes().';

alter table public.editor_notes enable row level security;

revoke all on table public.editor_notes from public, anon, authenticated;
grant select (venue_type, venue_id, body, published_at, updated_at)
  on public.editor_notes to anon, authenticated;

create policy editor_notes_public_read on public.editor_notes
  for select to anon, authenticated
  using (published_at is not null);

-- The one place that says who may write editor's notes. Admins today;
-- "or public.is_editor()" later.
create function public.can_write_editor_notes()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_admin();
$$;

revoke execute on function public.can_write_editor_notes() from public, anon;
grant execute on function public.can_write_editor_notes() to authenticated;

create function public.editor_note_venue_exists(p_venue_type text, p_venue_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select case p_venue_type
    when 'restaurant'   then exists (select 1 from public.restaurants   where id = p_venue_id)
    when 'hotel'        then exists (select 1 from public.hotels        where id = p_venue_id)
    when 'private_chef' then exists (select 1 from public.private_chefs where id = p_venue_id)
    when 'vineyard'     then exists (select 1 from public.vineyards     where id = p_venue_id)
    else false
  end;
$$;

revoke execute on function public.editor_note_venue_exists(text, uuid) from public, anon, authenticated;

-- Saves the note as a draft (p_publish false) or published (true). The
-- first publication date is kept across later edits; updated_at moves.
create function public.save_editor_note(
  p_venue_type text,
  p_venue_id uuid,
  p_body text,
  p_publish boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_body text := btrim(coalesce(p_body, ''));
begin
  if not public.can_write_editor_notes() then
    raise exception 'Not allowed to write editor''s notes';
  end if;
  if not public.editor_note_venue_exists(p_venue_type, p_venue_id) then
    raise exception 'No % with id %', p_venue_type, p_venue_id;
  end if;
  if char_length(v_body) not between 1 and 1200 then
    raise exception 'An editor''s note is 1 to 1200 characters';
  end if;

  insert into public.editor_notes as n
    (venue_type, venue_id, body, published_at, author_id, updated_by)
  values
    (p_venue_type, p_venue_id, v_body,
     case when p_publish then now() end, auth.uid(), auth.uid())
  on conflict (venue_type, venue_id) do update
     set body         = excluded.body,
         published_at = case when p_publish
                             then coalesce(n.published_at, now())
                        end,
         updated_at   = now(),
         updated_by   = auth.uid();
end;
$$;

revoke execute on function public.save_editor_note(text, uuid, text, boolean) from public, anon;
grant execute on function public.save_editor_note(text, uuid, text, boolean) to authenticated;

create function public.delete_editor_note(p_venue_type text, p_venue_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.can_write_editor_notes() then
    raise exception 'Not allowed to write editor''s notes';
  end if;
  delete from public.editor_notes
   where venue_type = p_venue_type and venue_id = p_venue_id;
end;
$$;

revoke execute on function public.delete_editor_note(text, uuid) from public, anon;
grant execute on function public.delete_editor_note(text, uuid) to authenticated;

-- The note as a writer sees it, draft or published. No rows when none.
create function public.get_editor_note_draft(p_venue_type text, p_venue_id uuid)
returns table (body text, published_at timestamptz, updated_at timestamptz)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.can_write_editor_notes() then
    raise exception 'Not allowed to write editor''s notes';
  end if;
  return query
    select n.body, n.published_at, n.updated_at
      from public.editor_notes n
     where n.venue_type = p_venue_type and n.venue_id = p_venue_id;
end;
$$;

revoke execute on function public.get_editor_note_draft(text, uuid) from public, anon;
grant execute on function public.get_editor_note_draft(text, uuid) to authenticated;

-- Hottest places ---------------------------------------------------------

create table public.hottest_places (
  id             uuid primary key default gen_random_uuid(),
  restaurant_id  uuid not null references public.restaurants(id) on delete cascade,
  marked_on      date not null default current_date,
  removed_on     date,
  marked_by      uuid references public.profiles(id) on delete set null,
  removed_by     uuid references public.profiles(id) on delete set null,
  created_at     timestamptz not null default now(),
  constraint hottest_places_dates_valid
    check (removed_on is null or removed_on >= marked_on)
);

create unique index hottest_places_one_current_idx
  on public.hottest_places (restaurant_id)
  where removed_on is null;

create index hottest_places_restaurant_idx
  on public.hottest_places (restaurant_id);

comment on table public.hottest_places is
  'Restaurants we mark as a hottest place: our own editorial pick, not an '
  'award, never gold. Current while removed_on is null. Set only through '
  'set_hottest_place(), which checks is_admin(). Every current one is '
  'expected to carry a published editor''s note; get_editor_note_tasks() '
  'lists those that do not.';

alter table public.hottest_places enable row level security;

revoke all on table public.hottest_places from public, anon, authenticated;
grant select (id, restaurant_id, marked_on, removed_on, created_at)
  on public.hottest_places to anon, authenticated;

create policy hottest_places_public_read on public.hottest_places
  for select to anon, authenticated
  using (true);

-- Marks (p_hottest true) or unmarks a restaurant. Marking one already
-- marked, or unmarking one that is not, changes nothing.
create function public.set_hottest_place(p_restaurant_id uuid, p_hottest boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Not an admin';
  end if;
  if not exists (select 1 from public.restaurants where id = p_restaurant_id) then
    raise exception 'No restaurant with id %', p_restaurant_id;
  end if;
  if p_hottest then
    insert into public.hottest_places (restaurant_id, marked_by)
    select p_restaurant_id, auth.uid()
     where not exists (
       select 1 from public.hottest_places
        where restaurant_id = p_restaurant_id and removed_on is null
     );
  else
    update public.hottest_places
       set removed_on = greatest(current_date, marked_on), removed_by = auth.uid()
     where restaurant_id = p_restaurant_id and removed_on is null;
  end if;
end;
$$;

revoke execute on function public.set_hottest_place(uuid, boolean) from public, anon;
grant execute on function public.set_hottest_place(uuid, boolean) to authenticated;

-- What the Community hero shows: current picks of open restaurants, the
-- latest first, with the same card fields restaurant_rankings carries.
create view public.hottest_places_current
with (security_invoker = true)
as
select
  rf.id as restaurant_id,
  rf.name,
  rf.city_name as city,
  rf.flag_emoji as country_flag,
  rf.michelin_stars,
  rf.card_photo_url,
  rf.card_focus_x,
  rf.card_focus_y,
  rf.card_zoom,
  h.marked_on
from public.hottest_places h
join public.restaurants_full rf on rf.id = h.restaurant_id
where h.removed_on is null
  and rf.status = 'open'
order by h.marked_on desc, h.created_at desc;

grant select on public.hottest_places_current to anon, authenticated;

-- Review's tasks: every current hottest place (open or not) without a
-- published editor's note, the longest waiting first. has_draft says a
-- draft is already started.
create function public.get_editor_note_tasks()
returns table (
  venue_type text,
  venue_id uuid,
  venue_name text,
  venue_city text,
  marked_on date,
  has_draft boolean
)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.can_write_editor_notes() then
    raise exception 'Not allowed to write editor''s notes';
  end if;
  return query
    select 'restaurant'::text, r.id, r.name, c.name, h.marked_on,
           exists (select 1 from public.editor_notes d
                    where d.venue_type = 'restaurant' and d.venue_id = r.id)
      from public.hottest_places h
      join public.restaurants r on r.id = h.restaurant_id
      left join public.cities c on c.id = r.city_id
     where h.removed_on is null
       and not exists (
         select 1 from public.editor_notes n
          where n.venue_type = 'restaurant'
            and n.venue_id = r.id
            and n.published_at is not null
       )
     order by h.marked_on, r.name;
end;
$$;

revoke execute on function public.get_editor_note_tasks() from public, anon;
grant execute on function public.get_editor_note_tasks() to authenticated;

commit;
