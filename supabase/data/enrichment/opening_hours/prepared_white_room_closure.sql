-- QA-612: The White Room by Jacob Jan Boerma (rest_0108, Amsterdam) permanently closed.
-- Written 2026-12-02. PREPARED, NOT APPLIED.
--
-- Evidence: the venue's own site, https://www.restaurantthewhiteroom.com/,
-- read 2026-12-02: "Het restaurant is inmiddels officieel gesloten, nu wij ons
-- voorbereiden op een spannend nieuw hoofdstuk." / "The restaurant has now
-- officially closed as we prepare for an exciting new chapter." No date is
-- given and no booking is offered, so status_since stays NULL rather than a
-- guessed date (as with Aqua, QA-253, and Spectrum).
--
-- The MICHELIN star is not touched here: the loss is recorded when MICHELIN's
-- next Dutch selection drops it, as was done for Spectrum (rest_0144).
--
-- One transaction; aborts unless rest_0108 is still the open White Room.

begin;

do $$
begin
  if not exists (
    select 1 from public.restaurants
     where restaurant_code = 'rest_0108' and country_code = 'NL' and status = 'open'
  ) then
    raise exception 'rest_0108 is not an open NL restaurant -- re-check before applying';
  end if;
end $$;

update public.restaurants
   set status = 'permanently_closed',
       status_note = 'Het restaurant is officieel gesloten, volgens de eigen website (gelezen 2 december 2026); sluitingsdatum niet vermeld.',
       updated_at = now()
 where restaurant_code = 'rest_0108' and country_code = 'NL' and status = 'open';

commit;
