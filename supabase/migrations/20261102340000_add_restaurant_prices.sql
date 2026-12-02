-- Restaurant prices and price categories.
--
-- Plan: docs/Architecture/PRICE_CATEGORIES_PLAN.md, decided by the product
-- owner on 2026-12-02 ("Yes, recommended"). Real date: 2026-12-02. The
-- filename is a sequence number, the next after 20261102330000.
--
-- restaurant_prices: the prices a restaurant publishes itself, one row per
-- price, as published: the menu's own name, the amount and currency as
-- written (never converted), and only what the venue states about it
-- (per person, drinks included, courses), null where it says nothing.
-- A wine or drinks pairing is a row of its own, never added to a menu.
--
-- price_band_scales: per currency, the four bands. EUR only for now;
-- a restaurant priced in a currency without a scale shows its figure
-- and no band.
--
-- restaurant_price_bands: the band is derived, never stored. Basis: the
-- lowest confirmed dinner menu that is per person and does not include
-- drinks, checked in the last 12 months; a lunch menu only when there is
-- no such dinner menu. A stale or uncertain price gives no band.
--
-- Per person: decided by the product owner on 2026-12-02 ("Count as per
-- person"), a menu price counts as per person unless the venue says
-- otherwise. A recheck of the Dutch sites found the wording on one page
-- in 71: restaurants don't write "p.p." beside a tasting menu. The row
-- still keeps per_person null where the venue is silent, so the stored
-- data says only what the venue said; the reading lives here, in the
-- view, where it can change without touching a row.
--
-- Restaurants only: hotels wait for the pilot in the plan.
--
-- Writes: our collected prices go in by a reviewed data file; a claimed
-- restaurant replaces its own through set_restaurant_prices(), which
-- checks is_active_venue_manager() (the single source of edit
-- permission) and goes live at once, as opening hours do (decided
-- 2026-11-02 for hours, 2026-12-02 for prices). No client insert, update
-- or delete. Its own revoke from public, anon is in this file (CLAUDE.md).

begin;

create table public.restaurant_prices (
  id              uuid primary key default gen_random_uuid(),
  restaurant_id   uuid not null references public.restaurants(id) on delete cascade,
  kind            text not null check (kind in ('dinner_menu', 'lunch_menu', 'pairing', 'other')),
  menu_name       text check (menu_name is null or length(menu_name) between 1 and 120),
  amount          numeric(10, 2) not null check (amount > 0),
  currency        char(3) not null check (currency ~ '^[A-Z]{3}$'),
  per_person      boolean,
  includes_drinks boolean,
  courses         smallint check (courses is null or courses between 1 and 30),
  source_url      text,
  checked_on      date not null,
  certainty       text not null check (certainty in ('confirmed', 'unclear')),
  set_by          uuid references public.profiles(id) on delete set null,
  set_at          timestamptz not null default now()
);

create index restaurant_prices_restaurant_idx on public.restaurant_prices (restaurant_id);

alter table public.restaurant_prices enable row level security;

create policy restaurant_prices_read on public.restaurant_prices
  for select to anon, authenticated using (true);

revoke all on table public.restaurant_prices from public, anon, authenticated;
grant select (id, restaurant_id, kind, menu_name, amount, currency, per_person,
              includes_drinks, courses, checked_on, certainty)
  on public.restaurant_prices to anon, authenticated;

create table public.price_band_scales (
  currency    char(3) not null check (currency ~ '^[A-Z]{3}$'),
  band        smallint not null check (band between 1 and 4),
  from_amount numeric(10, 2) not null check (from_amount >= 0),
  to_amount   numeric(10, 2),
  primary key (currency, band),
  check (to_amount is null or to_amount > from_amount)
);

alter table public.price_band_scales enable row level security;

create policy price_band_scales_read on public.price_band_scales
  for select to anon, authenticated using (true);

revoke all on table public.price_band_scales from public, anon, authenticated;
grant select on public.price_band_scales to anon, authenticated;

-- Decided 2026-12-02: under 75, 75 to 124, 125 to 199, 200 and above.
insert into public.price_band_scales (currency, band, from_amount, to_amount) values
  ('EUR', 1, 0, 75),
  ('EUR', 2, 75, 125),
  ('EUR', 3, 125, 200),
  ('EUR', 4, 200, null);

create view public.restaurant_price_bands
with (security_invoker = true) as
with basis as (
  select distinct on (p.restaurant_id)
         p.restaurant_id, p.amount, p.currency, p.kind, p.checked_on
    from public.restaurant_prices p
   where p.certainty = 'confirmed'
     and p.per_person is not false
     and p.includes_drinks is not true
     and p.kind in ('dinner_menu', 'lunch_menu')
     and p.checked_on >= current_date - 365
   order by p.restaurant_id,
            (p.kind = 'dinner_menu') desc,
            p.amount asc
)
select b.restaurant_id,
       s.band,
       b.amount   as from_amount,
       b.currency,
       b.kind     as basis_kind,
       b.checked_on
  from basis b
  left join public.price_band_scales s
    on s.currency = b.currency
   and b.amount >= s.from_amount
   and (s.to_amount is null or b.amount < s.to_amount);

grant select on public.restaurant_price_bands to anon, authenticated;

-- Replaces all of a restaurant's prices. p_prices is a JSON array of
-- {"kind", "menu_name", "amount", "currency", "per_person",
--  "includes_drinks", "courses"}; an empty array takes them off the page.
-- The venue is the source, so its rows are confirmed and checked today.
create function public.set_restaurant_prices(
  p_restaurant_id uuid,
  p_prices jsonb
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_active_venue_manager('restaurant', p_restaurant_id) then
    raise exception 'Not a manager of this restaurant';
  end if;
  if p_prices is null or jsonb_typeof(p_prices) <> 'array' then
    raise exception 'p_prices must be a JSON array';
  end if;
  if jsonb_array_length(p_prices) > 30 then
    raise exception 'At most 30 prices';
  end if;

  delete from public.restaurant_prices where restaurant_id = p_restaurant_id;
  insert into public.restaurant_prices
    (restaurant_id, kind, menu_name, amount, currency, per_person,
     includes_drinks, courses, source_url, checked_on, certainty, set_by, set_at)
  select p_restaurant_id, x.kind, nullif(btrim(x.menu_name), ''), x.amount,
         upper(x.currency), x.per_person, x.includes_drinks, x.courses,
         null, current_date, 'confirmed', auth.uid(), now()
    from jsonb_to_recordset(p_prices) as x(kind text, menu_name text, amount numeric,
                                           currency text, per_person boolean,
                                           includes_drinks boolean, courses smallint);
end;
$$;

revoke execute on function public.set_restaurant_prices(uuid, jsonb) from public, anon;
grant execute on function public.set_restaurant_prices(uuid, jsonb) to authenticated;

commit;
