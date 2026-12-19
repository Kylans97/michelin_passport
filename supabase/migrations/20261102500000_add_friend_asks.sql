-- Ask your friends: a member asks friends where to go, and friends answer
-- with restaurants and hotels from the catalogue.
--
-- Written 2026-12-19. Product owner, 2026-12-19: "wat als je in de app ook
-- kan chatten met vrienden, of je bijvoorbeeld kan vragen om aanbevelingen
-- aan je vrienden in de app?", then "Ja, schrijf het plan", then "Het hoeft
-- niet gelinkt te zijn aan een trip. Je kan ook gewoon willen gaan eten en
-- niet weten wat er leuk zou zijn. Dus neem dat mee en bouw fase 1".
-- Plan: docs/Architecture/ASK_YOUR_FRIENDS_PLAN.md (phase 1). Its five
-- open questions were taken as proposed, with "where" optional and no trip.
--
-- 1. friend_asks, friend_ask_recipients, friend_ask_answers.
-- 2. can_see_friend_ask: the author, or a recipient who is still an
--    accepted friend of the author. Never across a block.
-- 3. RLS: reads only; every write goes through a function below. A
--    recipient sees their own recipient row only, never who else was asked.
--    Answers are visible to everyone who can see the ask; the answerer's
--    name only to the asker and the answerer's own friends.
-- 4. create_friend_ask: to all accepted friends or chosen ones, up to 50,
--    up to 5 open asks per member, open 14 days.
-- 5. answer_friend_ask (up to 5 places per friend per ask, one
--    notification per ask while unread), pass_friend_ask ("No idea", the
--    asker is never told), remove_friend_ask_answer, close_friend_ask,
--    delete_friend_ask; an ask's notifications go with it.
-- 6. get_friend_asks, get_friend_ask_answers.
-- 7. Notification types friend_ask_received and friend_ask_answered,
--    subject type friend_ask.
-- 8. Both pushed (send-push needs the matching change to word them).
-- 9. Every older reader hides the two types, so a shipped build never sees
--    a type it cannot show.
-- 10. get_notifications_v14 and get_unread_notification_count_v14, the
--     next build's pair; v13 is now v14 without the two types.
-- 11. Usage events and screens for the feature; a reported answer.
--
-- Filename: after the highest migration in production and on any branch
-- at writing time (20261102490000). REQUIRES it only as sort order. The
-- reader and check definitions in sections 7 to 11 are production's own
-- (read from a replay of every migration, which matches production's
-- ledger) with only the new values added. Not yet applied.
--
-- Every SECURITY DEFINER function created here has its execute revoked
-- from public and anon in this file (CLAUDE.md).

begin;

-- ============================================================
-- 1. Tables
-- ============================================================

create table public.friend_asks (
  id            uuid primary key default gen_random_uuid(),
  author_id     uuid not null references public.profiles(id) on delete cascade,
  question      text not null
    constraint friend_asks_question_length
    check (question = btrim(question) and char_length(question) between 1 and 200),
  -- Where, optional: a catalogue city, or only a country. An ask with no
  -- place is "anywhere".
  city_id       uuid references public.cities(id) on delete set null,
  country_code  text check (country_code is null or country_code ~ '^[A-Z]{2}$'),
  wants         text not null default 'restaurant'
    check (wants in ('restaurant', 'hotel', 'both')),
  created_at    timestamptz not null default now(),
  closes_at     timestamptz not null default now() + interval '14 days',
  closed_at     timestamptz
);

create index friend_asks_author_idx on public.friend_asks (author_id, created_at desc);

comment on table public.friend_asks is
  'A member''s question to friends about where to go, answered with '
  'restaurants and hotels from the catalogue. Open 14 days unless closed '
  'earlier. 20261102500000.';

