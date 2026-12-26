-- pgTAP tests for teacher photos on the Faculty page.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a2', 'admin@test.local'),
  ('00000000-0000-0000-0000-0000000000b1', 'teacher@test.local');
insert into role_assignments (user_id, role) values
  ('00000000-0000-0000-0000-0000000000a2', 'school_admin'),
  ('00000000-0000-0000-0000-0000000000b1', 'teacher');
insert into teachers (id, name_en, show_on_website, photo_path) values
  ('30000000-0000-0000-0000-000000000001', 'Listed Teacher', true, 'teachers/listed.jpg'),
  ('30000000-0000-0000-0000-000000000002', 'Hidden Teacher', false, 'teachers/hidden.jpg');

-- ---------- Faculty page ----------
set local role anon;
select is((select photo_path from get_public_faculty()), 'teachers/listed.jpg', 'the Faculty page gets the photo of a listed teacher');
select is((select count(*)::int from get_public_faculty()), 1, 'photos of unlisted teachers are not exposed');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('public-assets', 'teachers/x.jpg')$$,
  '42501', null, 'visitors cannot upload photos');
reset role;

-- ---------- Uploads ----------
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
select throws_ok($$insert into storage.objects (bucket_id, name) values ('public-assets', 'teachers/x.jpg')$$,
  '42501', null, 'a teacher cannot upload photos');
update teachers set photo_path = 'teachers/y.jpg' where id = '30000000-0000-0000-0000-000000000001';
select is((select photo_path from teachers where id = '30000000-0000-0000-0000-000000000001'), 'teachers/listed.jpg',
  'a teacher cannot change a photo');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}';
select lives_ok($$insert into storage.objects (bucket_id, name) values ('public-assets', 'teachers/new.jpg')$$,
  'an administrator uploads a photo to the teachers folder');
update teachers set photo_path = 'teachers/new.jpg' where id = '30000000-0000-0000-0000-000000000001';
select is((select photo_path from teachers where id = '30000000-0000-0000-0000-000000000001'), 'teachers/new.jpg',
  'an administrator sets the photo');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('public-assets', 'students/x.jpg')$$,
  '42501', null, 'uploads outside the known folders are still refused');
reset role;

select * from finish();
rollback;
