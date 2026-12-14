-- Archive accepted assignments while retaining all group work and grades.
alter table public.assignments
  add column if not exists archived_at timestamptz;

create index if not exists assignments_teacher_archive_idx
  on public.assignments (teacher_id, archived_at, created_at desc);

-- Freeze student drafts and submissions after the teacher archives an assignment.
create or replace function public.group_assignment_is_open(target_group uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.groups g
    join public.assignments a on a.id = g.assignment_id
    where g.id = target_group
      and a.is_published = true
      and a.archived_at is null
  );
$$;

grant execute on function public.group_assignment_is_open(uuid) to authenticated;

drop policy if exists "group members edit draft" on public.group_drafts;
create policy "group members edit draft" on public.group_drafts
for insert to authenticated
with check (
  public.is_group_member(group_id)
  and public.group_assignment_is_open(group_id)
  and updated_by = (select auth.uid())
);

drop policy if exists "group members update draft" on public.group_drafts;
create policy "group members update draft" on public.group_drafts
for update to authenticated
using (
  public.is_group_member(group_id)
  and public.group_assignment_is_open(group_id)
)
with check (
  public.is_group_member(group_id)
  and public.group_assignment_is_open(group_id)
  and updated_by = (select auth.uid())
);

drop policy if exists "group members submit" on public.submissions;
create policy "group members submit" on public.submissions
for insert to authenticated
with check (
  public.is_group_member(group_id)
  and public.group_assignment_is_open(group_id)
  and submitted_by = (select auth.uid())
);

drop policy if exists "group members update submission" on public.submissions;
create policy "group members update submission" on public.submissions
for update to authenticated
using (
  public.is_group_member(group_id)
  and public.group_assignment_is_open(group_id)
)
with check (
  public.is_group_member(group_id)
  and public.group_assignment_is_open(group_id)
  and submitted_by = (select auth.uid())
);
