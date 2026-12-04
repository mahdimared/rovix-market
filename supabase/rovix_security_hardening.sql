-- ROVIX security hardening
-- Internal trigger functions must not be callable through the public Data API.
revoke all on function public.guard_rovix_profile_role() from public, anon, authenticated;
revoke all on function public.handle_rovix_new_user() from public, anon, authenticated;

-- These RPCs are intentionally limited to authenticated customers/sellers.
revoke all on function public.cancel_rovix_order(uuid) from public, anon;
grant execute on function public.cancel_rovix_order(uuid) to authenticated;
revoke all on function public.get_rovix_seller_orders() from public, anon;
grant execute on function public.get_rovix_seller_orders() to authenticated;

-- Cover foreign keys used by order and catalog lookups.
create index if not exists order_items_order_id_idx on public.order_items(order_id);
create index if not exists order_items_product_id_idx on public.order_items(product_id);
create index if not exists order_items_seller_id_idx on public.order_items(seller_id);
create index if not exists orders_customer_id_idx on public.orders(customer_id);
create index if not exists products_category_id_idx on public.products(category_id);
create index if not exists products_seller_id_idx on public.products(seller_id);
