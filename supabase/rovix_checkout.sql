-- ROVIX secure checkout: run once in the Supabase SQL Editor.
-- Creates a pending order, snapshots prices, reserves stock, and calculates
-- the platform commission at 10% inside one database transaction.

create or replace function public.create_rovix_order(p_items jsonb)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_customer uuid := auth.uid();
  v_order_id uuid;
  v_total numeric(12,2) := 0;
  v_item record;
  v_customer_role text;
begin
  if v_customer is null then
    raise exception 'يجب تسجيل الدخول لإتمام الطلب';
  end if;

  if p_items is null or jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'بيانات السلة غير صحيحة';
  end if;
  if jsonb_array_length(p_items) = 0 then
    raise exception 'السلة فارغة';
  end if;

  if exists (
    select 1 from jsonb_to_recordset(p_items) as i(product_id uuid, quantity integer)
    where i.product_id is null or i.quantity is null or i.quantity < 1
  ) then
    raise exception 'بيانات المنتجات أو الكميات غير صحيحة';
  end if;

  if (
    select count(distinct i.product_id)
    from jsonb_to_recordset(p_items) as i(product_id uuid, quantity integer)
  ) <> (
    select count(distinct p.id)
    from jsonb_to_recordset(p_items) as i(product_id uuid, quantity integer)
    join public.products p on p.id = i.product_id and p.is_active = true
  ) then
    raise exception 'يوجد منتج غير متاح في السلة';
  end if;

  -- Only customer accounts may place orders; sellers must use the seller dashboard.
  select role into v_customer_role
  from public.profiles
  where id = v_customer;

  if not found then
    raise exception 'ملف حساب الزبون غير موجود';
  end if;

  if v_customer_role <> 'customer' then
    raise exception 'حساب التاجر لا يمكنه إنشاء طلب شراء';
  end if;

  -- Lock each product row, validate stock, and calculate the trusted total
  -- from database prices (never from prices supplied by the phone).
  for v_item in
    select p.id, p.seller_id, p.price, i.quantity
    from public.products p
    join (
      select product_id, sum(quantity)::integer as quantity
      from jsonb_to_recordset(p_items) as x(product_id uuid, quantity integer)
      group by product_id
    ) i on i.product_id = p.id
    where p.is_active = true
    order by p.id
    for update of p
  loop
    if (select stock from public.products where id = v_item.id) < v_item.quantity then
      raise exception 'الكمية المتوفرة لا تكفي للمنتج: %', v_item.id;
    end if;
    v_total := v_total + (v_item.price * v_item.quantity);
  end loop;

  if v_total <= 0 then
    raise exception 'لم يتم العثور على منتجات صالحة في السلة';
  end if;

  insert into public.orders (customer_id, total_amount, commission_amount, status)
  values (v_customer, v_total, round(v_total * 0.10, 2), 'pending')
  returning id into v_order_id;

  for v_item in
    select p.id, p.seller_id, p.price, i.quantity
    from public.products p
    join (
      select product_id, sum(quantity)::integer as quantity
      from jsonb_to_recordset(p_items) as x(product_id uuid, quantity integer)
      group by product_id
    ) i on i.product_id = p.id
    where p.is_active = true
    order by p.id
  loop
    insert into public.order_items
      (order_id, product_id, seller_id, quantity, unit_price, commission_rate)
    values
      (v_order_id, v_item.id, v_item.seller_id, v_item.quantity, v_item.price, 10);

    update public.products
    set stock = stock - v_item.quantity
    where id = v_item.id;
  end loop;

  return v_order_id;
end;
$$;

revoke all on function public.create_rovix_order(jsonb) from public;
grant execute on function public.create_rovix_order(jsonb) to authenticated;
