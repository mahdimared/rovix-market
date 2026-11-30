-- ROVIX client API permissions and seller profile security
-- Run once in the ROVIX Supabase SQL Editor.

grant usage on schema public to anon, authenticated;

grant select on public.categories to anon, authenticated;
grant select on public.products to anon, authenticated;
grant insert, update on public.products to authenticated;

grant select, insert, update on public.profiles to authenticated;
grant select, insert, update on public.seller_profiles to authenticated;

-- A seller may only read and manage their own seller profile.
drop policy if exists "Sellers can view own store profile" on public.seller_profiles;
create policy "Sellers can view own store profile"
on public.seller_profiles
for select
to authenticated
using (id = auth.uid());

drop policy if exists "Sellers can create own store profile" on public.seller_profiles;
create policy "Sellers can create own store profile"
on public.seller_profiles
for insert
to authenticated
with check (
  id = auth.uid()
  and exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'seller'
  )
);

drop policy if exists "Sellers can update own store profile" on public.seller_profiles;
create policy "Sellers can update own store profile"
on public.seller_profiles
for update
to authenticated
using (
  id = auth.uid()
  and exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'seller'
  )
)
with check (
  id = auth.uid()
  and exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'seller'
  )
);

-- Prevent a normal client from creating or changing an admin role.
create or replace function public.guard_rovix_profile_role()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    if new.role = 'admin' then
      raise exception 'Only the trusted server can assign the admin role';
    end if;
    if tg_op = 'UPDATE' and new.role is distinct from old.role then
      raise exception 'Profile roles cannot be changed by the client';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_rovix_profile_role on public.profiles;
create trigger guard_rovix_profile_role
before insert or update of role on public.profiles
for each row execute function public.guard_rovix_profile_role();

-- Create the public profile automatically when a user signs up.
-- This also works when email confirmation means signUp returns no session.
create or replace function public.handle_rovix_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  selected_role text;
begin
  selected_role := case
    when new.raw_user_meta_data ->> 'role' = 'seller' then 'seller'
    else 'customer'
  end;

  insert into public.profiles (id, full_name, phone, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.raw_user_meta_data ->> 'phone', ''),
    selected_role
  )
  on conflict (id) do nothing;

  if selected_role = 'seller' then
    insert into public.seller_profiles (id, store_name)
    values (
      new.id,
      coalesce(nullif(new.raw_user_meta_data ->> 'store_name', ''), 'متجر جديد')
    )
    on conflict (id) do nothing;
  end if;

  return new;
end;
$$;

drop trigger if exists on_rovix_auth_user_created on auth.users;
create trigger on_rovix_auth_user_created
after insert on auth.users
for each row execute function public.handle_rovix_new_user();
