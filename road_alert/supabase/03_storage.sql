-- =====================================================================
-- RoadAlert - 03_storage.sql
-- Private bucket for report photos + storage policies.
-- Objects are stored as: <user_id>/<report_id>/<timestamp>_<n>.<ext>
-- =====================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'report-images', 'report-images', false,
  5242880,                                        -- 5 MB per file
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = 5242880,
      allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

-- Upload only into your own folder.
drop policy if exists "report images: insert own folder" on storage.objects;
create policy "report images: insert own folder" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'report-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Read your own images; employees can read all (needed for signed URLs).
drop policy if exists "report images: read own or employee" on storage.objects;
create policy "report images: read own or employee" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'report-images'
    and ((storage.foldername(name))[1] = auth.uid()::text or public.is_employee())
  );

-- No UPDATE / DELETE policies: uploaded evidence is immutable from the app.
