-- Tabriz Shose support ticket system. Already applied to the connected Supabase project.
create table if not exists public.ts_support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  phone text not null,
  subject text not null check (char_length(subject) between 3 and 120),
  message text not null check (char_length(message) between 5 and 5000),
  status text not null default 'new' check (status in ('new','answered','closed')),
  admin_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists ts_support_tickets_user_created_idx on public.ts_support_tickets(user_id, created_at desc);
create index if not exists ts_support_tickets_status_created_idx on public.ts_support_tickets(status, created_at desc);
alter table public.ts_support_tickets enable row level security;
grant select, insert, update on public.ts_support_tickets to authenticated;
drop policy if exists "customers create own support tickets" on public.ts_support_tickets;
create policy "customers create own support tickets" on public.ts_support_tickets for insert to authenticated
with check (auth.uid() = user_id and char_length(subject) between 3 and 120 and char_length(message) between 5 and 5000);
drop policy if exists "customers read own support tickets" on public.ts_support_tickets;
create policy "customers read own support tickets" on public.ts_support_tickets for select to authenticated
using (auth.uid() = user_id or (auth.jwt()->'app_metadata'->>'role') = 'admin');
drop policy if exists "admins update support tickets" on public.ts_support_tickets;
create policy "admins update support tickets" on public.ts_support_tickets for update to authenticated
using ((auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((auth.jwt()->'app_metadata'->>'role') = 'admin');
