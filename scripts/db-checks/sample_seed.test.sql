-- Harness-only check: the school's real structure (school_data.sql) applies cleanly
-- and can be re-run; the sample data applies on top of it, works with the
-- admission workflow, and the removal script deletes only the sample rows.
begin;
select plan(30);

-- ---------- School data ----------
-- @include supabase/seed/school_data.sql

select is((select count(*)::int from classes), 12, 'school classes: Play, Nursery, Class 1 to Class 10');
select is((select count(*)::int from class_streams where medium = 'bangla_medium'), 12, 'Bangla Medium offered from Play to Class 10');
select is((select count(*)::int from class_streams where medium = 'english_version'), 7, 'English Version offered from Play to Class 5');
select is((select count(*)::int from class_streams where admission_open), 0, 'admission stays closed until the office opens it');
select is((select code from academic_years where is_current), '2026', '2026 is the current academic year');
select is((select count(*)::int from sections), 38, '19 sections in each of 2026 and 2027');
select is(
  (select string_agg(se.name || ':' || se.shift, ',' order by c.level)
   from sections se join classes c on c.id = se.class_id join academic_years y on y.id = se.academic_year_id
   where y.code = '2026' and se.medium = 'bangla_medium'),
  'Rose:morning,Cosmos:morning,Orchid:morning,Camellia:morning,Daisy:morning,Gem:day,Jewel:day,Platinum:day,Iridium:day,Platypus:day,Pathfinder:day,Sojourner:day',
  'Bangla Medium section names and shifts match the school list');
select is(
  (select count(*)::int from sections where medium = 'english_version' and shift = 'morning'), 14,
  'every English Version section is in the morning shift');
-- Running the file again changes nothing.
-- @include supabase/seed/school_data.sql
select is((select count(*)::int from sections) + (select count(*)::int from classes), 50,
  'running school_data.sql twice creates no duplicates');

-- ---------- Sample data on top ----------
-- @include supabase/seed/sample_data.sql

select is((select count(*)::int from students where notes = 'SAMPLE RECORD'), 6, 'six sample students created');
select is((select count(*)::int from student_enrollments where section_id is not null), 6, 'sample students are placed in the real sections');
select is((select count(*)::int from teacher_assignments), 3, 'sample teaching assignments created');
select ok((select count(*) > 0 from student_marks), 'sample marks created');
select is((select count(*)::int from timetable_entries), 36, 'a full sample week is timetabled (6 days x 6 lessons)');
select is((select count(*)::int from fee_structures), 48, 'sample fee structures for 12 classes x 4 categories');
select ok(
  (select count(*) > 0 from _exam_results(md5('kiisc-sample:exam:half-yearly-2026')::uuid,
     md5('kiisc:section:2026:class-6:bangla_medium')::uuid)),
  'results can be calculated for the sample exam');
select is((select count(*)::int from get_public_faculty()), 0, 'no teacher is shown on the public website');
select is(
  (select string_agg(check_name, ', ') from integrity_report() where problems > 0 and check_name <> 'no_active_super_admin'),
  null, 'the data passes the integrity report (no super admin exists yet in a fresh database)');
select is((select count(*)::int from admission_document_types where is_required), 2, 'two required sample documents');
select is((select is_open from admission_settings), true, 'sample admission is open');

-- The office opens admission for 2027 (as an administrator would), then a parent applies.
update academic_years set admission_open = true where code = '2027';
update class_streams set admission_open = true;
set local role service_role;
select is(
  (select submit_admission_application(
    jsonb_build_object(
      'academic_year_id', md5('kiisc:year:2027')::uuid,
      'class_id', md5('kiisc:class:class-6')::uuid,
      'medium', 'bangla_medium',
      'student_name_en', 'Test Child', 'date_of_birth', current_date - interval '11 years', 'gender', 'female',
      'guardian_name', 'Test Parent', 'guardian_relationship', 'Mother', 'guardian_phone', '01812345678',
      'present_address', 'Narayanganj', 'permanent_address', 'Narayanganj'),
    jsonb_build_array(
      jsonb_build_object('document_type_id', md5('kiisc-sample:doctype:birth-certificate')::uuid, 'storage_path', 'applications/s1.pdf',
                         'file_name', 'b.pdf', 'mime_type', 'application/pdf', 'size_bytes', 10),
      jsonb_build_object('document_type_id', md5('kiisc-sample:doctype:student-photo')::uuid, 'storage_path', 'applications/s2.jpg',
                         'file_name', 'p.jpg', 'mime_type', 'image/jpeg', 'size_bytes', 10))
  ) ->> 'reference_no'),
  'KI-APP-2027-00001', 'an application can be submitted against the school setup');
reset role;

-- Remove the test application, then the sample data.
delete from admission_applications;
-- @include supabase/seed/remove_sample_data.sql

select is((select count(*)::int from students), 0, 'sample students removed');
select is((select count(*)::int from teachers), 0, 'sample teachers removed');
select is((select count(*)::int from examinations), 0, 'sample examination removed');
select is((select count(*)::int from timetable_entries), 0, 'sample timetable removed');
select is((select count(*)::int from fee_structures) + (select count(*)::int from fee_categories), 0, 'sample fees removed');
select is((select count(*)::int from holidays) + (select count(*)::int from guardians), 0, 'sample holidays and guardians removed');
select is((select count(*)::int from classes) + (select count(*)::int from sections), 50, 'the real classes and sections are kept');
select is((select count(*)::int from subjects) + (select count(*)::int from academic_terms), 0, 'sample subjects and terms removed');
select is((select count(*)::int from notices), 0, 'sample notices removed');

select * from finish();
rollback;
