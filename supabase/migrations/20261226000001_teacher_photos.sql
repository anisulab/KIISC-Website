-- Teacher photos for the public Faculty page.
-- Photos live in the public-assets bucket under teachers/ (random file names)
-- and are shown only for teachers with show_on_website = true.

alter table public.teachers
  add column photo_path text check (photo_path is null or char_length(photo_path) <= 300);

-- Allow uploads to the teachers/ folder (same managers as before).
drop policy "public-assets: managers upload" on storage.objects;
create policy "public-assets: managers upload" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'public-assets'
    and public.is_content_manager()
    and (storage.foldername(name))[1] in ('notices', 'events', 'gallery', 'documents', 'branding', 'teachers')
  );

drop function public.get_public_faculty();
create function public.get_public_faculty()
returns table (id uuid, name_en text, name_bn text, designation_en text, designation_bn text,
               qualification_en text, qualification_bn text, photo_path text)
language sql stable security definer set search_path = public as $$
  select t.id, t.name_en, t.name_bn, t.designation_en, t.designation_bn,
         t.qualification_en, t.qualification_bn, t.photo_path
  from public.teachers t
  where t.show_on_website and t.is_active
  order by t.sort_order, t.name_en;
$$;
revoke execute on function public.get_public_faculty() from public;
grant execute on function public.get_public_faculty() to anon, authenticated;