create table public.friend_ask_recipients (
  ask_id     uuid not null references public.friend_asks(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  -- "No idea": the friend dismissed it. The asker is never told.
  passed_at  timestamptz,
  primary key (ask_id, user_id)
);

create index friend_ask_recipients_user_idx on public.friend_ask_recipients (user_id);

create table public.friend_ask_answers (
  id           uuid primary key default gen_random_uuid(),
  ask_id       uuid not null references public.friend_asks(id) on delete cascade,
  author_id    uuid not null references public.profiles(id) on delete cascade,
  entity_type  text not null check (entity_type in ('restaurant', 'hotel')),
  -- No foreign key, as everywhere entity_id is used; answer_friend_ask
  -- checks the venue exists.
  entity_id    uuid not null,
  note         text
    constraint friend_ask_answers_note_length
    check (note is null or (note = btrim(note) and char_length(note) between 1 and 280)),
  created_at   timestamptz not null default now(),
  unique (ask_id, author_id, entity_type, entity_id)
);

create index friend_ask_answers_ask_idx on public.friend_ask_answers (ask_id, created_at);

-- ============================================================
-- 2. Who can see an ask
-- ============================================================

-- The author, or a recipient who is still an accepted friend of the author
-- (a block ends the friendship row's 'accepted' status, so never across a
-- block).
create function public.can_see_friend_ask(p_ask_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.friend_asks a
     where a.id = p_ask_id
       and auth.uid() is not null
       and (a.author_id = auth.uid()
            or (exists (select 1 from public.friend_ask_recipients r
                         where r.ask_id = a.id and r.user_id = auth.uid())
                and public.is_friend(a.author_id)))
  );
$$;

revoke execute on function public.can_see_friend_ask(uuid) from public, anon;
grant execute on function public.can_see_friend_ask(uuid) to authenticated;

-- Whether two members are accepted friends (is_friend only asks about the
-- caller).
create function public.friend_ask_are_friends(p_a uuid, p_b uuid)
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

revoke execute on function public.friend_ask_are_friends(uuid, uuid) from public, anon, authenticated;

-- ============================================================
-- 3. RLS: reads only, writes through the functions below
-- ============================================================

alter table public.friend_asks enable row level security;
alter table public.friend_ask_recipients enable row level security;
alter table public.friend_ask_answers enable row level security;

revoke all on public.friend_asks from anon, authenticated;
revoke all on public.friend_ask_recipients from anon, authenticated;
revoke all on public.friend_ask_answers from anon, authenticated;
grant select on public.friend_asks to authenticated;
grant select on public.friend_ask_answers to authenticated;
grant select on public.friend_ask_recipients to authenticated;

create policy friend_asks_select on public.friend_asks
  for select to authenticated
  using (public.can_see_friend_ask(id));

-- Your own row only: who else was asked is never listed to a recipient.
create policy friend_ask_recipients_select on public.friend_ask_recipients
  for select to authenticated
  using (user_id = auth.uid()
         or exists (select 1 from public.friend_asks a
                     where a.id = ask_id and a.author_id = auth.uid()));

-- Every answer on an ask you can see, except across a block, and except an
-- answer whose author is no longer a friend of the asker. A function, so
-- the friendship of two other members is never something a caller can ask
-- about directly.
create function public.can_see_friend_ask_answer(p_answer_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.friend_ask_answers x
      join public.friend_asks a on a.id = x.ask_id
     where x.id = p_answer_id
       and public.can_see_friend_ask(a.id)
       and not public.member_list_blocked(x.author_id, auth.uid())
       and public.friend_ask_are_friends(a.author_id, x.author_id)
  );
$$;

revoke execute on function public.can_see_friend_ask_answer(uuid) from public, anon;
grant execute on function public.can_see_friend_ask_answer(uuid) to authenticated;

create policy friend_ask_answers_select on public.friend_ask_answers
  for select to authenticated
  using (public.can_see_friend_ask_answer(id));

-- ============================================================
-- 4. Asking
-- ============================================================

-- Sends a question to all accepted friends (p_all_friends) or to the
-- friends listed. Members who are not accepted friends are left out
-- silently. Returns the new ask's id.
create function public.create_friend_ask(
  p_question     text,
  p_city_id      uuid default null,
  p_country_code text default null,
  p_wants        text default 'restaurant',
  p_recipient_ids uuid[] default null,
  p_all_friends  boolean default false
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_question text := btrim(coalesce(p_question, ''));
  v_country text := upper(nullif(btrim(coalesce(p_country_code, '')), ''));
  v_ids uuid[];
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  if char_length(v_question) not between 1 and 200 then
    raise exception 'A question is 1 to 200 characters.' using errcode = '22023';
  end if;
  if p_wants not in ('restaurant', 'hotel', 'both') then
    raise exception 'Ask for restaurants, hotels or both.' using errcode = '22023';
  end if;
  if p_city_id is not null then
    select c.country_code into v_country from public.cities c where c.id = p_city_id;
    if v_country is null then
      raise exception 'Unknown city.' using errcode = 'P0002';
    end if;
  end if;

  if (select count(*) from public.friend_asks
       where author_id = v_uid and closed_at is null and closes_at > now()) >= 5 then
    raise exception 'You can have up to 5 open questions.' using errcode = '54000';
  end if;

  select array_agg(distinct friend_id) into v_ids
    from (
      select case when f.requester_id = v_uid then f.addressee_id else f.requester_id end as friend_id
        from public.friendships f
       where f.status = 'accepted'
         and (f.requester_id = v_uid or f.addressee_id = v_uid)
    ) fr
   where coalesce(p_all_friends, false)
      or fr.friend_id = any (coalesce(p_recipient_ids, '{}'));

  if v_ids is null or cardinality(v_ids) = 0 then
    raise exception 'Choose at least one friend.' using errcode = '22023';
  end if;
  if cardinality(v_ids) > 50 then
    raise exception 'You can ask up to 50 friends at once.' using errcode = '54000';
  end if;

  insert into public.friend_asks (author_id, question, city_id, country_code, wants)
  values (v_uid, v_question, p_city_id, v_country, p_wants)
  returning id into v_id;

  insert into public.friend_ask_recipients (ask_id, user_id)
  select v_id, unnest(v_ids);

  insert into public.notifications (recipient_id, type, subject_type, subject_id)
  select unnest(v_ids), 'friend_ask_received', 'friend_ask', v_id;

  return v_id;
end;
$$;

revoke execute on function public.create_friend_ask(text, uuid, text, text, uuid[], boolean) from public, anon;
grant execute on function public.create_friend_ask(text, uuid, text, text, uuid[], boolean) to authenticated;

-- ============================================================
-- 5. Answering
-- ============================================================

-- Suggests a restaurant or hotel for an open ask you were sent. The same
-- place twice returns the first answer, with the new note if one is given.
-- The asker gets one notification per ask while it is unread.
create function public.answer_friend_ask(
  p_ask_id      uuid,
  p_entity_type text,
  p_entity_id   uuid,
  p_note        text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_ask public.friend_asks;
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;
  select * into v_ask from public.friend_asks where id = p_ask_id;
  if v_ask.id is null or v_ask.author_id = v_uid
     or not exists (select 1 from public.friend_ask_recipients
                     where ask_id = p_ask_id and user_id = v_uid)
     or not public.is_friend(v_ask.author_id) then
    raise exception 'This question is no longer available.' using errcode = 'P0002';
  end if;
  if v_ask.closed_at is not null or v_ask.closes_at <= now() then
    raise exception 'This question is closed.' using errcode = '55000';
  end if;
  if v_note is not null and char_length(v_note) > 280 then
    raise exception 'A note is up to 280 characters.' using errcode = '22023';
  end if;
  if p_entity_type = 'restaurant' then
    if v_ask.wants = 'hotel' then
      raise exception 'This question asks for hotels.' using errcode = '22023';
    end if;
    if not exists (select 1 from public.restaurants where id = p_entity_id) then
      raise exception 'Unknown restaurant.' using errcode = 'P0002';
    end if;
  elsif p_entity_type = 'hotel' then
    if v_ask.wants = 'restaurant' then
      raise exception 'This question asks for restaurants.' using errcode = '22023';
    end if;
    if not exists (select 1 from public.hotels where id = p_entity_id) then
      raise exception 'Unknown hotel.' using errcode = 'P0002';
    end if;
  else
    raise exception 'An answer is a restaurant or a hotel.' using errcode = '22023';
  end if;

  select id into v_id from public.friend_ask_answers
   where ask_id = p_ask_id and author_id = v_uid
     and entity_type = p_entity_type and entity_id = p_entity_id;
  if v_id is not null then
    if v_note is not null then
      update public.friend_ask_answers set note = v_note where id = v_id;
    end if;
    return v_id;
  end if;

  if (select count(*) from public.friend_ask_answers
       where ask_id = p_ask_id and author_id = v_uid) >= 5 then
    raise exception 'You can suggest up to 5 places for one question.' using errcode = '54000';
  end if;

  insert into public.friend_ask_answers (ask_id, author_id, entity_type, entity_id, note)
  values (p_ask_id, v_uid, p_entity_type, p_entity_id, v_note)
  returning id into v_id;

  update public.friend_ask_recipients set passed_at = null
   where ask_id = p_ask_id and user_id = v_uid;

  -- One notification per ask while unread: a new answer brings it to the
  -- top again instead of adding another.
  update public.notifications set created_at = now()
   where recipient_id = v_ask.author_id and type = 'friend_ask_answered'
     and subject_id = p_ask_id and is_read = false;
  if not found then
    insert into public.notifications (recipient_id, type, subject_type, subject_id)
    values (v_ask.author_id, 'friend_ask_answered', 'friend_ask', p_ask_id);
  end if;

  return v_id;
end;
$$;

revoke execute on function public.answer_friend_ask(uuid, text, uuid, text) from public, anon;
grant execute on function public.answer_friend_ask(uuid, text, uuid, text) to authenticated;

-- "No idea": the recipient dismisses an ask. The asker is never told.
create function public.pass_friend_ask(p_ask_id uuid)
returns void
language sql
security definer
set search_path = public
as $$
  update public.friend_ask_recipients set passed_at = now()
   where ask_id = p_ask_id and user_id = auth.uid();
  update public.notifications set is_read = true
   where recipient_id = auth.uid() and type = 'friend_ask_received'
     and subject_id = p_ask_id;
$$;

revoke execute on function public.pass_friend_ask(uuid) from public, anon;
grant execute on function public.pass_friend_ask(uuid) to authenticated;

-- Removes an answer: its author, or the asker.
create function public.remove_friend_ask_answer(p_answer_id uuid)
returns void
language sql
security definer
set search_path = public
as $$
  delete from public.friend_ask_answers x
   where x.id = p_answer_id
     and (x.author_id = auth.uid()
          or exists (select 1 from public.friend_asks a
                      where a.id = x.ask_id and a.author_id = auth.uid()));
$$;

revoke execute on function public.remove_friend_ask_answer(uuid) from public, anon;
grant execute on function public.remove_friend_ask_answer(uuid) to authenticated;

-- Closes your ask early. Answers stay readable.
create function public.close_friend_ask(p_ask_id uuid)
returns void
language sql
security definer
set search_path = public
as $$
  update public.friend_asks set closed_at = now()
   where id = p_ask_id and author_id = auth.uid() and closed_at is null;
$$;

revoke execute on function public.close_friend_ask(uuid) from public, anon;
grant execute on function public.close_friend_ask(uuid) to authenticated;

-- Deletes your ask, its answers and its notifications.
create function public.delete_friend_ask(p_ask_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (select 1 from public.friend_asks
                  where id = p_ask_id and author_id = auth.uid()) then
    return;
  end if;
  delete from public.notifications
   where subject_type = 'friend_ask' and subject_id = p_ask_id;
  delete from public.friend_asks where id = p_ask_id;
end;
$$;

revoke execute on function public.delete_friend_ask(uuid) from public, anon;
grant execute on function public.delete_friend_ask(uuid) to authenticated;

-- Notifications of an ask go with it, however it is deleted (an account
-- deletion cascades here too).
create function public.friend_asks_after_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.notifications
   where subject_type = 'friend_ask' and subject_id = old.id;
  return null;
end;
$$;

revoke execute on function public.friend_asks_after_delete() from public, anon, authenticated;

create trigger friend_asks_after_delete
  after delete on public.friend_asks
  for each row execute function public.friend_asks_after_delete();

-- ============================================================
-- 6. Reading
-- ============================================================

-- Your asks and the asks sent to you that you can still see, newest first.
create function public.get_friend_asks()
returns table (
  id uuid,
  is_mine boolean,
  author_id uuid,
  author_username text,
  author_display_name text,
  author_avatar_url text,
  question text,
  city_id uuid,
  city_name text,
  country_code text,
  wants text,
  created_at timestamptz,
  closes_at timestamptz,
  is_open boolean,
  answer_count integer,
  my_answer_count integer,
  passed boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select a.id, a.author_id = auth.uid(),
         p.id, p.username, p.display_name, p.avatar_url,
         a.question, a.city_id, c.name, a.country_code, a.wants,
         a.created_at, a.closes_at,
         a.closed_at is null and a.closes_at > now(),
         (select count(*)::integer from public.friend_ask_answers x
           where x.ask_id = a.id
             and not public.member_list_blocked(x.author_id, auth.uid())
             and public.friend_ask_are_friends(a.author_id, x.author_id)),
         (select count(*)::integer from public.friend_ask_answers x
           where x.ask_id = a.id and x.author_id = auth.uid()),
         coalesce((select r.passed_at is not null from public.friend_ask_recipients r
                    where r.ask_id = a.id and r.user_id = auth.uid()), false)
    from public.friend_asks a
    join public.profiles p on p.id = a.author_id
    left join public.cities c on c.id = a.city_id
   where public.can_see_friend_ask(a.id)
   order by a.created_at desc;
$$;

revoke execute on function public.get_friend_asks() from public, anon;
grant execute on function public.get_friend_asks() to authenticated;

-- One ask's answers, oldest first, with the venue and who suggested it.
-- The answerer's name shows to the asker and to the answerer's own
-- friends; to anyone else the answer is "a friend of" the asker.
create function public.get_friend_ask_answers(p_ask_id uuid)
returns table (
  id uuid,
  is_mine boolean,
  author_id uuid,
  author_username text,
  author_display_name text,
  author_avatar_url text,
  entity_type text,
  entity_id uuid,
  venue_name text,
  venue_city text,
  note text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select x.id, x.author_id = auth.uid(),
         case when shown then p.id end,
         case when shown then p.username end,
         case when shown then p.display_name end,
         case when shown then p.avatar_url end,
         x.entity_type, x.entity_id,
         coalesce(r.name, h.name),
         coalesce(rc.name, hc.name),
         x.note, x.created_at
    from public.friend_asks a
    join public.friend_ask_answers x on x.ask_id = a.id
    join public.profiles p on p.id = x.author_id
    left join public.restaurants r on x.entity_type = 'restaurant' and r.id = x.entity_id
    left join public.cities rc on rc.id = r.city_id
    left join public.hotels h on x.entity_type = 'hotel' and h.id = x.entity_id
    left join public.cities hc on hc.id = h.city_id
    cross join lateral (
      select (a.author_id = auth.uid() or x.author_id = auth.uid()
              or public.is_friend(x.author_id)) as shown
    ) s
   where a.id = p_ask_id
     and public.can_see_friend_ask(a.id)
     and not public.member_list_blocked(x.author_id, auth.uid())
     and public.friend_ask_are_friends(a.author_id, x.author_id)
     and coalesce(r.id, h.id) is not null
   order by x.created_at;
$$;

revoke execute on function public.get_friend_ask_answers(uuid) from public, anon;
grant execute on function public.get_friend_ask_answers(uuid) to authenticated;

-- ============================================================
-- 7. Notification types
-- ============================================================

alter table notifications
  drop constraint notifications_type_check,
  add constraint notifications_type_check CHECK ((type = ANY (ARRAY['friend_request_received'::text, 'friend_request_accepted'::text, 'missing_listing_added'::text, 'venue_invite_received'::text, 'venue_invite_accepted'::text, 'venue_invite_declined'::text, 'venue_claim_received'::text, 'venue_claim_approved'::text, 'venue_claim_rejected'::text, 'venue_about_approved'::text, 'venue_about_rejected'::text, 'venue_photo_approved'::text, 'venue_photo_rejected'::text, 'event_approved'::text, 'event_rejected'::text, 'trip_invite_received'::text, 'trip_invite_accepted'::text, 'followed_venue_event'::text, 'birthday'::text, 'booking_window_opening'::text, 'invite_link_accepted'::text, 'invite_link_join_request'::text, 'invite_link_join_approved'::text, 'invite_link_join_declined'::text, 'visit_tag_received'::text, 'visit_tag_accepted'::text, 'chapeau_received'::text, 'group_invite_received'::text, 'group_post_added'::text, 'group_list_added'::text, 'group_post_chapeau'::text, 'hottest_place_added'::text, 'trip_tip_received'::text, 'friend_challenge_completed'::text, 'group_challenge_completed'::text, 'friend_ask_received'::text, 'friend_ask_answered'::text])));

alter table notifications
  drop constraint notifications_subject_type_check,
  add constraint notifications_subject_type_check CHECK ((subject_type = ANY (ARRAY['friendship'::text, 'missing_listing_report'::text, 'venue_invite'::text, 'venue_claim'::text, 'venue_about_submission'::text, 'venue_photo_submission'::text, 'event'::text, 'planned_trip_member'::text, 'profile'::text, 'booking_reminder'::text, 'invite_link_redemption'::text, 'visit_companion'::text, 'visit'::text, 'event_stamp'::text, 'group_member'::text, 'group_post'::text, 'member_list'::text, 'hottest_place'::text, 'trip_tip'::text, 'challenge_completion'::text, 'group_challenge_completion'::text, 'friend_ask'::text])));

-- ============================================================
-- 8. Push: both new types are pushed (send-push sends them under the
--    friends setting). Production's definition with the two types added.
-- ============================================================

CREATE OR REPLACE FUNCTION public.notify_push_for_notifications()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'vault'
AS $function$
declare
  v_secret text;
  v_ids uuid[];
  v_chunk uuid[];
  v_offset int := 0;
begin
  select array_agg(id) into v_ids
    from new_rows
   where type in ('friend_request_received', 'followed_venue_event', 'birthday',
                  'booking_window_opening', 'invite_link_accepted',
                  'invite_link_join_request', 'visit_tag_received',
                  'group_invite_received',
                  'hottest_place_added', 'trip_tip_received',
                  'friend_ask_received', 'friend_ask_answered');
  if v_ids is null then
    return null;
  end if;

  begin
    select decrypted_secret into v_secret
      from vault.decrypted_secrets
     where name = 'send_push_webhook_secret';

    if v_secret is null then
      raise warning 'notify_push_for_notifications: webhook secret not found in vault — '
        'skipping push for % notification(s)', cardinality(v_ids);
      return null;
    end if;

    while v_offset < cardinality(v_ids) loop
      v_chunk := v_ids[v_offset + 1 : v_offset + 500];
      perform net.http_post(
        url := 'https://wcmxugunvwsrulcpeyrc.supabase.co/functions/v1/send-push',
        body := jsonb_build_object('notification_ids', to_jsonb(v_chunk)),
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'x-webhook-secret', v_secret
        ),
        timeout_milliseconds := 10000
      );
      v_offset := v_offset + 500;
    end loop;
  exception when others then
    -- Best-effort: never take the notification insert down with it.
    raise warning 'notify_push_for_notifications: failed to queue push — %', sqlerrm;
  end;
  return null;
end;
$function$;

-- ============================================================
-- 9. Every reader a shipped build may call hides the new types.
--    Each is its current definition with the two types added to its
--    list; get_notifications_v3 and _v4 read _v4 and _v5, so they
--    follow. The *_base functions are untouched.
-- ============================================================

CREATE OR REPLACE FUNCTION public.get_notifications()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select id, type, subject_type, subject_id, is_read, created_at, other_user_id,
         other_username, other_display_name, other_avatar_url, listing_subject_type,
         listing_name, listing_city, invite_venue_type, invite_venue_id,
         invite_venue_name, invite_venue_city, invite_note, invite_status,
         invite_expires_at, claim_venue_type, claim_venue_id, claim_venue_name,
         claim_venue_city, claim_review_note, submission_venue_type,
         submission_venue_id, submission_venue_name, submission_venue_city,
         submission_review_note, friendship_status
    from public.get_notifications_v2()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'event_approved', 'event_rejected');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v2()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select id, type, subject_type, subject_id, is_read, created_at,
         other_user_id, other_username, other_display_name, other_avatar_url,
         listing_subject_type, listing_name, listing_city, invite_venue_type,
         invite_venue_id, invite_venue_name, invite_venue_city, invite_note,
         invite_status, invite_expires_at, claim_venue_type, claim_venue_id,
         claim_venue_name, claim_venue_city, claim_review_note,
         submission_venue_type, submission_venue_id, submission_venue_name,
         submission_venue_city, submission_review_note, friendship_status,
         event_name, event_start_date, event_review_note, event_venue_type,
         event_venue_id, event_venue_name
    from public.get_notifications_v3()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'trip_invite_received', 'trip_invite_accepted');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v5()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v6_rows()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v6()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v7_base()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v7()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v8_base()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v8()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v9_base()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v9()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v10_base()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v10()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    n.id, n.type, n.subject_type, n.subject_id, n.is_read, n.created_at,
    coalesce(n.other_user_id, ga.id),
    coalesce(n.other_username, ga.username),
    coalesce(n.other_display_name, ga.display_name),
    coalesce(n.other_avatar_url, ga.avatar_url),
    n.listing_subject_type, n.listing_name, n.listing_city,
    n.invite_venue_type, n.invite_venue_id, n.invite_venue_name, n.invite_venue_city,
    n.invite_note, n.invite_status, n.invite_expires_at,
    n.claim_venue_type, n.claim_venue_id, n.claim_venue_name, n.claim_venue_city,
    n.claim_review_note,
    n.submission_venue_type, n.submission_venue_id, n.submission_venue_name,
    n.submission_venue_city, n.submission_review_note,
    n.friendship_status,
    n.event_name, n.event_start_date, n.event_review_note, n.event_venue_type,
    n.event_venue_id, n.event_venue_name,
    n.trip_id, n.trip_title, n.trip_start_date, n.trip_end_date, n.trip_member_status,
    n.booking_restaurant_id, n.booking_restaurant_name, n.booking_planned_month,
    n.booking_opens_on, n.booking_opens_time, n.booking_timezone,
    n.link_kind, n.link_venue_name, n.link_visited_on, n.link_trip_id,
    n.link_trip_title, n.link_redemption_status, n.link_became_friends, n.link_visit_id,
    n.tag_status, n.tag_visit_id, n.tag_entity_type, n.tag_entity_id,
    n.tag_venue_name, n.tag_visited_on, n.tag_copy_visit_id,
    case when n.type = 'group_post_chapeau' then gch.cnt else n.chapeau_count end,
    n.chapeau_subject_name,
    n.chapeau_entity_type,
    g.id,
    g.name,
    gm.status,
    gp.kind,
    case gp.kind
      when 'restaurant' then gr.name
      when 'hotel' then gh.name
      when 'event' then ge.name
      when 'visit' then gp.snapshot ->> 'venue_name'
      when 'wine' then coalesce(gp.snapshot ->> 'wine_name', gp.snapshot ->> 'producer')
    end,
    gl.title
  from public.get_notifications_v10_base() n
  left join public.group_members gm
    on n.subject_type = 'group_member' and gm.id = n.subject_id
  left join public.group_posts gp
    on n.subject_type = 'group_post' and gp.id = n.subject_id
  left join public.member_lists gl
    on n.subject_type = 'member_list' and gl.id = n.subject_id
  left join lateral (
    select count(*)::integer as cnt,
           (array_agg(c.user_id order by c.created_at desc))[1] as latest
      from public.chapeaus c
     where c.subject_type = 'group_post' and c.subject_id = n.subject_id
       and not public.member_list_blocked(c.user_id, auth.uid())
  ) gch on n.type = 'group_post_chapeau'
  left join public.groups g on g.id = coalesce(gm.group_id, gp.group_id, gl.group_id)
  left join public.restaurants gr on gr.id = gp.restaurant_id
  left join public.hotels gh on gh.id = gp.hotel_id
  left join public.events ge on ge.id = gp.event_id
  left join public.profiles ga on ga.id = case n.type
      when 'group_invite_received' then gm.invited_by
      when 'group_post_added' then gp.author_id
      when 'group_list_added' then gl.owner_id
      when 'group_post_chapeau' then gch.latest
    end
  -- A post, list or Chapeau the member can no longer reach says nothing;
  -- an invite stays, showing it is no longer open.
  where (n.type not in ('group_post_added', 'group_list_added', 'group_post_chapeau')
         or (g.id is not null and public.is_group_member(g.id)))
    and (n.type <> 'group_post_chapeau' or coalesce(gch.cnt, 0) > 0)
    and n.type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v11()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v12_base()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_notifications_v12()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text, tip_id uuid, tip_entity_type text, tip_entity_id uuid, tip_venue_name text, tip_venue_city text, tip_trip_id uuid, tip_trip_title text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select *
    from public.get_notifications_v13_base()
   where type not in ('friend_ask_received', 'friend_ask_answered', 'friend_challenge_completed', 'group_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 
       'event_approved', 'event_rejected',
       'trip_invite_received', 'trip_invite_accepted',
       'followed_venue_event', 'birthday', 'booking_window_opening',
       'invite_link_accepted', 'invite_link_join_request',
       'invite_link_join_approved', 'invite_link_join_declined',
       'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
       'group_invite_received', 'group_post_added',
       'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v2()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 
       'trip_invite_received', 'trip_invite_accepted',
       'followed_venue_event', 'birthday', 'booking_window_opening',
       'invite_link_accepted', 'invite_link_join_request',
       'invite_link_join_approved', 'invite_link_join_declined',
       'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
       'group_invite_received', 'group_post_added',
       'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v3()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'followed_venue_event', 'birthday', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v4()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'birthday', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v5()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'booking_window_opening',
                      'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v6()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'invite_link_accepted', 'invite_link_join_request',
                      'invite_link_join_approved', 'invite_link_join_declined',
                      'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v7()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'visit_tag_received', 'visit_tag_accepted', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v8()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.notifications
   where recipient_id = auth.uid() and is_read = false
     and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'chapeau_received',
                      'group_invite_received', 'group_post_added',
                      'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v9()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed', 'group_invite_received', 'group_post_added',
                     'group_list_added', 'group_post_chapeau');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v10()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('friend_ask_received', 'friend_ask_answered', 'hottest_place_added', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v11()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('friend_ask_received', 'friend_ask_answered', 'trip_tip_received', 'friend_challenge_completed', 'group_challenge_completed');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v12()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('friend_ask_received', 'friend_ask_answered', 'friend_challenge_completed', 'group_challenge_completed');
$function$;

-- ============================================================
-- 10. get_notifications_v14: v13's shape plus the ask. v13 becomes v14
--     without the two new types, so a shipped build reading v13 sees
--     exactly what it saw before.
-- ============================================================

CREATE OR REPLACE FUNCTION public.get_notifications_v14()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text, tip_id uuid, tip_entity_type text, tip_entity_id uuid, tip_venue_name text, tip_venue_city text, tip_trip_id uuid, tip_trip_title text, challenge_id uuid, challenge_title text, challenge_friend_count integer, ask_id uuid, ask_question text, ask_answer_count integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select
    b.id,
    b.type,
    b.subject_type,
    b.subject_id,
    b.is_read,
    b.created_at,
    coalesce(b.other_user_id, cp.id, ap.id),
    coalesce(b.other_username, cp.username, ap.username),
    coalesce(b.other_display_name, cp.display_name, ap.display_name),
    coalesce(b.other_avatar_url, cp.avatar_url, ap.avatar_url),
    b.listing_subject_type,
    b.listing_name,
    b.listing_city,
    b.invite_venue_type,
    b.invite_venue_id,
    b.invite_venue_name,
    b.invite_venue_city,
    b.invite_note,
    b.invite_status,
    b.invite_expires_at,
    b.claim_venue_type,
    b.claim_venue_id,
    b.claim_venue_name,
    b.claim_venue_city,
    b.claim_review_note,
    b.submission_venue_type,
    b.submission_venue_id,
    b.submission_venue_name,
    b.submission_venue_city,
    b.submission_review_note,
    b.friendship_status,
    b.event_name,
    b.event_start_date,
    b.event_review_note,
    b.event_venue_type,
    b.event_venue_id,
    b.event_venue_name,
    b.trip_id,
    b.trip_title,
    b.trip_start_date,
    b.trip_end_date,
    b.trip_member_status,
    b.booking_restaurant_id,
    b.booking_restaurant_name,
    b.booking_planned_month,
    b.booking_opens_on,
    b.booking_opens_time,
    b.booking_timezone,
    b.link_kind,
    b.link_venue_name,
    b.link_visited_on,
    b.link_trip_id,
    b.link_trip_title,
    b.link_redemption_status,
    b.link_became_friends,
    b.link_visit_id,
    b.tag_status,
    b.tag_visit_id,
    b.tag_entity_type,
    b.tag_entity_id,
    b.tag_venue_name,
    b.tag_visited_on,
    b.tag_copy_visit_id,
    b.chapeau_count,
    b.chapeau_subject_name,
    b.chapeau_entity_type,
    coalesce(b.group_id, gcc.group_id),
    coalesce(b.group_name, gg.name),
    b.group_member_status,
    b.group_post_kind,
    b.group_subject_name,
    b.group_list_title,
    b.hottest_restaurant_id,
    b.hottest_restaurant_name,
    b.hottest_restaurant_city,
    b.tip_id,
    b.tip_entity_type,
    b.tip_entity_id,
    b.tip_venue_name,
    b.tip_venue_city,
    b.tip_trip_id,
    b.tip_trip_title,
    ch.id,
    ch.title,
    case when cc.id is null then null else (
      select count(*)::integer
        from public.challenge_completions c2
        join public.friendships f
          on f.status = 'accepted'
         and ((f.requester_id = auth.uid() and f.addressee_id = c2.user_id)
           or (f.addressee_id = auth.uid() and f.requester_id = c2.user_id))
       where c2.challenge_id = cc.challenge_id
         and c2.period_start = cc.period_start
    ) end,
    fa.id,
    fa.question,
    case when fa.id is null then null else (
      select count(*)::integer from public.friend_ask_answers x
       where x.ask_id = fa.id
         and not public.member_list_blocked(x.author_id, auth.uid())
         and public.friend_ask_are_friends(fa.author_id, x.author_id)
    ) end
  from public.get_notifications_v13_base() b
  -- A question you were sent (its asker), or answers to yours (the most
  -- recent friend who answered).
  left join public.friend_asks fa
    on b.type in ('friend_ask_received', 'friend_ask_answered') and fa.id = b.subject_id
  left join lateral (
    select x.author_id from public.friend_ask_answers x
     where b.type = 'friend_ask_answered' and x.ask_id = fa.id
       and not public.member_list_blocked(x.author_id, auth.uid())
       and public.friend_ask_are_friends(fa.author_id, x.author_id)
     order by x.created_at desc limit 1
  ) la on true
  left join public.profiles ap
    on ap.id = case when b.type = 'friend_ask_received' then fa.author_id else la.author_id end
  left join public.challenge_completions cc
    on b.type = 'friend_challenge_completed' and cc.id = b.subject_id
  left join public.group_challenge_completions gcc
    on b.type = 'group_challenge_completed' and gcc.id = b.subject_id
  left join public.challenges ch on ch.id = coalesce(cc.challenge_id, gcc.challenge_id)
  left join public.profiles cp on cp.id = cc.user_id
  left join public.groups gg on gg.id = gcc.group_id
  -- A completion whose friend, group or challenge is gone, or a group the
  -- member has left, says nothing.
  where (b.type <> 'friend_challenge_completed' or (cc.id is not null and ch.id is not null))
    and (b.type <> 'group_challenge_completed'
         or (gcc.id is not null and ch.id is not null and public.is_group_member(gcc.group_id)))
    -- A question you can no longer see, or answers that are all gone, say
    -- nothing.
    and (b.type <> 'friend_ask_received' or (fa.id is not null and public.can_see_friend_ask(fa.id)))
    and (b.type <> 'friend_ask_answered' or la.author_id is not null);
$function$;

revoke execute on function public.get_notifications_v14() from public, anon;
grant execute on function public.get_notifications_v14() to authenticated;

CREATE OR REPLACE FUNCTION public.get_notifications_v13()
 RETURNS TABLE(id uuid, type text, subject_type text, subject_id uuid, is_read boolean, created_at timestamp with time zone, other_user_id uuid, other_username text, other_display_name text, other_avatar_url text, listing_subject_type text, listing_name text, listing_city text, invite_venue_type text, invite_venue_id uuid, invite_venue_name text, invite_venue_city text, invite_note text, invite_status text, invite_expires_at timestamp with time zone, claim_venue_type text, claim_venue_id uuid, claim_venue_name text, claim_venue_city text, claim_review_note text, submission_venue_type text, submission_venue_id uuid, submission_venue_name text, submission_venue_city text, submission_review_note text, friendship_status text, event_name text, event_start_date date, event_review_note text, event_venue_type text, event_venue_id uuid, event_venue_name text, trip_id uuid, trip_title text, trip_start_date date, trip_end_date date, trip_member_status text, booking_restaurant_id uuid, booking_restaurant_name text, booking_planned_month date, booking_opens_on date, booking_opens_time time without time zone, booking_timezone text, link_kind text, link_venue_name text, link_visited_on date, link_trip_id uuid, link_trip_title text, link_redemption_status text, link_became_friends boolean, link_visit_id uuid, tag_status text, tag_visit_id uuid, tag_entity_type text, tag_entity_id uuid, tag_venue_name text, tag_visited_on date, tag_copy_visit_id uuid, chapeau_count integer, chapeau_subject_name text, chapeau_entity_type text, group_id uuid, group_name text, group_member_status text, group_post_kind text, group_subject_name text, group_list_title text, hottest_restaurant_id uuid, hottest_restaurant_name text, hottest_restaurant_city text, tip_id uuid, tip_entity_type text, tip_entity_id uuid, tip_venue_name text, tip_venue_city text, tip_trip_id uuid, tip_trip_title text, challenge_id uuid, challenge_title text, challenge_friend_count integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select n.id,
         n.type,
         n.subject_type,
         n.subject_id,
         n.is_read,
         n.created_at,
         n.other_user_id,
         n.other_username,
         n.other_display_name,
         n.other_avatar_url,
         n.listing_subject_type,
         n.listing_name,
         n.listing_city,
         n.invite_venue_type,
         n.invite_venue_id,
         n.invite_venue_name,
         n.invite_venue_city,
         n.invite_note,
         n.invite_status,
         n.invite_expires_at,
         n.claim_venue_type,
         n.claim_venue_id,
         n.claim_venue_name,
         n.claim_venue_city,
         n.claim_review_note,
         n.submission_venue_type,
         n.submission_venue_id,
         n.submission_venue_name,
         n.submission_venue_city,
         n.submission_review_note,
         n.friendship_status,
         n.event_name,
         n.event_start_date,
         n.event_review_note,
         n.event_venue_type,
         n.event_venue_id,
         n.event_venue_name,
         n.trip_id,
         n.trip_title,
         n.trip_start_date,
         n.trip_end_date,
         n.trip_member_status,
         n.booking_restaurant_id,
         n.booking_restaurant_name,
         n.booking_planned_month,
         n.booking_opens_on,
         n.booking_opens_time,
         n.booking_timezone,
         n.link_kind,
         n.link_venue_name,
         n.link_visited_on,
         n.link_trip_id,
         n.link_trip_title,
         n.link_redemption_status,
         n.link_became_friends,
         n.link_visit_id,
         n.tag_status,
         n.tag_visit_id,
         n.tag_entity_type,
         n.tag_entity_id,
         n.tag_venue_name,
         n.tag_visited_on,
         n.tag_copy_visit_id,
         n.chapeau_count,
         n.chapeau_subject_name,
         n.chapeau_entity_type,
         n.group_id,
         n.group_name,
         n.group_member_status,
         n.group_post_kind,
         n.group_subject_name,
         n.group_list_title,
         n.hottest_restaurant_id,
         n.hottest_restaurant_name,
         n.hottest_restaurant_city,
         n.tip_id,
         n.tip_entity_type,
         n.tip_entity_id,
         n.tip_venue_name,
         n.tip_venue_city,
         n.tip_trip_id,
         n.tip_trip_title,
         n.challenge_id,
         n.challenge_title,
         n.challenge_friend_count
    from public.get_notifications_v14() n
   where n.type not in ('friend_ask_received', 'friend_ask_answered');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v13()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false
    and type not in ('friend_ask_received', 'friend_ask_answered');
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count_v14()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer
  from public.notifications
  where recipient_id = auth.uid() and is_read = false;
$function$;

revoke execute on function public.get_unread_notification_count_v14() from public, anon;
grant execute on function public.get_unread_notification_count_v14() to authenticated;

-- ============================================================
-- 11. Usage events, screens and reports
-- ============================================================

alter table app_usage_events
  drop constraint app_usage_events_event_name_check,
  add constraint app_usage_events_event_name_check CHECK ((event_name = ANY (ARRAY['screen_opened'::text, 'explore_search_performed'::text, 'explore_filter_applied'::text, 'event_opened'::text, 'ticket_link_opened'::text, 'event_website_opened'::text, 'explore_friends_visit_opened'::text, 'explore_friends_favourite_opened'::text, 'explore_taste_friend_opened'::text, 'explore_popular_opened'::text, 'explore_most_saved_opened'::text, 'friend_photo_opened'::text, 'friend_suggestion_added'::text, 'member_instagram_opened'::text, 'profile_about_saved'::text, 'profile_instagram_saved'::text, 'visit_saved_without_stamp'::text, 'member_list_created'::text, 'member_list_entry_added'::text, 'member_list_shared'::text, 'venue_recommendation_saved'::text, 'my_wines_globe_opened'::text, 'group_created'::text, 'group_invite_sent'::text, 'group_invite_accepted'::text, 'group_post_shared'::text, 'group_list_created'::text, 'group_list_entry_added'::text, 'profile_favourites_saved'::text, 'member_favourite_opened'::text, 'profile_channels_saved'::text, 'member_channel_opened'::text, 'hottest_places_seen'::text, 'hottest_place_opened'::text, 'challenges_opened'::text, 'friend_ask_created'::text, 'friend_ask_answered'::text, 'friend_ask_passed'::text, 'friend_ask_answer_saved'::text])));

alter table app_usage_events
  drop constraint app_usage_events_screen_check,
  add constraint app_usage_events_screen_check CHECK ((screen = ANY (ARRAY['explore'::text, 'passport'::text, 'news'::text, 'community'::text, 'profile'::text, 'events'::text, 'guides'::text, 'map'::text, 'friends'::text, 'friend_profile'::text, 'notifications'::text, 'trip_detail'::text, 'visited'::text, 'member_friends'::text, 'find_friends'::text, 'member_lists'::text, 'member_list'::text, 'groups'::text, 'group'::text, 'friend_asks'::text, 'friend_ask'::text])));

alter table content_reports
  drop constraint content_reports_content_type_check,
  add constraint content_reports_content_type_check CHECK ((content_type = ANY (ARRAY['photo'::text, 'rating'::text, 'profile'::text, 'event'::text, 'friend_ask_answer'::text])));

commit;
