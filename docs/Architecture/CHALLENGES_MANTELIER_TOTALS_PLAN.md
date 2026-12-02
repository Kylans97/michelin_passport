# Challenges: the Mantelier section (totals across all members)

Status: **plan, not built.** Written 2026-12-02. Needs one migration; nothing
has been created or applied.

The Challenges tab (Community, next to Groups) has two sections today:
Personal and Friends. The third, **Mantelier**, shows what all members have
done together. It can only exist through a server function, because no
member may read other members' visits or wines directly (RLS).

## What it shows

| Figure | How it is counted | Exact? |
|---|---|---|
| Stars together | For every member, each starred restaurant they visited counts once, at its current number of stars; summed over all members. A return visit adds nothing. | Yes |
| Starred restaurants | Distinct starred restaurants visited by at least one member. | Yes |
| Ratings given | Visits with a score. | Yes |
| Bottles | `visit_wines` rows with `bottle_size` in `bottle`, `half`, `magnum`. A magnum counts as one bottle. | Yes, as logged |
| Glasses | `visit_wines` rows with `bottle_size = 'glass'`. | See below |
| Wine estates | Distinct `vineyard_id` across `visit_wines`. | Yes |
| Countries | Distinct countries of visited restaurants and hotels. | Yes |

Decided by the product owner on 2026-12-02: bottles and glasses are counted,
never litres. A litre figure would need an assumed glass size and has no
answer for `other`.

**Glasses, honestly:** `visit_wines` has no quantity column. One row is one
wine logged by the glass, however many glasses were poured. The label must
say so, for example "wines by the glass", or a quantity column comes first.
`other` and a blank size are counted in neither figure.

**Distinct wines** are not counted. Producer, wine name and vintage are free
text, and deduplicating on text would be a guess. Distinct wine estates
(`vineyard_id`) are exact and stand in for it until wines have their own
identity.

## Server function

`public.get_mantelier_totals()`:
- `returns table (...)`, a single row, `security definer`, `stable`,
  `set search_path = ''`;
- in the same migration: `revoke execute on function
  public.get_mantelier_totals() from public, anon;` and `grant execute ...
  to authenticated`;
- verify with `has_function_privilege('anon', 'public.get_mantelier_totals()',
  'EXECUTE')`, which must be false.

It returns only totals, never a user id, name or per-member row.

## Open decisions for the product owner

1. **Private visits.** Totals are anonymous, so counting every visit,
   private ones included, reveals nothing about anyone. The alternative,
   counting only visits shared with friends or more widely, matches how
   challenges already count. Recommendation: count everything, since it is
   a sum and never an individual.
2. **Admin and test accounts.** These should probably be left out, via
   `public.admins` or a test flag, so the first figures are real.
3. **A threshold.** While membership is small, "14 stars together" reads
   thin. The section could stay hidden until, say, 100 stars.
4. **Cost.** It is cheap at today's size. Past tens of thousands of visits,
   it moves to a materialized view refreshed nightly.

## After the migration

The app adds a third section, "Mantelier", under Friends, using the same
quiet rows as the rest of the tab: a figure and a label, no cards, no gold.
