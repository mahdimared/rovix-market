-- ROVIX: safely cancel a pending order and restore its reserved stock.
-- Review this file before running it once in the Supabase SQL Editor.
-- This function does not process refunds or payment-provider cancellations.

create or replace function public.cancel_rovix_order(p_order_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_customer uuid := auth.uid();
  v_order_customer uuid;
  v_status text;
begin
  if v_customer is null then
    raise exception 'يجب تسجيل الدخول لإلغاء الطلب';
  end if;

  if p_order_id is null then
    raise exception 'رقم الطلب غير صحيح';
  end if;

  -- Lock the order so two cancellation attempts cannot restore stock twice.
  select customer_id, status
    into v_order_customer, v_status
  from public.orders
  where id = p_order_id
  for update;

  if not found then
    raise exception 'الطلب غير موجود';
  end if;

  if v_order_customer <> v_customer then
    raise exception 'لا يمكنك إلغاء طلب لا يخص حسابك';
  end if;

  if v_status <> 'pending' then
    raise exception 'يمكن إلغاء الطلبات قيد الانتظار فقط';
  end if;

  -- Restore exactly the quantities reserved by checkout.
  update public.products as p
  set stock = p.stock + reserved.quantity
  from (
    select product_id, sum(quantity)::integer as quantity
    from public.order_items
    where order_id = p_order_id
    group by product_id
  ) as reserved
  where p.id = reserved.product_id;

  -- Changing status while holding the order lock makes this operation
  -- idempotent: a second call cannot restore stock again.
  update public.orders
  set status = 'cancelled'
  where id = p_order_id;

  return true;
end;
$$;

revoke all on function public.cancel_rovix_order(uuid) from public;
grant execute on function public.cancel_rovix_order(uuid) to authenticated;
