-- MOS (rest_0069, Amsterdam): Instagram starting handle.
--
-- Written and applied 2026-12-16. The product owner, about tagging MOS in
-- an Instagram post and adding the handle to the app: "ja doe maar".
--
-- Source: the venue's own contact page, https://mosamsterdam.nl/contact,
-- links https://www.instagram.com/mosamsterdam/ (read 2026-12-16). The
-- homepage itself links no Instagram account. A starting value only: the
-- venue's own handle, once it submits one, takes over.
--
-- Guards: rest_0069 is MOS in NL, and it has no starting handle yet, so a
-- second run is refused. QA-630.

begin;

do $$
declare
  v_id uuid;
begin
  select id into v_id from public.restaurants
   where restaurant_code = 'rest_0069' and country_code = 'NL' and name = 'MOS';
  if v_id is null then
    raise exception 'rest_0069 is not MOS in NL';
  end if;
  if exists (select 1 from public.venue_instagram_starting_values
              where venue_type = 'restaurant' and venue_id = v_id) then
    raise exception 'MOS already has an Instagram starting value';
  end if;

  insert into public.venue_instagram_starting_values (venue_type, venue_id, handle, source_url, read_on)
  values ('restaurant', v_id, 'mosamsterdam', 'https://mosamsterdam.nl/contact', date '2026-12-16');

  if (select count(*) from public.venue_instagram_starting_values
       where venue_type = 'restaurant' and venue_id = v_id and handle = 'mosamsterdam') <> 1 then
    raise exception 'post-check failed';
  end if;
end $$;

commit;
