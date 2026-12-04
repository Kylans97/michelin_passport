-- Concierge: what a member types under "Something else" on the cuisine step.
-- Written 2026-12-04.
--
-- The product owner (2026-12-04) asked for an open text field beside the
-- cuisine drawings "voor als iemand iets anders wil". The app matches the
-- text to a cuisine family where it can (sushi to Japanese, tapas to
-- Spanish) and sends those families as before; the text itself is kept
-- here so we learn what people look for that the families do not cover.
--
-- One nullable column; nothing a shipped build reads changes. The app
-- sends it only when there is text and falls back to the row without it if
-- the column is missing (PGRST204), so it works on either side of this
-- migration. The member's own row, under the existing RLS.

alter table public.concierge_requests
  add column cuisine_text text
    check (cuisine_text is null or char_length(cuisine_text) between 1 and 80);
