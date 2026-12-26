-- School profile supplied by the institution on 2026-12-25 ("BELL SOFTWARE" sheet):
-- address, establishment, board, office hours and logo; section shifts;
-- teacher qualifications; teachers' dates of birth (administrators only).
-- The school's classes, sections and teachers are loaded by
-- supabase/seed/school_data.sql (run once), not here, so a fresh database
-- used by the automated tests stays empty.

-- ---------- Institution settings -------------------------------------------
-- The school has no EIIN, so eiin stays NULL (hidden on the website).
update public.institution_settings set
  address_en = 'Tushardhara R/A, Narayanganj, Bangladesh.',
  address_bn = 'তুষারধারা আবাসিক এলাকা, নারায়ণগঞ্জ, বাংলাদেশ।',
  established_year = coalesce(established_year, 2019),   -- established 16 December 2019
  board_affiliation = coalesce(board_affiliation, 'Dhaka'),
  office_hours_en = coalesce(office_hours_en, '8:30 AM – 3:00 PM'),
  office_hours_bn = coalesce(office_hours_bn, 'সকাল ৮:৩০ – বিকাল ৩:০০'),
  logo_path = coalesce(logo_path, '/branding/logo.png')  -- shipped in public/branding/
where id
  and address_en = 'Tushar Dhara Avenue, New Road, Jatrabari, Dhaka-1236, Bangladesh.';

-- ---------- Section shift ---------------------------------------------------
alter table public.sections
  add column shift text check (shift is null or shift in ('morning', 'day'));

-- ---------- Teacher qualifications (may be shown on the Faculty page) -------
alter table public.teachers
  add column qualification_en text check (char_length(qualification_en) <= 200),
  add column qualification_bn text check (char_length(qualification_bn) <= 200);

drop function public.get_public_faculty();
create function public.get_public_faculty()
returns table (id uuid, name_en text, name_bn text, designation_en text, designation_bn text,
               qualification_en text, qualification_bn text)
language sql stable security definer set search_path = public as $$
  select t.id, t.name_en, t.name_bn, t.designation_en, t.designation_bn, t.qualification_en, t.qualification_bn
  from public.teachers t
  where t.show_on_website and t.is_active
  order by t.sort_order, t.name_en;
$$;
revoke execute on function public.get_public_faculty() from public;
grant execute on function public.get_public_faculty() to anon, authenticated;

-- ---------- Teachers' personal details (administrators only) ----------------
-- Kept out of public.teachers, which every staff member and teacher can read.
create table public.teacher_personal_details (
  teacher_id uuid primary key references public.teachers (id) on delete cascade,
  date_of_birth date check (date_of_birth is null or date_of_birth between date '1930-01-01' and date '2020-12-31'),
  updated_at timestamptz not null default now()
);

create trigger teacher_personal_details_updated_at before update on public.teacher_personal_details
  for each row execute function public.set_updated_at();
create trigger teacher_personal_details_audit after insert or update or delete on public.teacher_personal_details
  for each row execute function public.audit_row_change();

alter table public.teacher_personal_details enable row level security;
revoke all on public.teacher_personal_details from anon;
revoke truncate, delete on public.teacher_personal_details from authenticated;

create policy "teacher personal: managers read" on public.teacher_personal_details for select to authenticated
  using (public.can_manage_teaching());
create policy "teacher personal: managers insert" on public.teacher_personal_details for insert to authenticated
  with check (public.can_manage_teaching());
create policy "teacher personal: managers update" on public.teacher_personal_details for update to authenticated
  using (public.can_manage_teaching()) with check (public.can_manage_teaching());
