-- =====================================================================
-- RoadAlert - 04_create_employee.sql   (ADMIN ONLY, run manually)
-- Employees can NEVER be created or promoted from the app.
--
-- 1. Dashboard > Authentication > Users > "Add user" (email + password,
--    tick "Auto Confirm User").
-- 2. Run the statement below in the SQL editor (auth.uid() is null there,
--    so the protect_profile_columns trigger allows it).
-- =====================================================================

update public.profiles
   set role = 'employee',
       full_name = case when full_name = '' then 'Agent communal' else full_name end
 where email = 'agent@commune.example';   -- <-- replace with the employee's e-mail

-- Demote:
-- update public.profiles set role = 'citizen' where email = 'agent@commune.example';

-- List employees:
-- select id, full_name, email, created_at from public.profiles where role = 'employee';
