-- ROVIX: return only the current seller's order line items.
-- Run once in the Supabase SQL Editor after reviewing.
-- Customer contact details and other sellers' line items are intentionally excluded.

create or replace function public.get_rovix_seller_orders()
returns table (
  order_id uuid,
  order_status text,
  order_created_at timestamptz,
  product_name text,
  quantity integer,
  unit_price numeric
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    o.id,
    o.status::text,
    o.created_at,
    p.name::text,
    oi.quantity,
    oi.unit_price
  from public.order_items oi
  join public.orders o on o.id = oi.order_id
  join public.products p on p.id = oi.product_id
  where oi.seller_id = auth.uid()
  order by o.created_at desc;
$$;

revoke all on function public.get_rovix_seller_orders() from public;
grant execute on function public.get_rovix_seller_orders() to authenticated;
