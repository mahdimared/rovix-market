-- ROVIX product image storage.
-- Run once in the Supabase SQL Editor after reviewing.
-- Public read is enabled so storefront product images can be displayed.
-- Only authenticated sellers can upload into their own user-id folder.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'rovix-products',
  'rovix-products',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = true,
    file_size_limit = 5242880,
    allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

drop policy if exists "ROVIX product images are public" on storage.objects;
create policy "ROVIX product images are public"
on storage.objects for select
to anon, authenticated
using (bucket_id = 'rovix-products');

drop policy if exists "Sellers upload their own ROVIX product images" on storage.objects;
create policy "Sellers upload their own ROVIX product images"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'rovix-products'
  and (storage.foldername(name))[1] = auth.uid()::text
  and exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role = 'seller'
  )
);
