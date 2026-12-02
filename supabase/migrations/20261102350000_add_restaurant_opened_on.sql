-- When a restaurant opened, and the restaurants that opened in the last
-- twelve months: Fresh find.
--
-- Plan: docs/Architecture/NEW_OPENINGS_PLAN.md, decided by the product
-- owner on 2026-12-02 (name Fresh find, a mark on the venue page, a rolling
-- 12-month window, a new concept counts and a move does not, Benelux
-- first). "Bouw het maar", the same day. Real date: 2026-12-02. The
-- filename is a sequence number, the next after 20261102340000.
--
-- opened_on is a verified fact, like the address: the first day the
-- restaurant served guests at its current concept, as precisely as the
-- source allows (opened_on_precision: day, month or year; a month or a
-- year is stored as its first day). Its source and the day it was checked
-- sit beside it. Blank is correct when no acceptable source exists. The
-- catalogue's usual rules hold: no client writes (restaurants is
-- write-restricted), values come in by reviewed data files.
--
-- restaurants_new_openings: who is a Fresh find today, derived and never
-- stored, so a restaurant leaves the list by itself when it turns one.
-- Day or month precision only (a year cannot tell eleven months from
-- thirteen); a month counts while its first day is within the window, so a
-- restaurant leaves on time, not late. Open restaurants only.
--
-- No function, so no revoke is needed.

begin;

alter table public.restaurants
  add column opened_on date,
  add column opened_on_precision text,
  add column opened_on_source_url text,
  add column opened_on_verified_on date;

alter table public.restaurants
  add constraint restaurants_opened_on_precision_valid
    check (opened_on_precision is null or opened_on_precision in ('day', 'month', 'year')),
  add constraint restaurants_opened_on_complete
    check ((opened_on is null) = (opened_on_precision is null)
           and (opened_on is null or opened_on_verified_on is not null)),
  add constraint restaurants_opened_on_normalised
    check (opened_on is null
           or opened_on_precision = 'day'
           or (opened_on_precision = 'month' and extract(day from opened_on) = 1)
           or (opened_on_precision = 'year' and extract(day from opened_on) = 1
               and extract(month from opened_on) = 1));

comment on column public.restaurants.opened_on is
  'First day the restaurant served guests at its current concept, as precise '
  'as its source allows (see opened_on_precision; a month or year is stored as '
  'its first day). A move of the same restaurant keeps its date; a new concept '
  'gets a new one. NULL when no acceptable source exists. Drives '
  'restaurants_new_openings (Fresh find).';

create view public.restaurants_new_openings
with (security_invoker = true) as
select r.id as restaurant_id,
       r.opened_on,
       r.opened_on_precision
  from public.restaurants r
 where r.status = 'open'
   and r.opened_on_precision in ('day', 'month')
   and r.opened_on >= (current_date - interval '12 months')::date
   and r.opened_on <= current_date;

grant select on public.restaurants_new_openings to anon, authenticated;

commit;
