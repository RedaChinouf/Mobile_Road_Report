-- =====================================================================
-- RoadAlert - 02_rls_policies.sql
-- Row Level Security. Run after 01_schema.sql.
-- Principle: deny by default; every allowed action has an explicit policy.
-- =====================================================================

alter table public.profiles        enable row level security;
alter table public.reports         enable row level security;
alter table public.report_images   enable row level security;
alter table public.report_comments enable row level security;
alter table public.notifications   enable row level security;

-- Anonymous (not logged in) users get nothing.
revoke all on public.profiles, public.reports, public.report_images,
              public.report_comments, public.notifications from anon;

-- ------------------------------------------------------------- profiles
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_employee());

-- No INSERT policy: profiles are created only by the handle_new_user trigger.
-- No DELETE policy: removal happens via auth.users cascade.

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());   -- role changes are blocked by trg_protect_profile

-- -------------------------------------------------------------- reports
drop policy if exists reports_select on public.reports;
create policy reports_select on public.reports
  for select to authenticated
  using (user_id = auth.uid() or public.is_employee());

drop policy if exists reports_insert_own on public.reports;
create policy reports_insert_own on public.reports
  for insert to authenticated
  with check (user_id = auth.uid() and status = 'pending');

-- Only employees can update (and the trigger restricts them to the status).
drop policy if exists reports_update_employee on public.reports;
create policy reports_update_employee on public.reports
  for update to authenticated
  using (public.is_employee())
  with check (public.is_employee());

-- No DELETE policy: nobody deletes reports through the API.

-- ------------------------------------------------------- report_images
drop policy if exists report_images_select on public.report_images;
create policy report_images_select on public.report_images
  for select to authenticated
  using (
    public.is_employee()
    or exists (select 1 from public.reports r
               where r.id = report_images.report_id and r.user_id = auth.uid())
  );

drop policy if exists report_images_insert_own on public.report_images;
create policy report_images_insert_own on public.report_images
  for insert to authenticated
  with check (
    exists (select 1 from public.reports r
            where r.id = report_images.report_id and r.user_id = auth.uid())
    -- the stored path must live in the caller's own storage folder
    and split_part(image_url, '/', 1) = auth.uid()::text
  );

-- ----------------------------------------------------- report_comments
drop policy if exists report_comments_select on public.report_comments;
create policy report_comments_select on public.report_comments
  for select to authenticated
  using (
    public.is_employee()
    or exists (select 1 from public.reports r
               where r.id = report_comments.report_id and r.user_id = auth.uid())
  );

drop policy if exists report_comments_insert_employee on public.report_comments;
create policy report_comments_insert_employee on public.report_comments
  for insert to authenticated
  with check (public.is_employee() and employee_id = auth.uid());

-- ------------------------------------------------------- notifications
drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own on public.notifications
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- No INSERT policy: notifications are created by security-definer triggers.
