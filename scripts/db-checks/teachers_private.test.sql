-- Harness-only check for the private teachers' list (supabase/seed/private/,
-- kept off GitHub). Skipped automatically on computers that do not have it.
begin;
select plan(9);

-- @include supabase/seed/school_data.sql
-- @include supabase/seed/private/teachers.sql

select is((select count(*)::int from teachers), 35, '35 teachers loaded');
select is((select staff_code from teachers where id = md5('kiisc:teacher:1')::uuid), 'KI-T-001', 'staff codes follow the school list (first)');
select is((select staff_code from teachers where id = md5('kiisc:teacher:35')::uuid), 'KI-T-035', 'staff codes follow the school list (last)');
select is((select count(*)::int from teachers where name_bn is null or qualification_en is null or qualification_bn is null or joined_on is null), 0,
  'every teacher has a Bengali name, qualifications and a joining date');
select is((select count(*)::int from teachers where show_on_website), 0, 'no teacher is on the website without consent');
select is((select count(*)::int from teacher_personal_details where date_of_birth is not null), 35, 'dates of birth stored in the admin-only table');
select is((select count(*)::int from get_public_faculty()), 0, 'the public Faculty page lists nobody yet');

-- Running it again changes nothing.
-- @include supabase/seed/private/teachers.sql
select is((select count(*)::int from teachers) + (select count(*)::int from teacher_personal_details), 70, 'running it twice creates no duplicates');

-- The sample data still applies on top, and its removal keeps the real teachers.
-- @include supabase/seed/sample_data.sql
-- @include supabase/seed/remove_sample_data.sql
select is((select count(*)::int from teachers), 35, 'removing the sample data keeps the 35 real teachers');

select * from finish();
rollback;
