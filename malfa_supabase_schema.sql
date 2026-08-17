-- MALFA CAFE MENU - SUPABASE SCHEMA
-- Run this entire file in Supabase SQL Editor.

create extension if not exists pgcrypto;

create table if not exists public.menu_settings (
  id uuid primary key default gen_random_uuid(),
  shop_name text not null default 'ملفا',
  shop_name_en text default 'Malfa',
  description text default 'قهوة مختصة بروح سعودية دافئة',
  logo_url text default '',
  primary_color text not null default '#5B6B45',
  bg_color text not null default '#F6F1E6',
  button_color text not null default '#3E4A2E',
  phone text default '',
  instagram text default '',
  whatsapp text default '',
  location text default '',
  hours text default '8:00 ص - 12:00 م',
  updated_at timestamptz not null default now()
);

insert into public.menu_settings (shop_name,shop_name_en,description,primary_color,bg_color,button_color,hours)
select 'ملفا','Malfa','قهوة مختصة بروح سعودية دافئة','#5B6B45','#F6F1E6','#3E4A2E','8:00 ص - 12:00 م'
where not exists (select 1 from public.menu_settings);

create table if not exists public.menu_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  icon text not null default '☕',
  sort_order integer not null default 0,
  hidden boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.menu_products (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.menu_categories(id) on delete restrict,
  name text not null,
  description text default '',
  price numeric(10,2) not null default 0,
  price_on_request boolean not null default false,
  image_url text default '',
  featured boolean not null default false,
  hidden boolean not null default false,
  sort_order integer not null default 0,
  sizes jsonb not null default '[]'::jsonb,
  addons jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sizes_must_be_array check (jsonb_typeof(sizes) = 'array'),
  constraint addons_must_be_array check (jsonb_typeof(addons) = 'array')
);

create index if not exists idx_products_category on public.menu_products(category_id);
create index if not exists idx_products_sort on public.menu_products(category_id, sort_order);
create index if not exists idx_categories_sort on public.menu_categories(sort_order);

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;

drop trigger if exists menu_settings_updated_at on public.menu_settings;
create trigger menu_settings_updated_at before update on public.menu_settings
for each row execute function public.set_updated_at();

drop trigger if exists menu_categories_updated_at on public.menu_categories;
create trigger menu_categories_updated_at before update on public.menu_categories
for each row execute function public.set_updated_at();

drop trigger if exists menu_products_updated_at on public.menu_products;
create trigger menu_products_updated_at before update on public.menu_products
for each row execute function public.set_updated_at();

create or replace function public.is_menu_admin()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.admin_users
    where user_id = (select auth.uid())
  );
$$;

revoke all on function public.is_menu_admin() from public;
grant execute on function public.is_menu_admin() to anon, authenticated;

alter table public.menu_settings enable row level security;
alter table public.menu_categories enable row level security;
alter table public.menu_products enable row level security;
alter table public.admin_users enable row level security;

drop policy if exists "public read settings" on public.menu_settings;
drop policy if exists "admin insert settings" on public.menu_settings;
drop policy if exists "admin update settings" on public.menu_settings;
drop policy if exists "admin delete settings" on public.menu_settings;
create policy "public read settings" on public.menu_settings for select to anon, authenticated using (true);
create policy "admin insert settings" on public.menu_settings for insert to authenticated with check ((select public.is_menu_admin()));
create policy "admin update settings" on public.menu_settings for update to authenticated using ((select public.is_menu_admin())) with check ((select public.is_menu_admin()));
create policy "admin delete settings" on public.menu_settings for delete to authenticated using ((select public.is_menu_admin()));

drop policy if exists "public read categories" on public.menu_categories;
drop policy if exists "admin insert categories" on public.menu_categories;
drop policy if exists "admin update categories" on public.menu_categories;
drop policy if exists "admin delete categories" on public.menu_categories;
create policy "public read categories" on public.menu_categories for select to anon, authenticated using (true);
create policy "admin insert categories" on public.menu_categories for insert to authenticated with check ((select public.is_menu_admin()));
create policy "admin update categories" on public.menu_categories for update to authenticated using ((select public.is_menu_admin())) with check ((select public.is_menu_admin()));
create policy "admin delete categories" on public.menu_categories for delete to authenticated using ((select public.is_menu_admin()));

drop policy if exists "public read products" on public.menu_products;
drop policy if exists "admin insert products" on public.menu_products;
drop policy if exists "admin update products" on public.menu_products;
drop policy if exists "admin delete products" on public.menu_products;
create policy "public read products" on public.menu_products for select to anon, authenticated using (true);
create policy "admin insert products" on public.menu_products for insert to authenticated with check ((select public.is_menu_admin()));
create policy "admin update products" on public.menu_products for update to authenticated using ((select public.is_menu_admin())) with check ((select public.is_menu_admin()));
create policy "admin delete products" on public.menu_products for delete to authenticated using ((select public.is_menu_admin()));

create policy "admin read own record" on public.admin_users
for select to authenticated using (user_id = (select auth.uid()));

grant select on public.menu_settings, public.menu_categories, public.menu_products to anon, authenticated;
grant insert, update, delete on public.menu_settings, public.menu_categories, public.menu_products to authenticated;
grant select on public.admin_users to authenticated;

insert into storage.buckets (id, name, public)
values ('menu-images','menu-images',true)
on conflict (id) do update set public = true;

drop policy if exists "public view menu images" on storage.objects;
drop policy if exists "admin upload menu images" on storage.objects;
drop policy if exists "admin update menu images" on storage.objects;
drop policy if exists "admin delete menu images" on storage.objects;

create policy "public view menu images" on storage.objects
for select to anon, authenticated
using (bucket_id = 'menu-images');

create policy "admin upload menu images" on storage.objects
for insert to authenticated
with check (bucket_id = 'menu-images' and (select public.is_menu_admin()));

create policy "admin update menu images" on storage.objects
for update to authenticated
using (bucket_id = 'menu-images' and (select public.is_menu_admin()))
with check (bucket_id = 'menu-images' and (select public.is_menu_admin()));

create policy "admin delete menu images" on storage.objects
for delete to authenticated
using (bucket_id = 'menu-images' and (select public.is_menu_admin()));

insert into public.menu_categories (id,name,icon,sort_order,hidden) values
('00000000-0000-0000-0000-000000000001','القهوة الساخنة','☕',0,false),
('00000000-0000-0000-0000-000000000002','القهوة الباردة','🧊',1,false),
('00000000-0000-0000-0000-000000000003','الحلويات','🍰',2,false)
on conflict (id) do nothing;

insert into public.menu_products
(id,category_id,name,description,price,price_on_request,image_url,featured,hidden,sort_order,sizes,addons) values
('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','لاتيه','إسبريسو مع حليب مبخّر ورغوة ناعمة',22,false,'',true,false,0,'[]','[]'),
('10000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002','آيس أمريكانو','إسبريسو مضاعف مع ماء بارد وثلج',18,false,'',false,false,0,'[]','[]'),
('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000003','تشيز كيك التوت','طبقة جبن كريمي مع صوص التوت الطازج',28,false,'',true,false,0,'[]','[]')
on conflict (id) do nothing;

-- بعد إنشاء حساب الإدارة من Supabase Authentication > Users:
-- insert into public.admin_users (user_id)
-- values ('ضع-UUID-حساب-الإدارة-هنا');
