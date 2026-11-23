-- =====================================================================
-- RoadAlert - 01_schema.sql
-- Tables, constraints, indexes, triggers and helper functions.
-- Run in: Supabase Dashboard > SQL Editor (as the default "postgres" role).
-- Then run 02_rls_policies.sql, 03_storage.sql.
-- =====================================================================

-- ---------------------------------------------------------------- tables
create table if not exists public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  full_name   text not null default '' check (char_length(full_name) <= 120),
  email       text not null check (char_length(email) <= 254),
  role        text not null default 'citizen' check (role in ('citizen', 'employee')),
  created_at  timestamptz not null default now()
);

create table if not exists public.reports (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null,
  title        text not null check (char_length(btrim(title)) between 5 and 100),
  description  text not null check (char_length(btrim(description)) between 10 and 1000),
  category     text not null check (category in (
                 'road_damage', 'pothole', 'broken_traffic_light',
                 'dangerous_situation', 'flooding', 'road_obstruction', 'other')),
  latitude     double precision not null check (latitude  between -90  and 90),
  longitude    double precision not null check (longitude between -180 and 180),
  status       text not null default 'pending'
                 check (status in ('pending', 'in_progress', 'resolved', 'rejected')),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint reports_user_id_fkey
    foreign key (user_id) references public.profiles (id) on delete cascade
);

create table if not exists public.report_images (
  id          uuid primary key default gen_random_uuid(),
  report_id   uuid not null,
  -- Storage path inside the private 'report-images' bucket: <user_id>/<report_id>/<file>
  image_url   text not null check (char_length(image_url) between 1 and 300),
  created_at  timestamptz not null default now(),
  constraint report_images_report_id_fkey
    foreign key (report_id) references public.reports (id) on delete cascade
);

create table if not exists public.report_comments (
  id           uuid primary key default gen_random_uuid(),
  report_id    uuid not null,
  employee_id  uuid not null,
  comment      text not null check (char_length(btrim(comment)) between 1 and 1000),
  created_at   timestamptz not null default now(),
  constraint report_comments_report_id_fkey
    foreign key (report_id) references public.reports (id) on delete cascade,
  constraint report_comments_employee_id_fkey
    foreign key (employee_id) references public.profiles (id) on delete cascade
);

create table if not exists public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null,
  title       text not null,
  message     text not null,
  is_read     boolean not null default false,
  created_at  timestamptz not null default now(),
  constraint notifications_user_id_fkey
    foreign key (user_id) references public.profiles (id) on delete cascade
);

-- --------------------------------------------------------------- indexes
create index if not exists idx_reports_user_id      on public.reports (user_id);
create index if not exists idx_reports_status       on public.reports (status);
create index if not exists idx_reports_category     on public.reports (category);
create index if not exists idx_reports_created_at   on public.reports (created_at desc);
create index if not exists idx_report_images_report on public.report_images (report_id);
create index if not exists idx_report_comments_rep  on public.report_comments (report_id, created_at);
create index if not exists idx_notifications_user   on public.notifications (user_id, is_read, created_at desc);
create index if not exists idx_profiles_role        on public.profiles (role);

-- ------------------------------------------------------ helper functions
-- SECURITY DEFINER so that policies can check the caller's role without
-- recursing into the profiles RLS policies.
create or replace function public.is_employee()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'employee'
  );
$$;

revoke all on function public.is_employee() from public;
grant execute on function public.is_employee() to authenticated;

-- ------------------------------------------------------------- triggers
-- 1) New auth user -> profile. The role is ALWAYS 'citizen': nothing coming
--    from the client (raw_user_meta_data) can influence it.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, email, role)
  values (
    new.id,
    left(coalesce(new.raw_user_meta_data ->> 'full_name', ''), 120),
    coalesce(new.email, ''),
    'citizen'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 2) Profiles: API callers can never change role / id / email.
