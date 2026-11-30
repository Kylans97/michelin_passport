-- Im Schiffchen (rest_1950, Düsseldorf) marked permanently closed (QA-599).
-- Product owner, 2026-11-30: "Yes, mark it closed".
--
-- Evidence, read 2026-11-30: its MICHELIN page says "Restaurant closed.";
-- its own website (im-schiffchen.de) only redirects to a Facebook page.
-- No closing date is stated, so status_since stays NULL. The row is kept,
-- as every closed venue is (visits reference it). Guarded on the stored
-- status; resolves on restaurant_code AND country_code.

begin;

do $fix$
declare n int;
begin
  update public.restaurants
     set status = 'permanently_closed',
         status_note = 'MICHELIN page says ''Restaurant closed.''; own site im-schiffchen.de only redirects to Facebook, both read 2026-11-30; date not stated. QA-599.',
         updated_at = now()
   where restaurant_code = 'rest_1950' and country_code = 'DE' and status = 'open';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'rest_1950: % rows', n; end if;
end $fix$;

commit;
