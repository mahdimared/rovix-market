-- ROVIX security hardening
-- Internal trigger functions must not be callable through the public Data API.
revoke all on function public.guard_rovix_profile_role() from public, anon, authenticated;
revoke all on function public.handle_rovix_new_user() from public, anon, authenticated;

-- These RPCs are intentionally limited to authenticated customers/sellers.
revoke all on function public.cancel_rovix_order(uuid) from public, anon;
grant execute on function public.cancel_rovix_order(uuid) to authenticated;
revoke all on function public.get_rovix_seller_orders() from public, anon;
grant execute on function public.get_rovix_seller_orders() to authenticated;
