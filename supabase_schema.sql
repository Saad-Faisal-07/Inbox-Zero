-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- 1. Profiles Table (Linked to auth.users)
create table public.profiles (
  id uuid references auth.users on delete cascade primary key,
  username text,
  email text,
  is_pro boolean default false not null,
  pro_expiry timestamp with time zone,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.profiles enable row level security;

create policy "Users can read own profile" on public.profiles
  for select using (auth.uid() = id);

create policy "Users can update own profile" on public.profiles
  for update using (auth.uid() = id);

create policy "Users can insert own profile" on public.profiles
  for insert with check (auth.uid() = id);

-- Trigger to automatically create profile on signup
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, username, email, is_pro)
  values (new.id, split_part(new.email, '@', 1), new.email, false);
  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- 2. VIPs Table
create table public.vips (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references public.profiles(id) on delete cascade not null,
  sender_email text not null,
  sender_name text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique (user_id, sender_email)
);

alter table public.vips enable row level security;

create policy "Users can manage their own VIPs" on public.vips
  for all using (auth.uid() = user_id);

-- 3. Custom Rules Table
create table public.custom_rules (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references public.profiles(id) on delete cascade not null,
  rule_type text not null check (rule_type in ('vip', 'keyword', 'delete', 'archive')),
  value text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.custom_rules enable row level security;

create policy "Users can manage their own rules" on public.custom_rules
  for all using (auth.uid() = user_id);

-- 4. Settings Table
create table public.settings (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references public.profiles(id) on delete cascade unique not null,
  auto_archive_days integer default 90 not null,
  auto_delete_spam boolean default true not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.settings enable row level security;

create policy "Users can manage their own settings" on public.settings
  for all using (auth.uid() = user_id);

-- Trigger to automatically create settings for new profile
create or replace function public.handle_new_profile_settings()
returns trigger as $$
begin
  insert into public.settings (user_id, auto_archive_days, auto_delete_spam)
  values (new.id, 90, true);
  return new;
end;
$$ language plpgsql security definer;

create trigger on_profile_created
  after insert on public.profiles
  for each row execute procedure public.handle_new_profile_settings();

-- 5. Daily Usage Table (For Free Tier limits: 50 sorted emails per day)
create table public.daily_usage (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references public.profiles(id) on delete cascade not null,
  date date default current_date not null,
  count integer default 0 not null,
  unique (user_id, date)
);

alter table public.daily_usage enable row level security;

create policy "Users can read own daily usage" on public.daily_usage
  for select using (auth.uid() = user_id);

create policy "Users can update own daily usage" on public.daily_usage
  for all using (auth.uid() = user_id);

-- 6. Emails Table (Persisted across sessions)
create table public.emails (
  id text primary key, -- Gmail message ID or unique simulated ID
  user_id uuid references public.profiles(id) on delete cascade not null,
  sender_name text,
  sender_email text,
  subject text,
  snippet text,
  body text,
  category text not null,
  internal_date bigint not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.emails enable row level security;

create policy "Users can manage their own emails" on public.emails
  for all using (auth.uid() = user_id);
