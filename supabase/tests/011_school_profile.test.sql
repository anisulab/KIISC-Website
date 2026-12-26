-- pgTAP tests for the school profile migration: section shifts, teacher
-- qualifications on the Faculty page, private dates of birth.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- ---------- Fixtures ----------
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a2', 'admin@test.local'),
  ('00000000-0000-0000-0000-0000000000c1', 'principal@test.local'),
  ('00000000-0000-0000-0000-0000000000b1', 'teacher@test.local');
insert into role_assignments (user_id, role) values
  ('00000000-0000-0000-0000-0000000000a2', 'school_admin'),
  ('00000000-0000-0000-0000-0000000000c1', 'principal'),
  ('00000000-0000-0000-0000-0000000000b1', 'teacher');

insert into teachers (id, name_en, qualification_en, qualification_bn, show_on_website) values
  ('30000000-0000-0000-0000-000000000001', 'Public Teacher', 'M.Sc. (Mathematics)', 'এম.এস.সি (গণিত)', true),
  ('30000000-0000-0000-0000-000000000002', 'Private Teacher', 'B.A.', 'বি.এ', false);
insert into teacher_personal_details (teacher_id, date_of_birth) values
  ('30000000-0000-0000-0000-000000000001', '1990-05-01');

-- ---------- Institution profile ----------
select is((select address_en from institution_settings), 'Tushardhara R/A, Narayanganj, Bangladesh.', 'address updated');
select is((select established_year from institution_settings), 2019, 'established 2019');
select is((select eiin from institution_settings), null, 'no EIIN is invented');
select is((select logo_path from institution_settings), '/branding/logo.png', 'logo shipped with the website');

-- ---------- Public Faculty page ----------
set local role anon;
select is((select qualification_en from get_public_faculty()), 'M.Sc. (Mathematics)', 'the Faculty page shows the qualification of a consenting teacher');
select is((select count(*)::int from get_public_faculty()), 1, 'teachers without consent are not listed');
select throws_ok($$select * from teacher_personal_details$$, '42501', null, 'visitors cannot read dates of birth');
reset role;

-- ---------- Dates of birth: administrators only ----------
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
select is((select count(*)::int from teachers), 2, 'a teacher can read the staff list');
select is((select count(*)::int from teacher_personal_details), 0, 'a teacher cannot read dates of birth');
select throws_ok(
  $$insert into teacher_personal_details (teacher_id, date_of_birth) values ('30000000-0000-0000-0000-000000000002', '1991-01-01')$$,
  '42501', null, 'a teacher cannot add a date of birth');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}';
select is((select date_of_birth from teacher_personal_details), date '1990-05-01', 'an administrator reads dates of birth');
insert into teacher_personal_details (teacher_id, date_of_birth) values ('30000000-0000-0000-0000-000000000002', '1991-01-01')
  on conflict (teacher_id) do update set date_of_birth = excluded.date_of_birth;
select is((select count(*)::int from teacher_personal_details), 2, 'an administrator saves a date of birth (upsert)');
reset role;

-- ---------- Section shift ----------
insert into academic_years (id, code, name_en, starts_on, ends_on)
  values ('10000000-0000-0000-0000-000000000026', '2026', 'AY 2026', '2026-01-01', '2026-12-31');
insert into classes (id, code, name_en, level) values ('20000000-0000-0000-0000-000000000006', 'class-6', 'Class 6', 6);
insert into class_streams (class_id, medium) values ('20000000-0000-0000-0000-000000000006', 'bangla_medium');
select throws_ok(
  $$insert into sections (academic_year_id, class_id, medium, name, shift)
    values ('10000000-0000-0000-0000-000000000026', '20000000-0000-0000-0000-000000000006', 'bangla_medium', 'Platinum', 'evening')$$,
  '23514', null, 'only morning or day shifts are accepted');

select * from finish();
rollback;
