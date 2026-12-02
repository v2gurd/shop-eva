-- Tabriz Shose admin dashboard policies
-- Already applied to the connected Supabase project.
drop policy if exists "admin manages payment cards" on public.ts_payment_cards;
create policy "admin manages payment cards" on public.ts_payment_cards for all to authenticated
using ((auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists "admin manages site settings" on public.ts_site_settings;
create policy "admin manages site settings" on public.ts_site_settings for all to authenticated
using ((auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists "admin reads store orders" on public.ts_store_orders;
create policy "admin reads store orders" on public.ts_store_orders for select to authenticated
using ((auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists "admin updates store orders" on public.ts_store_orders;
create policy "admin updates store orders" on public.ts_store_orders for update to authenticated
using ((auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists "admin reads store order items" on public.ts_store_order_items;
create policy "admin reads store order items" on public.ts_store_order_items for select to authenticated
using ((auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists "admin reads receipt files" on storage.objects;
create policy "admin reads receipt files" on storage.objects for select to authenticated
using (bucket_id = 'ts-receipts' and (auth.jwt()->'app_metadata'->>'role') = 'admin');
grant select,insert,update,delete on public.ts_payment_cards to authenticated;
grant select,insert,update,delete on public.ts_site_settings to authenticated;
grant select,update on public.ts_store_orders to authenticated;
grant select on public.ts_store_order_items to authenticated;
