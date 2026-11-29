-- Member lists: a member's own lists of favourite restaurants and hotels,
-- shared with friends in the app or with anyone through a link.
--
-- Asked for by the product owner on 2026-11-29 ("Ik wil ook dat
-- gebruikers ook hun eigen lijstjes kunnen maken met favoriete
-- restaurants en dat ze die lijstjes ook weer kunnen delen met vrienden
-- in de app maar ook makkelijk kunnen delen naar mensen buiten de app").
-- Choices made by the product owner the same day, in the session that
-- wrote this:
--   - each list has its own setting: private (the default), friends, or
--     anyone with the link. Friends also see a link list. One stable
--     link per list, which the member can reset to cut off old copies;
--   - the public page mantelier.app/l/<token> shows the maker's first
--     name only: no photo, no username, no way to their profile;
--   - a short note per entry (280 characters) and an optional
--     description for the list, shown wherever the list is shown;
--   - someone who may see a list can follow it (it stays under their
--     lists and changes with the maker's, no notifications) and can save
--     a copy of their own;
--   - restaurants and hotels.
--
-- Written 2026-11-29 on claude/member-lists. The number is sort order,
-- not a date: it follows 20261101990000, the highest migration on any
-- open branch that day (the Explore branch, unapplied), with a gap so
-- that branch can add its next ones without a clash. Nothing earlier
-- depends on it and it depends on nothing in flight.
--
-- PREPARED, NOT APPLIED until the product owner says yes.
--
-- Who sees what (member_list_access below is the one place it is
-- decided):
--   owner        everything, always;
--   friend       a friends or link list of an accepted friend;
--   link holder  a link list, given its current token;
--   follower     a link list they followed through its current token
--                (a reset link ends that); a friend who followed keeps it
--                while they are friends and the list is not private;
--   blocked      nothing, either direction, even with the link;
--   anon         only get_public_member_list, only a link list, and only
--                the maker's first name.
-- Members who turned off being findable are unaffected: a list reaches
-- a stranger only through a link its maker chose to send, and even then
-- carries nothing that leads to the profile.
--
-- Purely additive. Shipped builds never read these tables.

begin;

-- ============================================================
-- 1. Tables
-- ============================================================

create table public.member_lists (
  id           uuid primary key default gen_random_uuid(),
  owner_id     uuid not null default auth.uid()
                 references public.profiles(id) on delete cascade,
  title        text not null
                 check (char_length(btrim(title)) between 1 and 80),
  description  text
                 check (description is null or char_length(description) <= 500),
  visibility   text not null default 'private'
                 check (visibility in ('private', 'friends', 'link')),
  -- 22 url-safe characters, set by the insert trigger below and changed
  -- only by reset_member_list_link. What mantelier.app/l/<token> carries.
  share_token  text not null unique,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create index member_lists_owner_idx on public.member_lists (owner_id, updated_at desc);

create table public.member_list_items (
  id           uuid primary key default gen_random_uuid(),
  list_id      uuid not null references public.member_lists(id) on delete cascade,
  -- Polymorphic like wishlist and visits: no foreign key on entity_id;
  -- the trigger below checks the venue exists when it is added.
  entity_type  text not null check (entity_type in ('restaurant', 'hotel')),
  entity_id    uuid not null,
  note         text check (note is null or char_length(note) <= 280),
  position     integer not null default 0,
  added_at     timestamptz not null default now(),
  unique (list_id, entity_type, entity_id)
);

create index member_list_items_list_idx on public.member_list_items (list_id, position);

create table public.member_list_follows (
  user_id      uuid not null references public.profiles(id) on delete cascade,
  list_id      uuid not null references public.member_lists(id) on delete cascade,
  -- The token the list was followed through, or null when followed as a
  -- friend. Access through a link lasts only while it is the current one.
  via_token    text,
  followed_at  timestamptz not null default now(),
  primary key (user_id, list_id)
);

create index member_list_follows_list_idx on public.member_list_follows (list_id);

alter table public.member_lists enable row level security;
alter table public.member_list_items enable row level security;
alter table public.member_list_follows enable row level security;

-- ============================================================
-- 2. Access (internal helpers first)
-- ============================================================

create function public.member_list_new_token()
returns text
language sql
volatile
set search_path = public
as $$
  select left(rtrim(translate(encode(
    decode(replace(gen_random_uuid()::text, '-', ''), 'hex')
    || decode(replace(gen_random_uuid()::text, '-', ''), 'hex'),
    'base64'), '+/', '-_'), '='), 22);
$$;

revoke execute on function public.member_list_new_token() from public, anon, authenticated;

-- Whether two members have blocked each other, either way round.
create function public.member_list_blocked(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'blocked'
      and least(f.requester_id, f.addressee_id) = least(p_a, p_b)
      and greatest(f.requester_id, f.addressee_id) = greatest(p_a, p_b)
  );
$$;

revoke execute on function public.member_list_blocked(uuid, uuid) from public, anon, authenticated;

create function public.member_list_are_friends(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and least(f.requester_id, f.addressee_id) = least(p_a, p_b)
      and greatest(f.requester_id, f.addressee_id) = greatest(p_a, p_b)
  );
$$;

revoke execute on function public.member_list_are_friends(uuid, uuid) from public, anon, authenticated;

-- How [p_viewer] may see [p_list]: 'owner', 'friend', 'link', 'follower',
-- or null for not at all. [p_token] is the token the viewer holds, if any.
create function public.member_list_access(
  p_list public.member_lists,
  p_viewer uuid,
  p_token text default null
)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select case
    when p_list.id is null then null
    when p_viewer is not null and p_list.owner_id = p_viewer then 'owner'
    when p_viewer is not null
         and public.member_list_blocked(p_list.owner_id, p_viewer) then null
    when p_viewer is not null
         and p_list.visibility in ('friends', 'link')
         and public.member_list_are_friends(p_list.owner_id, p_viewer) then 'friend'
    when p_list.visibility = 'link'
         and p_token is not null and p_token = p_list.share_token then 'link'
    when p_viewer is not null
         and p_list.visibility = 'link'
         and exists (
           select 1 from public.member_list_follows f
           where f.list_id = p_list.id and f.user_id = p_viewer
             and f.via_token = p_list.share_token
         ) then 'follower'
    else null
  end;
$$;

revoke execute on function public.member_list_access(public.member_lists, uuid, text) from public, anon, authenticated;

-- For the policies below: may the caller see this list without a token.
-- Policies run as the caller, so this one is granted to authenticated.
create function public.can_view_member_list(p_list_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.member_list_access(l, auth.uid()) is not null
    from public.member_lists l
   where l.id = p_list_id;
$$;

revoke execute on function public.can_view_member_list(uuid) from public, anon;
grant execute on function public.can_view_member_list(uuid) to authenticated;

-- ============================================================
-- 3. Policies and grants
-- ============================================================

-- Reads: the owner, and whoever member_list_access lets in without a
-- token. Holding a link reads through get_member_list instead.
create policy member_lists_select on public.member_lists
  for select to authenticated
  using (owner_id = auth.uid() or public.can_view_member_list(id));

create policy member_lists_insert on public.member_lists
  for insert to authenticated
  with check (owner_id = auth.uid());

create policy member_lists_update on public.member_lists
  for update to authenticated
  using (owner_id = auth.uid())
  with check (owner_id = auth.uid());

create policy member_lists_delete on public.member_lists
  for delete to authenticated
  using (owner_id = auth.uid());

create policy member_list_items_select on public.member_list_items
  for select to authenticated
  using (public.can_view_member_list(list_id));

create policy member_list_items_insert on public.member_list_items
  for insert to authenticated
  with check (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid()
  ));

create policy member_list_items_update on public.member_list_items
  for update to authenticated
  using (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid()
  ))
  with check (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid()
  ));

create policy member_list_items_delete on public.member_list_items
  for delete to authenticated
  using (exists (
    select 1 from public.member_lists l
    where l.id = list_id and l.owner_id = auth.uid()
  ));

-- A member sees and ends their own follows; following goes through
-- follow_member_list, which checks access. The maker gets a count only.
create policy member_list_follows_select on public.member_list_follows
  for select to authenticated
  using (user_id = auth.uid());

create policy member_list_follows_delete on public.member_list_follows
  for delete to authenticated
  using (user_id = auth.uid());

-- Column grants: share_token, owner_id and the timestamps are never a
-- client write; nor is an item's list or venue after it was added.
revoke all on public.member_lists from anon, authenticated;
revoke all on public.member_list_items from anon, authenticated;
revoke all on public.member_list_follows from anon, authenticated;

grant select, delete on public.member_lists to authenticated;
grant insert (title, description, visibility) on public.member_lists to authenticated;
grant update (title, description, visibility) on public.member_lists to authenticated;

grant select, delete on public.member_list_items to authenticated;
grant insert (list_id, entity_type, entity_id, note, position) on public.member_list_items to authenticated;
grant update (note) on public.member_list_items to authenticated;

grant select, delete on public.member_list_follows to authenticated;

-- ============================================================
-- 4. Triggers
-- ============================================================

-- A new list: its own token (the client cannot send one: no column
-- grant), and at most 100 per member.
create function public.member_lists_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.share_token := public.member_list_new_token();
  new.title := btrim(new.title);
  new.created_at := now();
  new.updated_at := now();
  -- owner_id: a client insert is held to auth.uid() by member_lists_insert;
  -- copy_member_list sets it itself.
  if (select count(*) from public.member_lists where owner_id = new.owner_id) >= 100 then
    raise exception 'You have 100 lists already. Remove one first.'
      using errcode = '54000';
  end if;
  return new;
end;
$$;

revoke execute on function public.member_lists_before_insert() from public, anon, authenticated;

create trigger member_lists_before_insert
  before insert on public.member_lists
  for each row execute function public.member_lists_before_insert();

create function public.member_lists_before_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.title := btrim(new.title);
  new.updated_at := now();
  return new;
end;
$$;

revoke execute on function public.member_lists_before_update() from public, anon, authenticated;

create trigger member_lists_before_update
  before update on public.member_lists
  for each row execute function public.member_lists_before_update();

-- A new entry: the venue must exist, a list holds at most 200, and it
-- goes to the end unless a position was given.
create function public.member_list_items_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.entity_type = 'restaurant'
     and not exists (select 1 from public.restaurants where id = new.entity_id) then
    raise exception 'That restaurant could not be found' using errcode = '23503';
  end if;
  if new.entity_type = 'hotel'
     and not exists (select 1 from public.hotels where id = new.entity_id) then
    raise exception 'That hotel could not be found' using errcode = '23503';
  end if;
  if (select count(*) from public.member_list_items where list_id = new.list_id) >= 200 then
    raise exception 'A list holds up to 200 places.' using errcode = '54000';
  end if;
  if new.position is null or new.position = 0 then
    new.position := coalesce(
      (select max(position) from public.member_list_items where list_id = new.list_id), 0
    ) + 1;
  end if;
  new.note := nullif(btrim(new.note), '');
  new.added_at := now();
  return new;
end;
$$;

revoke execute on function public.member_list_items_before_insert() from public, anon, authenticated;

create trigger member_list_items_before_insert
  before insert on public.member_list_items
  for each row execute function public.member_list_items_before_insert();

create function public.member_list_items_before_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.note := nullif(btrim(new.note), '');
  return new;
end;
$$;

revoke execute on function public.member_list_items_before_update() from public, anon, authenticated;

create trigger member_list_items_before_update
  before update of note on public.member_list_items
  for each row execute function public.member_list_items_before_update();

-- Any change to the entries moves the list's updated_at, so lists sort
-- by when they last changed.
create function public.member_list_items_touch_list()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.member_lists
     set updated_at = now()
   where id = coalesce(new.list_id, old.list_id);
  return null;
end;
$$;

revoke execute on function public.member_list_items_touch_list() from public, anon, authenticated;

create trigger member_list_items_touch_list
  after insert or update or delete on public.member_list_items
  for each row execute function public.member_list_items_touch_list();

-- ============================================================
-- 5. Reading a list
-- ============================================================

-- One list's entries with what a card needs to name them. Internal.
create function public.member_list_entries(p_list_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(e order by e.position, e.added_at), '[]'::jsonb)
    from (
      select i.id, i.entity_type, i.entity_id, i.note, i.position, i.added_at,
             v.name, v.city, v.country, v.country_code,
             v.michelin_stars, v.michelin_keys,
             v.card_photo_url, v.card_focus_x, v.card_focus_y, v.card_zoom
        from public.member_list_items i
        join lateral (
          select r.name, c.name as city, co.name as country, c.country_code,
                 r.michelin_stars::smallint as michelin_stars, null::smallint as michelin_keys,
                 r.card_photo_url, r.card_focus_x, r.card_focus_y, r.card_zoom
            from public.restaurants_full r
            left join public.cities c on c.id = r.city_id
            left join public.countries co on co.country_code = c.country_code
           where i.entity_type = 'restaurant' and r.id = i.entity_id
          union all
          select h.name, c.name, co.name, c.country_code,
                 null::smallint, h.michelin_keys::smallint,
                 h.card_photo_url, h.card_focus_x, h.card_focus_y, h.card_zoom
            from public.hotels_full h
            left join public.cities c on c.id = h.city_id
            left join public.countries co on co.country_code = c.country_code
           where i.entity_type = 'hotel' and h.id = i.entity_id
        ) v on true
       where i.list_id = p_list_id
    ) e;
$$;

revoke execute on function public.member_list_entries(uuid) from public, anon, authenticated;

create function public.member_list_first_name(p_owner uuid)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select nullif(split_part(btrim(coalesce(p.display_name, '')), ' ', 1), '')
    from public.profiles p
   where p.id = p_owner;
$$;

revoke execute on function public.member_list_first_name(uuid) from public, anon, authenticated;

-- A list for a signed-in member, by id (owner, friend, follower) or by
-- token (link holder). Null when they may not see it. The maker is named
-- in full and linked (owner_id) only for the owner and friends; anyone
-- else gets the first name alone. The token, visibility and follower
-- count are for the owner only.
create function public.get_member_list(p_list_id uuid default null, p_token text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_list public.member_lists;
  v_access text;
  v_owner boolean;
  v_friend boolean;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if p_list_id is not null then
    select * into v_list from public.member_lists where id = p_list_id;
  elsif p_token is not null then
    select * into v_list from public.member_lists where share_token = p_token;
  end if;
  v_access := public.member_list_access(v_list, v_uid, p_token);
  if v_access is null then
    return null;
  end if;
  v_owner := v_access = 'owner';
  v_friend := v_owner or public.member_list_are_friends(v_list.owner_id, v_uid);

  return jsonb_build_object(
    'id', v_list.id,
    'title', v_list.title,
    'description', v_list.description,
    'updated_at', v_list.updated_at,
    'access', v_access,
    'is_owner', v_owner,
    'owner_id', case when v_friend then v_list.owner_id end,
    'owner_name', case
      when v_friend then (select p.display_name from public.profiles p where p.id = v_list.owner_id)
      else public.member_list_first_name(v_list.owner_id)
    end,
    'visibility', case when v_owner then v_list.visibility end,
    'share_token', case when v_owner then v_list.share_token end,
    'follower_count', case when v_owner then
      (select count(*) from public.member_list_follows f where f.list_id = v_list.id) end,
    'is_following', exists (
      select 1 from public.member_list_follows f
      where f.list_id = v_list.id and f.user_id = v_uid
    ),
    'items', public.member_list_entries(v_list.id)
  );
end;
$$;

revoke execute on function public.get_member_list(uuid, text) from public, anon;
grant execute on function public.get_member_list(uuid, text) to authenticated;

-- The website's page, mantelier.app/l/<token>: the one function here
-- deliberately executable by anon. Only a list set to "anyone with the
-- link", and of its maker only the first name. A signed-in caller who
-- blocked or was blocked by the maker gets nothing.
create function public.get_public_member_list(p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_list public.member_lists;
begin
  if p_token is null or char_length(p_token) <> 22 then
    return jsonb_build_object('state', 'unavailable');
  end if;
  select * into v_list from public.member_lists where share_token = p_token;
  if v_list.id is null
     or v_list.visibility <> 'link'
     or (auth.uid() is not null and public.member_list_blocked(v_list.owner_id, auth.uid())) then
    return jsonb_build_object('state', 'unavailable');
  end if;
  return jsonb_build_object(
    'state', 'open',
    'title', v_list.title,
    'description', v_list.description,
    'maker_first_name', public.member_list_first_name(v_list.owner_id),
    'updated_at', v_list.updated_at,
    'items', (
      select coalesce(jsonb_agg(
        e.value - 'id' - 'added_at' - 'position'
      ), '[]'::jsonb)
      from jsonb_array_elements(public.member_list_entries(v_list.id)) e
    )
  );
end;
$$;

revoke execute on function public.get_public_member_list(text) from public, anon;
grant execute on function public.get_public_member_list(text) to anon, authenticated;

-- ============================================================
-- 6. Overviews
-- ============================================================

-- The first entry's card photo, for a list's tile.
create function public.member_list_cover(p_list_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select e.value - 'note'
    from jsonb_array_elements(public.member_list_entries(p_list_id)) e
   where e.value ->> 'card_photo_url' is not null
   limit 1;
$$;

revoke execute on function public.member_list_cover(uuid) from public, anon, authenticated;

-- The caller's own lists, newest change first.
create function public.get_my_member_lists()
returns table (
  id uuid,
  title text,
  description text,
  visibility text,
  share_token text,
  item_count integer,
  follower_count integer,
  updated_at timestamptz,
  cover jsonb
)
language sql
stable
security definer
set search_path = public
as $$
  select l.id, l.title, l.description, l.visibility, l.share_token,
         (select count(*)::int from public.member_list_items i where i.list_id = l.id),
         (select count(*)::int from public.member_list_follows f where f.list_id = l.id),
         l.updated_at,
         public.member_list_cover(l.id)
    from public.member_lists l
   where l.owner_id = auth.uid()
   order by l.updated_at desc;
$$;

revoke execute on function public.get_my_member_lists() from public, anon;
grant execute on function public.get_my_member_lists() to authenticated;

-- Lists the caller follows and may still see. A list they lost access
-- to (made private, link reset, unfriended, blocked) drops out; the
-- follow row stays and counts again if access returns.
create function public.get_followed_member_lists()
returns table (
  id uuid,
  title text,
  owner_name text,
  item_count integer,
  updated_at timestamptz,
  cover jsonb
)
language sql
stable
security definer
set search_path = public
as $$
  select l.id, l.title,
         case when public.member_list_are_friends(l.owner_id, auth.uid())
              then (select p.display_name from public.profiles p where p.id = l.owner_id)
              else public.member_list_first_name(l.owner_id) end,
         (select count(*)::int from public.member_list_items i where i.list_id = l.id),
         l.updated_at,
         public.member_list_cover(l.id)
    from public.member_list_follows f
    join public.member_lists l on l.id = f.list_id
   where f.user_id = auth.uid()
     and public.member_list_access(l, auth.uid()) in ('friend', 'follower')
   order by l.updated_at desc;
$$;

revoke execute on function public.get_followed_member_lists() from public, anon;
grant execute on function public.get_followed_member_lists() to authenticated;

-- A friend's lists the caller may see, for their profile. Empty for
-- anyone who is not a friend (a link list is reached by its link alone).
create function public.get_member_lists_of(p_owner uuid)
returns table (
  id uuid,
  title text,
  description text,
  item_count integer,
  updated_at timestamptz,
  is_following boolean,
  cover jsonb
)
language sql
stable
security definer
set search_path = public
as $$
  select l.id, l.title, l.description,
         (select count(*)::int from public.member_list_items i where i.list_id = l.id),
         l.updated_at,
         exists (select 1 from public.member_list_follows f
                 where f.list_id = l.id and f.user_id = auth.uid()),
         public.member_list_cover(l.id)
    from public.member_lists l
   where l.owner_id = p_owner
     and p_owner <> auth.uid()
     and public.member_list_access(l, auth.uid()) = 'friend'
     and exists (select 1 from public.member_list_items i where i.list_id = l.id)
   order by l.updated_at desc;
$$;

revoke execute on function public.get_member_lists_of(uuid) from public, anon;
grant execute on function public.get_member_lists_of(uuid) to authenticated;

-- ============================================================
-- 7. Owner actions
-- ============================================================

-- A new link: the old one stops working at once, for the page and for
-- anyone who followed through it.
create function public.reset_member_list_link(p_list_id uuid)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_token text;
begin
  update public.member_lists
     set share_token = public.member_list_new_token()
   where id = p_list_id and owner_id = auth.uid()
  returning share_token into v_token;
  if v_token is null then
    raise exception 'That list could not be found' using errcode = 'P0002';
  end if;
  return v_token;
end;
$$;

revoke execute on function public.reset_member_list_link(uuid) from public, anon;
grant execute on function public.reset_member_list_link(uuid) to authenticated;

-- The entries in the order given. Ids not on the list are ignored;
-- entries left out keep their place after the given ones.
create function public.reorder_member_list_items(p_list_id uuid, p_item_ids uuid[])
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.member_lists where id = p_list_id and owner_id = auth.uid()
  ) then
    raise exception 'That list could not be found' using errcode = 'P0002';
  end if;
  update public.member_list_items i
     set position = o.ord
    from unnest(p_item_ids) with ordinality as o(item_id, ord)
   where i.id = o.item_id and i.list_id = p_list_id;
  update public.member_list_items i
     set position = coalesce(array_length(p_item_ids, 1), 0) + r.rn
    from (
      select id, row_number() over (order by position, added_at) as rn
        from public.member_list_items
       where list_id = p_list_id and not (id = any (coalesce(p_item_ids, '{}')))
    ) r
   where i.id = r.id;
end;
$$;

revoke execute on function public.reorder_member_list_items(uuid, uuid[]) from public, anon;
grant execute on function public.reorder_member_list_items(uuid, uuid[]) to authenticated;

-- ============================================================
-- 8. Following and copying
-- ============================================================

create function public.follow_member_list(p_list_id uuid, p_token text default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_list public.member_lists;
  v_access text;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  select * into v_list from public.member_lists where id = p_list_id;
  v_access := public.member_list_access(v_list, v_uid, p_token);
  if v_access is null then
    raise exception 'That list could not be found' using errcode = 'P0002';
  end if;
  if v_access = 'owner' then
    raise exception 'This is your own list' using errcode = '22023';
  end if;
  insert into public.member_list_follows (user_id, list_id, via_token)
  -- The token is kept whenever it is the current one, so a friend who
  -- followed through the link keeps the list if the friendship ends.
  values (v_uid, v_list.id,
          case when p_token is not null and p_token = v_list.share_token then p_token end)
  on conflict (user_id, list_id) do update
    set via_token = coalesce(excluded.via_token, public.member_list_follows.via_token);
end;
$$;

revoke execute on function public.follow_member_list(uuid, text) from public, anon;
grant execute on function public.follow_member_list(uuid, text) to authenticated;

-- A private copy of the caller's own, entries and notes included.
-- Nothing ties it back to the original.
create function public.copy_member_list(p_list_id uuid, p_token text default null)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_list public.member_lists;
  v_new uuid;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  select * into v_list from public.member_lists where id = p_list_id;
  if public.member_list_access(v_list, v_uid, p_token) is null then
    raise exception 'That list could not be found' using errcode = 'P0002';
  end if;
  insert into public.member_lists (owner_id, title, description, visibility)
  values (v_uid, v_list.title, v_list.description, 'private')
  returning id into v_new;
  insert into public.member_list_items (list_id, entity_type, entity_id, note, position)
  select v_new, i.entity_type, i.entity_id, i.note, i.position
    from public.member_list_items i
   where i.list_id = v_list.id
   order by i.position, i.added_at;
  return v_new;
end;
$$;

revoke execute on function public.copy_member_list(uuid, text) from public, anon;
grant execute on function public.copy_member_list(uuid, text) to authenticated;

commit;