--    Promotions are done from the SQL editor (auth.uid() is null there).
create or replace function public.protect_profile_columns()
returns trigger
language plpgsql
as $$
begin
  if auth.uid() is not null then
    if new.role is distinct from old.role then
      raise exception 'Changing the role is not allowed';
    end if;
    new.id         := old.id;
    new.email      := old.email;
    new.created_at := old.created_at;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_profile on public.profiles;
create trigger trg_protect_profile
  before update on public.profiles
  for each row execute function public.protect_profile_columns();

-- 3) Reports: keep updated_at fresh; API callers (employees) may only change
--    the status, never the content or the owner.
create or replace function public.guard_report_update()
returns trigger
language plpgsql
as $$
begin
  if auth.uid() is not null then
    new.id          := old.id;
    new.user_id     := old.user_id;
    new.title       := old.title;
    new.description := old.description;
    new.category    := old.category;
    new.latitude    := old.latitude;
    new.longitude   := old.longitude;
    new.created_at  := old.created_at;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_guard_report_update on public.reports;
create trigger trg_guard_report_update
  before update on public.reports
  for each row execute function public.guard_report_update();

-- 4) Notifications: users may only flip is_read on their own rows.
create or replace function public.guard_notification_update()
returns trigger
language plpgsql
as $$
begin
  if auth.uid() is not null then
    new.id         := old.id;
    new.user_id    := old.user_id;
    new.title      := old.title;
    new.message    := old.message;
    new.created_at := old.created_at;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_guard_notification_update on public.notifications;
create trigger trg_guard_notification_update
  before update on public.notifications
  for each row execute function public.guard_notification_update();

-- 5) Status change -> notify the citizen.
create or replace function public.notify_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  label text;
begin
  if new.status is distinct from old.status then
    label := case new.status
      when 'pending'     then 'En attente'
      when 'in_progress' then 'En cours de traitement'
      when 'resolved'    then 'Résolu'
      when 'rejected'    then 'Rejeté'
      else new.status
    end;
    insert into public.notifications (user_id, title, message)
    values (
      new.user_id,
      'Statut mis à jour',
      'Votre signalement « ' || left(new.title, 60) || ' » est maintenant : ' || label || '.'
    );
  end if;
  return new;
end;
$$;

drop trigger if exists trg_notify_status_change on public.reports;
create trigger trg_notify_status_change
  after update of status on public.reports
  for each row execute function public.notify_status_change();

-- 6) New employee comment -> notify the citizen.
create or replace function public.notify_new_comment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  owner uuid;
  rtitle text;
begin
  select user_id, title into owner, rtitle from public.reports where id = new.report_id;
  if owner is not null then
    insert into public.notifications (user_id, title, message)
    values (owner, 'Nouveau commentaire',
            'Un agent a commenté votre signalement « ' || left(rtitle, 60) || ' ».');
  end if;
  return new;
end;
$$;

drop trigger if exists trg_notify_new_comment on public.report_comments;
create trigger trg_notify_new_comment
  after insert on public.report_comments
  for each row execute function public.notify_new_comment();

-- ------------------------------------------- community map (anonymised)
-- Citizens cannot read other people's reports (RLS), but the map should show
-- where incidents are. This function exposes ONLY category, status, position
-- and date: no title, description, photos or author.
create or replace function public.get_public_incidents()
returns table (
  id uuid,
  category text,
  status text,
  latitude double precision,
  longitude double precision,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select r.id, r.category, r.status, r.latitude, r.longitude, r.created_at
  from public.reports r
  where r.status in ('pending', 'in_progress', 'resolved')
  order by r.created_at desc
  limit 500;
$$;

revoke all on function public.get_public_incidents() from public;
grant execute on function public.get_public_incidents() to authenticated;

-- ---------------------------------------------------- realtime (optional)
do $$
begin
  alter publication supabase_realtime add table public.notifications;
exception when duplicate_object then null;
end $$;
