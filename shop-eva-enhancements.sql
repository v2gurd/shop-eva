-- Tabriz Shose: favorites, verified product reviews, store policies, tracking columns
-- Run once in Supabase SQL Editor for project psvesfkxtmlnjyhphsfs.

alter table public.ts_store_products
  add column if not exists gallery_urls jsonb not null default '[]'::jsonb,
  add column if not exists material text,
  add column if not exists fit text,
  add column if not exists weight text,
  add column if not exists features jsonb not null default '[]'::jsonb,
  add column if not exists stock integer not null default 0;

alter table public.ts_store_orders
  add column if not exists tracking_code text,
  add column if not exists shipping_note text;

create table if not exists public.ts_product_favorites (
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.ts_store_products(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, product_id)
);
alter table public.ts_product_favorites enable row level security;
grant select, insert, delete on public.ts_product_favorites to authenticated;
drop policy if exists ts_favorites_owner_select on public.ts_product_favorites;
create policy ts_favorites_owner_select on public.ts_product_favorites for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists ts_favorites_owner_insert on public.ts_product_favorites;
create policy ts_favorites_owner_insert on public.ts_product_favorites for insert to authenticated with check ((select auth.uid()) = user_id);
drop policy if exists ts_favorites_owner_delete on public.ts_product_favorites;
create policy ts_favorites_owner_delete on public.ts_product_favorites for delete to authenticated using ((select auth.uid()) = user_id);

create table if not exists public.ts_product_reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.ts_store_products(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  title text not null default '',
  body text not null check (char_length(body) between 8 and 1000),
  is_approved boolean not null default false,
  created_at timestamptz not null default now(),
  unique (product_id, user_id)
);
create index if not exists ts_product_reviews_product_approved_idx
  on public.ts_product_reviews(product_id, is_approved, created_at desc);
alter table public.ts_product_reviews enable row level security;
grant select, insert, update, delete on public.ts_product_reviews to anon, authenticated;
drop policy if exists ts_reviews_public_read_approved on public.ts_product_reviews;
create policy ts_reviews_public_read_approved on public.ts_product_reviews for select to anon, authenticated using (is_approved = true or (select auth.uid()) = user_id or public.ts_is_admin());
drop policy if exists ts_reviews_owner_insert_verified on public.ts_product_reviews;
create policy ts_reviews_owner_insert_verified on public.ts_product_reviews for insert to authenticated
with check (
  (select auth.uid()) = user_id
  and is_approved = false
  and exists (
    select 1
    from public.ts_store_order_items i
    join public.ts_store_orders o on o.id = i.order_id
    where i.product_id = ts_product_reviews.product_id
      and o.user_id = (select auth.uid())
      and o.status = 'delivered'
  )
);
drop policy if exists ts_reviews_admin_update on public.ts_product_reviews;
create policy ts_reviews_admin_update on public.ts_product_reviews for update to authenticated
using (public.ts_is_admin()) with check (public.ts_is_admin());
drop policy if exists ts_reviews_admin_delete on public.ts_product_reviews;
create policy ts_reviews_admin_delete on public.ts_product_reviews for delete to authenticated using (public.ts_is_admin());

create table if not exists public.ts_store_policies (
  policy_key text primary key,
  title text not null,
  body text not null,
  updated_at timestamptz not null default now()
);
alter table public.ts_store_policies enable row level security;
grant select on public.ts_store_policies to anon, authenticated;
grant insert, update, delete on public.ts_store_policies to authenticated;
drop policy if exists ts_store_policies_public_read on public.ts_store_policies;
create policy ts_store_policies_public_read on public.ts_store_policies for select to anon, authenticated using (true);
drop policy if exists ts_store_policies_admin_insert on public.ts_store_policies;
create policy ts_store_policies_admin_insert on public.ts_store_policies for insert to authenticated with check (public.ts_is_admin());
drop policy if exists ts_store_policies_admin_update on public.ts_store_policies;
create policy ts_store_policies_admin_update on public.ts_store_policies for update to authenticated using (public.ts_is_admin()) with check (public.ts_is_admin());
drop policy if exists ts_store_policies_admin_delete on public.ts_store_policies;
create policy ts_store_policies_admin_delete on public.ts_store_policies for delete to authenticated using (public.ts_is_admin());

insert into public.ts_store_policies(policy_key,title,body) values
('shipping','ارسال سفارش','سفارش‌ها پس از تأیید پرداخت آماده‌سازی و با روش ارسال فروشگاه ارسال می‌شوند. کد رهگیری پس از ارسال در حساب کاربری شما نمایش داده می‌شود.'),
('returns','تعویض و مرجوعی','در صورت وجود ایراد یا مغایرت، پیش از استفاده از محصول با پشتیبانی فروشگاه تماس بگیرید تا درخواست شما بررسی شود.'),
('sizing','راهنمای انتخاب سایز','پیش از سفارش طول هر دو پا را از پاشنه تا نوک بلندترین انگشت اندازه بگیرید و بر اساس پای بزرگ‌تر انتخاب کنید. قالب برندها ممکن است متفاوت باشد.'),
('authenticity','اصالت کالا','اطلاعات جنس و ویژگی‌های هر محصول در صفحه همان محصول درج می‌شود. برای دریافت توضیحات بیشتر می‌توانید تیکت پشتیبانی ثبت کنید.'),
('faq','سؤالات متداول','برای پیگیری سفارش وارد حساب کاربری شوید. پس از ارسال سفارش، کد رهگیری در بخش سفارش‌های من قابل مشاهده خواهد بود.')
on conflict (policy_key) do nothing;

-- Keep the existing public image bucket. Admins already manage product media through ts-hero.
-- Customer order receipts remain in the private ts-receipts bucket.
