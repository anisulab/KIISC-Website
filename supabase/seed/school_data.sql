-- =====================================================================
-- SCHOOL DATA: real information supplied by the institution (2026-12-25).
-- Classes, streams and sections (with shifts).
--
-- Apply: run this file once in the Lovable Cloud SQL editor, after the
-- migrations and BEFORE supabase/seed/sample_data.sql (if you use samples).
-- Running it again is safe: existing rows are left as they are.
--
-- Not included because the school has not supplied them yet: subjects /
-- curriculum, period timings, fees. Add them in the admin console.
--
-- =====================================================================
begin;

-- ---------- Academic years ----------
-- 2026 is the running year; 2027 is ready with the same sections. In January,
-- tick "Current year" on 2027 in Admin → Academic setup → Academic years.
insert into public.academic_years (id, code, name_en, name_bn, starts_on, ends_on, is_current, admission_open)
select md5('kiisc:year:' || y.code)::uuid, y.code, 'Academic Year ' || y.code, y.name_bn,
       make_date(y.code::int, 1, 1), make_date(y.code::int, 12, 31),
       y.code = '2026' and not exists (select 1 from public.academic_years where is_current), false
from (values ('2026', 'শিক্ষাবর্ষ ২০২৬'), ('2027', 'শিক্ষাবর্ষ ২০২৭')) as y(code, name_bn)
on conflict (code) do nothing;

-- ---------- Classes: Bangla Medium Play–Ten, English Version Play–Five ----------
insert into public.classes (id, code, name_en, name_bn, level)
select md5('kiisc:class:' || c.code)::uuid, c.code, c.name_en, c.name_bn, c.level
from (values
  ('play', 'Play', 'প্লে', -2),
  ('nursery', 'Nursery', 'নার্সারি', -1),
  ('class-1', 'Class 1', 'প্রথম শ্রেণি', 1),
  ('class-2', 'Class 2', 'দ্বিতীয় শ্রেণি', 2),
  ('class-3', 'Class 3', 'তৃতীয় শ্রেণি', 3),
  ('class-4', 'Class 4', 'চতুর্থ শ্রেণি', 4),
  ('class-5', 'Class 5', 'পঞ্চম শ্রেণি', 5),
  ('class-6', 'Class 6', 'ষষ্ঠ শ্রেণি', 6),
  ('class-7', 'Class 7', 'সপ্তম শ্রেণি', 7),
  ('class-8', 'Class 8', 'অষ্টম শ্রেণি', 8),
  ('class-9', 'Class 9', 'নবম শ্রেণি', 9),
  ('class-10', 'Class 10', 'দশম শ্রেণি', 10)
) as c(code, name_en, name_bn, level)
on conflict (code) do nothing;

-- Admission is closed until the office opens it per class (Admin → Academic setup).
insert into public.class_streams (class_id, medium, admission_open)
select c.id, s.medium, false
from public.classes c
cross join (values ('bangla_medium'::public.education_medium), ('english_version'::public.education_medium)) as s(medium)
where c.code in ('play', 'nursery', 'class-1', 'class-2', 'class-3', 'class-4', 'class-5',
                 'class-6', 'class-7', 'class-8', 'class-9', 'class-10')
  and (s.medium = 'bangla_medium' or c.level <= 5)
on conflict do nothing;

-- ---------- Sections (one per class and stream) with shifts ----------
insert into public.sections (id, academic_year_id, class_id, medium, name, shift)
select md5('kiisc:section:' || y.code || ':' || c.code || ':' || x.medium)::uuid,
       y.id, c.id, x.medium::public.education_medium, x.name, x.shift
from (values
  ('play', 'bangla_medium', 'Rose', 'morning'),
  ('nursery', 'bangla_medium', 'Cosmos', 'morning'),
  ('class-1', 'bangla_medium', 'Orchid', 'morning'),
  ('class-2', 'bangla_medium', 'Camellia', 'morning'),
  ('class-3', 'bangla_medium', 'Daisy', 'morning'),
  ('class-4', 'bangla_medium', 'Gem', 'day'),
  ('class-5', 'bangla_medium', 'Jewel', 'day'),
  ('class-6', 'bangla_medium', 'Platinum', 'day'),
  ('class-7', 'bangla_medium', 'Iridium', 'day'),
  ('class-8', 'bangla_medium', 'Platypus', 'day'),
  ('class-9', 'bangla_medium', 'Pathfinder', 'day'),
  ('class-10', 'bangla_medium', 'Sojourner', 'day'),
  ('play', 'english_version', 'Lotus', 'morning'),
  ('nursery', 'english_version', 'Laurel', 'morning'),
  ('class-1', 'english_version', 'Lavender', 'morning'),
  ('class-2', 'english_version', 'Topaz', 'morning'),
  ('class-3', 'english_version', 'Pearl', 'morning'),
  ('class-4', 'english_version', 'Sapphire', 'morning'),
  ('class-5', 'english_version', 'Emerald', 'morning')
) as x(class_code, medium, name, shift)
join public.classes c on c.code = x.class_code
join public.academic_years y on y.code in ('2026', '2027')
join public.class_streams cs on cs.class_id = c.id and cs.medium = x.medium::public.education_medium
on conflict do nothing;

-- Teachers: see supabase/seed/private/teachers.sql (kept off GitHub because it
-- holds staff personal details). Run it once, after this file.

commit;
