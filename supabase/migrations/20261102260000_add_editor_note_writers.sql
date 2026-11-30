-- Editors: members who may write Editor's Notes and nothing else.
--
-- Written 2026-11-30. Product owner, the same day: "Kan je Veranique
-- Scheepstra het recht geven om een Editor's Note te schrijven? Verder
-- krijgt ze geen andere rechten voor nu." Asked whether an editor, like
-- an admin, needs two-step sign-in: "No, password is enough".
--
-- 20261102150000 made can_write_editor_notes() the single source of this
-- permission ("Admins today; or public.is_editor() later"). This is that
-- later: a small editors table, is_editor(), and can_write_editor_notes()
-- = is_admin() or is_editor(). Every editor's note write already goes
-- through save_editor_note / delete_editor_note / get_editor_note_draft,
-- which ask can_write_editor_notes(), and the app shows the "Write an
-- editor's note" link from the same function, so shipped builds need no
-- change.
--
-- An editor gets nothing else: not is_admin(), so no Review queue,
-- Insights, claims, photos, hottest places or Studio. get_editor_note_tasks
-- (hottest places still without a note) also asks can_write_editor_notes(),
-- so an editor could read that list; the app shows it only inside Review,
-- which is admin only, and it names nothing that isn't public already.
--
-- Like public.admins: no client policy or grant on public.editors, rows
-- are added by hand (dashboard or a reviewed SQL file). Active access is
-- the absence of revocation (revoked_at is null), as for venue managers.
-- Unlike admins, no two-step sign-in is required (product owner's call
-- above).
--
-- The one editor added here: Veranique Scheepstra (@veraniquescheepstra),
-- resolved on her profile id and username together, never on name.
--
-- Every new SECURITY DEFINER function revokes execute from public, anon
-- in this migration (CLAUDE.md).

begin;

create table public.editors (
  user_id     uuid primary key references public.profiles(id) on delete cascade,
  added_at    timestamptz not null default now(),
  revoked_at  timestamptz,
  note        text
);

comment on table public.editors is
  'Members who may write Editor''s Notes and nothing else. Active while '
  'revoked_at is null. Added by hand; no client access.';

alter table public.editors enable row level security;
revoke all on table public.editors from public, anon, authenticated;

create function public.is_editor()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select auth.uid() is not null
     and exists (select 1 from public.editors e
                  where e.user_id = auth.uid() and e.revoked_at is null);
$$;

revoke execute on function public.is_editor() from public, anon;
grant execute on function public.is_editor() to authenticated;

create or replace function public.can_write_editor_notes()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_admin() or public.is_editor();
$$;

revoke execute on function public.can_write_editor_notes() from public, anon;
grant execute on function public.can_write_editor_notes() to authenticated;

-- Skipped, not failed, where the profile is missing, so a from-scratch
-- replay (no member data) still runs; on production the row is checked
-- after the apply.
insert into public.editors (user_id, note)
select p.id, 'Product owner, 2026-11-30: may write Editor''s Notes, no other rights.'
  from public.profiles p
 where p.id = '1a394ad1-1d7b-4995-a3a4-f399f644dd56'
   and p.username = 'veraniquescheepstra';

commit;
