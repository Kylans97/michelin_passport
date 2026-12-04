-- Concierge: "Not for me" and the day asked about, in the request log.
-- Written 2026-12-04.
--
-- The product owner (2026-12-04): when nothing in the five suits, a button
-- at the foot loads five new places, "en dat we dat bijhouden en dan kijken
-- wat iemand wel kiest". The app shows the next five of the ten the
-- concierge already ranked and logs them as a new concierge_requests row
-- whose follows_request_id is the row turned down. Reading a request
-- together with the one it follows shows what a member skipped and what
-- they opened, saved or booked after it (concierge_outcomes on the new row).
--
-- The day, the moment and the party (from 20261102430000) were not in the
-- log yet; they go in the same row now.
--
-- Nothing a shipped build reads changes: four nullable columns, and the
-- insert policy gains one condition on the new column only. The app sends
-- the new columns and falls back to the old row if they are missing, so it
-- works on either side of this migration.

alter table public.concierge_requests
  add column follows_request_id uuid
    references public.concierge_requests (id) on delete set null,
  add column request_date date,
  add column slot text check (slot in ('lunch', 'dinner')),
  add column party_size smallint check (party_size between 1 and 50);

create index concierge_requests_follows_idx
  on public.concierge_requests (follows_request_id)
  where follows_request_id is not null;

-- A follow up may only point at the member's own earlier request. The new
-- row's column is named with the table, never bare: inside the subquery a
-- bare follows_request_id resolves to p's own column (found on the local
-- replay, where it refused every follow up).
drop policy concierge_requests_own_insert on public.concierge_requests;
create policy concierge_requests_own_insert on public.concierge_requests
  for insert to authenticated with check (
    user_id = auth.uid()
    and (
      follows_request_id is null
      or exists (
        select 1 from public.concierge_requests p
         where p.id = concierge_requests.follows_request_id
           and p.user_id = auth.uid()
      )
    )
  );
