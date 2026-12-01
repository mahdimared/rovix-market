-- ROVIX read-only database audit.
-- Safe to run: this script only reads schema metadata and does not change data,
-- tables, policies, permissions, or functions.

select
  c.table_name,
  c.ordinal_position,
  c.column_name,
  c.data_type,
  c.udt_name,
  c.is_nullable,
  c.column_default
from information_schema.columns c
where c.table_schema = 'public'
  and c.table_name in (
    'categories',
    'products',
    'profiles',
    'seller_profiles',
    'orders',
    'order_items'
  )
order by c.table_name, c.ordinal_position;

-- Show whether row-level security is enabled on the ROVIX tables.
select
  n.nspname as schema_name,
  t.relname as table_name,
  t.relrowsecurity as rls_enabled,
  t.relforcerowsecurity as rls_forced
from pg_class t
join pg_namespace n on n.oid = t.relnamespace
where n.nspname = 'public'
  and t.relname in (
    'categories',
    'products',
    'profiles',
    'seller_profiles',
    'orders',
    'order_items'
  )
  and t.relkind = 'r'
order by t.relname;

-- Show existing policies without changing them.
select
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
from pg_policies
where schemaname = 'public'
  and tablename in (
    'categories',
    'products',
    'profiles',
    'seller_profiles',
    'orders',
    'order_items'
  )
order by tablename, policyname;
