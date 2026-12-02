create table if not exists public.ts_site_settings (
 setting_key text primary key, setting_value text not null default '', updated_at timestamptz not null default now()
);
alter table public.ts_site_settings enable row level security;
drop policy if exists "Public can read Tabriz Shose site settings" on public.ts_site_settings;
create policy "Public can read Tabriz Shose site settings" on public.ts_site_settings for select to anon, authenticated using (true);
drop policy if exists "Admins can manage Tabriz Shose site settings" on public.ts_site_settings;
create policy "Admins can manage Tabriz Shose site settings" on public.ts_site_settings for all to authenticated
using ((auth.jwt()->'app_metadata'->>'role')='admin')
with check ((auth.jwt()->'app_metadata'->>'role')='admin');
insert into public.ts_site_settings(setting_key,setting_value) values ('hero_image_url','') on conflict (setting_key) do nothing;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('ts-hero','ts-hero',true,10485760,array['image/png','image/jpeg','image/webp'])
on conflict(id) do update set public=true,file_size_limit=10485760,allowed_mime_types=array['image/png','image/jpeg','image/webp'];
drop policy if exists "Public can view Tabriz Shose hero" on storage.objects;
create policy "Public can view Tabriz Shose hero" on storage.objects for select to anon,authenticated using(bucket_id='ts-hero');
drop policy if exists "Admins can upload Tabriz Shose hero" on storage.objects;
create policy "Admins can upload Tabriz Shose hero" on storage.objects for insert to authenticated
with check(bucket_id='ts-hero' and (auth.jwt()->'app_metadata'->>'role')='admin');
drop policy if exists "Admins can update Tabriz Shose hero" on storage.objects;
create policy "Admins can update Tabriz Shose hero" on storage.objects for update to authenticated
using(bucket_id='ts-hero' and (auth.jwt()->'app_metadata'->>'role')='admin')
with check(bucket_id='ts-hero' and (auth.jwt()->'app_metadata'->>'role')='admin');
drop policy if exists "Admins can delete Tabriz Shose hero" on storage.objects;
create policy "Admins can delete Tabriz Shose hero" on storage.objects for delete to authenticated
using(bucket_id='ts-hero' and (auth.jwt()->'app_metadata'->>'role')='admin');
-- Create manager in Supabase Auth first, then replace email and run:
-- update auth.users set raw_app_meta_data=coalesce(raw_app_meta_data,'{}'::jsonb)||'{"role":"admin"}'::jsonb where email='YOUR_ADMIN_EMAIL';


-- After creating the manager account in Supabase Authentication > Users,
-- replace the email below and run this statement in SQL Editor:
-- UPDATE auth.users
-- SET raw_app_meta_data = COALESCE(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'::jsonb
-- WHERE email = 'manager@example.com';

-- IMPORTANT:
-- Enable Phone provider in Authentication > Providers > Phone.
-- Configure a real SMS provider (Twilio or another supported provider).
-- OTP authentication will not send SMS until this is configured.
