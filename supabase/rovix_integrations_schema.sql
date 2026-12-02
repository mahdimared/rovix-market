-- ROVIX external integrations foundation.
-- Run once in Supabase SQL Editor. Does not enable a provider or mark orders paid.
create table if not exists public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete restrict,
  customer_id uuid not null references auth.users(id) on delete restrict,
  provider text not null check (provider in ('qicard')),
  provider_payment_id text unique,
  amount numeric(12,2) not null check (amount > 0),
  currency text not null default 'IQD' check (currency = 'IQD'),
  status text not null default 'pending'
    check (status in ('pending','processing','succeeded','failed','cancelled','refunded')),
  payment_url text,
  provider_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists payment_transactions_customer_created_idx
  on public.payment_transactions(customer_id, created_at desc);

alter table public.payment_transactions enable row level security;
revoke all on public.payment_transactions from anon, authenticated;
grant select on public.payment_transactions to authenticated;

drop policy if exists "Customers can view own payment transactions" on public.payment_transactions;
create policy "Customers can view own payment transactions"
on public.payment_transactions for select to authenticated
using (customer_id = auth.uid());

create table if not exists public.order_shipments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete restrict,
  provider text not null check (provider in ('prime')),
  provider_shipment_id text,
  tracking_number text,
  tracking_url text,
  status text not null default 'pending'
    check (status in ('pending','booked','picked_up','in_transit','out_for_delivery','delivered','delivery_failed','returned','cancelled')),
  last_event jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists order_shipments_tracking_idx
  on public.order_shipments(tracking_number);

alter table public.order_shipments enable row level security;
revoke all on public.order_shipments from anon, authenticated;
grant select on public.order_shipments to authenticated;

drop policy if exists "Order parties can view shipment" on public.order_shipments;
create policy "Order parties can view shipment"
on public.order_shipments for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = order_shipments.order_id
      and o.customer_id = auth.uid()
  )
  or exists (
    select 1 from public.order_items oi
    where oi.order_id = order_shipments.order_id
      and oi.seller_id = auth.uid()
  )
);

-- Only trusted server functions using the service role may create/update
-- payment and shipment records. Never expose service_role to the mobile app.
