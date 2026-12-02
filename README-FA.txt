# Tabriz Shose — Supabase integration

## Files
- `index.html`: storefront; phone-number OTP sign-in via Supabase Auth.
- `verify.html`: verifies the SMS OTP using Supabase.
- `admin.html`: manager login through Supabase email/password; hero and product image uploads to Supabase Storage.
- `supabase-setup.sql`: creates the public site-settings table, the `ts-hero` Storage bucket, and restrictive admin policies.
- `hero-shoe.png`: local fallback image already referenced by the existing hero animation.

## GitHub Pages
Upload all files to the repository root, preserving these filenames. Enable GitHub Pages from the repository's main branch/root.

## Supabase setup (required)
The project URL and publishable key are already configured in the HTML:
`https://psvesfkxtmlnjyhphsfs.supabase.co`

1. Open Supabase SQL Editor and run `supabase-setup.sql`.
2. In Authentication → Providers → Phone, enable Phone.
3. Configure an SMS provider. Supabase cannot deliver real SMS OTP until a provider is configured.
4. In Authentication → Users, create the manager account with email/password.
5. In SQL Editor, run the manager-role update statement at the end of `supabase-setup.sql`, replacing `manager@example.com` with the manager's actual email.
6. In Authentication → URL Configuration, add the GitHub Pages website URL to the allowed redirect/site URLs if required.

## Important scope / honesty
This update moves customer sign-in and image storage to Supabase. Hero and product images are uploaded to the `ts-hero` bucket; the hero URL is read from `ts_site_settings`. Existing product records, cart, and order records in the supplied site are still stored in browser `localStorage`; they are **not yet migrated to shared Supabase database tables**. This means products/orders are not automatically shared across devices or browsers. The supplied SQL does not claim to migrate them.

The admin role is checked from Supabase `app_metadata`, and Storage/table write policies also require that role. Never place a Supabase `service_role` secret in these HTML files; only the publishable key is included.
