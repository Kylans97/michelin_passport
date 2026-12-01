-- Member search finds people by first and last name together.
--
-- Written 2026-12-01. Tester feedback the product owner passed on the same
-- day: "Zoeken op voor- en achternaam levert geen persoon op. ... Ik wil
-- ook op voor en achternaam van de gebruiker kunnen zoeken."
--
-- search_profiles already matched the display name, but one word at a
-- time against the whole query: "Veranique" found Veranique Scheepstra,
-- "Veranique Scheepstra" did not, because no single word starts with a
-- two-word query. Now a member matches when
--   * the username starts with the query (a leading @ is ignored), or
--   * the display name starts with the query ("Veranique Sch"), or
--   * every word of the query starts some word of the display name
--     ("scheepstra veranique", "ver sch").
-- Everything else is production's definition unchanged: the same columns,
-- the two-character floor, the block and discoverability rule, the order
-- and the limit of 20. Shipped builds call it as before, so no app change
-- is needed.
--
-- create or replace keeps the existing grants; the revoke is restated as
-- CLAUDE.md asks for every SECURITY DEFINER function a migration writes.

begin;

create or replace function public.search_profiles(query text)
 returns table(id uuid, username text, display_name text, avatar_url text, relationship_status text)
 language sql
 stable security definer
 set search_path to 'public'
as $function$
  with q as (
    select btrim(ltrim(btrim(query), '@')) as text
  ),
  words as (
    select array_remove(regexp_split_to_array((select text from q), '\s+'), '') as list
  )
  select
    p.id,
    p.username,
    p.display_name,
    p.avatar_url,
    case
      when f.status is null then null
      when f.status = 'accepted' then 'accepted'
      when f.status = 'pending' and f.requester_id = auth.uid() then 'pending_sent'
      when f.status = 'pending' and f.addressee_id = auth.uid() then 'pending_received'
      when f.status = 'declined' then 'declined'
      else null
    end
  from public.profiles p
  left join public.friendships f
    on (f.requester_id = auth.uid() and f.addressee_id = p.id)
    or (f.addressee_id = auth.uid() and f.requester_id = p.id)
  where auth.uid() is not null
    and p.id <> auth.uid()
    and char_length(trim(query)) >= 2
    -- and still two characters once a leading @ is gone, so "@" or "@@"
    -- never matches everyone
    and char_length((select text from q)) >= 2
    and (
      (p.username is not null and p.username ilike ((select text from q) || '%'))
      or (
        p.display_name is not null
        and (
          p.display_name ilike ((select text from q) || '%')
          or not exists (
            select 1
            from unnest((select list from words)) as typed
            where not exists (
              select 1
              from unnest(regexp_split_to_array(p.display_name, '\s+')) as word
              where word ilike (typed || '%')
            )
          )
        )
      )
    )
    and (f.status is null or f.status <> 'blocked')
    and (p.is_discoverable or f.status in ('accepted', 'pending'))
  order by p.username
  limit 20;
$function$;

revoke execute on function public.search_profiles(text) from public, anon;
grant execute on function public.search_profiles(text) to authenticated;

commit;
