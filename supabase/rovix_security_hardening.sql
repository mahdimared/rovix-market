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

-- RLS policy performance: evaluate auth.uid() once per statement.
drop policy if exists "Customers can view own order items" on public.order_items;
create policy "Customers can view own order items" on public.order_items for select to authenticated
using (exists (select 1 from public.orders where orders.id = order_items.order_id and orders.customer_id = (select auth.uid())));

drop policy if exists "Order parties can view shipment" on public.order_shipments;
create policy "Order parties can view shipment" on public.order_shipments for select to authenticated
using (exists (select 1 from public.orders o where o.id = order_shipments.order_id and o.customer_id = (select auth.uid())) or exists (select 1 from public.order_items oi where oi.order_id = order_shipments.order_id and oi.seller_id = (select auth.uid())));

drop policy if exists "Customers can create own orders" on public.orders;
create policy "Customers can create own orders" on public.orders for insert to authenticated with check (customer_id = (select auth.uid()));
drop policy if exists "Customers can view own orders" on public.orders;
create policy "Customers can view own orders" on public.orders for select to authenticated using (customer_id = (select auth.uid()));
drop policy if exists "Customers can view own payment transactions" on public.payment_transactions;
create policy "Customers can view own payment transactions" on public.payment_transactions for select to authenticated using (customer_id = (select auth.uid()));

drop policy if exists "Anyone can view active products" on public.products;
drop policy if exists "Sellers can view own products" on public.products;
create policy "Anyone can view active products" on public.products for select to anon, authenticated using (is_active = true or seller_id = (select auth.uid()));
drop policy if exists "Sellers can add products" on public.products;
create policy "Sellers can add products" on public.products for insert to authenticated with check (seller_id = (select auth.uid()) and exists (select 1 from public.profiles where profiles.id = (select auth.uid()) and profiles.role = 'seller'));
drop policy if exists "Sellers can update own products" on public.products;
create policy "Sellers can update own products" on public.products for update to authenticated using (seller_id = (select auth.uid())) with check (seller_id = (select auth.uid()));

drop policy if exists "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile" on public.profiles for insert to authenticated with check ((select auth.uid()) = id);
drop policy if exists "Users can update own profile" on public.profiles;
create policy "Users can update own profile" on public.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
drop policy if exists "Users can view own profile" on public.profiles;
create policy "Users can view own profile" on public.profiles for select to authenticated using ((select auth.uid()) = id);

drop policy if exists "Sellers can create own store profile" on public.seller_profiles;
create policy "Sellers can create own store profile" on public.seller_profiles for insert to authenticated with check (id = (select auth.uid()) and exists (select 1 from public.profiles where profiles.id = (select auth.uid()) and profiles.role = 'seller'));
drop policy if exists "Sellers can update own store profile" on public.seller_profiles;
create policy "Sellers can update own store profile" on public.seller_profiles for update to authenticated using (id = (select auth.uid()) and exists (select 1 from public.profiles where profiles.id = (select auth.uid()) and profiles.role = 'seller')) with check (id = (select auth.uid()) and exists (select 1 from public.profiles where profiles.id = (select auth.uid()) and profiles.role = 'seller'));
drop policy if exists "Sellers can view own store profile" on public.seller_profiles;
create policy "Sellers can view own store profile" on public.seller_profiles for select to authenticated using (id = (select auth.uid()));
