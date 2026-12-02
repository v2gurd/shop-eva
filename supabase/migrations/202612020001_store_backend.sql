-- Tabriz Shose: server-side store, card-to-card payment and admin identity schema
create extension if not exists pgcrypto;

create table if not exists public.ts_admin_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[A-Za-z0-9_]{3,40}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ts_store_products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null default 'men',
  description text not null default '',
  price bigint not null check (price >= 0),
  image_url text,
  sizes jsonb not null default '{}'::jsonb,
  colors jsonb not null default '[]'::jsonb,
  active boolean not null default true,
  stock integer not null default 0 check (stock >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ts_payment_cards (
  id uuid primary key default gen_random_uuid(),
  card_number text not null check (card_number ~ '^[0-9]{16}$'),
  holder_name text not null,
  bank_name text not null default '',
  note text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.ts_store_orders (
  id uuid primary key default gen_random_uuid(),
  order_number bigint generated always as identity unique,
  user_id uuid not null references auth.users(id),
  full_name text not null,
  phone text not null,
  city text not null,
  full_address text not null,
  postal_code text not null,
  note text not null default '',
  subtotal bigint not null check (subtotal >= 0),
  total bigint not null check (total >= 0),
  payment_card_id uuid references public.ts_payment_cards(id),
  payment_card_snapshot text not null,
  payment_holder_snapshot text not null,
  status text not null default 'awaiting_payment' check (status in ('awaiting_payment','receipt_submitted','paid','preparing','shipped','delivered','rejected','expired','cancelled')),
  expires_at timestamptz not null default (now() + interval '30 minutes'),
  receipt_path text,
  admin_note text not null default '',
  created_at timestamptz not null default now(),
  paid_at timestamptz
);

create table if not exists public.ts_store_order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.ts_store_orders(id) on delete cascade,
  product_id uuid references public.ts_store_products(id),
  product_name text not null,
  unit_price bigint not null check (unit_price >= 0),
  quantity integer not null check (quantity between 1 and 20),
  selected_size text not null default '',
  selected_color text not null default ''
);

create index if not exists ts_store_orders_user_idx on public.ts_store_orders(user_id, created_at desc);
create index if not exists ts_store_orders_status_idx on public.ts_store_orders(status, expires_at);

alter table public.ts_admin_accounts enable row level security;
alter table public.ts_store_products enable row level security;
alter table public.ts_payment_cards enable row level security;
alter table public.ts_store_orders enable row level security;
alter table public.ts_store_order_items enable row level security;

-- Admin privilege comes only from server-controlled app_metadata.role.
create or replace function public.ts_is_admin() returns boolean language sql stable security definer set search_path=public,auth as $$
 select coalesce(auth.jwt()->'app_metadata'->>'role','') = 'admin';
$$;

 drop policy if exists ts_products_public_read on public.ts_store_products;
create policy ts_products_public_read on public.ts_store_products for select to anon,authenticated using (active or public.ts_is_admin());
drop policy if exists ts_products_admin_all on public.ts_store_products;
create policy ts_products_admin_all on public.ts_store_products for all to authenticated using (public.ts_is_admin()) with check (public.ts_is_admin());
drop policy if exists ts_cards_admin_all on public.ts_payment_cards;
create policy ts_cards_admin_all on public.ts_payment_cards for all to authenticated using (public.ts_is_admin()) with check (public.ts_is_admin());
drop policy if exists ts_admin_accounts_self_read on public.ts_admin_accounts;
create policy ts_admin_accounts_self_read on public.ts_admin_accounts for select to authenticated using (user_id=auth.uid() or public.ts_is_admin());
drop policy if exists ts_admin_accounts_admin_write on public.ts_admin_accounts;
create policy ts_admin_accounts_admin_write on public.ts_admin_accounts for all to authenticated using (public.ts_is_admin()) with check (public.ts_is_admin());
drop policy if exists ts_orders_owner_read on public.ts_store_orders;
create policy ts_orders_owner_read on public.ts_store_orders for select to authenticated using (user_id=auth.uid() or public.ts_is_admin());
drop policy if exists ts_orders_admin_update on public.ts_store_orders;
create policy ts_orders_admin_update on public.ts_store_orders for update to authenticated using (public.ts_is_admin()) with check (public.ts_is_admin());
drop policy if exists ts_items_owner_read on public.ts_store_order_items;
create policy ts_items_owner_read on public.ts_store_order_items for select to authenticated using (exists(select 1 from public.ts_store_orders o where o.id=order_id and (o.user_id=auth.uid() or public.ts_is_admin())));

-- Create an order from server-side product prices; card choice is random and fixed per order.
create or replace function public.ts_create_store_order(
 p_full_name text, p_phone text, p_city text, p_address text, p_postal_code text,
 p_note text, p_items jsonb
) returns jsonb language plpgsql security definer set search_path=public,auth as $$
declare v_uid uuid := auth.uid(); v_card public.ts_payment_cards%rowtype; v_order public.ts_store_orders%rowtype;
 v_item jsonb; v_product public.ts_store_products%rowtype; v_qty int; v_sum bigint := 0;
begin
 if v_uid is null then raise exception 'AUTH_REQUIRED'; end if;
 if length(trim(coalesce(p_full_name,'')))<3 or length(regexp_replace(coalesce(p_phone,''),'\D','','g'))<10 or length(trim(coalesce(p_city,'')))<2 or length(trim(coalesce(p_address,'')))<8 or length(trim(coalesce(p_postal_code,'')))<5 then raise exception 'INVALID_DELIVERY_DETAILS'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'EMPTY_CART'; end if;
 select * into v_card from public.ts_payment_cards where active=true order by random() limit 1;
 if not found then raise exception 'NO_ACTIVE_PAYMENT_CARD'; end if;
 -- Validate every product and calculate total on the database, never trust browser prices.
 for v_item in select * from jsonb_array_elements(p_items) loop
   select * into v_product from public.ts_store_products where id=(v_item->>'product_id')::uuid and active=true for share;
   if not found then raise exception 'PRODUCT_UNAVAILABLE'; end if;
   v_qty := greatest(1,least(20,coalesce((v_item->>'quantity')::int,1)));
   v_sum := v_sum + v_product.price * v_qty;
 end loop;
 insert into public.ts_store_orders(user_id,full_name,phone,city,full_address,postal_code,note,subtotal,total,payment_card_id,payment_card_snapshot,payment_holder_snapshot)
 values(v_uid,p_full_name,p_phone,p_city,p_address,p_postal_code,coalesce(p_note,''),v_sum,v_sum,v_card.id,v_card.card_number,v_card.holder_name) returning * into v_order;
 for v_item in select * from jsonb_array_elements(p_items) loop
   select * into v_product from public.ts_store_products where id=(v_item->>'product_id')::uuid and active=true;
   v_qty := greatest(1,least(20,coalesce((v_item->>'quantity')::int,1)));
   insert into public.ts_store_order_items(order_id,product_id,product_name,unit_price,quantity,selected_size,selected_color)
   values(v_order.id,v_product.id,v_product.name,v_product.price,v_qty,coalesce(v_item->>'size',''),coalesce(v_item->>'color',''));
 end loop;
 return jsonb_build_object('id',v_order.id,'order_number',v_order.order_number,'total',v_order.total,'expires_at',v_order.expires_at,'card_number',v_order.payment_card_snapshot,'card_holder',v_order.payment_holder_snapshot);
end; $$;
revoke all on function public.ts_create_store_order(text,text,text,text,text,text,jsonb) from public;
grant execute on function public.ts_create_store_order(text,text,text,text,text,text,jsonb) to authenticated;

-- Customer submits receipt only while the 30-minute payment window is open.
create or replace function public.ts_submit_receipt(p_order_id uuid,p_receipt_path text) returns void language plpgsql security definer set search_path=public,auth as $$
declare v_order public.ts_store_orders%rowtype;
begin
 select * into v_order from public.ts_store_orders where id=p_order_id and user_id=auth.uid() for update;
 if not found then raise exception 'ORDER_NOT_FOUND'; end if;
 if v_order.status='awaiting_payment' and now()>v_order.expires_at then
   update public.ts_store_orders set status='expired' where id=p_order_id;
   raise exception 'PAYMENT_WINDOW_EXPIRED';
 end if;
 if v_order.status<>'awaiting_payment' then raise exception 'ORDER_NOT_ACCEPTING_RECEIPTS'; end if;
 if p_receipt_path is null or length(p_receipt_path)>500 then raise exception 'INVALID_RECEIPT_PATH'; end if;
 update public.ts_store_orders set receipt_path=p_receipt_path,status='receipt_submitted' where id=p_order_id;
end; $$;
revoke all on function public.ts_submit_receipt(uuid,text) from public;
grant execute on function public.ts_submit_receipt(uuid,text) to authenticated;

-- Expiry is enforced whenever the order is acted upon; optional cron can run this every minute.
create or replace function public.ts_expire_unpaid_orders() returns integer language plpgsql security definer set search_path=public as $$
declare n integer;
begin update public.ts_store_orders set status='expired' where status='awaiting_payment' and expires_at<now(); get diagnostics n=row_count; return n; end; $$;
revoke all on function public.ts_expire_unpaid_orders() from public,anon,authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('ts-receipts','ts-receipts',false,10485760,array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict(id) do update set public=false,file_size_limit=10485760,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists ts_receipts_owner_upload on storage.objects;
create policy ts_receipts_owner_upload on storage.objects for insert to authenticated with check(bucket_id='ts-receipts' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists ts_receipts_admin_read on storage.objects;
create policy ts_receipts_admin_read on storage.objects for select to authenticated using(bucket_id='ts-receipts' and public.ts_is_admin());
drop policy if exists ts_receipts_owner_read on storage.objects;
create policy ts_receipts_owner_read on storage.objects for select to authenticated using(bucket_id='ts-receipts' and (storage.foldername(name))[1]=auth.uid()::text);

-- Add initial active card(s) manually in the admin panel after it is connected.
