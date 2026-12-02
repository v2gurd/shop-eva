TABRIZ SHOSE — Update pack

Files:
- index.html: removes the featured price from the animated hero; adds customer support ticket submission and tracking.
- admin.html: manager username login via the existing Supabase Edge Function; adds an admin ticket inbox with reply and status management.
- support-tickets.sql: database migration. It has already been applied to the connected Supabase project.

Upload index.html and admin.html to the ROOT of the GitHub Pages repository, replacing the existing files. Keep verify.html and existing images/assets unchanged. Do NOT upload Tabriz-Shose-Create-Manager.html again.

Instagram and direct support links are intentionally hidden until the exact Instagram username and support Telegram username are supplied.
Customer ticket submission requires phone OTP sign-in. Tickets are stored in Supabase with RLS: customers see only their own tickets; admins can read and reply to all tickets.
