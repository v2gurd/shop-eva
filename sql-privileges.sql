-- Run once in Supabase SQL Editor for project psvesfkxtmlnjyhphsfs.
-- RLS policies remain the actual row-level security boundary.
grant select on public.ts_store_products, public.ts_site_settings to anon, authenticated;
grant select, insert, update, delete on public.ts_store_products, public.ts_payment_cards,
  public.ts_store_orders, public.ts_store_order_items, public.ts_admin_accounts,
  public.ts_site_settings to authenticated;
grant select, insert, update, delete on public.ts_store_products, public.ts_payment_cards,
  public.ts_store_orders, public.ts_store_order_items, public.ts_admin_accounts,
  public.ts_site_settings to service_role;
grant usage, select on all sequences in schema public to service_role, authenticated;
grant execute on function public.ts_create_store_order(text,text,text,text,text,text,jsonb) to authenticated;
grant execute on function public.ts_submit_receipt(uuid,text) to authenticated;
grant execute on function public.ts_expire_unpaid_orders() to service_role;
grant execute on function public.ts_is_admin() to authenticated;
